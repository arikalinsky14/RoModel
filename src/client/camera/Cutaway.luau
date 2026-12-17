--!strict
-- Drops the walls that face the camera to stubs and fades them back when the camera moves on.
-- Fades run on a per-frame lerp owned here: TweenService works on serialized properties and
-- LocalTransparencyModifier is not one, so a NumberValue tween or a lerp is the safe route.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CutawayMath = require(ReplicatedStorage.Shared.camera.CutawayMath)
local Types = require(ReplicatedStorage.Shared.Types)
local Units = require(ReplicatedStorage.Shared.Units)
local DollhouseCamera = require("./DollhouseCamera")

local FADE_SECONDS = 0.15
local WAIT_TIMEOUT = 10
-- SurfacePainter's mark on a wall's Full. RenovateController sets the attribute, on this client
-- only, while a preview hides the server's mark.
local FLAW_NAME = "Flaw"
local PREVIEW_HIDDEN = "PreviewHidden"

type WallState = {
	id: string,
	full: BasePart,
	stub: BasePart,
	extraFull: { BasePart }, -- Full_2 ... : the other solid pieces of a wall with openings
	extraStub: { BasePart }, -- Stub_2 ...
	trim: { BasePart }, -- frames, glass and door slabs; they fade with the wall
	trimShadow: { [BasePart]: boolean }, -- each trim part's own CastShadow, restored by stop()
	midX: number,
	midZ: number,
	normalX: number,
	normalZ: number,
	interior: boolean,
	castShadow: boolean,
	alpha: number, -- 0 = full wall shown, 1 = cut down to the stub
	goal: number,
	mounted: { BasePart },
	marks: { [Instance]: RBXScriptConnection }, -- one per Flaw child of full
}

local Cutaway = {}

local walls: { WallState } = {}
local furnitureFolder: Instance? = nil
local disconnectPose: (() -> ())? = nil
local connections: { RBXScriptConnection } = {}
local fadeConn: RBXScriptConnection? = nil
local rescanPending = false
local generation = 0
local origin: CFrame = CFrame.new()
-- Decision F13: the room holding the camera focus decides which interior walls stand.
local rooms: { CutawayMath.RoomRect } = {}
local focusedId: string? = nil

-- Children ignore their parent's LocalTransparencyModifier, so each mark gets the wall's alpha.
local function applyFlaw(w: WallState, child: Instance)
	if child:IsA("BasePart") and child.Name == FLAW_NAME then
		child.LocalTransparencyModifier = if child:GetAttribute(PREVIEW_HIDDEN) == true then 1 else w.alpha
	end
end

local function apply(w: WallState)
	for _, child in w.full:GetChildren() do
		applyFlaw(w, child)
	end
	w.full.LocalTransparencyModifier = w.alpha
	w.stub.LocalTransparencyModifier = 1 - w.alpha
	for _, p in w.extraFull do
		p.LocalTransparencyModifier = w.alpha
	end
	for _, p in w.trim do
		p.LocalTransparencyModifier = w.alpha
	end
	for _, p in w.extraStub do
		p.LocalTransparencyModifier = 1 - w.alpha
	end
	for i = #w.mounted, 1, -1 do
		local p = w.mounted[i]
		if p.Parent == nil then
			table.remove(w.mounted, i)
		else
			p.LocalTransparencyModifier = w.alpha
		end
	end
end

local function collectMounted(w: WallState)
	local list: { BasePart } = {}
	local folder = furnitureFolder
	if folder then
		for _, item in folder:GetChildren() do
			if item:GetAttribute("MountedOn") == w.id then
				if item:IsA("BasePart") then
					table.insert(list, item)
				end
				for _, d in item:GetDescendants() do
					if d:IsA("BasePart") then
						table.insert(list, d)
					end
				end
			end
		end
	end
	for _, p in w.mounted do
		if not table.find(list, p) and p.Parent ~= nil then
			p.LocalTransparencyModifier = 0
		end
	end
	w.mounted = list
end

local function stopFade()
	if fadeConn then
		fadeConn:Disconnect()
		fadeConn = nil
	end
end

local function fadeStep(dt: number)
	local moving = false
	local delta = dt / FADE_SECONDS
	for _, w in walls do
		if w.alpha ~= w.goal then
			if w.goal > w.alpha then
				w.alpha = math.min(w.goal, w.alpha + delta)
			else
				w.alpha = math.max(w.goal, w.alpha - delta)
			end
			apply(w)
			moving = moving or w.alpha ~= w.goal
		end
	end
	if not moving then
		stopFade()
	end
end

local function startFade()
	if fadeConn == nil then
		fadeConn = RunService.RenderStepped:Connect(fadeStep)
	end
end

-- Everything below is room-local meters: the eye, wall face midpoints and normals.
-- Runs on every pose change, which covers yaw changes and every focus move (including those under
-- 0.25 m); the pose changes whenever the eye can change, so nothing is skipped.
local function evaluate(snap: boolean)
	local eyeWorld = DollhouseCamera.getPose()
	local eye = origin:PointToObjectSpace(eyeWorld)
	local infos: { CutawayMath.WallInfo } = {}
	for _, w in walls do
		table.insert(infos, {
			id = w.id,
			midX = w.midX,
			midZ = w.midZ,
			normalX = w.normalX,
			normalZ = w.normalZ,
			interior = w.interior,
		})
	end
	local f = DollhouseCamera.getFocus()
	focusedId = CutawayMath.focusedRoom(rooms, f.x, f.z, focusedId)
	local focus = CutawayMath.focusOf(rooms, focusedId)
	local set = CutawayMath.cutSet(infos, Units.toMeters(eye.X), Units.toMeters(eye.Z), focus)
	local animate = false
	for _, w in walls do
		local goal = if set[w.id] then 1 else 0
		if goal ~= w.goal or snap then
			w.goal = goal
			w.full.CastShadow = goal == 0 and w.castShadow
			for _, p in w.extraFull do
				p.CastShadow = goal == 0 and w.castShadow
			end
			for _, p in w.trim do
				-- each trim part keeps its own shadow flag (glass never casts)
				p.CastShadow = goal == 0 and w.trimShadow[p] == true
			end
			collectMounted(w)
			if snap then
				w.alpha = goal
				apply(w)
			end
		end
		if w.alpha ~= w.goal then
			animate = true
		end
	end
	if animate then
		startFade()
	end
end

local function onPoseChanged()
	evaluate(false)
end

local function rescan()
	for _, w in walls do
		collectMounted(w)
		apply(w)
	end
end

local function hookFurniture(folder: Instance)
	table.insert(
		connections,
		folder.DescendantAdded:Connect(function(d)
			if d:GetAttribute("MountedOn") == nil or rescanPending then
				return
			end
			rescanPending = true
			task.defer(function()
				if not rescanPending then
					return
				end
				rescanPending = false
				rescan()
			end)
		end)
	)
end

local function watchFlaw(w: WallState, child: Instance)
	if not (child:IsA("BasePart") and child.Name == FLAW_NAME) then
		return
	end
	if w.marks[child] == nil then
		w.marks[child] = child:GetAttributeChangedSignal(PREVIEW_HIDDEN):Connect(function()
			applyFlaw(w, child)
		end)
	end
	applyFlaw(w, child)
end

local function unwatchFlaw(w: WallState, child: Instance)
	local conn = w.marks[child]
	if conn then
		conn:Disconnect()
		w.marks[child] = nil
	end
end

-- Covers marks already on the wall and ones a later repaint or undo adds.
local function hookFlaws(w: WallState)
	table.insert(
		connections,
		w.full.ChildAdded:Connect(function(child)
			watchFlaw(w, child)
		end)
	)
	table.insert(
		connections,
		w.full.ChildRemoved:Connect(function(child)
			unwatchFlaw(w, child)
		end)
	)
	for _, child in w.full:GetChildren() do
		watchFlaw(w, child)
	end
end

-- Id of the room holding the camera focus, or nil before the first pose or without zone rooms.
function Cutaway.focusedRoomId(): string?
	return focusedId
end

-- True while the wall is cut (or fading toward the stub), so its Full part must not be tapped.
function Cutaway.isCut(wallId: string): boolean
	for _, w in walls do
		if w.id == wallId then
			return w.goal == 1
		end
	end
	return false
end

function Cutaway.stop()
	generation += 1
	if disconnectPose then
		disconnectPose()
		disconnectPose = nil
	end
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	stopFade()
	for _, w in walls do
		w.alpha, w.goal = 0, 0
		for _, conn in w.marks do
			conn:Disconnect()
		end
		table.clear(w.marks)
		for _, child in w.full:GetChildren() do
			applyFlaw(w, child)
		end
		w.full.CastShadow = w.castShadow
		w.full.LocalTransparencyModifier = 0
		w.stub.LocalTransparencyModifier = 1
		for _, p in w.extraFull do
			p.CastShadow = w.castShadow
			p.LocalTransparencyModifier = 0
		end
		for _, p in w.trim do
			p.CastShadow = w.trimShadow[p] == true
			p.LocalTransparencyModifier = 0
		end
		for _, p in w.extraStub do
			p.LocalTransparencyModifier = 1
		end
		for _, p in w.mounted do
			p.LocalTransparencyModifier = 0
		end
	end
	table.clear(walls)
	rooms = {}
	focusedId = nil
	furnitureFolder = nil
	rescanPending = false
end

-- Waits for each Wall_<id> to have its Full and Stub, hides every stub at once, then follows the
-- camera. Call after DollhouseCamera.start. origin is the PlotOrigin CFrame. zone gives the room
-- rects (room-local meters, the camera focus's space); without it every interior wall stays cut.
function Cutaway.start(roomModel: Model, origin_: CFrame, zone: Types.ZoneDef?)
	Cutaway.stop()
	origin = origin_
	local list: { CutawayMath.RoomRect } = {}
	if zone then
		for _, r in zone.rooms do
			table.insert(list, { id = r.id, min = { x = r.min.x, z = r.min.z }, size = { x = r.size.x, z = r.size.z } })
		end
	end
	rooms = list
	local gen = generation
	local plot = roomModel.Parent
	furnitureFolder = if plot then plot:FindFirstChild("Furniture") else nil

	local found: { WallState } = {}
	for _, child in roomModel:GetChildren() do
		if child:IsA("Model") and string.sub(child.Name, 1, 5) == "Wall_" then
			local full = child:WaitForChild("Full", WAIT_TIMEOUT)
			local stub = child:WaitForChild("Stub", WAIT_TIMEOUT)
			if gen ~= generation then
				return -- stopped or restarted while waiting
			end
			if full and stub and full:IsA("BasePart") and stub:IsA("BasePart") then
				local nx = child:GetAttribute("NormalX")
				local nz = child:GetAttribute("NormalZ")
				if type(nx) == "number" and type(nz) == "number" then
					-- the wall's face line: the part centre pulled back by half its thickness
					local localN = origin:VectorToObjectSpace(Vector3.new(nx, 0, nz))
					local c = origin:PointToObjectSpace(full.Position)
					local half = Units.toMeters(full.Size.Z) / 2
					local lnx, lnz = localN.X, localN.Z
					-- RoomBuilder names the face midpoint, because a wall with openings has a Full
					-- piece that is not centred on the wall
					local attrX, attrZ = child:GetAttribute("MidX"), child:GetAttribute("MidZ")
					local midX = Units.toMeters(c.X) - lnx * half
					local midZ = Units.toMeters(c.Z) - lnz * half
					if type(attrX) == "number" and type(attrZ) == "number" then
						midX, midZ = attrX, attrZ
					end
					local extraFull: { BasePart } = {}
					local extraStub: { BasePart } = {}
					local trim: { BasePart } = {}
					local trimShadow: { [BasePart]: boolean } = {}
					local trimModel = child:FindFirstChild("Trim")
					if trimModel then
						for _, piece in trimModel:GetChildren() do
							if piece:IsA("BasePart") and piece:GetAttribute("Trim") == true then
								table.insert(trim, piece)
								trimShadow[piece] = piece.CastShadow
							end
						end
					end
					for _, piece in child:GetChildren() do
						if piece:IsA("BasePart") and piece ~= full and piece ~= stub then
							if string.sub(piece.Name, 1, 5) == "Full_" then
								table.insert(extraFull, piece)
							elseif string.sub(piece.Name, 1, 5) == "Stub_" then
								table.insert(extraStub, piece)
							end
						end
					end
					table.insert(found, {
						id = string.sub(child.Name, 6),
						full = full,
						stub = stub,
						extraFull = extraFull,
						extraStub = extraStub,
						trim = trim,
						trimShadow = trimShadow,
						midX = midX,
						midZ = midZ,
						normalX = lnx,
						normalZ = lnz,
						interior = child:GetAttribute("Interior") == true,
						castShadow = full.CastShadow,
						alpha = 0,
						goal = 0,
						mounted = {} :: { BasePart },
						marks = {} :: { [Instance]: RBXScriptConnection },
					})
				else
					warn("Cutaway: " .. child.Name .. " has no NormalX or NormalZ")
				end
			else
				warn("Cutaway: " .. child.Name .. " is missing Full or Stub")
			end
		end
	end
	walls = found
	for _, w in walls do
		w.stub.LocalTransparencyModifier = 1
		for _, p in w.extraStub do
			p.LocalTransparencyModifier = 1
		end
		hookFlaws(w)
	end
	local plotInst = plot
	if furnitureFolder then
		hookFurniture(furnitureFolder)
	elseif plotInst then
		table.insert(
			connections,
			plotInst.ChildAdded:Connect(function(child)
				if child.Name == "Furniture" and furnitureFolder == nil then
					furnitureFolder = child
					hookFurniture(child)
					rescan()
				end
			end)
		)
	end
	evaluate(true)
	disconnectPose = DollhouseCamera.onChanged(onPoseChanged)
end

return Cutaway
