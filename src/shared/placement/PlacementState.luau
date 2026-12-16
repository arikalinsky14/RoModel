--!strict
-- Pure per-player placement state with undo/redo history. Every argument comes from a
-- remote, so every method fails closed with "bad_args" on anything unexpected.
-- Undo and redo restore states that were valid when made, so they skip collision checks.

local Types = require("../Types")
local Grid = require("./Grid")
local Recipe = require("../furniture/Recipe")

type Placement = Types.Placement
type Result = Types.Result
type Snapshot = Types.Snapshot
type ZoneDef = Types.ZoneDef
type Reason = Types.Reason

-- before = nil means the op created the item; after = nil means it removed the item.
type Entry = { id: string, before: Placement?, after: Placement? }

-- Public surface: methods only. Internal state is reachable only inside this module.
export type State = {
	place: (self: State, itemId: any, swatch: any, cellX: any, cellZ: any, rot: any, wall: any) -> Result,
	move: (self: State, id: any, cellX: any, cellZ: any, rot: any, wall: any) -> Result,
	remove: (self: State, id: any) -> Result,
	undo: (self: State) -> Result,
	redo: (self: State) -> Result,
	snapshot: (self: State) -> Snapshot,
	get: (self: State, id: any) -> Placement?,
}

type Internal = {
	room: ZoneDef,
	items: { Placement },
	undoStack: { Entry },
	redoStack: { Entry },
	counter: number,
}

local HISTORY_CAP = 100

local PlacementState = {}
PlacementState.__index = PlacementState

local function copy(p: Placement): Placement
	return {
		id = p.id,
		itemId = p.itemId,
		swatch = p.swatch,
		cellX = p.cellX,
		cellZ = p.cellZ,
		rot = p.rot,
		wall = p.wall,
	}
end

local function result(reason: Reason, id: string?): Result
	return { ok = reason == "ok", reason = reason, id = id }
end

local function copyRooms(rooms: { Types.RoomRect }): { Types.RoomRect }
	local out: { Types.RoomRect } = {}
	for _, r in rooms do
		table.insert(out, {
			id = r.id,
			name = r.name,
			min = { x = r.min.x, z = r.min.z },
			size = { x = r.size.x, z = r.size.z },
		})
	end
	return out
end

function PlacementState.new(room: ZoneDef): State
	local self: Internal = {
		room = {
			id = room.id,
			size = { x = room.size.x, z = room.size.z },
			rooms = copyRooms(room.rooms),
			walls = room.walls,
			wallHeight = room.wallHeight,
			wallThickness = room.wallThickness,
			interiorThickness = room.interiorThickness,
			stubHeight = room.stubHeight,
		},
		items = {},
		undoStack = {},
		redoStack = {},
		counter = 0,
	}
	return (setmetatable(self, PlacementState) :: any) :: State
end

local function indexOf(self: Internal, id: string): number?
	for i, p in self.items do
		if p.id == id then
			return i
		end
	end
	return nil
end

local function record(self: Internal, entry: Entry)
	table.insert(self.undoStack, entry)
	if #self.undoStack > HISTORY_CAP then
		table.remove(self.undoStack, 1)
	end
	table.clear(self.redoStack)
end

-- Make the world match `p` (nil removes `id`).
local function apply(self: Internal, id: string, p: Placement?)
	local i = indexOf(self, id)
	if p == nil then
		if i then
			table.remove(self.items, i)
		end
	elseif i then
		self.items[i] = copy(p)
	else
		table.insert(self.items, copy(p))
	end
end

-- A wall-flush placement stores the perpendicular cell nearest the derived centre.
local function normalized(self: Internal, c: Placement): Placement
	if c.wall == nil then
		return c
	end
	local fp = Recipe.footprintOf(c.itemId)
	local ctr = if fp then Grid.center(c, fp, self.room) else nil
	if not ctr then
		return c
	end
	local n = copy(c)
	n.cellX, n.cellZ = Grid.snap(ctr) -- the along-wall coordinate is already on a cell
	return n
end

function PlacementState.place(
	self: Internal,
	itemId: any,
	swatch: any,
	cellX: any,
	cellZ: any,
	rot: any,
	wall: any
): Result
	if wall ~= nil and type(wall) ~= "string" then
		return result("bad_args", nil)
	end
	if type(itemId) ~= "string" or not Grid.isInt(swatch) or not Grid.validArgs(cellX, cellZ, rot) then
		return result("bad_args", nil)
	end
	local item = Recipe.get(itemId)
	if not item then
		return result("unknown_item", nil)
	end
	if swatch < 1 or swatch > #item.swatches then
		return result("bad_args", nil)
	end
	local id = "p" .. (self.counter + 1)
	local candidate: Placement =
		{ id = id, itemId = itemId, swatch = swatch, cellX = cellX, cellZ = cellZ, rot = rot, wall = wall }
	local reason = Grid.check(self.room, Recipe.footprintOf, self.items, candidate, nil)
	if reason ~= "ok" then
		return result(reason, nil)
	end
	candidate = normalized(self, candidate)
	self.counter += 1
	table.insert(self.items, candidate)
	record(self, { id = id, before = nil, after = copy(candidate) })
	return result("ok", id)
end

function PlacementState.move(self: Internal, id: any, cellX: any, cellZ: any, rot: any, wall: any): Result
	if (wall ~= nil and type(wall) ~= "string") or type(id) ~= "string" or not Grid.validArgs(cellX, cellZ, rot) then
		return result("bad_args", nil)
	end
	local i = indexOf(self, id)
	if not i then
		return result("not_found", nil)
	end
	local current = self.items[i]
	local candidate: Placement = {
		id = id,
		itemId = current.itemId,
		swatch = current.swatch,
		cellX = cellX,
		cellZ = cellZ,
		rot = rot,
		wall = wall,
	}
	local reason = Grid.check(self.room, Recipe.footprintOf, self.items, candidate, id)
	if reason ~= "ok" then
		return result(reason, id)
	end
	candidate = normalized(self, candidate)
	if
		current.cellX == candidate.cellX
		and current.cellZ == candidate.cellZ
		and current.rot == rot
		and current.wall == candidate.wall
	then
		return result("ok", id) -- nothing changed, so no history entry
	end
	record(self, { id = id, before = copy(current), after = copy(candidate) })
	self.items[i] = candidate
	return result("ok", id)
end

function PlacementState.remove(self: Internal, id: any): Result
	if type(id) ~= "string" then
		return result("bad_args", nil)
	end
	local i = indexOf(self, id)
	if not i then
		return result("not_found", nil)
	end
	local current = self.items[i]
	table.remove(self.items, i)
	record(self, { id = id, before = copy(current), after = nil })
	return result("ok", id)
end

function PlacementState.undo(self: Internal): Result
	local entry = table.remove(self.undoStack)
	if not entry then
		return result("nothing_to_undo", nil)
	end
	local id = entry.id
	apply(self, id, entry.before)
	table.insert(self.redoStack, entry)
	return result("ok", id)
end

function PlacementState.redo(self: Internal): Result
	local entry = table.remove(self.redoStack)
	if not entry then
		return result("nothing_to_redo", nil)
	end
	local id = entry.id
	apply(self, id, entry.after)
	table.insert(self.undoStack, entry)
	return result("ok", id)
end

function PlacementState.snapshot(self: Internal): Snapshot
	local list: { Placement } = {}
	for _, p in self.items do
		table.insert(list, copy(p))
	end
	return {
		placements = list,
		surfaces = {},
		canUndo = #self.undoStack > 0,
		canRedo = #self.redoStack > 0,
		spent = 0,
		budget = 0,
		fixes = {},
		revealed = {},
		locked = false,
	}
end

function PlacementState.get(self: Internal, id: any): Placement?
	if type(id) ~= "string" then
		return nil
	end
	local i = indexOf(self, id)
	return if i then copy(self.items[i]) else nil
end

return PlacementState
