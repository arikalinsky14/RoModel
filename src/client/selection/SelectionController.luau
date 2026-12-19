--!strict
-- Tap a placed item to select it, then move or remove it. The client input router offers every
-- gesture here after the placement controller. The server re-checks Remove.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gestures = require(ReplicatedStorage.Shared.input.Gestures)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local PlaceMath = require(ReplicatedStorage.Shared.placement.PlaceMath)
local Recipe = require(ReplicatedStorage.Shared.furniture.Recipe)
local WallFace = require(ReplicatedStorage.Shared.zones.WallFace)
local Zones = require(ReplicatedStorage.Shared.zones.Zones)
local Scope = require(ReplicatedStorage.Shared.zones.Scope)
local Haptics = require("../ui/Haptics")
local ZoneClient = require("../round/ZoneClient")
local Hud = require("../ui/Hud")
local Theme = require("../ui/Theme")
local InputActions = require("../input/InputActions")

export type PlacementApi = {
	beginMove: (id: string) -> (),
	isActive: () -> boolean,
}

export type Context = {
	hud: Hud.Hud,
	remotes: Remotes.Remotes,
	furniture: Folder,
	room: Types.ZoneDef,
	placement: PlacementApi,
	roomModel: Instance,
	cutaway: { isCut: (wallId: string) -> boolean, isPartCut: (part: BasePart) -> boolean },
	-- true while a renovation preview is up; Move, Rotate and Remove do nothing then
	isPreviewing: () -> boolean,
	-- a hold landed on this target (the card shows it; Main hides it on finger up)
	onHold: ((id: string) -> ())?,
	-- the selection lost some of its surfaces to a rebuild; Main refreshes the store's target list
	onSelectionChanged: (() -> ())?,
}

local BLUEPRINT = Theme.world.blueprint
local RAY_LENGTH = 2000
-- Roblox draws at most 31 Highlights at once; a selection keeps well under that so the ghost,
-- the armed outline and a pulse still show. Solid slabs take the places first, stubs fill the rest.
local MAX_HIGHLIGHTS = 24

local SelectionController = {}

local ctx: Context? = nil
local conns: { () -> () } = {}
local selectedId: string? = nil
local extraIds: { string } = {} -- more selected surfaces of the same kind, in tap order (multi-select)
local highlights: { Highlight } = {} -- one per part of the selection (a wall face has several slabs)
local selectedIsSurface = false
local selectedQuiet = false -- the wall tool owns the HUD mode while this selection stands
local runIds: { [string]: boolean } = WallFace.runSet(Zones.house, nil)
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

-- Drops the selection. setIdle is false when another controller owns the HUD mode now.
local function deselect(setIdle: boolean)
	for _, hl in highlights do
		hl:Destroy()
	end
	highlights = {}
	local had = selectedId ~= nil
	local quiet = selectedQuiet
	selectedId = nil
	extraIds = {}
	selectedIsSurface = false
	selectedQuiet = false
	local c = ctx
	if c and had and setIdle and not quiet then
		c.hud:setMode("idle")
	end
end

local function exists(id: string): boolean
	for _, p in snapshot.placements do
		if p.id == id then
			return true
		end
	end
	return false
end

-- Every part of the room carrying this SurfaceId: the slabs of one wall face (Full, Full_n, Stub,
-- Stub_n) or the rectangles of one floor piece. Selecting a face outlines exactly these, so the
-- other side of the wall and the other rooms' stretches stay plain.
local function findSurfaceParts(id: string): { BasePart }
	local out: { BasePart } = {}
	local c = ctx
	if not c then
		return out
	end
	local stubs: { BasePart } = {}
	for _, d in c.roomModel:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("SurfaceId") == id then
			if string.sub(d.Name, 1, 4) == "Stub" then
				table.insert(stubs, d)
			else
				table.insert(out, d)
			end
		end
	end
	table.move(stubs, 1, #stubs, #out + 1, out)
	return out
end

-- Every selected id, the first one first.
local function allIds(): { string }
	local out: { string } = {}
	if selectedId ~= nil then
		table.insert(out, selectedId)
		for _, id in extraIds do
			table.insert(out, id)
		end
	end
	return out
end

-- A ceiling slab CeilingGuard keeps hidden (dollhouse): outlines and taps skip it.
local function isHiddenCeiling(inst: Instance): boolean
	return inst:IsA("BasePart") and inst.LocalTransparencyModifier >= 1 and CollectionService:HasTag(inst, "Ceiling")
end

-- Draws one outline per part of the selection: the item's model, or every slab of each selected
-- surface. Solid slabs take the places first, stubs fill the rest.
local function outline()
	for _, hl in highlights do
		hl:Destroy()
	end
	highlights = {}
	local c = ctx
	if not c then
		return
	end
	local solid: { Instance } = {}
	local stubs: { Instance } = {}
	for _, id in allIds() do
		local model: Instance? = c.furniture:FindFirstChild(id)
		if model and model:IsA("Model") then
			table.insert(solid, model)
		else
			for _, part in findSurfaceParts(id) do
				table.insert(if string.sub(part.Name, 1, 4) == "Stub" then stubs else solid, part)
			end
		end
	end
	table.move(stubs, 1, #stubs, #solid + 1, solid)
	for i, adornee in solid do
		if i > MAX_HIGHLIGHTS then
			break
		end
		local hl = Instance.new("Highlight")
		hl.Name = "SelectionHighlight"
		hl.OutlineColor = BLUEPRINT
		hl.FillTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Adornee = adornee
		hl.Enabled = not isHiddenCeiling(adornee)
		hl.Parent = adornee
		table.insert(highlights, hl)
	end
end

-- A ceiling outline shows only while its slab does (eye mode and the walk-through); Main calls this
-- when CeilingGuard shows or hides ceilings, so a ceiling selected in eye mode keeps its selection
-- after zooming out but draws nothing in the dollhouse.
function SelectionController.refreshVisibility()
	for _, hl in highlights do
		local a = hl.Adornee
		hl.Enabled = a == nil or not isHiddenCeiling(a)
	end
end

-- quiet: the caller owns the HUD mode (the wall tool), so the selection does not set it.
function SelectionController.select(id: string?, quiet: boolean?)
	local c = ctx
	if not c then
		return
	end
	if id == nil then
		deselect(true)
		return
	end
	if id == selectedId and #extraIds == 0 then
		return
	end
	local model: Instance? = c.furniture:FindFirstChild(id)
	local isSurface = false
	if not (model and model:IsA("Model")) then
		isSurface = #findSurfaceParts(id) > 0
		if not isSurface then
			return
		end
	end
	deselect(false)
	selectedIsSurface = isSurface
	selectedQuiet = quiet == true
	selectedId = id
	outline()
	if quiet ~= true then
		c.hud:setMode("selected")
	end
end

-- Drops the selection without touching the HUD mode (the caller is about to change it).
function SelectionController.clear()
	deselect(false)
end

function SelectionController.selected(): string?
	return selectedId
end

-- Every selected id, the first first. More than one only for surfaces of one kind.
function SelectionController.selectedAll(): { string }
	return allIds()
end

-- The kind of a surface id by the snapshot, nil for items and unknown ids.
local function surfaceKind(id: string): string?
	for _, sf in snapshot.surfaces do
		if sf.id == id then
			return sf.kind
		end
	end
	return nil
end

-- Multi-select: adds a surface of the selection's kind, or takes a selected one out. The last one
-- out ends the selection. Returns false when the id cannot join (not a surface of the same kind,
-- or the selection belongs to the wall tool), so the caller selects it alone instead.
function SelectionController.toggle(id: string): boolean
	local c = ctx
	local first = selectedId
	if not c or first == nil or not selectedIsSurface or selectedQuiet then
		return false
	end
	local kind = surfaceKind(first)
	if kind == nil or surfaceKind(id) ~= kind or #findSurfaceParts(id) == 0 then
		return false
	end
	if not Scope.hasSurface(ZoneClient.get(), id) then
		return false
	end
	local at = table.find(extraIds, id)
	if at ~= nil then
		table.remove(extraIds, at)
	elseif id == first then
		selectedId = table.remove(extraIds, 1)
	else
		table.insert(extraIds, id)
	end
	if selectedId == nil then
		deselect(true)
		return true
	end
	outline()
	c.hud:setMode("selected")
	return true
end

-- The wall face behind a wall surface id: its run (the Wall_<run> model) and side, "a" (the -x or
-- -z side) or "b". Exterior walls have no side. Nil for items, floors and unknown ids.
function SelectionController.wallFaceOf(id: string): WallFace.Parsed?
	return WallFace.parse(id, runIds)
end

-- The selected wall face, nil when the selection is not a wall.
function SelectionController.selectedWall(): WallFace.Parsed?
	local id = selectedId
	if id == nil or not selectedIsSurface or #extraIds > 0 then
		return nil -- a wall's own actions are for a single face
	end
	return WallFace.parse(id, runIds)
end

type Pick = { id: string, surface: boolean, floor: boolean }

-- One ray against the furniture and the room. Parts that may be hit: all furniture, floors, stubs
-- and the Full part of walls that are not cut. The list is rebuilt per tap (a dozen parts).
local function pick(x: number, y: number): Pick?
	local c, cam = ctx, workspace.CurrentCamera
	if not (c and cam) then
		return nil
	end
	local ray = cam:ScreenPointToRay(x, y)
	local include: { Instance } = { c.furniture }
	for _, d in c.roomModel:GetDescendants() do
		if d:IsA("BasePart") then
			local sid = d:GetAttribute("SurfaceId")
			if type(sid) == "string" then
				-- the cutaway is per run: a face piece (w_x_a@room) maps to its run id
				local face = WallFace.parse(sid, runIds)
				local cutFull = string.sub(d.Name, 1, 4) == "Full" and face ~= nil and c.cutaway.isPartCut(d)
				-- ceilings hidden by CeilingGuard (dollhouse) must not catch taps meant for the rooms
				-- and picked once CeilingGuard shows them (eye mode, tour)
				local hiddenCeiling = isHiddenCeiling(d)
				if not cutFull and not hiddenCeiling then
					table.insert(include, d)
				end
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include
	local hit = workspace:Raycast(ray.Origin, ray.Direction * RAY_LENGTH, params)
	if not hit then
		return nil
	end
	local sid = hit.Instance:GetAttribute("SurfaceId")
	if type(sid) == "string" and not hit.Instance:IsDescendantOf(c.furniture) then
		return { id = sid, surface = true, floor = string.sub(sid, 1, 6) == "floor_" }
	end
	local node: Instance? = hit.Instance
	while node and node.Parent ~= c.furniture do
		node = node.Parent
	end
	if node and node:IsA("Model") then
		return { id = node.Name, surface = false, floor = false }
	end
	return nil
end

-- The target id under a screen point (inset-free, as InputObject.Position), or nil. Used by the
-- hover poll; it never changes the selection.
function SelectionController.idAt(x: number, y: number): string?
	local c = ctx
	if not c or c.placement.isActive() then
		return nil
	end
	local hit = pick(x, y)
	return if hit then hit.id else nil
end

-- A hold selects the target (so the same info is reachable by tapping) and reports it to the
-- card. A locked house keeps the card but not the selection.
local function handleHold(c: Context, x: number, y: number): boolean
	local hit = pick(x, y)
	if not hit then
		return false
	end
	if not snapshot.locked then
		SelectionController.select(hit.id)
	end
	if c.onHold then
		c.onHold(hit.id)
	end
	return true
end

-- Info card only: reports the target under a hold without selecting it (used while a tier is armed
-- in a preview, where a hold must not change the selection).
function SelectionController.holdInfoOnly(x: number, y: number): boolean
	local c = ctx
	if not c or c.placement.isActive() then
		return false
	end
	local hit = pick(x, y)
	if not hit then
		return false
	end
	if c.onHold then
		c.onHold(hit.id)
	end
	return true
end

function SelectionController.handleGesture(e: Gestures.Event): boolean
	local c = ctx
	if not c or c.placement.isActive() then
		return false
	end
	if e.type == "hold" then
		return handleHold(c, e.x, e.y)
	end
	if e.type ~= "tap" then
		return false
	end
	local hit = pick(e.x, e.y)
	if hit then
		-- a tap on a surface of the selected kind adds it (or takes it out); anything else, a floor
		-- included, selects what was tapped (decision 22 amended: a floor tap no longer deselects)
		if not snapshot.locked then
			if not (hit.surface and SelectionController.toggle(hit.id)) then
				SelectionController.select(hit.id)
			end
		end
		return true
	end
	if selectedId ~= nil then
		deselect(true)
		return true
	end
	return false
end

function SelectionController.setSnapshot(s: Types.Snapshot)
	snapshot = s
	runIds = WallFace.runSet(Zones.house, s.walls)
	-- a wall edit rebuilds the face pieces: a selected face that no longer exists is dropped, one
	-- that was rebuilt (new parts) is outlined again
	local sel = selectedId
	if sel ~= nil and selectedIsSurface then
		local wanted = 0
		local kept: { string } = {}
		local gone = false
		local stale = false
		for _, id in allIds() do
			local parts = findSurfaceParts(id)
			if #parts == 0 then
				gone = true
			else
				table.insert(kept, id)
				wanted += math.min(#parts, MAX_HIGHLIGHTS)
			end
		end
		if #kept == 0 then
			local c = ctx
			deselect(not (c and c.placement.isActive()))
		else
			if gone then
				selectedId = kept[1]
				extraIds = table.move(kept, 2, #kept, 1, {})
				stale = true
			end
			-- a rebuilt face has new parts: outline it again
			if #highlights ~= math.min(wanted, MAX_HIGHLIGHTS) then
				stale = true
			end
			for _, hl in highlights do
				if hl.Adornee == nil or hl.Adornee.Parent == nil then
					stale = true
				end
			end
			if stale then
				outline()
				local c = ctx
				if gone and c and c.onSelectionChanged then
					c.onSelectionChanged()
				end
			end
		end
	end
	local id = selectedId
	if id and not selectedIsSurface and not exists(id) then
		local c = ctx
		deselect(not (c and c.placement.isActive()))
	end
end

local function onMove()
	local c, id = ctx, selectedId
	if not (c and id) or selectedIsSurface or c.isPreviewing() then
		return
	end
	c.placement.beginMove(id)
	-- Placement owns the HUD mode once a session started; otherwise fall back to idle.
	deselect(not c.placement.isActive())
end

local function onRemove()
	local c, id = ctx, selectedId
	if not (c and id) or selectedIsSurface or c.isPreviewing() then
		return
	end
	task.spawn(function()
		local ok, result = pcall(function(): Types.Result
			return c.remotes.Remove:InvokeServer(id)
		end)
		if ok and type(result) == "table" and result.ok then
			Haptics.confirm()
			return
		end
		if ctx == c and selectedId == nil and not c.placement.isActive() and exists(id) then
			SelectionController.select(id)
		end
	end)
	deselect(true)
end

local function onRotate()
	local c, id = ctx, selectedId
	if not (c and id) or selectedIsSurface or c.placement.isActive() or c.isPreviewing() then
		return
	end
	for _, p in snapshot.placements do
		if p.id == id then
			task.spawn(function()
				local ok, err = pcall(function()
					local mount = Recipe.mountInfo(p.itemId)
					if mount ~= nil and mount.mount == "wall" then
						return nil -- a wall item faces away from its wall and stays that way
					elseif mount ~= nil and mount.mount == "surface" then
						return c.remotes.Move:InvokeServer(
							id,
							p.cellX,
							p.cellZ,
							PlaceMath.stepRot(p.rot, 6),
							nil,
							nil,
							p.surface
						)
					end
					-- a rotate clears the wall snap and may step the item off the wall to fit
					local turned = PlaceMath.rotateOffWall(c.room, Recipe.footprintOf, snapshot.placements, p)
					if not turned then
						return nil -- no shake effect exists yet; the item stays put
					end
					return c.remotes.Move:InvokeServer(id, turned.cellX, turned.cellZ, turned.rot, nil, nil, nil)
				end)
				if not ok then
					warn("SelectionController: rotate failed: " .. tostring(err))
				end
			end)
			return
		end
	end
end

-- A new zone replaced the room: later checks read its rects and walls.
function SelectionController.setRoom(zone: Types.ZoneDef)
	if ctx ~= nil then
		ctx.room = zone
	end
end

function SelectionController.stop()
	for _, d in conns do
		d()
	end
	conns = {}
	InputActions.unbind("rotate_selected")
	deselect(false)
	ctx = nil
	runIds = WallFace.runSet(Zones.house, nil)
	snapshot = {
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
end

function SelectionController.start(context: Context)
	SelectionController.stop()
	ctx = context
	table.insert(conns, context.hud.onMove.connect(onMove))
	table.insert(conns, context.hud.onRemove.connect(onRemove))
	table.insert(conns, context.hud.onRotate.connect(onRotate))
	-- R turns the selected item a quarter; the belt's Rotate shows the key cap for it
	InputActions.bindKey("rotate_selected", { Enum.KeyCode.R }, function()
		onRotate()
	end)
end

return SelectionController
