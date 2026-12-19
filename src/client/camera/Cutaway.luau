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
local SLICE = 0.004 -- seconds of wall reading per frame; a house with many walls is read over a few frames
-- SurfacePainter's mark on a wall's Full. RenovateController sets the attribute, on this client
-- only, while a preview hides the server's mark.
local FLAW_NAME = "Flaw"
local PREVIEW_HIDDEN = "PreviewHidden"

-- One part that fades with its wall. A run is cut per stretch (decision F13 meets a long wall): u is
-- the part's position along the run in room-local metres, and the part is cut only when the run is
-- cut and u lies in front of the focused room. Parts of a wall carry their own fade.
type Item = {
	part: BasePart,
	kind: string, -- "full" (solid, trim, skin), "stub" or "mounted"
	u: number,
	alpha: number, -- 0 = full wall shown, 1 = cut down to the stub
	goal: number,
	shadow: boolean, -- the part's own CastShadow when the wall stands, restored by stop()
}

type WallState = {
	id: string,
	model: Model, -- the Wall_<id> model; a rebuilt wall is a new model, so the old state is dropped
	conns: { RBXScriptConnection }, -- flaw hooks of this wall
	full: BasePart,
	stub: BasePart,
	fullItem: Item, -- the Full part's item; the flaw marks follow its alpha
	items: { Item }, -- Full, Full_n, Stub, Stub_n, skins and trim
	midX: number,
	midZ: number,
	normalX: number,
	normalZ: number,
	interior: boolean,
	rooms: { string }, -- the rooms its faces look into (the model's Rooms attribute)
	alongX: boolean, -- the run goes along room-local x
	key: string, -- cut state and focused room at the last mounted scan
	cut: boolean, -- the run as a whole faces the eye (CutawayMath.cutSet)
	mounted: { Item },
	marks: { [Instance]: RBXScriptConnection }, -- one per Flaw child of full
}

local Cutaway = {}

-- Eye mode stands inside the room: no wall is cut while suspended (Cutaway.setSuspended).
local suspended = false

local walls: { WallState } = {}
local furnitureFolder: Instance? = nil
local disconnectPose: (() -> ())? = nil
local connections: { RBXScriptConnection } = {}
local fadeConn: RBXScriptConnection? = nil
local rescanPending = false
local generation = 0
local roomRoot: Instance? = nil -- the plot's Room model
local reconcileRunning = false
local firstRead = false -- start() just ran: its first reconcile reads every wall at once (no unread walls stand on screen)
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

-- The stretches of a wall's axis that the focused room covers; nil cuts the whole run.
local function focusRanges(w: WallState): { CutawayMath.Range }?
	return CutawayMath.rangesOf(rooms, focusedId, w.alongX)
end

-- Children ignore their parent's LocalTransparencyModifier, so each mark gets the wall's alpha.
local function applyFlaw(w: WallState, child: Instance)
	if child:IsA("BasePart") and child.Name == FLAW_NAME then
		child.LocalTransparencyModifier = if child:GetAttribute(PREVIEW_HIDDEN) == true or w.id == hiddenId
			then 1
			else w.fullItem.alpha
	end
end

local function applyItem(w: WallState, it: Item)
	local gone = w.id == hiddenId
	if it.kind == "stub" then
		it.part.LocalTransparencyModifier = if gone then 1 else 1 - it.alpha
	else
		it.part.LocalTransparencyModifier = if gone then 1 else it.alpha
	end
end

local function apply(w: WallState)
	for _, child in w.full:GetChildren() do
		applyFlaw(w, child)
	end
	for _, it in w.items do
		applyItem(w, it)
	end
	for i = #w.mounted, 1, -1 do
		local it = w.mounted[i]
		if it.part.Parent == nil then
			table.remove(w.mounted, i)
		else
			applyItem(w, it)
		end
	end
end

-- Position along the run, room-local metres, of a world position.
local function alongOf(w: WallState, world: Vector3): number
	local p = origin:PointToObjectSpace(world)
	return Units.toMeters(if w.alongX then p.X else p.Z)
end

local function collectMounted(w: WallState)
	local list: { Item } = {}
	local old: { [BasePart]: Item } = {}
	for _, it in w.mounted do
		old[it.part] = it
	end
	local folder = furnitureFolder
	if folder then
		for _, item in folder:GetChildren() do
			if item:GetAttribute("MountedOn") == w.id then
				-- the whole item follows the stretch its pivot hangs on
				local pivot: Vector3? = nil
				if item:IsA("BasePart") then
					pivot = item.Position
				elseif item:IsA("Model") then
					pivot = item:GetPivot().Position
				end
				local u = if pivot then alongOf(w, pivot) else 0
				local parts: { BasePart } = {}
				if item:IsA("BasePart") then
					table.insert(parts, item)
				end
				for _, d in item:GetDescendants() do
					if d:IsA("BasePart") then
						table.insert(parts, d)
					end
				end
				for _, part in parts do
					local it = old[part]
					if it == nil then
						it = { part = part, kind = "mounted", u = u, alpha = 0, goal = 0, shadow = true }
						-- joins at the state of its stretch, so it does not pop
						local g = if w.cut and CutawayMath.inRanges(u, focusRanges(w)) then 1 else 0
						it.alpha, it.goal = g, g
					else
						it.u = u
					end
					table.insert(list, it)
				end
			end
		end
	end
	local kept: { [BasePart]: boolean } = {}
	for _, it in list do
		kept[it.part] = true
	end
	for part in old do
		if not kept[part] and part.Parent ~= nil then
			part.LocalTransparencyModifier = 0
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

local function stepItem(it: Item, delta: number): boolean
	if it.alpha == it.goal then
		return false
	end
	if it.goal > it.alpha then
		it.alpha = math.min(it.goal, it.alpha + delta)
	else
		it.alpha = math.max(it.goal, it.alpha - delta)
	end
	return true
end

local function fadeStep(dt: number)
	local moving = false
	local delta = dt / FADE_SECONDS
	for _, w in walls do
		local changed = false
		for _, it in w.items do
			if stepItem(it, delta) then
				changed = true
				moving = moving or it.alpha ~= it.goal
			end
		end
		for _, it in w.mounted do
			if stepItem(it, delta) then
				changed = true
				moving = moving or it.alpha ~= it.goal
			end
		end
		if changed then
			apply(w)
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
				rooms = w.rooms,
			})
		end
		infosDirty = false
	end
	local f = DollhouseCamera.getFocus()
	focusedId = CutawayMath.focusedRoom(rooms, f.x, f.z, focusedId)
	local focus = CutawayMath.focusOf(rooms, focusedId)
	local set: { [string]: boolean } = if suspended
		then {}
		else CutawayMath.cutSet(infos, Units.toMeters(eye.X), Units.toMeters(eye.Z), focus)
	local animate = false
	for _, w in walls do
		w.cut = set[w.id] == true
		local ranges = focusRanges(w)
		local snapThis = snap or (snapOnly ~= nil and snapOnly[w] == true)
		local dirty = false
		local function settle(it: Item)
			local goal = if w.cut and CutawayMath.inRanges(it.u, ranges) then 1 else 0
			if goal ~= it.goal or snapThis then
				it.goal = goal
				if it.kind == "full" then
					it.part.CastShadow = goal == 0 and it.shadow
				end
				if snapThis then
					it.alpha = goal
					dirty = true
				end
			end
			if it.alpha ~= it.goal then
				animate = true
			end
		end
		for _, it in w.items do
			settle(it)
		end
		local key = tostring(w.cut) .. tostring(focusedId)
		if key ~= w.key or snapThis then
			w.key = key
			collectMounted(w)
		end
		for _, it in w.mounted do
			settle(it)
		end
		if dirty then
			apply(w)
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
			return w.fullItem.goal == 1
		end
	end
	return false
end

-- True while this one part (Full or a Full_n piece) is cut or fading toward the stub. Cuts are per
-- part, so a standing piece of a partly cut wall stays tappable.
function Cutaway.isPartCut(part: BasePart): boolean
	for _, w in walls do
		for _, it in w.items do
			if it.part == part then
				return it.goal == 1
			end
		end
	end
	return false
end

-- Turns the cutaway off (every wall stands full) or back on. Eye mode uses it; walls fade in at
-- once instead of snapping so entering reads smoothly. The flag survives stop() and start().
function Cutaway.setSuspended(on: boolean)
	if suspended == on then
		return
	end
	suspended = on
	if disconnectPose ~= nil then
		evaluate(false)
	end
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
		for _, conn in w.marks do
			conn:Disconnect()
		end
		table.clear(w.marks)
		for _, conn in w.conns do
			conn:Disconnect()
		end
		table.clear(w.conns)
		for _, it in w.items do
			it.alpha, it.goal = 0, 0
			if it.kind == "stub" then
				it.part.LocalTransparencyModifier = 1
			else
				it.part.CastShadow = it.shadow
				it.part.LocalTransparencyModifier = 0
			end
		end
		for _, child in w.full:GetChildren() do
			applyFlaw(w, child)
		end
		for _, it in w.mounted do
			it.part.LocalTransparencyModifier = 0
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

local function roomsOf(child: Model): { string }
	local out: { string } = {}
	local attr = child:GetAttribute("Rooms")
	if type(attr) == "string" and attr ~= "" then
		out = string.split(attr, ",")
	end
	return out
end

-- Reads one Wall_<id> model into a WallState. Yields while Full and Stub replicate. Nil when the
-- model is not a complete wall (it is warned about) or was removed meanwhile.
local function readWall(child: Model, gen: number?, org: CFrame): WallState?
	local full = child:FindFirstChild("Full") or child:WaitForChild("Full", WAIT_TIMEOUT)
	local stub = child:FindFirstChild("Stub") or child:WaitForChild("Stub", WAIT_TIMEOUT)
	if (gen ~= nil and gen ~= generation) or child.Parent == nil then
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
	local localN = org:VectorToObjectSpace(Vector3.new(nx, 0, nz))
	local c = org:PointToObjectSpace(full.Position)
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
	local alongX = math.abs(lnx) < math.abs(lnz) -- a wall facing z runs along x
	local items: { Item } = {}
	local function add(part: BasePart, kind: string)
		local p = org:PointToObjectSpace(part.Position)
		table.insert(items, {
			part = part,
			kind = kind,
			u = Units.toMeters(if alongX then p.X else p.Z),
			alpha = 0,
			goal = 0,
			shadow = part.CastShadow,
		})
	end
	local trimModel = child:FindFirstChild("Trim")
	if trimModel then
		for _, piece in trimModel:GetChildren() do
			if piece:IsA("BasePart") and piece:GetAttribute("Trim") == true then
				add(piece, "full")
			end
		end
	end
	-- a run has Full, Full_2 ... (one slab per face span) and Stub, Stub_2 ...
	for _, piece in child:GetChildren() do
		if piece:IsA("BasePart") then
			if piece == full or string.sub(piece.Name, 1, 5) == "Full_" then
				add(piece, "full")
			elseif piece == stub or string.sub(piece.Name, 1, 5) == "Stub_" then
				add(piece, "stub")
			elseif piece:GetAttribute("Skin") == true then
				-- HouseBuilder's siding skin on an exterior wall: it is cut with the wall piece it covers
				if string.sub(piece.Name, 1, 8) == "SkinFull" then
					add(piece, "full")
				elseif string.sub(piece.Name, 1, 8) == "SkinStub" then
					add(piece, "stub")
				end
			end
		end
	end
	local fullItem: Item? = nil
	for _, it in items do
		if it.part == full then
			fullItem = it
		end
	end
	assert(fullItem, "Full has an item")
	return {
		id = string.sub(child.Name, 6),
		model = child,
		conns = {},
		full = full,
		stub = stub,
		fullItem = fullItem,
		items = items,
		midX = midX,
		midZ = midZ,
		normalX = lnx,
		normalZ = lnz,
		interior = child:GetAttribute("Interior") == true,
		rooms = roomsOf(child),
		alongX = alongX,
		key = "",
		cut = false,
		mounted = {} :: { Item },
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
	local sliceStart = os.clock()
	local slicing = not firstRead
	firstRead = false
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
		local w = readWall(child, gen, origin)
		if gen ~= generation then
			return
		end
		if w ~= nil and child.Parent == root then
			apply(w)
			hookFlaws(w)
			table.insert(walls, w)
			read[w] = true
			changed = true
		end
		if slicing and os.clock() - sliceStart > SLICE then
			-- spend the rest of the work next frame; the walls read so far snap to their cut state now
			infosDirty = true
			evaluate(false, read)
			read = {}
			changed = false
			task.wait()
			if gen ~= generation then
				return
			end
			sliceStart = os.clock()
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

-- Walls of a room read ahead of its start (Cutaway.prepare), kept for one start.
type Ahead = { room: Model, origin: CFrame, todo: { Model }, at: number, states: { WallState } }
local aheads: { [Model]: Ahead } = {}

-- Reads the walls of `roomModel` for up to the time left until `deadline` (an os.clock() time), so
-- the start of the cutaway on it, at a cut to a new house, has no wall to read. Call every frame
-- until it returns true. Only walls that are already complete are read (nothing waits); the rest
-- are read by start as always. The result is used by the next start on the same room and origin.
function Cutaway.prepare(roomModel: Model, origin_: CFrame, deadline: number): boolean
	local a = aheads[roomModel]
	if a == nil or a.origin ~= origin_ then
		local todo: { Model } = {}
		for _, child in roomModel:GetChildren() do
			if isWallModel(child) then
				table.insert(todo, child :: Model)
			end
		end
		a = { room = roomModel, origin = origin_, todo = todo, at = 1, states = {} }
		aheads[roomModel] = a
	end
	local cur = a :: Ahead
	while cur.at <= #cur.todo do
		local child = cur.todo[cur.at]
		cur.at += 1
		if child.Parent == roomModel and child:FindFirstChild("Full") and child:FindFirstChild("Stub") then
			local w = readWall(child, nil, origin_)
			if w ~= nil then
				table.insert(cur.states, w)
			end
		end
		if os.clock() >= deadline then
			return cur.at > #cur.todo
		end
	end
	return true
end

-- Drops what prepare read (the tour moved on). Rooms in `keep` (the house about to be toured) keep theirs.
function Cutaway.forgetPrepared(keep: { Instance }?)
	for room in aheads do
		if keep == nil or not table.find(keep, room) then
			aheads[room] = nil
		end
	end
end

-- True while the running cutaway owns `room`: its walls are cut now, so a read ahead of that room
-- would record the cut state (CastShadow off) as the original.
function Cutaway.isRunningOn(room: Model): boolean
	return roomRoot == room and disconnectPose ~= nil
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
	-- walls read ahead join now; the rest are read by the first reconcile below
	local a = aheads[roomModel]
	aheads[roomModel] = nil
	if a ~= nil and a.origin == origin_ and a.at > #a.todo then
		for _, w in a.states do
			if w.model.Parent == roomModel then
				apply(w)
				hookFlaws(w)
				table.insert(walls, w)
			end
		end
		infosDirty = true
	end
	evaluate(true)
	firstRead = true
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
