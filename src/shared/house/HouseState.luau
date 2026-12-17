--!strict
-- Pure per-player house state: starting items and surfaces, placement, renovation, replace,
-- lock and undo/redo across all of it. Every argument comes from a remote, so every method
-- fails closed with "bad_args" on anything unexpected.
-- Undo and redo restore states that were valid when made, so they skip collision checks.
-- A history entry is a list of changes applied together (a replace is one entry).

local Types = require("../Types")
local Grid = require("../placement/Grid")
local Recipe = require("../furniture/Recipe")
local Ladder = require("../reno/Ladder")
local Budget = require("../reno/Budget")

type Placement = Types.Placement
type Surface = Types.Surface
type Reno = Types.Reno
type Result = Types.Result
type Snapshot = Types.Snapshot
type ZoneDef = Types.ZoneDef
type Reason = Types.Reason

-- The starting house. A ZoneDef that carries its own content satisfies this, so callers may
-- pass the same table twice.
export type Content = {
	budget: number?,
	startItems: { Placement }?,
	startSurfaces: { Types.StartSurface }?,
	fixes: { Types.FixDef }?,
}

-- before = nil means the change created the target; after = nil means it removed it.
type Change = {
	kind: "item" | "surface",
	id: string,
	before: Placement | Surface | nil,
	after: Placement | Surface | nil,
}
-- id is returned by redo, undoId by undo (a replace restores the old item).
type Entry = { id: string, undoId: string, changes: { Change } }

-- Public surface: methods only. Internal state is reachable only inside this module.
export type State = {
	place: (self: State, itemId: any, swatch: any, cellX: any, cellZ: any, rot: any, wall: any) -> Result,
	move: (self: State, id: any, cellX: any, cellZ: any, rot: any, wall: any) -> Result,
	remove: (self: State, id: any) -> Result,
	renovate: (self: State, targetId: any, tier: any, option: any) -> Result,
	replace: (
		self: State,
		oldId: any,
		itemId: any,
		swatch: any,
		cellX: any,
		cellZ: any,
		rot: any,
		wall: any
	) -> Result,
	undo: (self: State) -> Result,
	redo: (self: State) -> Result,
	lock: (self: State) -> (),
	unlock: (self: State) -> (),
	isLocked: (self: State) -> boolean,
	snapshot: (self: State) -> Snapshot,
	get: (self: State, id: any) -> Placement?,
}

type Internal = {
	room: ZoneDef, -- the zone plus its content, for Budget
	items: { Placement },
	surfaces: { Surface },
	surprises: { Budget.Surprise },
	undoStack: { Entry },
	redoStack: { Entry },
	counter: number,
	locked: boolean,
}

local HISTORY_CAP = 100

local HouseState = {}
HouseState.__index = HouseState

local function copyReno(r: Reno?): Reno?
	if r == nil then
		return nil
	end
	return { cleaned = r.cleaned, paint = r.paint, finish = r.finish, front = r.front, replaced = r.replaced }
end

local function copyDamage(d: { Types.PieceDamage }?): { Types.PieceDamage }?
	if d == nil then
		return nil
	end
	local out: { Types.PieceDamage } = {}
	for _, e in d do
		table.insert(out, { part = e.part, cond = e.cond, flaw = e.flaw })
	end
	return out
end

local function copy(p: Placement): Placement
	return {
		id = p.id,
		itemId = p.itemId,
		swatch = p.swatch,
		cellX = p.cellX,
		cellZ = p.cellZ,
		rot = p.rot,
		wall = p.wall,
		start = p.start,
		damage = copyDamage(p.damage),
		reno = copyReno(p.reno),
		replaces = p.replaces,
	}
end

local function copySurface(s: Surface): Surface
	return {
		id = s.id,
		kind = s.kind,
		ref = s.ref,
		cond = s.cond,
		flaw = s.flaw,
		reno = copyReno(s.reno) or {},
	}
end

local function renoEqual(a: Reno?, b: Reno?): boolean
	local x: Reno = a or {}
	local y: Reno = b or {}
	return x.cleaned == y.cleaned
		and x.paint == y.paint
		and x.finish == y.finish
		and x.front == y.front
		and x.replaced == y.replaced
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

local function copyWalls(walls: { Types.Wall }): { Types.Wall }
	local out: { Types.Wall } = {}
	for _, w in walls do
		table.insert(out, {
			id = w.id,
			a = { x = w.a.x, z = w.a.z },
			b = { x = w.b.x, z = w.b.z },
			normal = { x = w.normal.x, z = w.normal.z },
			room = w.room,
			interior = w.interior,
		})
	end
	return out
end

-- surprises and content come from server code, not remotes
function HouseState.new(zone: ZoneDef, content: Content?, surprises: { Budget.Surprise }?): State
	local c: Content = content or {}
	local startItems: { Placement } = {}
	for _, p in c.startItems or {} do
		table.insert(startItems, copy(p))
	end
	local startSurfaces: { Types.StartSurface } = {}
	local surfaces: { Surface } = {}
	for _, s in c.startSurfaces or {} do
		table.insert(startSurfaces, table.clone(s))
		table.insert(surfaces, { id = s.id, kind = s.kind, ref = s.ref, cond = s.cond, flaw = s.flaw, reno = {} })
	end
	local fixes: { Types.FixDef } = {}
	for _, f in c.fixes or {} do
		table.insert(fixes, table.clone(f))
	end
	local hidden: { Budget.Surprise } = {}
	for _, s in surprises or {} do
		table.insert(hidden, { id = s.id, target = s.target, cost = s.cost })
	end
	local items: { Placement } = {}
	for _, p in startItems do
		table.insert(items, copy(p))
	end
	local self: Internal = {
		room = {
			id = zone.id,
			zoneId = zone.zoneId,
			reference = zone.reference,
			icon = zone.icon,
			size = { x = zone.size.x, z = zone.size.z },
			rooms = copyRooms(zone.rooms),
			walls = copyWalls(zone.walls),
			wallHeight = zone.wallHeight,
			wallThickness = zone.wallThickness,
			interiorThickness = zone.interiorThickness,
			stubHeight = zone.stubHeight,
			budget = c.budget,
			startItems = startItems,
			startSurfaces = startSurfaces,
			fixes = fixes,
		},
		items = items,
		surfaces = surfaces,
		surprises = hidden,
		undoStack = {},
		redoStack = {},
		counter = 0,
		locked = false,
	}
	return (setmetatable(self, HouseState) :: any) :: State
end

local function indexOf(self: Internal, id: string): number?
	for i, p in self.items do
		if p.id == id then
			return i
		end
	end
	return nil
end

local function surfaceIndex(self: Internal, id: string): number?
	for i, s in self.surfaces do
		if s.id == id then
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

-- Make the world match `after` for one change (nil removes an item).
local function applyTo(self: Internal, kind: "item" | "surface", id: string, value: Placement | Surface | nil)
	if kind == "surface" then
		local i = surfaceIndex(self, id)
		if i and value ~= nil then
			self.surfaces[i] = copySurface(value :: Surface)
		end
		return
	end
	local i = indexOf(self, id)
	if value == nil then
		if i then
			table.remove(self.items, i)
		end
	elseif i then
		self.items[i] = copy(value :: Placement)
	else
		table.insert(self.items, copy(value :: Placement))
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

local function lockedResult(self: Internal): Result?
	if self.locked then
		return result("time_up", nil)
	end
	return nil
end

-- Shared argument checks for a new placement (place and replace).
local function checkNew(itemId: any, swatch: any, cellX: any, cellZ: any, rot: any, wall: any): Reason
	if wall ~= nil and type(wall) ~= "string" then
		return "bad_args"
	end
	if type(itemId) ~= "string" or not Grid.isInt(swatch) or not Grid.validArgs(cellX, cellZ, rot) then
		return "bad_args"
	end
	local item = Recipe.get(itemId)
	if not item or item.dated == true then
		-- dated originals only exist as start items; buying one reads as an unknown item
		return "unknown_item"
	end
	if swatch < 1 or swatch > #item.swatches then
		return "bad_args"
	end
	return "ok"
end

function HouseState.place(self: Internal, itemId: any, swatch: any, cellX: any, cellZ: any, rot: any, wall: any): Result
	local lock = lockedResult(self)
	if lock then
		return lock
	end
	local bad = checkNew(itemId, swatch, cellX, cellZ, rot, wall)
	if bad ~= "ok" then
		return result(bad, nil)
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
	record(self, {
		id = id,
		undoId = id,
		changes = { { kind = "item", id = id, before = nil, after = copy(candidate) } },
	})
	return result("ok", id)
end

function HouseState.move(self: Internal, id: any, cellX: any, cellZ: any, rot: any, wall: any): Result
	local lock = lockedResult(self)
	if lock then
		return lock
	end
	if (wall ~= nil and type(wall) ~= "string") or type(id) ~= "string" or not Grid.validArgs(cellX, cellZ, rot) then
		return result("bad_args", nil)
	end
	local i = indexOf(self, id)
	if not i then
		return result("not_found", nil)
	end
	local current = self.items[i]
	local candidate = copy(current)
	candidate.cellX, candidate.cellZ, candidate.rot, candidate.wall = cellX, cellZ, rot, wall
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
	record(self, {
		id = id,
		undoId = id,
		changes = { { kind = "item", id = id, before = copy(current), after = copy(candidate) } },
	})
	self.items[i] = candidate
	return result("ok", id)
end

function HouseState.remove(self: Internal, id: any): Result
	local lock = lockedResult(self)
	if lock then
		return lock
	end
	if type(id) ~= "string" then
		return result("bad_args", nil)
	end
	local i = indexOf(self, id)
	if not i then
		return result("not_found", nil)
	end
	local current = self.items[i]
	table.remove(self.items, i)
	record(self, {
		id = id,
		undoId = id,
		changes = { { kind = "item", id = id, before = copy(current), after = nil } },
	})
	return result("ok", id)
end

function HouseState.renovate(self: Internal, targetId: any, tier: any, option: any): Result
	local lock = lockedResult(self)
	if lock then
		return lock
	end
	if type(targetId) ~= "string" or type(tier) ~= "string" then
		return result("bad_args", nil)
	end
	local i = indexOf(self, targetId)
	local si = if i then nil else surfaceIndex(self, targetId)
	if i == nil and si == nil then
		return result("not_found", nil)
	end
	if i ~= nil then
		-- item replace and remove change placements, so they go through replace and remove
		if tier == "replace" or tier == "remove" then
			return result("bad_args", targetId)
		end
		local p = self.items[i]
		local reason = Ladder.check({ itemId = p.itemId, damage = p.damage, reno = p.reno }, tier, option)
		if reason ~= "ok" then
			return result(reason, targetId)
		end
		local after = copy(p)
		after.reno = Ladder.apply(p.reno, tier :: Types.Tier, option)
		if renoEqual(p.reno, after.reno) then
			return result("ok", targetId)
		end
		self.items[i] = after
		record(self, {
			id = targetId,
			undoId = targetId,
			changes = { { kind = "item", id = targetId, before = copy(p), after = copy(after) } },
		})
		return result("ok", targetId)
	end
	local s = self.surfaces[si :: number]
	local reason = Ladder.check({ kind = s.kind, cond = s.cond, reno = s.reno }, tier, option)
	if reason ~= "ok" then
		return result(reason, targetId)
	end
	local after = copySurface(s)
	after.reno = Ladder.apply(s.reno, tier :: Types.Tier, option)
	if renoEqual(s.reno, after.reno) then
		return result("ok", targetId)
	end
	self.surfaces[si :: number] = after
	record(self, {
		id = targetId,
		undoId = targetId,
		changes = { { kind = "surface", id = targetId, before = copySurface(s), after = copySurface(after) } },
	})
	return result("ok", targetId)
end

function HouseState.replace(
	self: Internal,
	oldId: any,
	itemId: any,
	swatch: any,
	cellX: any,
	cellZ: any,
	rot: any,
	wall: any
): Result
	local lock = lockedResult(self)
	if lock then
		return lock
	end
	if type(oldId) ~= "string" then
		return result("bad_args", nil)
	end
	local bad = checkNew(itemId, swatch, cellX, cellZ, rot, wall)
	if bad ~= "ok" then
		return result(bad, nil)
	end
	local oi = indexOf(self, oldId)
	if not oi then
		return result("not_found", nil)
	end
	local old = self.items[oi]
	local id = "p" .. (self.counter + 1)
	local candidate: Placement = {
		id = id,
		itemId = itemId,
		swatch = swatch,
		cellX = cellX,
		cellZ = cellZ,
		rot = rot,
		wall = wall,
		replaces = if old.start == true then old.id else old.replaces,
	}
	local reason = Grid.check(self.room, Recipe.footprintOf, self.items, candidate, oldId)
	if reason ~= "ok" then
		return result(reason, nil)
	end
	candidate = normalized(self, candidate)
	self.counter += 1
	table.remove(self.items, oi)
	table.insert(self.items, candidate)
	record(self, {
		id = id,
		undoId = oldId,
		changes = {
			{ kind = "item", id = oldId, before = copy(old), after = nil },
			{ kind = "item", id = id, before = nil, after = copy(candidate) },
		},
	})
	return result("ok", id)
end

function HouseState.undo(self: Internal): Result
	local lock = lockedResult(self)
	if lock then
		return lock
	end
	local entry = table.remove(self.undoStack)
	if not entry then
		return result("nothing_to_undo", nil)
	end
	for i = #entry.changes, 1, -1 do
		local ch = entry.changes[i]
		applyTo(self, ch.kind, ch.id, ch.before)
	end
	table.insert(self.redoStack, entry)
	return result("ok", entry.undoId)
end

function HouseState.redo(self: Internal): Result
	local lock = lockedResult(self)
	if lock then
		return lock
	end
	local entry = table.remove(self.redoStack)
	if not entry then
		return result("nothing_to_redo", nil)
	end
	for _, ch in entry.changes do
		applyTo(self, ch.kind, ch.id, ch.after)
	end
	table.insert(self.undoStack, entry)
	return result("ok", entry.id)
end

function HouseState.lock(self: Internal)
	self.locked = true
end

-- Opens a locked house again (the round service unlocks at renovate start).
function HouseState.unlock(self: Internal)
	self.locked = false
end

function HouseState.isLocked(self: Internal): boolean
	return self.locked
end

-- Only revealed surprises leave this module, as {id, target, cost}.
function HouseState.snapshot(self: Internal): Snapshot
	local list: { Placement } = {}
	for _, p in self.items do
		table.insert(list, copy(p))
	end
	local surfaces: { Surface } = {}
	for _, s in self.surfaces do
		table.insert(surfaces, copySurface(s))
	end
	local like: Budget.SnapshotLike = { placements = list, surfaces = surfaces }
	return {
		placements = list,
		surfaces = surfaces,
		canUndo = #self.undoStack > 0,
		canRedo = #self.redoStack > 0,
		spent = Budget.spent(self.room, like, self.surprises),
		budget = self.room.budget or 0,
		fixes = Budget.fixStatus(self.room, like),
		revealed = Budget.revealed(like, self.surprises),
		locked = self.locked,
	}
end

function HouseState.get(self: Internal, id: any): Placement?
	if type(id) ~= "string" then
		return nil
	end
	local i = indexOf(self, id)
	return if i then copy(self.items[i]) else nil
end

return HouseState
