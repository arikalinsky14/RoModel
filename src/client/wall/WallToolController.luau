--!strict
-- The wall tool (phase 5 task 9, decision 16). Client only; the server re-checks every EditWall.
--
--   off       idle (or another mode owns the screen)
--   tool      the belt button is on: tap a wall face or doorway to select, press and drag to draw
--   selected  a wall face or doorway is selected: remove, cut door, close door, move
--   drawing   a cell snapped ghost run follows the drag; released on a valid run it waits for Confirm
--             (add), or replaces the hidden selected run (move, one undo step)
--   door      a six cell ghost doorway slides along the selected run to legal spots; Confirm sends it
--
-- Validity and cost come from WallEdit (the server's own rules) on the player's current edits and
-- items, so the ghost is neutral when legal and red when not, and the budget bar lands on the cost
-- (money only, the beam of a load bearing removal included). A refusal from the server pulses what
-- caused it: an item for occupied, the room outlines for sealed; out_of_scope shows nothing new.
-- The input router offers every gesture here before selection and the camera. One finger draws,
-- two fingers still pan and orbit (those events are not ours).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CameraMath = require(ReplicatedStorage.Shared.camera.CameraMath)
local CellMap = require(ReplicatedStorage.Shared.house.CellMap)
local Gestures = require(ReplicatedStorage.Shared.input.Gestures)
local Money = require(ReplicatedStorage.Shared.ui.Money)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Units = require(ReplicatedStorage.Shared.Units)
local WallDraw = require(ReplicatedStorage.Shared.house.WallDraw)
local WallEdit = require(ReplicatedStorage.Shared.house.WallEdit)
local WallFace = require(ReplicatedStorage.Shared.zones.WallFace)
local WallMode = require(ReplicatedStorage.Shared.house.WallMode)
local WallModel = require(ReplicatedStorage.Shared.ui.WallModel)
local Zones = require(ReplicatedStorage.Shared.zones.Zones)
local Cutaway = require("../camera/Cutaway")
local RoomMarks = require("../camera/RoomMarks")
local ZoneClient = require("../round/ZoneClient")
local Haptics = require("../ui/Haptics")
local Hud = require("../ui/Hud")
local Store = require(ReplicatedStorage.Shared.ui.Store)
local Theme = require("../ui/Theme")
local UiStore = require("../ui/UiStore")
local InputActions = require("../input/InputActions")

type Vec2 = Types.Vec2

export type Context = {
	hud: Hud.Hud,
	remotes: Remotes.Remotes,
	camera: { screenToRoom: (x: number, y: number) -> Vec2?, isEye: (() -> boolean)? },
	origin: CFrame,
	furniture: Folder,
	selection: {
		select: (id: string?, quiet: boolean?) -> (),
		clear: () -> (),
		idAt: (x: number, y: number) -> string?,
		wallFaceOf: (id: string) -> WallFace.Parsed?,
		selected: () -> string?,
		holdInfoOnly: (x: number, y: number) -> boolean,
	},
}

local BLUEPRINT = Theme.world.blueprint
local BRICK = Theme.world.brick
local GHOST_TRANSPARENCY = 0.45
local DOOR_HEIGHT = 2.0 -- metres, the ghost doorway
local TAP_PLANE = 1.0 -- metres: a tap on a wall reads the plane through its middle
local EVAL_GAP_MOUSE = 0.12 -- seconds between two WallEdit runs while a drag moves
local EVAL_GAP_TOUCH = 0.2 -- phones rebuild the house slower

local function evalGap(): number
	return if InputActions.preferred() == "Touch" then EVAL_GAP_TOUCH else EVAL_GAP_MOUSE
end
local PULSE_SECONDS = 0.6
local FALLBACK_SPOTS = 4 -- legal spots tried when an item stands at the nearest one

local WallToolController = {}

local ctx: Context? = nil
local mode: WallMode.State = WallMode.off()
local snapshot: Types.Snapshot = {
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
local session = 0
local pending = false
local conns: { () -> () } = {}
local rconns: { RBXScriptConnection } = {}

-- What is selected: a wall run (by a face tap) or a doorway on it.
type Selection = { run: string, doorId: string? }
local selected: Selection? = nil

-- The run being drawn (a new wall, or the replacement of `moveRun`).
type Draw = {
	startX: number,
	startZ: number,
	run: WallDraw.Run?,
	outcome: WallEdit.Outcome?,
	dragging: boolean,
	stale: boolean, -- the run changed since the last WallEdit run
	lastEval: number,
}
local draw: Draw? = nil
local moveRun: string? = nil

-- The doorway being placed.
type DoorGhost = {
	spots: { number },
	at: number?,
	outcome: WallEdit.Outcome?,
	lastDesired: number?, -- the spot the last WallEdit runs were for
	lastSnap: Types.Snapshot?,
	lastEval: number,
	pendingT: number?, -- a slide held back by the gap
}
local door: DoorGhost? = nil

local refused = false -- the server refused this ghost; it stays red until the ghost changes
local confirmedOnce = false

local ghostFolder: Folder? = nil
local ghostWall: Part? = nil
local ghostDoor: Part? = nil
local marker: Part? = nil
local pulses: { Highlight } = {}
local lastModel: WallModel.Model? = nil

-- Small helpers ---------------------------------------------------------------------------

local function wallContext(): WallEdit.Context?
	return WallDraw.context(Zones.house, ZoneClient.id(), snapshot.walls, snapshot.placements)
end

local function hudModeOf(m: WallMode.Mode): Hud.Mode
	if m == "off" then
		return "idle"
	elseif m == "drawing" or m == "door" then
		return "drawing"
	end
	return "wall"
end

local function folder(): Folder
	local f = ghostFolder
	if f == nil or f.Parent == nil then
		f = Instance.new("Folder")
		f.Name = "WallGhost"
		f.Parent = workspace.CurrentCamera or workspace
		ghostFolder = f
	end
	return f :: Folder
end

local function ghostPart(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = GHOST_TRANSPARENCY
	p.Color = BLUEPRINT
	p.Parent = folder()
	return p
end

-- Places a box over inclusive cells, `height` metres high, `inflate` metres thicker on every side.
local function placeBox(part: Part, r: WallDraw.Run, height: number, inflate: number)
	local c = ctx
	if c == nil then
		return
	end
	local x0, z0 = Units.cellCorner(r.ax, r.az)
	local x1, z1 = Units.cellCorner(r.bx + 1, r.bz + 1)
	part.Size =
		Vector3.new(Units.toStuds(x1 - x0 + 2 * inflate), Units.toStuds(height), Units.toStuds(z1 - z0 + 2 * inflate))
	part.CFrame = c.origin
		* CFrame.new(Units.toStuds((x0 + x1) / 2), Units.toStuds(height / 2), Units.toStuds((z0 + z1) / 2))
end

local function destroy(inst: Instance?)
	if inst ~= nil then
		inst:Destroy()
	end
end

local function clearGhosts()
	destroy(ghostWall)
	destroy(ghostDoor)
	ghostWall, ghostDoor = nil, nil
end

local function clearMarker()
	destroy(marker)
	marker = nil
end

-- A money label over a ghost: the cost of the edit, nothing else.
local function setCostLabel(part: Part, cost: number?, valid: boolean)
	local existing = part:FindFirstChild("Cost")
	if cost == nil then
		destroy(existing)
		return
	end
	local label: TextLabel
	if existing ~= nil and existing:IsA("BillboardGui") then
		label = existing:FindFirstChildOfClass("TextLabel") :: TextLabel
	else
		destroy(existing)
		local gui = Instance.new("BillboardGui")
		gui.Name = "Cost"
		gui.AlwaysOnTop = true
		gui.Size = UDim2.fromOffset(96, 28)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
		gui.Adornee = part
		local t = Instance.new("TextLabel")
		t.BackgroundColor3 = Theme.tokens().tagBg
		t.BorderSizePixel = 0
		t.Size = UDim2.fromScale(1, 1)
		t.FontFace = Theme.fontBold
		t.TextSize = 16
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = t
		t.Parent = gui
		gui.Parent = part
		label = t
	end
	label.Text = Money.format(cost)
	label.TextColor3 = if valid then Theme.tokens().tagInk else BRICK
end

-- Refusal cues ------------------------------------------------------------------------------

local function clearPulses()
	for _, hl in pulses do
		hl:Destroy()
	end
	table.clear(pulses)
end

local function pulseItem(id: string)
	local c = ctx
	local model = if c then c.furniture:FindFirstChild(id) else nil
	if model == nil then
		return
	end
	local hl = Instance.new("Highlight")
	hl.FillColor = BRICK
	hl.OutlineColor = BRICK
	hl.FillTransparency = 0.2
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Adornee = model
	hl.Parent = model
	table.insert(pulses, hl)
	local tween = TweenService:Create(hl, TweenInfo.new(PULSE_SECONDS, Enum.EasingStyle.Quad), { FillTransparency = 1 })
	tween.Completed:Once(function()
		local i = table.find(pulses, hl)
		if i then
			table.remove(pulses, i)
		end
		hl:Destroy()
	end)
	tween:Play()
end

-- occupied pulses the item in the way, sealed the room outlines; out_of_scope and the geometry
-- reasons show nothing new (the ghost is red already).
local function showRefusal(reason: Types.Reason, blocking: string?)
	if reason == "occupied" and blocking ~= nil then
		pulseItem(blocking)
	elseif reason == "sealed" then
		RoomMarks.pulse()
	end
end

-- Model and store ----------------------------------------------------------------------------

local function publish()
	local m: WallModel.Model? = nil
	if mode.mode ~= "off" then
		local actions: WallDraw.Actions? = nil
		local sel = selected
		if mode.mode == "selected" and sel ~= nil then
			local wctx = wallContext()
			if wctx ~= nil then
				actions = WallDraw.actions(wctx, sel.run, sel.doorId)
			end
		end
		m = WallModel.build(mode.mode, actions)
	end
	if WallModel.same(m, lastModel) then
		return
	end
	lastModel = m
	UiStore.set({ wall = if m ~= nil then m else Store.CLEAR })
end

local function setBlocked(b: boolean)
	local c = ctx
	if c ~= nil then
		c.hud:setBlocked(b)
	end
end

local function setGhostCost(cost: number?)
	UiStore.set({ ghostCost = if cost ~= nil then cost else Store.CLEAR })
end

-- Run drawing ----------------------------------------------------------------------------------

local function wallHeight(): number
	return ZoneClient.get().wallHeight
end

local function paintDraw()
	local d = draw
	if d == nil then
		return
	end
	local run = d.run
	if run == nil then
		destroy(ghostWall)
		ghostWall = nil
		return
	end
	local part = ghostWall
	if part == nil or part.Parent == nil then
		part = ghostPart("Run")
		ghostWall = part
	end
	local p = part :: Part
	placeBox(p, run, wallHeight(), 0.005)
	local out = d.outcome
	local valid = out ~= nil and out.ok and not refused
	p.Color = if out == nil or valid then BLUEPRINT else BRICK
	setCostLabel(p, if out ~= nil and out.ok then out.cost else nil, valid)
end

-- Runs WallEdit on the ghost run and shows the verdict: colour, cost, Confirm enabled.
local function evaluateDraw(force: boolean)
	local d = draw
	if d == nil then
		return
	end
	local now = os.clock()
	if not force and now - d.lastEval < evalGap() then
		d.stale = true
		return
	end
	d.lastEval, d.stale = now, false
	local run = d.run
	local wctx = wallContext()
	if run == nil or wctx == nil or WallDraw.runLength(run) < WallEdit.MIN_LENGTH then
		d.outcome = nil
		setBlocked(true)
		setGhostCost(nil)
		paintDraw()
		return
	end
	local action: any = { kind = "add", ax = run.ax, az = run.az, bx = run.bx, bz = run.bz }
	if moveRun ~= nil then
		action.kind = "move"
		action.runId = moveRun
	end
	local out = WallEdit.apply(wctx, action)
	d.outcome = out
	setBlocked(not out.ok or refused)
	setGhostCost(if out.ok then out.cost else nil)
	paintDraw()
end

local function setDrawRun(run: WallDraw.Run?)
	local d = draw
	if d == nil then
		return
	end
	local same = run ~= nil
		and d.run ~= nil
		and run.ax == d.run.ax
		and run.az == d.run.az
		and run.bx == d.run.bx
		and run.bz == d.run.bz
	if same then
		return
	end
	d.run = run
	refused = false
	-- the ghost follows the finger at once; the verdict catches up within EVAL_GAP
	paintDraw()
	evaluateDraw(false)
end

local function pointToCell(x: number, y: number): (number?, number?)
	local c = ctx
	if c == nil then
		return nil, nil
	end
	local p = c.camera.screenToRoom(x, y)
	if p == nil then
		return nil, nil
	end
	local size = Zones.house.cells
	-- a press off the house (the lot) does not start a wall
	local cx, cz = Units.cellAt(p.x, p.z)
	if cx < 0 or cz < 0 or cx >= size.x or cz >= size.z then
		return nil, nil
	end
	return cx, cz
end

-- In eye mode a wall drag starts only on floor within arm's reach of the eye; farther floor,
-- empty space and the sky leave the one finger drag to the look gesture.
local EYE_DRAW_REACH = 5 -- meters
local function eyeReaches(x: number, y: number): boolean
	local c, cam = ctx, workspace.CurrentCamera
	if c == nil or cam == nil or c.camera.isEye == nil or not c.camera.isEye() then
		return true
	end
	local p = c.camera.screenToRoom(x, y)
	if p == nil then
		return false
	end
	local eye = c.origin:PointToObjectSpace(cam.CFrame.Position)
	local dx, dz = p.x - Units.toMeters(eye.X), p.z - Units.toMeters(eye.Z)
	return math.sqrt(dx * dx + dz * dz) <= EYE_DRAW_REACH
end

-- The point a screen position reads on the plane planeY metres above the floor.
local function planePoint(x: number, y: number, planeY: number): Vec2?
	local c, cam = ctx, workspace.CurrentCamera
	if c == nil or cam == nil then
		return nil
	end
	local ray = cam:ScreenPointToRay(x, y)
	local o = c.origin:PointToObjectSpace(ray.Origin)
	local d = c.origin:VectorToObjectSpace(ray.Direction)
	return CameraMath.rayToFloor(
		{ x = Units.toMeters(o.X), y = Units.toMeters(o.Y) - planeY, z = Units.toMeters(o.Z) },
		{ x = d.X, y = d.Y, z = d.Z }
	)
end

local function newDraw(sx: number, sz: number): Draw
	return { startX = sx, startZ = sz, run = nil, outcome = nil, dragging = true, stale = false, lastEval = 0 }
end

-- Doorway placing -----------------------------------------------------------------------------

local function paintDoor()
	local dg, sel, wctx = door, selected, wallContext()
	if dg == nil or sel == nil or wctx == nil or dg.at == nil then
		destroy(ghostDoor)
		ghostDoor = nil
		return
	end
	local run = WallDraw.effRun(wctx, sel.run)
	if run == nil then
		return
	end
	local part = ghostDoor
	if part == nil or part.Parent == nil then
		part = ghostPart("Door")
		ghostDoor = part
	end
	local p = part :: Part
	local cells = WallDraw.doorCells(run, { id = "", run = sel.run, at = dg.at, width = WallEdit.DOOR_WIDTH })
	placeBox(p, cells, DOOR_HEIGHT, 0.02)
	local out = dg.outcome
	local valid = out ~= nil and out.ok and not refused
	p.Color = if valid then BLUEPRINT else BRICK
	setCostLabel(p, if out ~= nil and out.ok then out.cost else nil, valid)
end

-- Picks the legal spot nearest `t` cells along the run; an item at the nearest one moves it to the
-- next legal one. With no usable spot the nearest stays on show, red.
local function placeDoor(t: number, force: boolean)
	local dg, sel, wctx = door, selected, wallContext()
	if dg == nil or sel == nil or wctx == nil then
		return
	end
	local near = WallDraw.doorSpotsNear(dg.spots, WallDraw.desiredAt(t))
	-- the same nearest spot on the same snapshot gives the same verdict: nothing to rebuild
	if not force and near[1] == dg.lastDesired and dg.lastSnap == snapshot then
		dg.pendingT = nil
		return
	end
	local now = os.clock()
	if not force and now - dg.lastEval < evalGap() then
		dg.pendingT = t
		return
	end
	dg.lastEval, dg.pendingT, dg.lastDesired, dg.lastSnap = now, nil, near[1], snapshot
	local choice: number? = nil
	local verdict: WallEdit.Outcome? = nil
	for i = 1, math.min(#near, FALLBACK_SPOTS) do
		local out = WallEdit.apply(wctx, { kind = "door", runId = sel.run, at = near[i] } :: any)
		if i == 1 then
			choice, verdict = near[i], out
		end
		if out.ok then
			choice, verdict = near[i], out
			break
		end
	end
	dg.at, dg.outcome = choice, verdict
	refused = false
	setBlocked(verdict == nil or not verdict.ok)
	setGhostCost(if verdict ~= nil and verdict.ok then verdict.cost else nil)
	paintDoor()
end

-- Mode changes ----------------------------------------------------------------------------------

local function dropSelection()
	selected = nil
	clearMarker()
	local c = ctx
	if c ~= nil then
		c.selection.clear()
	end
end

local function clearDrawState()
	draw, door, moveRun = nil, nil, nil
	refused = false
	clearGhosts()
	Cutaway.setHidden(nil)
	setGhostCost(nil)
	setBlocked(false)
end

local function unbindAll()
	for _, d in conns do
		d()
	end
	table.clear(conns)
	for _, r in rconns do
		r:Disconnect()
	end
	table.clear(rconns)
	InputActions.unbind("wall_confirm")
end

local function teardown()
	local c = ctx
	session += 1
	pending = false
	unbindAll()
	clearDrawState()
	dropSelection()
	clearPulses()
	destroy(ghostFolder)
	ghostFolder = nil
	mode = WallMode.off()
	lastModel = nil
	UiStore.set({ wall = Store.CLEAR, ghostCost = Store.CLEAR })
	if c ~= nil then
		c.hud:setBlocked(false)
	end
end

-- Moves to `next`, running what leaving and entering a mode needs. Ends in idle when it is off.
local function applyMode(next: WallMode.State)
	local c = ctx
	if c == nil then
		return
	end
	local before = mode.mode
	mode = next
	if before ~= next.mode and (before == "drawing" or before == "door") then
		clearDrawState()
	end
	-- the selection survives only where "back" returns to it (selected itself, and its drawing or door)
	local keep = next.mode == "selected"
		or ((next.mode == "drawing" or next.mode == "door") and next.back == "selected")
	if not keep then
		dropSelection()
	end
	if next.mode == "off" then
		teardown()
		c.hud:setMode("idle")
		return
	end
	if next.mode == "drawing" or next.mode == "door" then
		setBlocked(true)
	end
	local hudMode = hudModeOf(next.mode)
	if hudModeOf(before) ~= hudMode or before == "off" then
		c.hud:setMode(hudMode)
	end
	publish()
end

-- Selecting -----------------------------------------------------------------------------------

local function selectFace(face: WallFace.Parsed)
	local c = ctx
	if c == nil then
		return
	end
	clearMarker()
	c.selection.select(face.id, true)
	selected = { run = face.run, doorId = nil }
	applyMode(WallMode.select(mode))
	publish()
end

local function selectDoorway(def: Types.DoorDef, cells: WallDraw.Run)
	local c = ctx
	if c == nil then
		return
	end
	c.selection.clear()
	clearMarker()
	local part = ghostPart("Doorway")
	part.Transparency = 0.55
	placeBox(part, cells, DOOR_HEIGHT, 0.02)
	marker = part
	selected = { run = def.run, doorId = def.id }
	applyMode(WallMode.select(mode))
	publish()
end

local function handleTap(x: number, y: number)
	local c = ctx
	if c == nil then
		return
	end
	local id = c.selection.idAt(x, y)
	local face = if id ~= nil then c.selection.wallFaceOf(id) else nil
	if face ~= nil then
		-- an exterior wall never changes: nothing to select, nothing new to show
		if not face.exterior then
			selectFace(face)
		elseif mode.mode == "selected" then
			applyMode(WallMode.deselect(mode))
		end
		return
	end
	-- a doorway is a gap in the wall: it is found by the floor cell under the tap
	local p = c.camera.screenToRoom(x, y)
	local wctx = wallContext()
	if p ~= nil and wctx ~= nil then
		local cx, cz = Units.cellAt(p.x, p.z)
		local def = WallDraw.doorAtCell(wctx, cx, cz)
		local run = if def ~= nil then WallDraw.effRun(wctx, def.run) else nil
		if def ~= nil and run ~= nil then
			selectDoorway(def, WallDraw.doorCells(run, def))
			return
		end
	end
	if mode.mode == "selected" then
		applyMode(WallMode.deselect(mode))
	end
end

-- Actions of a selected wall ----------------------------------------------------------------------

local function send(fn: () -> Types.Result, onOk: () -> ())
	local c = ctx
	if c == nil or pending then
		return
	end
	pending = true
	local mine = session
	task.spawn(function()
		local ok, result = pcall(fn)
		if session ~= mine then
			return
		end
		pending = false
		if ok and type(result) == "table" and result.ok then
			Haptics.confirm()
			onOk()
			return
		end
		refused = true
		if ok and type(result) == "table" then
			showRefusal(result.reason, if type(result.id) == "string" then result.id else nil)
		end
		-- the snapshot may have moved while the send was out: read the verdict again
		WallToolController.setSnapshot(snapshot)
		-- the ghost turns red until it changes; a plain action just stays as it is
		if door ~= nil then
			refused = true
			paintDoor()
			setBlocked(true)
		end
	end)
end

local function doRemove()
	local c, sel = ctx, selected
	if c == nil or sel == nil then
		return
	end
	local run = sel.run
	send(function()
		return c.remotes.EditWall:InvokeServer("remove", run)
	end, function()
		applyMode(WallMode.done(mode))
	end)
end

local function doClose()
	local c, sel = ctx, selected
	if c == nil or sel == nil or sel.doorId == nil then
		return
	end
	local doorId = sel.doorId :: string
	send(function()
		return c.remotes.EditWall:InvokeServer("close", doorId)
	end, function()
		applyMode(WallMode.done(mode))
	end)
end

local function beginMove()
	local sel = selected
	if sel == nil or mode.mode ~= "selected" then
		return
	end
	applyMode(WallMode.move(mode))
	moveRun = sel.run
	local d = newDraw(0, 0)
	d.dragging = false
	draw = d
	Cutaway.setHidden(sel.run)
	setGhostCost(nil)
end

local function beginDoor()
	local sel, wctx = selected, wallContext()
	if sel == nil or wctx == nil or mode.mode ~= "selected" then
		return
	end
	local run = WallDraw.effRun(wctx, sel.run)
	if run == nil then
		return
	end
	applyMode(WallMode.cutDoor(mode))
	door = { spots = WallDraw.doorSpots(wctx, sel.run), at = nil, outcome = nil, lastEval = 0 }
	placeDoor(CellMap.runLength(run) / 2, true)
end

-- The action buttons of the belt. A refused button pulses its cause instead of sending.
function WallToolController.action(tool: WallModel.Tool, wasRefused: boolean)
	local sel = selected
	if ctx == nil or mode.mode ~= "selected" or sel == nil then
		return
	end
	if wasRefused then
		local wctx = wallContext()
		if wctx ~= nil then
			local a = WallDraw.actions(wctx, sel.run, sel.doorId)
			local state = if tool == "remove"
				then a.remove
				elseif tool == "closeDoor" then a.close
				elseif tool == "cutDoor" then a.door
				else a.move
			showRefusal(state.reason, state.blocking)
		end
		return
	end
	if tool == "remove" then
		doRemove()
	elseif tool == "closeDoor" then
		doClose()
	elseif tool == "move" then
		beginMove()
	elseif tool == "cutDoor" then
		beginDoor()
	end
end

-- Confirm ----------------------------------------------------------------------------------------

local function confirm()
	local c = ctx
	if c == nil or pending then
		return
	end
	if mode.mode == "drawing" then
		local d = draw
		if d == nil or d.run == nil then
			return
		end
		evaluateDraw(true)
		local out = d.outcome
		if out == nil or not out.ok or refused then
			return
		end
		local run = d.run :: WallDraw.Run
		local moving = moveRun
		send(function()
			if moving ~= nil then
				return c.remotes.EditWall:InvokeServer("move", moving, run.ax, run.az, run.bx, run.bz)
			end
			return c.remotes.EditWall:InvokeServer("add", run.ax, run.az, run.bx, run.bz)
		end, function()
			confirmedOnce = true
			applyMode(WallMode.finish(mode))
		end)
	elseif mode.mode == "door" then
		local dg, sel = door, selected
		if dg == nil or sel == nil or dg.at == nil or dg.outcome == nil or not dg.outcome.ok or refused then
			return
		end
		local runId, at = sel.run, dg.at :: number
		send(function()
			return c.remotes.EditWall:InvokeServer("door", runId, at)
		end, function()
			applyMode(WallMode.finish(mode))
		end)
	end
end

-- Gestures ---------------------------------------------------------------------------------------

local function beginDraw(e: { x: number, y: number, dx: number, dy: number }): boolean
	local cx, cz = pointToCell(e.x - e.dx, e.y - e.dy)
	if cx == nil or cz == nil or not eyeReaches(e.x - e.dx, e.y - e.dy) then
		return false -- the press was off the house (or out of reach in eye mode): the camera may pan or look
	end
	if mode.mode ~= "drawing" then
		applyMode(WallMode.draw(mode))
	end
	clearGhosts()
	setGhostCost(nil)
	setBlocked(true)
	refused = false
	local d = newDraw(cx, cz)
	draw = d
	return true
end

local function dragTo(x: number, y: number)
	local d = draw
	if d == nil or not d.dragging then
		return
	end
	local cx, cz = pointToCell(x, y)
	if cx == nil or cz == nil then
		-- off the house: keep the last run (the finger may wander into the yard)
		return
	end
	local size = Zones.house.cells
	setDrawRun(WallDraw.snapRun(d.startX, d.startZ, cx, cz, size.x, size.z))
end

local function releaseDraw()
	local d = draw
	if d == nil then
		return
	end
	d.dragging = false
	if d.run ~= nil and WallDraw.runLength(d.run) < WallEdit.MIN_LENGTH then
		-- a one cell nudge is no wall: nothing to confirm
		d.run = nil
		refused = false
		paintDraw()
	end
	evaluateDraw(true)
	local out = d.outcome
	if out ~= nil and out.ok then
		if not confirmedOnce then
			local c = ctx
			if c ~= nil then
				c.hud:pulse("confirm")
			end
		end
	elseif out ~= nil then
		showRefusal(out.reason, out.blocking)
	end
end

local function slideDoor(x: number, y: number)
	local dg, sel, wctx = door, selected, wallContext()
	if dg == nil or sel == nil or wctx == nil then
		return
	end
	local run = WallDraw.effRun(wctx, sel.run)
	local p = planePoint(x, y, TAP_PLANE)
	if run == nil or p == nil then
		return
	end
	placeDoor(WallDraw.along(run, p.x, p.z), false)
end

function WallToolController.handleGesture(e: Gestures.Event): boolean
	local c = ctx
	if c == nil or mode.mode == "off" then
		return false
	end
	if pending then
		-- a confirm is in flight: the finger does nothing, and the camera does not pan under it
		return e.type == "tap" or e.type == "hold" or e.type == "dragStart" or e.type == "drag" or e.type == "dragEnd"
	end
	local m = mode.mode
	if m == "tool" or m == "selected" then
		if e.type == "tap" then
			handleTap(e.x, e.y)
			return true
		elseif e.type == "hold" then
			c.selection.holdInfoOnly(e.x, e.y)
			return true
		elseif e.type == "dragStart" then
			if beginDraw(e) then
				dragTo(e.x, e.y)
				return true
			end
		end
		return false
	elseif m == "drawing" then
		if e.type == "dragStart" then
			if beginDraw(e) then
				dragTo(e.x, e.y)
				return true
			end
			return false
		elseif e.type == "drag" then
			if draw ~= nil and draw.dragging then
				dragTo(e.x, e.y)
				return true
			end
			return false
		elseif e.type == "dragEnd" then
			if draw ~= nil and draw.dragging then
				releaseDraw()
				return true
			end
			return false
		end
		return e.type == "tap" or e.type == "hold"
	elseif m == "door" then
		if e.type == "tap" or e.type == "dragStart" or e.type == "drag" then
			slideDoor(e.x, e.y)
			return true
		end
		return e.type == "dragEnd" or e.type == "hold"
	end
	return false
end

-- Frame upkeep: a verdict that was held back while the drag moved runs once the gap has passed.
local function onFrame()
	local d = draw
	if d ~= nil and d.stale and os.clock() - d.lastEval >= evalGap() then
		evaluateDraw(true)
	end
	local dg = door
	if dg ~= nil and dg.pendingT ~= nil and os.clock() - dg.lastEval >= evalGap() then
		placeDoor(dg.pendingT, false)
	end
end

-- Lifecycle ---------------------------------------------------------------------------------------

local function enter()
	local c = ctx
	if c == nil or mode.mode ~= "off" then
		return
	end
	session += 1
	pending = false
	mode = WallMode.enter(mode)
	lastModel = nil
	table.insert(conns, c.hud.onConfirm.connect(confirm))
	table.insert(
		conns,
		c.hud.onCancel.connect(function()
			WallToolController.back()
		end)
	)
	InputActions.bindKey("wall_confirm", { Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter }, confirm)
	table.insert(rconns, RunService.RenderStepped:Connect(onFrame))
	c.hud:setMode("wall")
	publish()
end

-- The caller (Main) has already ended placing, previews, armed tools and the open catalog.
function WallToolController.enter()
	enter()
end

-- X, Backspace, a still right click, the Cancel button or a tap on the wall tool: one step back,
-- the last step is idle.
function WallToolController.back()
	if ctx == nil or mode.mode == "off" or pending then
		return
	end
	applyMode(WallMode.back(mode))
end

-- A structural action (remove, cut door, move) of the wall face selected in idle mode, pressed in
-- the selection belt. Remove sends at once; move and cut door arm the wall tool on that run and carry
-- on as if it had been selected there. A refused button pulses its cause.
function WallToolController.actOnSelection(tool: WallModel.Tool, wasRefused: boolean)
	local c = ctx
	if c == nil or pending then
		return
	end
	if mode.mode ~= "off" then
		WallToolController.action(tool, wasRefused)
		return
	end
	local id = c.selection.selected()
	local face = if id ~= nil then c.selection.wallFaceOf(id) else nil
	local wctx = wallContext()
	if face == nil or face.exterior or wctx == nil or snapshot.locked then
		return
	end
	local run = face.run
	if wasRefused then
		local a = WallDraw.actions(wctx, run, nil)
		local state = if tool == "remove" then a.remove elseif tool == "cutDoor" then a.door else a.move
		showRefusal(state.reason, state.blocking)
		return
	end
	if tool == "remove" then
		send(function()
			return c.remotes.EditWall:InvokeServer("remove", run)
		end, function()
			c.selection.clear()
			c.hud:setMode("idle")
		end)
	elseif tool == "move" or tool == "cutDoor" then
		enter()
		if mode.mode ~= "tool" then
			return
		end
		selected = { run = run, doorId = nil }
		applyMode(WallMode.select(mode))
		WallToolController.action(tool, false)
	end
end

function WallToolController.isActive(): boolean
	return mode.mode ~= "off"
end

function WallToolController.mode(): WallMode.Mode
	return mode.mode
end

-- Ends the tool from anywhere (a locked house, the catalog opening, a phase change) and returns
-- the HUD to idle when the tool owned it.
function WallToolController.stop()
	local c = ctx
	if mode.mode == "off" then
		return
	end
	teardown()
	if c ~= nil then
		c.hud:setMode("idle")
	end
end

-- The snapshot changed: the walls, items and budget under the ghost may have moved.
function WallToolController.setSnapshot(s: Types.Snapshot)
	snapshot = s
	if mode.mode == "off" or pending then
		return
	end
	local wctx = wallContext()
	if wctx == nil then
		return
	end
	local sel = selected
	if sel ~= nil then
		local run = WallDraw.effRun(wctx, sel.run)
		local doorGone = sel.doorId ~= nil and WallDraw.doorDef(wctx, sel.doorId) == nil
		if sel.doorId ~= nil and not doorGone then
			-- a doorway that was closed is no doorway any more
			doorGone = s.walls.closed[sel.doorId] == true
		end
		if run == nil then
			-- the selected run is gone (an undo or an edit elsewhere): back to the tool
			applyMode({ mode = "tool", back = "off" })
			return
		elseif doorGone then
			selected = { run = sel.run, doorId = nil }
			clearMarker()
		end
	end
	if mode.mode == "drawing" and draw ~= nil then
		evaluateDraw(true)
	elseif mode.mode == "door" and door ~= nil then
		local wasAt = door.at
		local now = selected
		if now == nil then
			return
		end
		door.spots = WallDraw.doorSpots(wctx, now.run)
		if wasAt ~= nil then
			placeDoor(wasAt + WallEdit.DOOR_WIDTH / 2, true)
		end
	end
	publish()
end

-- The structural actions of a wall face selected in idle mode go to the store for the selection
-- belt. The verdicts run WallEdit, so they are worked out once per (target, snapshot).
local idleModel: WallModel.Model? = nil
local idleTarget: string? = nil
local idleSnap: Types.Snapshot? = nil
local idleMode = ""
local unsubscribe: (() -> ())? = nil

local function syncIdle()
	local c = ctx
	if c == nil then
		return
	end
	local st = UiStore.get()
	local live = if mode.mode == "off" and st.mode == "selected" and not snapshot.locked then st.target else nil
	if live == idleTarget and snapshot == idleSnap and st.mode == idleMode then
		return
	end
	idleTarget, idleSnap, idleMode = live, snapshot, st.mode
	local model: WallModel.Model? = nil
	local face = if live ~= nil then c.selection.wallFaceOf(live) else nil
	local wctx = wallContext()
	if face ~= nil and not face.exterior and wctx ~= nil then
		local built = WallModel.build("selected", WallDraw.actions(wctx, face.run, nil))
		if #built.buttons > 0 then
			model = built
		end
	end
	if WallModel.same(model, idleModel) then
		return
	end
	idleModel = model
	UiStore.set({ wallActions = if model ~= nil then model else Store.CLEAR })
end

function WallToolController.start(context: Context)
	WallToolController.stop()
	ctx = context
	if unsubscribe ~= nil then
		unsubscribe()
	end
	unsubscribe = UiStore.subscribe(syncIdle)
end

return WallToolController
