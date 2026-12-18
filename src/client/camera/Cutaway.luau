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
	model: Model, -- the Wall_<id> model; a rebuilt wall is a new model, so the old state is dropped
	conns: { RBXScriptConnection }, -- flaw hooks of this wall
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
local roomRoot: Instance? = nil -- the plot's Room model
local reconcileRunning = false
local reconcileAgain = false
local origin: CFrame = CFrame.new()
-- Decision F13: the room holding the camera focus decides which interior walls stand.
local rooms: { CutawayMath.RoomRect } = {}
local focusedId: string? = nil
-- The wall tool hides the run it is moving (client only): all of its parts stay fully transparent.
local hiddenId: string? = nil
-- What CutawayMath.cutSet reads per wall. A wall's face line never changes, so the list is rebuilt
-- only when `walls` changes (reconcile, stop), not on every camera pose.
local infos: { CutawayMath.WallInfo } = {}
local infosDirty = true

-- Children ignore their parent's LocalTransparencyModifier, so each mark gets the wall's alpha.
local function applyFlaw(w: WallState, child: Instance)
	if child:IsA("BasePart") and child.Name == FLAW_NAME then
		child.LocalTransparencyModifier = if child:GetAttribute(PREVIEW_HIDDEN) == true or w.id == hiddenId
			then 1
			else w.alpha
	end
end

local function apply(w: WallState)
	local gone = w.id == hiddenId
	local alpha = if gone then 1 else w.alpha
	local stubAlpha = if gone then 1 else 1 - w.alpha
	for _, child in w.full:GetChildren() do
		applyFlaw(w, child)
	end
	w.full.LocalTransparencyModifier = alpha
	w.stub.LocalTransparencyModifier = stubAlpha
	for _, p in w.extraFull do
		p.LocalTransparencyModifier = alpha
	end
	for _, p in w.trim do
		p.LocalTransparencyModifier = alpha
	end
	for _, p in w.extraStub do
		p.LocalTransparencyModifier = stubAlpha
	end
	for i = #w.mounted, 1, -1 do
		local p = w.mounted[i]
		if p.Parent == nil then
			table.remove(w.mounted, i)
		else
			p.LocalTransparencyModifier = alpha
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
local function evaluate(snap: boolean, snapOnly: { [WallState]: boolean }?)
	local eyeWorld = DollhouseCamera.getPose()
	local eye = origin:PointToObjectSpace(eyeWorld)
	if infosDirty then
		infos = {}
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
		infosDirty = false
	end
	local f = DollhouseCamera.getFocus()
	focusedId = CutawayMath.focusedRoom(rooms, f.x, f.z, focusedId)
	local focus = CutawayMath.focusOf(rooms, focusedId)
	local set = CutawayMath.cutSet(infos, Units.toMeters(eye.X), Units.toMeters(eye.Z), focus)
	local animate = false
	for _, w in walls do
		local goal = if set[w.id] then 1 else 0
		local snapThis = snap or (snapOnly ~= nil and snapOnly[w] == true)
		if goal ~= w.goal or snapThis then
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
			if snapThis then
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
		w.conns,
		w.full.ChildAdded:Connect(function(child)
			watchFlaw(w, child)
		end)
	)
	table.insert(
		w.conns,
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
	hiddenId = nil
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
		for _, conn in w.conns do
			conn:Disconnect()
		end
		table.clear(w.conns)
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
	infos, infosDirty = {}, true
	rooms = {}
	focusedId = nil
	furnitureFolder = nil
	rescanPending = false
	roomRoot = nil
	reconcileRunning = false
	reconcileAgain = false
end

local function isWallModel(inst: Instance): boolean
	return inst:IsA("Model") and string.sub(inst.Name, 1, 5) == "Wall_"
end

-- Reads one Wall_<id> model into a WallState. Yields while Full and Stub replicate. Nil when the
-- model is not a complete wall (it is warned about) or was removed meanwhile.
local function readWall(child: Model, gen: number): WallState?
	local full = child:FindFirstChild("Full") or child:WaitForChild("Full", WAIT_TIMEOUT)
	local stub = child:FindFirstChild("Stub") or child:WaitForChild("Stub", WAIT_TIMEOUT)
	if gen ~= generation or child.Parent == nil then
		return nil -- stopped, restarted or replaced while waiting
	end
	if not (full and stub and full:IsA("BasePart") and stub:IsA("BasePart")) then
		warn("Cutaway: " .. child.Name .. " is missing Full or Stub")
		return nil
	end
	local nx = child:GetAttribute("NormalX")
	local nz = child:GetAttribute("NormalZ")
	if not (type(nx) == "number" and type(nz) == "number") then
		warn("Cutaway: " .. child.Name .. " has no NormalX or NormalZ")
		return nil
	end
	-- the wall's face line: the part centre pulled back by half its thickness
	local localN = origin:VectorToObjectSpace(Vector3.new(nx, 0, nz))
	local c = origin:PointToObjectSpace(full.Position)
	local half = Units.toMeters(full.Size.Z) / 2
	local lnx, lnz = localN.X, localN.Z
	-- HouseBuilder names the face midpoint, because a wall with openings has a Full piece that is not
	-- centred on the wall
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
	-- a run has Full, Full_2 ... (one slab per face span) and Stub, Stub_2 ...
	for _, piece in child:GetChildren() do
		if piece:IsA("BasePart") and piece ~= full and piece ~= stub then
			if string.sub(piece.Name, 1, 5) == "Full_" then
				table.insert(extraFull, piece)
			elseif string.sub(piece.Name, 1, 5) == "Stub_" then
				table.insert(extraStub, piece)
			elseif piece:GetAttribute("Skin") == true then
				-- HouseBuilder's siding skin on an exterior wall: it is cut with the wall piece it covers
				if string.sub(piece.Name, 1, 8) == "SkinFull" then
					table.insert(extraFull, piece)
				elseif string.sub(piece.Name, 1, 8) == "SkinStub" then
					table.insert(extraStub, piece)
				end
			end
		end
	end
	return {
		id = string.sub(child.Name, 6),
		model = child,
		conns = {},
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
	}
end

-- A rebuilt wall is a new model and the old one is destroyed, so there is nothing to restore.
local function dropWall(w: WallState)
	for _, conn in w.marks do
		conn:Disconnect()
	end
	for _, conn in w.conns do
		conn:Disconnect()
	end
	table.clear(w.marks)
	table.clear(w.conns)
end

-- Brings `walls` in line with the Wall_ models under the room: drops the states of models that are
-- gone, reads the new ones. HouseBuilder.update replaces the runs an edit touches (and a round
-- reset puts them back), and each replacement lands here through ChildAdded and ChildRemoved.
local function reconcileOnce(gen: number)
	local root = roomRoot
	if root == nil then
		return
	end
	local changed = false
	-- only the walls read now snap to their cut state; the others keep their fade
	local read: { [WallState]: boolean } = {}
	for i = #walls, 1, -1 do
		local w = walls[i]
		if w.model.Parent ~= root then
			dropWall(w)
			table.remove(walls, i)
			changed = true
		end
	end
	local known: { [Instance]: boolean } = {}
	for _, w in walls do
		known[w.model] = true
	end
	local fresh: { Model } = {}
	for _, child in root:GetChildren() do
		if isWallModel(child) and not known[child] then
			table.insert(fresh, child :: Model)
		end
	end
	for _, child in fresh do
		local w = readWall(child, gen)
		if gen ~= generation then
			return
		end
		if w ~= nil and child.Parent == root then
			w.stub.LocalTransparencyModifier = 1
			for _, p in w.extraStub do
				p.LocalTransparencyModifier = 1
			end
			hookFlaws(w)
			table.insert(walls, w)
			read[w] = true
			changed = true
		end
	end
	if changed then
		infosDirty = true
		evaluate(false, read)
	end
end

local function requestReconcile()
	if reconcileRunning then
		reconcileAgain = true
		return
	end
	reconcileRunning = true
	local gen = generation
	task.spawn(function()
		repeat
			reconcileAgain = false
			local ok, err = pcall(reconcileOnce, gen)
			if not ok then
				warn("Cutaway: rescan failed: " .. tostring(err))
			end
			if gen ~= generation then
				return -- stop() reset the flags
			end
		until not reconcileAgain
		reconcileRunning = false
	end)
end

-- The live zone changed (wall edits merged or split rooms): the focus test reads the new rects.
function Cutaway.setZone(zone: Types.ZoneDef)
	local list: { CutawayMath.RoomRect } = {}
	for _, r in zone.rooms do
		table.insert(list, { id = r.id, min = { x = r.min.x, z = r.min.z }, size = { x = r.size.x, z = r.size.z } })
	end
	rooms = list
	if disconnectPose ~= nil then
		evaluate(false)
	end
end

-- Follows the Wall_ models of the room: every interior run and exterior wall, in scope or not (the
-- house reads as one, so out of scope rooms keep the cutaway and are never greyed). It hides every
-- stub at once, then follows the camera. Models that appear later (a wall edit, a round reset)
-- are picked up and models that vanish are dropped. Call after DollhouseCamera.start. origin_ is
-- the PlotOrigin CFrame. zone gives the room rects (room-local meters, the camera focus's space);
-- without it every interior wall stays cut.
function Cutaway.start(roomModel: Model, origin_: CFrame, zone: Types.ZoneDef?)
	Cutaway.stop()
	origin = origin_
	roomRoot = roomModel
	if zone then
		Cutaway.setZone(zone)
	end
	local plot = roomModel.Parent
	furnitureFolder = if plot then plot:FindFirstChild("Furniture") else nil

	table.insert(
		connections,
		roomModel.ChildAdded:Connect(function(child)
			if isWallModel(child) then
				requestReconcile()
			end
		end)
	)
	table.insert(
		connections,
		roomModel.ChildRemoved:Connect(function(child)
			if isWallModel(child) then
				requestReconcile()
			end
		end)
	)
	if furnitureFolder then
		hookFurniture(furnitureFolder)
	elseif plot then
		table.insert(
			connections,
			plot.ChildAdded:Connect(function(child)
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
	requestReconcile()
end

-- Hides the run (the wall tool draws its replacement) or shows it again with nil. Client only. A
-- run that is rebuilt while hidden stays hidden (apply reads the id).
function Cutaway.setHidden(runId: string?)
	local before = hiddenId
	hiddenId = runId
	for _, w in walls do
		if w.id == before or w.id == runId then
			apply(w)
		end
	end
end

-- Looks for Wall_ models again. Main calls it when a round resets, in case a rebuild did not
-- announce itself.
function Cutaway.rescan()
	if roomRoot ~= nil then
		requestReconcile()
	end
end

return Cutaway
