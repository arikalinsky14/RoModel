--!strict
-- Ghost placement and move. The client input router offers every gesture to handleGesture
-- first. The server re-checks everything; the local check only drives the ghost colour.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CameraMath = require(ReplicatedStorage.Shared.camera.CameraMath)
local Assembler = require(ReplicatedStorage.Shared.furniture.Assembler)
local CounterJoin = require(ReplicatedStorage.Shared.furniture.CounterJoin)
local Gestures = require(ReplicatedStorage.Shared.input.Gestures)
local Grid = require(ReplicatedStorage.Shared.placement.Grid)
local PlaceMath = require(ReplicatedStorage.Shared.placement.PlaceMath)
local Recipe = require(ReplicatedStorage.Shared.furniture.Recipe)
local Scope = require(ReplicatedStorage.Shared.zones.Scope)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Units = require(ReplicatedStorage.Shared.Units)
local World = require(ReplicatedStorage.Shared.placement.World)
local Hud = require("../ui/Hud")
local Theme = require("../ui/Theme")
local InputActions = require("../input/InputActions")
local GuiHit = require("../ui/GuiHit")
local Haptics = require("../ui/Haptics")

type Vec2 = Types.Vec2
type Snapshot = Types.Snapshot
type Placement = Types.Placement

export type Context = {
	hud: Hud.Hud,
	camera: {
		screenToRoom: (x: number, y: number) -> Vec2?,
		getPose: () -> (Vector3, Vector3),
	},
	remotes: Remotes.Remotes,
	room: Types.ZoneDef,
	origin: CFrame,
	furniture: Folder,
	roomModel: Model?, -- the built room, for pulsing a wall's trim when an opening blocks
}

local BLUEPRINT = Theme.world.blueprint
local BRICK = Theme.world.brick
local GRAB_MARGIN = 0.15
local PULSE_SECONDS = 0.6
local KEY_ACTIONS = { "place_rotate90", "place_rotateL", "place_rotateR", "place_cancel", "place_confirm" }
local ARROWS = {
	{ "place_up", Enum.KeyCode.Up, 0, -1 },
	{ "place_down", Enum.KeyCode.Down, 0, 1 },
	{ "place_left", Enum.KeyCode.Left, -1, 0 },
	{ "place_right", Enum.KeyCode.Right, 1, 0 },
}

local PlacementController = {}

local ctx: Context? = nil
local snapshot: Snapshot = {
	placements = {},
	surfaces = {},
	canUndo = false,
	canRedo = false,
	spent = 0,
	budget = 0,
	fixes = {},
	revealed = {},
	locked = false,
	walls = { removed = {}, added = {}, doors = {}, closed = {} },
}
local listeners: { [number]: (string?, boolean?) -> () } = {}
local nextListenerId = 0

-- Per-session state, reset on every begin.
local active = false
local itemId = ""
local swatch = 1
local topSwatch: number? = nil -- index into the item's topSwatches
-- The item the ghost stands in for: moved (Move on confirm) or replaced (Replace on confirm). Either
-- way its real model is hidden locally and it is ignored in the overlap check.
local movingId: string? = nil
local replacing = false
local cellX, cellZ, rot = 0, 0, 0
local wall: string? = nil
local surface: string? = nil -- the item a decor piece sits on
-- Set by a rotate or a nudge off the wall. Drag and tap (click) moves clear it; mouse hover
-- never snaps while it is set. Only moveToPoint snaps.
local snapSuppressed = false
local ghost: Model? = nil
local ghostExtKey = "" -- counter join extension the ghost was built with
local highlight: Highlight? = nil
local conns: { () -> () } = {}
local rconns: { RBXScriptConnection } = {}
local dragging = false
local grab: Vec2 = { x = 0, z = 0 }
local pending = false
local refused = false
local blocked = false
-- The candidate stands in a room outside the round's scope: the server refuses it (out_of_scope),
-- and the refusal shows as no ghost.
local outOfScope = false
local ghostHidden: Model? = nil -- the ghost model currently hidden for that
local lastMouse: Vector2? = nil
local pulse: { hls: { Highlight }, id: string, t0: number }? = nil
local hidden: { [BasePart]: number } = {}
local session = 0
local swallowDrag = false
-- Eye mode (phase 6): a ceiling item follows the pointer on the ceiling plane. In the dollhouse it
-- follows the floor point under the pointer and its ghost hangs at ceiling height above that cell.
local eyeMode = false

local function footprintOf(id: string): Vec2?
	return Recipe.footprintOf(id)
end

local function candidateAt(cx: number, cz: number, r: number, w: string?, s: string?): Placement
	return {
		id = "ghost",
		itemId = itemId,
		swatch = swatch,
		cellX = cx,
		cellZ = cz,
		rot = r,
		wall = w,
		surface = s,
		topSwatch = topSwatch,
	}
end

-- "floor", "rug", "wall" or "surface" for the item being placed.
local function mountKind(): string
	local info = Recipe.mountInfo(itemId)
	return if info then info.mount else "floor"
end

local function currentCenter(): Vec2
	local c = ctx
	local fp = footprintOf(itemId)
	if c and fp and wall then
		local ctr = Grid.center(candidateAt(cellX, cellZ, rot, wall, surface), fp, c.room)
		if ctr then
			return ctr
		end
	end
	return Grid.cellCenter(cellX, cellZ)
end

local function clearPulse()
	if pulse then
		for _, hl in pulse.hls do
			hl:Destroy()
		end
		pulse = nil
	end
end

local function startPulse(id: string)
	if pulse and pulse.id == id then
		return
	end
	clearPulse()
	local c = ctx
	if not c then
		return
	end
	local model = c.furniture:FindFirstChild(id)
	if not model then
		return
	end
	local hl = Instance.new("Highlight")
	hl.FillColor = BRICK
	hl.OutlineColor = BRICK
	hl.FillTransparency = 0.5
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Adornee = model
	hl.Parent = model
	pulse = { hls = { hl }, id = id, t0 = os.clock() }
end

-- Walls whose opening blocks the candidate, from the same rule Grid.check applies.
local function blockingWalls(candidate: Placement): { string }
	local c = ctx
	local fp = footprintOf(candidate.itemId)
	local info = Recipe.mountInfo(candidate.itemId)
	if not (c and fp and info) then
		return {}
	end
	local center = Grid.center(candidate, fp, c.room)
	if not center then
		return {}
	end
	return Grid.blockingOpenings(
		c.room,
		candidate,
		info.mount,
		center,
		fp,
		Grid.corners(center, fp, candidate.rot),
		info.height,
		Grid.elevation(candidate, Recipe.mountInfo, snapshot.placements),
		info.window
	)
end

-- Brief highlight on the trim (frames, glass, door slab) of the walls that block the candidate:
-- one Highlight per wall, on the wall's "Trim" model.
local function startTrimPulse(candidate: Placement)
	local c = ctx
	local roomModel = if c then c.roomModel else nil
	if not (c and roomModel) then
		return
	end
	local walls = blockingWalls(candidate)
	local key = table.concat(walls, ",")
	if pulse and pulse.id == key then
		return
	end
	local hls: { Highlight } = {}
	for _, wallId in walls do
		local wallModel = roomModel:FindFirstChild("Wall_" .. wallId)
		local trim = if wallModel then wallModel:FindFirstChild("Trim") else nil
		if trim and trim:IsA("Model") then
			local hl = Instance.new("Highlight")
			hl.FillColor = BRICK
			hl.OutlineColor = BRICK
			hl.FillTransparency = 0.5
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Adornee = trim
			hl.Parent = trim
			table.insert(hls, hl)
		end
	end
	if #hls == 0 then
		return
	end
	clearPulse()
	pulse = { hls = hls, id = key, t0 = os.clock() }
end

local function hideReal()
	local c, id = ctx, movingId
	if not (c and id) then
		return
	end
	local model = c.furniture:FindFirstChild(id)
	if model then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and hidden[d] == nil then
				hidden[d] = d.LocalTransparencyModifier
				d.LocalTransparencyModifier = 1
			end
		end
	end
end

local function restoreReal()
	for part, prev in hidden do
		if part.Parent then
			part.LocalTransparencyModifier = prev
		end
	end
	hidden = {}
end

-- Hides the ghost (and its outline) while the candidate is in an out of scope room, shows it again
-- when it comes back. Cheap when nothing changes; a rebuilt ghost model is a new model.
local function syncGhostShown()
	local g = ghost
	if g == nil then
		return
	end
	if outOfScope == (ghostHidden == g) then
		return
	end
	ghostHidden = if outOfScope then g else nil
	for _, d in g:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if outOfScope then 1 else 0
		end
	end
	if highlight then
		highlight.Enabled = not outOfScope
	end
end

local function evaluate()
	local c = ctx
	if not (c and active) then
		return
	end
	local candidate = candidateAt(cellX, cellZ, rot, wall, surface)
	local reason, otherId = Grid.check(c.room, footprintOf, snapshot.placements, candidate, movingId, Recipe.mountInfo)
	-- a room that exists and is outside the scope; a spot outside every room keeps its ghost (and
	-- its out_of_bounds colour)
	local room = if c.room.scopeRooms ~= nil then Scope.itemRoom(c.room, candidate) else nil
	outOfScope = room ~= nil and not Scope.hasRoom(c.room, room)
	blocked = reason ~= "ok" or refused or outOfScope
	if outOfScope then
		clearPulse()
	end
	syncGhostShown()
	-- an out of scope ghost is hidden: nothing to point at
	if not outOfScope and reason == "overlap" and otherId == "opening" then
		startTrimPulse(candidate)
	elseif not outOfScope and reason == "overlap" and otherId then
		startPulse(otherId)
	end
	if highlight then
		local color = if blocked then BRICK else BLUEPRINT
		highlight.FillColor = color
		highlight.OutlineColor = color
	end
	c.hud:setBlocked(blocked)
end

-- The ghost's top stretches to its neighbours like the real counter will, so the ghost is rebuilt
-- when the join it would make changes (the real neighbours update when the server confirms).
local function refreshGhostJoin()
	local c, g = ctx, ghost
	if not (c and g) or mountKind() ~= "floor" then
		return
	end
	local info = CounterJoin.itemInfo(itemId)
	if info == nil or info.top == nil then
		return
	end
	local others: { Placement } = {}
	for _, p in snapshot.placements do
		if p.id ~= movingId then
			table.insert(others, p)
		end
	end
	local cand = candidateAt(cellX, cellZ, rot, wall, surface)
	table.insert(others, cand)
	local ext = CounterJoin.compute(c.room, others)[cand.id]
	local key = CounterJoin.key(ext)
	if key == ghostExtKey then
		return
	end
	local ok, model = pcall(function()
		return Assembler.build(itemId, swatch, { ghost = true, topSwatch = topSwatch, topExtend = ext })
	end)
	if not ok then
		return
	end
	ghostExtKey = key
	model.Parent = g.Parent
	model:PivotTo(g:GetPivot())
	if highlight then
		highlight.Adornee = model
		highlight.Parent = model
	end
	g:Destroy()
	ghost = model
	syncGhostShown()
end

local function applyPose()
	refreshGhostJoin()
	local c, g = ctx, ghost
	if c and g then
		local fp = footprintOf(itemId) or { x = 0, z = 0 }
		local cand = candidateAt(cellX, cellZ, rot, wall, surface)
		local lift = Grid.elevation(cand, Recipe.mountInfo, snapshot.placements)
		g:PivotTo(World.placementCFrame(c.origin, cand, fp, c.room, lift))
	end
end

local function setCell(cx: number, cz: number, r: number, w: string?, s: string?)
	if cx ~= cellX or cz ~= cellZ or r ~= rot or w ~= wall or s ~= surface then
		refused = false
	end
	cellX, cellZ, rot, wall, surface = cx, cz, r, w, s
	applyPose()
	evaluate()
end

-- Leaves the wall: the cell becomes the one nearest the flush centre, rot stays.
local function unsnap()
	snapSuppressed = true
	if wall then
		local ctr = currentCenter()
		cellX, cellZ = Grid.snap(ctr)
		wall = nil
	end
end

-- explicit is true for a drag or a tap or click, false for mouse hover.
local function moveToPoint(p: Vec2, explicit: boolean)
	local c = ctx
	if not c or pending then
		return
	end
	local fp = footprintOf(itemId)
	if not fp then
		return
	end
	if explicit then
		snapSuppressed = false
	end
	local mount = mountKind()
	if mount == "wall" then
		-- always on a face: the nearest one within 3 m of the point
		local info = Recipe.mountInfo(itemId)
		local cx, cz, r, w = PlaceMath.wallTarget(c.room, p, fp, wall, info ~= nil and info.window == true)
		if cx and cz and r and w then
			setCell(cx, cz, r, w, nil)
		end
		return
	elseif mount == "doorway" then
		-- always in a doorway of the right width: the nearest one within 1.5 m of the point
		local cx, cz, r, w = PlaceMath.doorwayTarget(c.room, p, fp, rot)
		if cx and cz and r and w then
			setCell(cx, cz, r, w, nil)
		end
		return
	elseif mount == "ceiling" then
		-- the room under the point, the cell nearest it that keeps the clearance from every wall
		local info = Recipe.mountInfo(itemId)
		if info then
			local cx, cz = PlaceMath.ceilingTarget(c.room, p, fp, rot, Grid.ceilingClearance(info), info.outdoor)
			if cx and cz then
				setCell(cx, cz, rot, nil, nil)
			end
		end
		return
	elseif mount == "surface" then
		local decor = candidateAt(cellX, cellZ, rot, nil, nil)
		decor.id = movingId or "ghost"
		local cx, cz, host =
			PlaceMath.surfaceTarget(c.room, footprintOf, Recipe.mountInfo, snapshot.placements, decor, p)
		if cx and cz and host then
			setCell(cx, cz, rot, nil, host)
		end
		return
	end
	local info = Recipe.mountInfo(itemId)
	local cx, cz, r, w = PlaceMath.dragTarget(
		c.room,
		p,
		fp,
		rot,
		not snapSuppressed,
		wall,
		if info then info.outdoor else nil,
		Recipe.mountInfo
	)
	setCell(cx, cz, r, w, nil)
end

local function finish(placedId: string?)
	local wasReplace = replacing
	if not active then
		return
	end
	active = false
	session += 1
	swallowDrag = dragging
	local c = ctx
	for _, d in conns do
		d()
	end
	conns = {}
	for _, r in rconns do
		r:Disconnect()
	end
	rconns = {}
	for _, a in KEY_ACTIONS do
		InputActions.unbind(a)
	end
	for _, a in ARROWS do
		InputActions.unbind(a[1] :: string)
	end
	clearPulse()
	restoreReal()
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	highlight = nil
	dragging = false
	pending = false
	refused = false
	blocked = false
	outOfScope, ghostHidden = false, nil
	movingId = nil
	replacing = false
	wall = nil
	surface = nil
	snapSuppressed = false
	lastMouse = nil
	if c then
		c.hud:setBlocked(false)
		c.hud:setMode("idle")
	end
	for _, fn in table.clone(listeners) do
		fn(placedId, wasReplace and placedId ~= nil)
	end
end

local function confirm()
	local c = ctx
	if not (c and active) or pending then
		return
	end
	evaluate()
	if blocked then
		return
	end
	pending = true
	local mine = session
	local id, sw, cx, cz, r, moving, w, sf, ts = itemId, swatch, cellX, cellZ, rot, movingId, wall, surface, topSwatch
	local isReplace = replacing
	-- the ghost stands on a virtual wall; the server takes the run and face (or an exterior wall id)
	local wn: string?, wf: ("a" | "b")? = nil, nil
	if w ~= nil then
		wn, wf = Grid.wallRef(c.room, w)
	end
	task.spawn(function()
		local ok, result = pcall(function(): Types.Result
			if moving and isReplace then
				return c.remotes.Replace:InvokeServer(moving, id, sw, cx, cz, r, wn, wf, sf, ts)
			elseif moving then
				return c.remotes.Move:InvokeServer(moving, cx, cz, r, wn, wf, sf)
			end
			return c.remotes.Place:InvokeServer(id, sw, cx, cz, r, wn, wf, sf, ts)
		end)
		if session ~= mine then
			return
		end
		pending = false
		if ok and type(result) == "table" and result.ok then
			Haptics.confirm()
			local rid = result.id
			finish(if type(rid) == "string" then rid elseif moving and not isReplace then moving else nil)
		else
			refused = true
			evaluate()
		end
	end)
end

local function rotateBy(delta: number)
	local c = ctx
	if not (c and active) or pending then
		return
	end
	local mount = mountKind()
	if mount == "wall" then
		return -- a wall item faces away from its wall and stays that way
	elseif mount == "doorway" then
		-- a half turn swaps hinge side and swing together
		setCell(cellX, cellZ, PlaceMath.stepRot(rot, 12), wall, nil)
		return
	elseif mount == "surface" then
		setCell(cellX, cellZ, PlaceMath.stepRot(rot, delta), nil, surface)
		return
	elseif mount == "ceiling" then
		setCell(cellX, cellZ, PlaceMath.stepRot(rot, delta), nil, nil)
		return
	end
	if wall then
		-- turn about the flush centre, then step off the wall; overlaps are ignored here (the
		-- ghost may show red for them) but a box leaving the room never passes
		local turned =
			PlaceMath.rotateOffWall(c.room, footprintOf, {}, candidateAt(cellX, cellZ, rot, wall, nil), delta)
		if turned then
			snapSuppressed = true
			setCell(turned.cellX, turned.cellZ, turned.rot, nil, nil)
			return
		end
	end
	unsnap()
	local cand = candidateAt(cellX, cellZ, rot, nil, nil)
	local fp = footprintOf(cand.itemId)
	if not fp then
		setCell(cellX, cellZ, PlaceMath.stepRot(rot, delta), nil, nil)
		return
	end
	local freed = PlaceMath.rotateFree(c.room, cand, fp, delta, Recipe.mountInfo)
	setCell(freed.cellX, freed.cellZ, freed.rot, nil, nil)
end

local function nudge(dx: number, dz: number)
	local c = ctx
	if not (c and active) or pending then
		return
	end
	local eye, look = c.camera.getPose()
	local f = c.origin:VectorToObjectSpace(look - eye)
	local ax, az = PlaceMath.nudgeAxis(dx, dz, f.X, f.Z)
	if ax == 0 and az == 0 then
		return
	end
	local mount = mountKind()
	if mount == "doorway" then
		return -- a door stays in its doorway; drag or tap to pick another
	end
	if surface then
		setCell(cellX + ax, cellZ + az, rot, nil, surface) -- the server refuses a step off the top
		return
	end
	if wall then
		local room = Grid.roomAt(c.room, currentCenter())
		local _, _, n = Grid.wallFace(c.room, wall, if room then room.id else "")
		-- along the wall keeps the snap; any step across it leaves the wall (wall items stay on it)
		local across = if n and n.x ~= 0 then ax else az
		if n and across == 0 then
			setCell(cellX + ax, cellZ + az, rot, wall, nil)
			return
		end
		if mount == "wall" then
			return
		end
		unsnap()
	end
	setCell(cellX + ax, cellZ + az, rot, nil, nil)
end

-- True when the point is over any drawn GUI (React panels included, not just the Hud).
local function overGui(x: number, y: number): boolean
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	return pg ~= nil and GuiHit.over(pg, x, y)
end

local function mousePoint(): (number, number)
	local m = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	return m.X, m.Y
end

-- Room-local meters where `ray` meets the plane y = planeY (meters above the floor).
local function rayToPlane(ray: Ray, planeY: number): Vec2?
	local c = ctx
	if not c then
		return nil
	end
	local o = c.origin:PointToObjectSpace(ray.Origin)
	local d = c.origin:VectorToObjectSpace(ray.Direction)
	return CameraMath.rayToFloor(
		{ x = Units.toMeters(o.X), y = Units.toMeters(o.Y) - planeY, z = Units.toMeters(o.Z) },
		{ x = d.X, y = d.Y, z = d.Z }
	)
end

-- Room-local meters where `ray` meets the plane y = planeY from below (a ray heading up), for the
-- ceiling plane seen from eye height. CameraMath.rayToFloor only takes rays heading down.
local function rayToCeilingPlane(ray: Ray, planeY: number): Vec2?
	local c = ctx
	if not c then
		return nil
	end
	local o = c.origin:PointToObjectSpace(ray.Origin)
	local d = c.origin:VectorToObjectSpace(ray.Direction)
	if d.Y <= 1e-6 then
		return nil
	end
	local t = (planeY - Units.toMeters(o.Y)) / d.Y
	if t < 0 or t ~= t then
		return nil
	end
	local ox, oz = Units.toMeters(o.X), Units.toMeters(o.Z)
	return { x = ox + d.X * t, z = oz + d.Z * t }
end

-- Where the pointer is in room metres. A wall item reads the plane through its middle and a
-- decor piece the plane of the top it is over, so the ghost follows the surface under the finger
-- and not the floor behind it.
local function screenPoint(x: number, y: number): Vec2?
	local c = ctx
	if not c then
		return nil
	end
	local cam = workspace.CurrentCamera
	local info = Recipe.mountInfo(itemId)
	if cam and info and info.mount == "ceiling" and eyeMode then
		-- eye mode: the point on the ceiling plane under the pointer, nothing when it looks down
		return rayToCeilingPlane(cam:ScreenPointToRay(x, y), info.mountHeight + info.height / 2)
	end
	if cam and info and (info.mount == "wall" or surface ~= nil) then
		local lift =
			Grid.elevation(candidateAt(cellX, cellZ, rot, wall, surface), Recipe.mountInfo, snapshot.placements)
		local p = rayToPlane(cam:ScreenPointToRay(x, y), lift + info.height / 2)
		if p then
			if info.mount ~= "wall" then
				return p
			end
			-- A wall item stays in the room it is in; no room means the floor point.
			local room = PlaceMath.pickRoom(c.room, Grid.cellCenter(cellX, cellZ))
			if room then
				return {
					x = math.clamp(p.x, room.min.x, room.min.x + room.size.x),
					z = math.clamp(p.z, room.min.z, room.min.z + room.size.z),
				}
			end
		end
	end
	return c.camera.screenToRoom(x, y)
end

local function onFrame()
	local c = ctx
	if not (c and active) then
		return
	end
	if pulse then
		local age = os.clock() - pulse.t0
		if age >= PULSE_SECONDS or not pulse.hls[1].Parent then
			clearPulse()
		else
			local f = 0.45 + 0.35 * math.sin(age / PULSE_SECONDS * math.pi * 4)
			for _, hl in pulse.hls do
				hl.FillTransparency = f
			end
		end
	end
	if InputActions.preferred() == "KeyboardAndMouse" and not dragging and not pending then
		local mx, my = mousePoint()
		local last = lastMouse
		if not last or last.X ~= mx or last.Y ~= my then
			lastMouse = Vector2.new(mx, my)
			if last and not c.hud:isOver(mx, my) and not overGui(mx, my) then
				local p = screenPoint(mx, my)
				if p then
					moveToPoint(p, false)
				end
			end
		end
	end
end

local function startSession(
	id: string,
	sw: number,
	cx: number,
	cz: number,
	r: number,
	moving: string?,
	w: string?,
	isReplace: boolean?,
	sf: string?,
	ts: number?
)
	local c = ctx
	if not c then
		return
	end
	if active then
		finish(nil)
	end
	local cam = workspace.CurrentCamera
	local ok, model = pcall(function()
		return Assembler.build(id, sw, { ghost = true, topSwatch = ts })
	end)
	if not ok or not cam then
		warn("PlacementController: cannot build ghost for " .. tostring(id))
		return
	end
	active = true
	session += 1
	swallowDrag = false
	itemId, swatch, movingId, topSwatch = id, sw, moving, ts
	replacing = isReplace == true
	cellX, cellZ, rot, wall, surface = cx, cz, r, w, sf
	pending, refused, dragging, blocked = false, false, false, false
	outOfScope, ghostHidden = false, nil
	ghost = model
	ghostExtKey = ""
	model.Parent = cam
	local hl = Instance.new("Highlight")
	hl.FillColor = BLUEPRINT
	hl.OutlineColor = BLUEPRINT
	hl.FillTransparency = 0.6
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Adornee = model
	hl.Parent = model
	highlight = hl

	local hud = c.hud
	hud:setMode("placing")
	table.insert(conns, hud.onConfirm.connect(confirm))
	table.insert(
		conns,
		hud.onCancel.connect(function()
			PlacementController.cancel()
		end)
	)
	table.insert(
		conns,
		hud.onRotate.connect(function(kind: string)
			rotateBy(if kind == "hold" then 1 else 6)
		end)
	)
	InputActions.bindKey("place_rotate90", { Enum.KeyCode.R }, function()
		rotateBy(6)
	end)
	InputActions.bindKey("place_rotateL", { Enum.KeyCode.Q }, function()
		rotateBy(-1)
	end)
	InputActions.bindKey("place_rotateR", { Enum.KeyCode.E }, function()
		rotateBy(1)
	end)
	InputActions.bindKey("place_cancel", { Enum.KeyCode.Escape, Enum.KeyCode.Backspace }, function()
		PlacementController.cancel()
	end)
	InputActions.bindKey("place_confirm", { Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter }, confirm)
	for _, a in ARROWS do
		local dx, dz = a[3] :: number, a[4] :: number
		InputActions.bindKey(a[1] :: string, { a[2] :: Enum.KeyCode }, function()
			nudge(dx, dz)
		end)
	end
	table.insert(rconns, RunService.RenderStepped:Connect(onFrame))
	if moving then
		hideReal()
	end
	applyPose()
	evaluate()
end

function PlacementController.start(context: Context)
	PlacementController.stop()
	ctx = context
end

-- A new zone replaced the room: later checks read its rects and walls.
function PlacementController.setRoom(zone: Types.ZoneDef)
	if ctx ~= nil then
		ctx.room = zone
		if active then
			evaluate() -- the rooms moved under the ghost: colour and scope check again
		end
	end
end

function PlacementController.stop()
	finish(nil)
	ctx = nil
end

-- Eye mode on or off (DollhouseCamera's listener, wired in Main).
function PlacementController.setEye(on: boolean)
	eyeMode = on
end

function PlacementController.isActive(): boolean
	return active
end

function PlacementController.begin(id: string, sw: number, ts: number?)
	local c = ctx
	if not c then
		return
	end
	local fp = Recipe.footprintOf(id)
	if not fp then
		return
	end
	local cam = workspace.CurrentCamera
	local cx, cz = math.floor(c.room.size.x / Units.GRID / 2 + 0.5), math.floor(c.room.size.z / Units.GRID / 2 + 0.5)
	if cam then
		local v = cam.ViewportSize
		local p = rayToPlane(cam:ViewportPointToRay(v.X / 2, v.Y / 2), 0)
		if p then
			cx, cz = Grid.snap({
				x = math.clamp(p.x, 0, c.room.size.x),
				z = math.clamp(p.z, 0, c.room.size.z),
			})
		end
	end
	-- wall items open on the nearest face and decor on the first top, so the ghost starts valid
	local info = Recipe.mountInfo(id)
	if info ~= nil and info.mount == "ceiling" then
		-- eye mode starts under the middle of the screen on the ceiling plane; the dollhouse starts
		-- over the floor point there. A start the room cannot take falls back to the default cell.
		local start: Vec2 = Grid.cellCenter(cx, cz)
		if cam then
			local v = cam.ViewportSize
			local ray = cam:ViewportPointToRay(v.X / 2, v.Y / 2)
			local hit = if eyeMode
				then rayToCeilingPlane(ray, info.mountHeight + info.height / 2)
				else rayToPlane(ray, 0)
			if hit then
				start = hit
			end
		end
		local tx, tz = PlaceMath.ceilingTarget(c.room, start, fp, 0, Grid.ceilingClearance(info), info.outdoor)
		if tx and tz then
			startSession(id, sw, tx, tz, 0, nil, nil, nil, nil, ts)
			return
		end
	elseif info ~= nil and info.mount == "wall" then
		local wx, wz, wr, ww = PlaceMath.wallTarget(c.room, Grid.cellCenter(cx, cz), fp, nil, info.window == true)
		if wx and wz and wr and ww then
			startSession(id, sw, wx, wz, wr, nil, ww, nil, nil, ts)
			return
		end
	elseif info ~= nil and info.mount == "doorway" then
		-- the nearest free doorway in scope, however far; with none free there is nothing to
		-- place (a door never starts on the floor)
		local dx, dz, dr, dw =
			PlaceMath.freeDoorwayTarget(c.room, snapshot.placements, Grid.cellCenter(cx, cz), fp, 0, nil)
		if dx and dz and dr and dw then
			startSession(id, sw, dx, dz, dr, nil, dw, nil, nil, ts)
		end
		return
	elseif info ~= nil and info.mount == "surface" then
		local decor: Placement = { id = "ghost", itemId = id, swatch = sw, cellX = 0, cellZ = 0, rot = 0 }
		for _, h in snapshot.placements do
			local hinfo, hfp = Recipe.mountInfo(h.itemId), Recipe.footprintOf(h.itemId)
			if hinfo ~= nil and hfp ~= nil and hinfo.top ~= nil then
				local centre = Grid.topOf(c.room, h, hfp, hinfo)
				if centre then
					local sx, sz, host = PlaceMath.surfaceTarget(
						c.room,
						footprintOf,
						Recipe.mountInfo,
						snapshot.placements,
						decor,
						centre
					)
					if sx and sz and host then
						startSession(id, sw, sx, sz, 0, nil, nil, nil, host, ts)
						return
					end
				end
			end
		end
	elseif info ~= nil and info.outdoor == "only" then
		-- a patio item opens in the middle of the deck (an outdoor room of the scope), so the ghost starts valid
		for _, room in c.room.rooms do
			if room.outdoor == true then
				local middle = { x = room.min.x + room.size.x / 2, z = room.min.z + room.size.z / 2 }
				local dx, dz, dr =
					PlaceMath.dragTarget(c.room, middle, fp, 0, false, nil, info.outdoor, Recipe.mountInfo)
				startSession(id, sw, dx, dz, dr, nil, nil, nil, nil, ts)
				return
			end
		end
	end
	startSession(id, sw, cx, cz, 0, nil, nil, nil, nil, ts)
end

-- The virtual wall id a stored wall mount (run plus face, or an exterior wall) stands on.
local function virtualWall(c: Context, p: Placement): string?
	if p.wall == nil then
		return nil
	end
	local w = Grid.wallFor(c.room, p)
	return if w then w.id else p.wall
end

function PlacementController.beginMove(id: string)
	local c = ctx
	if not c then
		return
	end
	for _, p in snapshot.placements do
		if p.id == id then
			startSession(
				p.itemId,
				p.swatch,
				p.cellX,
				p.cellZ,
				p.rot,
				id,
				virtualWall(c, p),
				nil,
				p.surface,
				p.topSwatch
			)
			return
		end
	end
end

-- Ghost of the picked catalog item at the old item's spot and wall; confirm sends Replace.
function PlacementController.beginReplace(oldId: string, newItemId: string, sw: number, ts: number?)
	local c = ctx
	if not c or not Recipe.footprintOf(newItemId) then
		return
	end
	for _, p in snapshot.placements do
		if p.id == oldId then
			local info = Recipe.mountInfo(newItemId)
			local keep = if info ~= nil and info.mount == "surface" then p.surface else nil
			startSession(newItemId, sw, p.cellX, p.cellZ, p.rot, oldId, virtualWall(c, p), true, keep, ts)
			return
		end
	end
end

-- force ends the session even with a confirm in flight (a locked snapshot); the late reply is
-- dropped because finish bumps the session.
function PlacementController.cancel(force: boolean?)
	if pending and force ~= true then
		return
	end
	finish(nil)
end

function PlacementController.setSnapshot(s: Snapshot)
	snapshot = s
	if not active then
		return
	end
	local id = movingId
	if id then
		local found = false
		for _, p in s.placements do
			if p.id == id then
				found = true
				break
			end
		end
		if not found then
			-- A replace in flight: the server publishes before it replies and the old id is gone.
			-- The reply finishes the session with the new id.
			if pending and replacing then
				return
			end
			finish(nil)
			return
		end
		hideReal()
	end
	evaluate()
end

-- replaced is true when the session was a Replace that the server accepted.
function PlacementController.onEnded(fn: (placedId: string?, replaced: boolean?) -> ()): () -> ()
	nextListenerId += 1
	local key = nextListenerId
	listeners[key] = fn
	return function()
		listeners[key] = nil
	end
end

local function onGhost(p: Vec2): boolean
	local poly = Grid.corners(currentCenter(), footprintOf(itemId) or { x = 0, z = 0 }, rot)
	return PlaceMath.insideGrown(p, poly, GRAB_MARGIN)
end

-- Tests the floor point and the point on the plane half the item's height up, since a finger
-- lands on the visible top of the item, not on the floor behind it.
local function hitsGhost(x: number, y: number): boolean
	local c = ctx
	if not c then
		return false
	end
	local floorPoint = screenPoint(x, y)
	if floorPoint and onGhost(floorPoint) then
		return true
	end
	local cam = workspace.CurrentCamera
	local resolved = Recipe.resolved(itemId)
	if cam and resolved then
		local lift =
			Grid.elevation(candidateAt(cellX, cellZ, rot, wall, surface), Recipe.mountInfo, snapshot.placements)
		local lifted = rayToPlane(cam:ScreenPointToRay(x, y), lift + resolved.height / 2)
		if lifted and onGhost(lifted) then
			return true
		end
	end
	return false
end

function PlacementController.handleGesture(e: Gestures.Event): boolean
	local c = ctx
	if not (c and active) then
		if swallowDrag then
			if e.type == "dragEnd" then
				swallowDrag = false
				return true
			end
			return e.type == "drag"
		end
		return false
	end
	if e.type == "dragStart" then
		if pending then
			return false
		end
		if hitsGhost(e.x - e.dx, e.y - e.dy) then
			local p = screenPoint(e.x - e.dx, e.y - e.dy)
			local now = screenPoint(e.x, e.y)
			if p and now then
				dragging = true
				local center = currentCenter()
				grab = { x = center.x - p.x, z = center.z - p.z }
				moveToPoint({ x = now.x + grab.x, z = now.z + grab.z }, true)
				return true
			end
		end
		return false
	elseif e.type == "drag" then
		if not dragging then
			return false
		end
		local p = screenPoint(e.x, e.y)
		if p then
			moveToPoint({ x = p.x + grab.x, z = p.z + grab.z }, true)
		end
		return true
	elseif e.type == "dragEnd" then
		if not dragging then
			return false
		end
		dragging = false
		return true
	elseif e.type == "tap" then
		local pc = InputActions.preferred() == "KeyboardAndMouse"
		if hitsGhost(e.x, e.y) then
			if pc then
				confirm()
			end
			return true
		end
		local p = screenPoint(e.x, e.y)
		if not p then
			return false
		end
		moveToPoint(p, true)
		return true
	end
	return false
end

return PlacementController
