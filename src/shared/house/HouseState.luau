--!strict
-- Pure per-player house state: starting items and surfaces, placement, renovation, replace,
-- lock and undo/redo across all of it. Every argument comes from a remote, so every method
-- fails closed with "bad_args" on anything unexpected.
-- Undo and redo restore states that were valid when made, so they skip collision checks.
-- A history entry is a list of changes applied together (a replace is one entry).
-- Scope (phase 5 decision 2): every action refuses with "out_of_scope" unless the item's room (by
-- its cell, its wall face's room or its decor host's room) or the surface's room is a scope room.
-- Wall mounts store `wall = <runId>` plus `face` (an exterior wall mount: its id and no face);
-- Grid resolves the virtual wall only inside a check. The geometry is rebuilt from (house, edits)
-- whenever the edits change (`HouseState.setEdits`).

local Types = require("../Types")
local Grid = require("../placement/Grid")
local ArgCheck = require("./ArgCheck")
local Recipe = require("../furniture/Recipe")
local Ladder = require("../reno/Ladder")
local Budget = require("../reno/Budget")
local Palette = require("../reno/Palette")
local Units = require("../Units")
local HouseGeo = require("./HouseGeo")
local CellMap = require("./CellMap")
local Scope = require("../zones/Scope")
local CeilingId = require("../zones/CeilingId")
local RoomGraph = require("./RoomGraph")
local WallEdit = require("./WallEdit")
local StartExtra = require("./StartExtra")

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

-- Everything a wall edit changes: the edits, the surface list (piece ids change with the walls)
-- and the start look of each piece. History keeps no geometry (it is big): undo and redo rebuild
-- it from the edits.
type WallState = {
	edits: Types.WallEdits,
	surfaces: { Surface },
	startSurfaces: { Types.StartSurface },
}

-- before = nil means the change created the target; after = nil means it removed it. A "walls"
-- change carries whole before and after states instead (wall edits share the item history).
type Change = {
	kind: "item" | "surface" | "walls",
	id: string,
	before: Placement | Surface | nil,
	after: Placement | Surface | nil,
	wallsBefore: WallState?,
	wallsAfter: WallState?,
}
-- id is returned by redo, undoId by undo (a replace restores the old item).
type Entry = { id: string, undoId: string, changes: { Change } }

-- Public surface: methods only. Internal state is reachable only inside this module.
export type State = {
	place: (
		self: State,
		itemId: any,
		swatch: any,
		cellX: any,
		cellZ: any,
		rot: any,
		wall: any,
		face: any,
		surface: any,
		topSwatch: any
	) -> Result,
	move: (
		self: State,
		id: any,
		cellX: any,
		cellZ: any,
		rot: any,
		wall: any,
		face: any,
		surface: any
	) -> Result,
	remove: (self: State, id: any) -> Result,
	renovate: (self: State, targetId: any, tier: any, option: any) -> Result,
	renovateMany: (self: State, targets: any, tier: any, option: any) -> Result,
	replace: (
		self: State,
		oldId: any,
		itemId: any,
		swatch: any,
		cellX: any,
		cellZ: any,
		rot: any,
		wall: any,
		face: any,
		surface: any,
		topSwatch: any
	) -> Result,
	editWall: (self: State, action: any, p1: any, p2: any, p3: any, p4: any, p5: any) -> Result,
	undo: (self: State) -> Result,
	redo: (self: State) -> Result,
	topIsWalls: (self: State, redo: boolean) -> boolean,
	zone: (self: State) -> ZoneDef,
	geometry: (self: State) -> HouseGeo.Geo?,
	lock: (self: State) -> (),
	unlock: (self: State) -> (),
	isLocked: (self: State) -> boolean,
	snapshot: (self: State) -> Snapshot,
	get: (self: State, id: any) -> Placement?,
}

type Internal = {
	room: ZoneDef, -- the zone plus its content, for Budget
	house: Types.HouseDef?, -- the house the zone views, for rebuilding the geometry on edits
	edits: Types.WallEdits,
	geo: HouseGeo.Geo?, -- geometry of (house, edits), built on first use
	items: { Placement },
	surfaces: { Surface },
	surprises: { Budget.Surprise },
	undoStack: { Entry },
	redoStack: { Entry },
	counter: number,
	locked: boolean,
	finished: boolean, -- locked again after having been unlocked
	unlockedOnce: boolean,
}

local HISTORY_CAP = 100

local HouseState = {}
HouseState.__index = HouseState

local function copyReno(r: Reno?): Reno?
	if r == nil then
		return nil
	end
	return {
		cleaned = r.cleaned,
		paint = r.paint,
		finish = r.finish,
		front = r.front,
		replaced = r.replaced,
		pick = r.pick,
	}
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
		face = p.face,
		start = p.start,
		damage = copyDamage(p.damage),
		reno = copyReno(p.reno),
		replaces = p.replaces,
		surface = p.surface,
		topSwatch = p.topSwatch,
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
		and x.pick == y.pick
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
			category = r.category,
			outdoor = r.outdoor,
			min = { x = r.min.x, z = r.min.z },
			size = { x = r.size.x, z = r.size.z },
		})
	end
	return out
end

local function copyOpenings(list: { Types.Opening }?): { Types.Opening }?
	if list == nil then
		return nil
	end
	local out: { Types.Opening } = {}
	for _, o in list do
		table.insert(out, table.clone(o))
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
			openings = copyOpenings(w.openings),
			run = w.run,
			face = w.face,
		})
	end
	return out
end

local copyEdits = WallEdit.copyEdits

-- surprises and content come from server code, not remotes. `house` (the house `zone` is a scope
-- view of) lets `setEdits` rebuild the geometry; a state without one cannot take wall edits.
function HouseState.new(
	zone: ZoneDef,
	content: Content?,
	surprises: { Budget.Surprise }?,
	house: Types.HouseDef?
): State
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
		house = house,
		edits = CellMap.noEdits(),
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
			scopeRooms = zone.scopeRooms,
			surfaceInfo = zone.surfaceInfo,
			clearances = zone.clearances,
			doorways = zone.doorways,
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
		finished = false,
		unlockedOnce = false,
	}
	return (setmetatable(self, HouseState) :: any) :: State
end

local function geoOf(self: Internal): HouseGeo.Geo
	local house = self.house
	assert(house ~= nil, "HouseState: the state was made without a house")
	local cached = self.geo
	if cached ~= nil then
		return cached
	end
	local geo = HouseGeo.shared(house, self.edits)
	self.geo = geo
	return geo
end

-- Swaps rooms, walls, keep-clear strips, surface info and scope rooms for the geometry of the
-- current edits, as NEW arrays (Grid caches per walls array).
local function installGeo(self: Internal, geo: HouseGeo.Geo)
	local house = self.house :: Types.HouseDef
	local scope = house.scopes[self.room.zoneId]
	assert(scope ~= nil, "HouseState: the house has no scope " .. tostring(self.room.zoneId))
	local room = self.room
	room.rooms = geo.zone.rooms
	room.walls = geo.zone.walls
	room.clearances = geo.zone.clearances
	room.doorways = geo.zone.doorways
	room.surfaceInfo = HouseGeo.surfaceInfo(house, geo)
	room.scopeRooms = HouseGeo.scopeRooms(geo, scope.seeds)
	self.geo = geo
end

local function cellsOfRects(rects: { Types.CellRect }): number
	local n = 0
	for _, r in rects do
		n += (r.x1 - r.x0 + 1) * (r.z1 - r.z0 + 1)
	end
	return n
end

local function spanOverlap(a: { RoomGraph.Span }, b: { RoomGraph.Span }): number
	local n = 0
	for _, x in a do
		for _, y in b do
			local lo, hi = math.max(x.from, y.from), math.min(x.to, y.to)
			if hi >= lo then
				n += hi - lo + 1
			end
		end
	end
	return n
end

-- Surface ids of walls are `wall_<face id>`; the face id is what follows the prefix.
local WALL_PREFIX_LEN = #"wall_"
local COND_RANK: { [string]: number } = { broken = 1, damaged = 2, worn = 3, good = 4 }

-- Bare subfloor left by a removed wall, and the default look of a new wall face.
local STRIP_LOOK = { color = "#8F8672", material = "Concrete" }
local NEW_WALL_LOOK = { color = "#D9C9A3", material = "SmoothPlastic" }
-- The ceiling over a strip: smooth drywall, good (the patch is part of the demolition price).
local STRIP_CEILING_LOOK = { color = "#F5F3EE", material = "SmoothPlastic" }

-- The surface list for the pieces of newGeo (decision 4 and 7a). Finishes follow the patch (floor)
-- or the run, side and room (wall face), never the piece id: a piece takes the finish of the old
-- piece of the same patch in the same room, else the biggest old piece of that patch (a split
-- gives both halves the old finish, a merge keeps each patch's own). A strip patch is new bare
-- subfloor (damaged, crack). Returns the surfaces and their start looks, sorted by id.
local function rebuildSurfaces(
	self: Internal,
	oldGeo: HouseGeo.Geo,
	newGeo: HouseGeo.Geo
): ({ Surface }, { Types.StartSurface })
	local house = self.house :: Types.HouseDef
	local byId: { [string]: Surface } = {}
	for _, s in self.surfaces do
		byId[s.id] = s
	end
	local startById: { [string]: Types.StartSurface } = {}
	for _, s in self.room.startSurfaces or {} do
		startById[s.id] = s
	end
	type OldFloor = { id: string, room: string, area: number }
	local oldFloor: { [string]: { OldFloor } } = {}
	for roomId, list in oldGeo.graph.floorPieces do
		for _, piece in list do
			local bucket = oldFloor[piece.patch]
			if bucket == nil then
				bucket = {}
				oldFloor[piece.patch] = bucket
			end
			table.insert(bucket, { id = piece.id, room = roomId, area = cellsOfRects(piece.rects) })
		end
	end
	local oldFaces: { [string]: { RoomGraph.FacePiece } } = {}
	for _, piece in RoomGraph.allFacePieces(oldGeo.graph) do
		local bucket = oldFaces[piece.face]
		if bucket == nil then
			bucket = {}
			oldFaces[piece.face] = bucket
		end
		table.insert(bucket, piece)
	end

	local out: { Surface } = {}
	local outStart: { Types.StartSurface } = {}
	local function emit(
		id: string,
		kind: "wall" | "floor" | "ceiling",
		ref: string,
		fromId: string?,
		fallback: Types.StartSurface
	)
		local old = if fromId then byId[fromId] else nil
		local oldStart = if fromId then startById[fromId] else nil
		local base = oldStart or fallback
		table.insert(out, {
			id = id,
			kind = kind,
			ref = ref,
			cond = if old then old.cond else base.cond,
			flaw = if old then old.flaw else base.flaw,
			reno = if old then copyReno(old.reno) or {} else {},
		})
		table.insert(outStart, {
			id = id,
			kind = kind,
			ref = ref,
			color = base.color,
			material = base.material,
			materialId = base.materialId,
			cond = base.cond,
			flaw = base.flaw,
		})
	end

	for roomId, list in newGeo.graph.floorPieces do
		for _, piece in list do
			local from: string? = nil
			local best = -1
			for _, c in oldFloor[piece.patch] or {} do
				local score = if c.room == roomId then math.huge else c.area
				if score > best then
					best, from = score, c.id
				end
			end
			emit(piece.id, "floor", roomId, from, {
				id = piece.id,
				kind = "floor",
				ref = roomId,
				color = STRIP_LOOK.color,
				material = STRIP_LOOK.material,
				cond = "damaged",
				flaw = "crack",
			})
			-- the ceiling above follows the floor piece it mirrors (same patch rule); outdoor
			-- floor pieces have none
			if piece.outdoor ~= true then
				local ceilingId = CeilingId.fromFloor(piece.id) :: string
				local patch = (CeilingId.parse(ceilingId) :: CeilingId.Parsed).patch
				emit(ceilingId, "ceiling", patch, if from then CeilingId.fromFloor(from) else nil, {
					id = ceilingId,
					kind = "ceiling",
					ref = patch,
					color = STRIP_CEILING_LOOK.color,
					material = STRIP_CEILING_LOOK.material,
					cond = "good",
					flaw = nil,
				})
			end
		end
	end
	for id, piece in RoomGraph.allFacePieces(newGeo.graph) do
		local from: string? = nil
		local best = -1
		-- a merged piece takes the worst effective condition among the old pieces it covers (ties:
		-- the same room, then the largest overlap); with no overlap, the same room or biggest span
		local worst = math.huge
		for _, c in oldFaces[piece.face] or {} do
			local overlap = spanOverlap(c.spans, piece.spans)
			local score = if c.room == piece.room then math.huge else overlap
			if overlap > 0 then
				local old = byId[c.id]
				local rank = if old then COND_RANK[(Ladder.surfaceEffective(old.cond, old.reno))] or 4 else 4
				if rank < worst or (rank == worst and score > best) then
					worst, best, from = rank, score, c.id
				end
			elseif worst == math.huge and score > best then
				best, from = score, c.id
			end
		end
		emit(id, "wall", string.sub(id, WALL_PREFIX_LEN + 1), from, {
			id = id,
			kind = "wall",
			ref = string.sub(id, WALL_PREFIX_LEN + 1),
			color = NEW_WALL_LOOK.color,
			material = NEW_WALL_LOOK.material,
			cond = "good",
			flaw = nil,
		})
	end
	for _, w in house.exterior do
		local id = "wall_" .. w.id
		local old = byId[id]
		local start = startById[id]
		if old ~= nil and start ~= nil then
			table.insert(out, copySurface(old))
			table.insert(outStart, table.clone(start))
		end
	end
	local order: { [string]: number } = {}
	local ids: { string } = {}
	for _, s in out do
		table.insert(ids, s.id)
	end
	table.sort(ids)
	for i, id in ids do
		order[id] = i
	end
	table.sort(out, function(a: Surface, b: Surface)
		return order[a.id] < order[b.id]
	end)
	table.sort(outStart, function(a: Types.StartSurface, b: Types.StartSurface)
		return order[a.id] < order[b.id]
	end)
	return out, outStart
end

-- Makes (edits, geo) the state: surfaces and their start looks follow the walls.
local function applyEdits(self: Internal, edits: Types.WallEdits, geo: HouseGeo.Geo)
	local oldGeo = geoOf(self)
	local surfaces, starts = rebuildSurfaces(self, oldGeo, geo)
	self.edits = copyEdits(edits)
	self.surfaces = surfaces
	self.room.startSurfaces = starts
	installGeo(self, geo)
end

local function wallStateOf(self: Internal): WallState
	local surfaces: { Surface } = {}
	for _, s in self.surfaces do
		table.insert(surfaces, copySurface(s))
	end
	local starts: { Types.StartSurface } = {}
	for _, s in self.room.startSurfaces or {} do
		table.insert(starts, table.clone(s))
	end
	return { edits = copyEdits(self.edits), surfaces = surfaces, startSurfaces = starts }
end

local function restoreWalls(self: Internal, ws: WallState)
	local surfaces: { Surface } = {}
	for _, s in ws.surfaces do
		table.insert(surfaces, copySurface(s))
	end
	local starts: { Types.StartSurface } = {}
	for _, s in ws.startSurfaces do
		table.insert(starts, table.clone(s))
	end
	self.edits = copyEdits(ws.edits)
	self.surfaces = surfaces
	self.room.startSurfaces = starts
	installGeo(self, HouseGeo.shared(self.house :: Types.HouseDef, ws.edits))
end

-- Replaces the player's wall edits and rebuilds rooms, walls, keep-clear strips, surface info,
-- scope rooms and the surface list from (house, edits). Records no history. Refuses with
-- "occupied" (and leaves the state alone) when a placed item would no longer stand legally
-- (decision 11). The edits must otherwise already be valid: use editWall for player actions.
function HouseState.setEdits(state: State, edits: Types.WallEdits): Result
	local self = (state :: any) :: Internal
	local house = self.house
	assert(house ~= nil, "HouseState.setEdits: the state was made without a house")
	local geo = HouseGeo.shared(house, edits)
	local blocked = WallEdit.firstBlocked(self.items, geoOf(self), geo)
	if blocked ~= nil then
		return result("occupied", blocked)
	end
	applyEdits(self, edits, geo)
	return result("ok", nil)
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
local function applyTo(self: Internal, kind: "item" | "surface" | "walls", id: string, value: Placement | Surface | nil)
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

-- A wall-flush placement stores the perpendicular cell nearest the derived centre (for a door item
-- the derived centre is its doorway centre).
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

local mountOf = Recipe.mountInfo

local function dependents(self: Internal, hostId: string): { Placement }
	local out: { Placement } = {}
	for _, p in self.items do
		if p.surface == hostId then
			table.insert(out, p)
		end
	end
	return out
end

-- Decor follows its host: each piece keeps its offset from the host centre, turned by the host's
-- rotation change, and snaps to the nearest cell that still fits (the 3x3 around the exact spot,
-- nearest first). `newHost` is the host as it will stand. Returns one change per decor piece.
-- A piece that cannot fit makes the whole carry fail (drop = false, the move is refused with the
-- piece's id) or is removed with the host swap (drop = true, used by replace).
type Try = { x: number, z: number, dist: number }

local function carry(self: Internal, oldHost: Placement, newHost: Placement, drop: boolean): ({ Change }?, string?)
	local deps = dependents(self, oldHost.id)
	local changes: { Change } = {}
	if #deps == 0 then
		return changes, nil
	end
	local gone: { [string]: boolean } = { [oldHost.id] = true }
	for _, d in deps do
		gone[d.id] = true
	end
	local working: { Placement } = { newHost }
	for _, p in self.items do
		if not gone[p.id] then
			table.insert(working, p)
		end
	end
	local ofp, nfp = Recipe.footprintOf(oldHost.itemId), Recipe.footprintOf(newHost.itemId)
	local oc = if ofp then Grid.center(oldHost, ofp, self.room) else nil
	local nc = if nfp then Grid.center(newHost, nfp, self.room) else nil
	local drot = newHost.rot - oldHost.rot
	for _, d in deps do
		local moved: Placement? = nil
		if oc and nc then
			local rel = Grid.rotate(
				{ x = Grid.cellCenter(d.cellX, d.cellZ).x - oc.x, z = Grid.cellCenter(d.cellX, d.cellZ).z - oc.z },
				drot
			)
			local ideal = { x = nc.x + rel.x, z = nc.z + rel.z }
			local bx, bz = Grid.snap(ideal)
			local tries: { Try } = {}
			for dx = -1, 1 do
				for dz = -1, 1 do
					local c = Grid.cellCenter(bx + dx, bz + dz)
					table.insert(tries, { x = bx + dx, z = bz + dz, dist = (c.x - ideal.x) ^ 2 + (c.z - ideal.z) ^ 2 })
				end
			end
			table.sort(tries, function(a: Try, b: Try)
				return a.dist < b.dist
			end)
			for _, t in tries do
				local cand = copy(d)
				cand.cellX, cand.cellZ, cand.rot, cand.surface = t.x, t.z, (d.rot + drot) % Units.ROT_STEPS, newHost.id
				if (Grid.check(self.room, Recipe.footprintOf, working, cand, nil, mountOf)) == "ok" then
					moved = cand
					break
				end
			end
		end
		if moved then
			table.insert(working, moved)
			local ch: Change = { kind = "item", id = d.id, before = copy(d), after = copy(moved) }
			table.insert(changes, ch)
		elseif drop then
			local ch: Change = { kind = "item", id = d.id, before = copy(d), after = nil }
			table.insert(changes, ch)
		else
			return nil, d.id
		end
	end
	return changes, nil
end

-- One change forward (after) or back (before).
local function applyChange(self: Internal, ch: Change, forward: boolean)
	if ch.kind == "walls" then
		local ws = if forward then ch.wallsAfter else ch.wallsBefore
		if ws ~= nil then
			restoreWalls(self, ws)
		end
		return
	end
	applyTo(self, ch.kind, ch.id, if forward then ch.after else ch.before)
end

local function applyChanges(self: Internal, changes: { Change })
	for _, ch in changes do
		applyChange(self, ch, true)
	end
end

local function lockedResult(self: Internal): Result?
	if self.locked then
		return result("time_up", nil)
	end
	return nil
end

-- A face is nil, "a" or "b", and only a wall mount has one.
local function faceOk(wall: any, face: any): boolean
	if face == nil then
		return true
	end
	return wall ~= nil and (face == "a" or face == "b")
end

-- A Grid verdict that would otherwise leak: an ok or overlap for a candidate outside the scope reads
-- out_of_scope (no information about another scope's furniture).
local function outOfScope(self: Internal, reason: string, candidate: Placement): boolean
	return (reason == "ok" or reason == "overlap") and not Scope.hasItem(self.room, candidate)
end

-- A wall mount on a house run names the run and a face; a virtual wall id (what Grid resolves to
-- inside a check) is never a valid stored wall. bad_args for that, ok otherwise.
local function wallNameOk(self: Internal, p: Placement): boolean
	if p.wall == nil or p.face ~= nil then
		return true
	end
	local w = Grid.wallFor(self.room, p)
	return w == nil or w.run == nil
end

-- Shared argument checks for a new placement (place and replace).
local function checkNew(
	itemId: any,
	swatch: any,
	cellX: any,
	cellZ: any,
	rot: any,
	wall: any,
	face: any,
	surface: any,
	topSwatch: any
): Reason
	if (wall ~= nil and type(wall) ~= "string") or (surface ~= nil and type(surface) ~= "string") then
		return "bad_args"
	end
	if not faceOk(wall, face) then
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
	-- topSwatch is optional, but only an item with topSwatches takes one, and only in its range
	if topSwatch ~= nil then
		if item.topSwatches == nil or not Grid.isInt(topSwatch) or topSwatch < 1 or topSwatch > #item.topSwatches then
			return "bad_args"
		end
	end
	return "ok"
end

function HouseState.place(
	self: Internal,
	itemId: any,
	swatch: any,
	cellX: any,
	cellZ: any,
	rot: any,
	wall: any,
	face: any,
	surface: any,
	topSwatch: any
): Result
	local lock = lockedResult(self)
	if lock then
		return lock
	end
	local bad = checkNew(itemId, swatch, cellX, cellZ, rot, wall, face, surface, topSwatch)
	if bad ~= "ok" then
		return result(bad, nil)
	end
	local id = "p" .. (self.counter + 1)
	local candidate: Placement = {
		id = id,
		itemId = itemId,
		swatch = swatch,
		cellX = cellX,
		cellZ = cellZ,
		rot = rot,
		wall = wall,
		face = face,
		surface = surface,
		topSwatch = topSwatch,
	}
	if not wallNameOk(self, candidate) then
		return result("bad_args", nil)
	end
	local reason = Grid.check(self.room, Recipe.footprintOf, self.items, candidate, nil, mountOf)
	if outOfScope(self, reason, candidate) then
		return result("out_of_scope", nil)
	end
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

function HouseState.move(
	self: Internal,
	id: any,
	cellX: any,
	cellZ: any,
	rot: any,
	wall: any,
	face: any,
	surface: any
): Result
	local lock = lockedResult(self)
	if lock then
		return lock
	end
	if
		(wall ~= nil and type(wall) ~= "string")
		or (surface ~= nil and type(surface) ~= "string")
		or type(id) ~= "string"
		or not Grid.validArgs(cellX, cellZ, rot)
		or not faceOk(wall, face)
	then
		return result("bad_args", nil)
	end
	local i = indexOf(self, id)
	if not i then
		return result("not_found", nil)
	end
	local current = self.items[i]
	if not Scope.hasItem(self.room, current) then
		return result("out_of_scope", id)
	end
	local candidate = copy(current)
	candidate.cellX, candidate.cellZ, candidate.rot, candidate.wall = cellX, cellZ, rot, wall
	candidate.face = face
	candidate.surface = surface
	if not wallNameOk(self, candidate) then
		return result("bad_args", nil)
	end
	local reason = Grid.check(self.room, Recipe.footprintOf, self.items, candidate, id, mountOf)
	if outOfScope(self, reason, candidate) then
		return result("out_of_scope", id)
	end
	if reason ~= "ok" then
		return result(reason, id)
	end
	candidate = normalized(self, candidate)
	if
		current.cellX == candidate.cellX
		and current.cellZ == candidate.cellZ
		and current.rot == rot
		and current.wall == candidate.wall
		and current.face == candidate.face
		and current.surface == candidate.surface
	then
		return result("ok", id) -- nothing changed, so no history entry
	end
	-- decor on this item travels with it, or the move is refused
	local carried, failed = carry(self, current, candidate, false)
	if not carried then
		return result("overlap", failed)
	end
	local changes: { Change } = { { kind = "item", id = id, before = copy(current), after = copy(candidate) } }
	for _, ch in carried do
		table.insert(changes, ch)
	end
	applyChanges(self, changes)
	record(self, { id = id, undoId = id, changes = changes })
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
	if not Scope.hasItem(self.room, current) then
		return result("out_of_scope", id)
	end
	-- decor on a removed item goes with it, in the same history entry
	local changes: { Change } = { { kind = "item", id = id, before = copy(current), after = nil } }
	for _, d in dependents(self, id) do
		local ch: Change = { kind = "item", id = d.id, before = copy(d), after = nil }
		table.insert(changes, ch)
	end
	applyChanges(self, changes)
	record(self, { id = id, undoId = id, changes = changes })
	return result("ok", id)
end

-- True when the round drew hidden hardwood under this floor piece (surprises are server side only).
local function hasHiddenHardwood(self: Internal, surfaceId: string): boolean
	local base = Budget.baseId(surfaceId)
	for _, sp in self.surprises do
		if sp.id == Budget.HARDWOOD and Budget.baseId(sp.target) == base then
			return true
		end
	end
	return false
end

-- Checks one renovate target and builds its change. A failed check returns the refusing Result; a
-- target the tier would leave as it is returns neither (nothing to record). Shared by renovate and
-- renovateMany, so a batch refuses exactly what a single call refuses. The one difference is `many`:
-- a batch skips a ceiling already at the refinish option (no charge, no refusal, not an undo
-- entry of its own), while a single call on it is refused as no_change by Ladder.check.
local function planRenovate(self: Internal, targetId: any, tier: any, option: any, many: boolean): (Result?, Change?)
	if type(targetId) ~= "string" or type(tier) ~= "string" then
		return result("bad_args", nil), nil
	end
	local i = indexOf(self, targetId)
	local si = if i then nil else surfaceIndex(self, targetId)
	if i == nil and si == nil then
		return result("not_found", nil), nil
	end
	if i ~= nil then
		-- item replace and remove change placements, so they go through replace and remove
		if tier == "replace" or tier == "remove" then
			return result("bad_args", targetId), nil
		end
		local p = self.items[i]
		if not Scope.hasItem(self.room, p) then
			return result("out_of_scope", targetId), nil
		end
		local reason = Ladder.check({ itemId = p.itemId, damage = p.damage, reno = p.reno }, tier, option)
		if reason ~= "ok" then
			return result(reason, targetId), nil
		end
		local after = copy(p)
		after.reno = Ladder.apply(p.reno, tier :: Types.Tier, option)
		if renoEqual(p.reno, after.reno) then
			return nil, nil
		end
		return nil, { kind = "item", id = targetId, before = copy(p), after = copy(after) }
	end
	local s = self.surfaces[si :: number]
	if not Scope.hasSurface(self.room, s.id) then
		return result("out_of_scope", targetId), nil
	end
	local current: string? = nil
	if s.kind == "ceiling" then
		for _, st in self.room.startSurfaces or {} do
			if st.id == s.id then
				current = Ladder.ceilingFinish(s.reno, st.material, st.materialId)
			end
		end
	end
	if many and tier == "refinish" and current ~= nil and option == current then
		return nil, nil -- already that finish: a batch leaves it as it is, no charge
	end
	local reason = Ladder.check(
		{ kind = s.kind, cond = s.cond, reno = s.reno, current = current, deck = Ladder.isDeck(s.id) },
		tier,
		option
	)
	if reason ~= "ok" then
		return result(reason, targetId), nil
	end
	local after = copySurface(s)
	local stored: any = option
	if tier == "replace" and s.kind == "floor" and not Ladder.isDeck(s.id) then
		-- a wood pick over a floor with hidden hardwood builds the refinished original instead
		local opt = Palette.surfaceReplace.floor.byId[option]
		if opt ~= nil and opt.wood == true and hasHiddenHardwood(self, s.id) then
			stored = Budget.FOUND_OAK
		end
	end
	after.reno = Ladder.apply(s.reno, tier :: Types.Tier, stored)
	if stored == Budget.FOUND_OAK then
		-- the look is the found oak, the charge is the picked option (Budget.surfaceCost, revealed)
		after.reno.pick = option
	end
	if renoEqual(s.reno, after.reno) then
		return nil, nil
	end
	return nil, { kind = "surface", id = targetId, before = copySurface(s), after = copySurface(after) }
end

function HouseState.renovate(self: Internal, targetId: any, tier: any, option: any): Result
	local lock = lockedResult(self)
	if lock then
		return lock
	end
	local refused, change = planRenovate(self, targetId, tier, option, false)
	if refused then
		return refused
	end
	if change then
		applyChanges(self, { change })
		record(self, { id = targetId, undoId = targetId, changes = { change } })
	end
	return result("ok", targetId)
end

-- The most targets one RenovateMany may name (ArgCheck enforces the same number).
HouseState.MAX_MANY = ArgCheck.MAX_MANY

-- One tier and option on several targets, all or nothing: every target is checked with the rules
-- of renovate, and only when all pass is any of them applied, as one undo step. A target the tier
-- would not change is skipped. A refusal names the first target that failed.
function HouseState.renovateMany(self: Internal, targets: any, tier: any, option: any): Result
	local lock = lockedResult(self)
	if lock then
		return lock
	end
	if type(targets) ~= "table" or type(tier) ~= "string" then
		return result("bad_args", nil)
	end
	local list: { string } = {}
	local seen: { [string]: boolean } = {}
	local count = 0
	for _ in targets do
		count += 1
	end
	for i = 1, count do
		local id = (targets :: { any })[i]
		if type(id) ~= "string" or seen[id] then
			return result("bad_args", nil)
		end
		seen[id] = true
		table.insert(list, id)
	end
	if #list == 0 or #list > HouseState.MAX_MANY then
		return result("bad_args", nil)
	end
	local changes: { Change } = {}
	for _, id in list do
		local refused, change = planRenovate(self, id, tier, option, true)
		if refused then
			return refused
		end
		if change then
			table.insert(changes, change)
		end
	end
	if #changes > 0 then
		applyChanges(self, changes)
		record(self, { id = list[1], undoId = list[1], changes = changes })
	end
	return result("ok", list[1])
end

function HouseState.replace(
	self: Internal,
	oldId: any,
	itemId: any,
	swatch: any,
	cellX: any,
	cellZ: any,
	rot: any,
	wall: any,
	face: any,
	surface: any,
	topSwatch: any
): Result
	local lock = lockedResult(self)
	if lock then
		return lock
	end
	if type(oldId) ~= "string" then
		return result("bad_args", nil)
	end
	local bad = checkNew(itemId, swatch, cellX, cellZ, rot, wall, face, surface, topSwatch)
	if bad ~= "ok" then
		return result(bad, nil)
	end
	local oi = indexOf(self, oldId)
	if not oi then
		return result("not_found", nil)
	end
	local old = self.items[oi]
	if not Scope.hasItem(self.room, old) then
		return result("out_of_scope", nil)
	end
	local id = "p" .. (self.counter + 1)
	local candidate: Placement = {
		id = id,
		itemId = itemId,
		swatch = swatch,
		cellX = cellX,
		cellZ = cellZ,
		rot = rot,
		wall = wall,
		face = face,
		surface = surface,
		topSwatch = topSwatch,
		replaces = if old.start == true then old.id else old.replaces,
	}
	if not wallNameOk(self, candidate) then
		return result("bad_args", nil)
	end
	local reason = Grid.check(self.room, Recipe.footprintOf, self.items, candidate, oldId, mountOf)
	if outOfScope(self, reason, candidate) then
		return result("out_of_scope", nil)
	end
	if reason ~= "ok" then
		return result(reason, nil)
	end
	candidate = normalized(self, candidate)
	-- decor on the old item moves to the new one where it still fits, and is removed otherwise
	local carried = carry(self, old, candidate, true) or {}
	self.counter += 1
	local changes: { Change } = {
		{ kind = "item", id = oldId, before = copy(old), after = nil },
		{ kind = "item", id = id, before = nil, after = copy(candidate) },
	}
	for _, ch in carried do
		table.insert(changes, ch)
	end
	applyChanges(self, changes)
	record(self, { id = id, undoId = oldId, changes = changes })
	return result("ok", id)
end

-- A player's wall edit (WallEdit has the rules): one history entry on the same stack as items, so
-- undo and redo restore the edits, the surfaces and the money exactly. Arguments by action:
--   remove(runId) | add(ax, az, bx, bz) | door(runId, at) | close(doorId) | move(runId, ax, az, bx, bz)
-- The result id is the run or doorway made or acted on, or the placement in the way (occupied).
function HouseState.editWall(self: Internal, action: any, p1: any, p2: any, p3: any, p4: any, p5: any): Result
	local lock = lockedResult(self)
	if lock then
		return lock
	end
	local house = self.house
	local scope = if house then house.scopes[self.room.zoneId] else nil
	if house == nil or scope == nil then
		return result("bad_args", nil)
	end
	local act: WallEdit.Action = {}
	local extras: { any }
	if action == "remove" then
		act.kind, act.runId = action, p1
		extras = { p2, p3, p4, p5 }
	elseif action == "add" then
		act.kind, act.ax, act.az, act.bx, act.bz = action, p1, p2, p3, p4
		extras = { p5 }
	elseif action == "door" then
		act.kind, act.runId, act.at = action, p1, p2
		extras = { p3, p4, p5 }
	elseif action == "close" then
		act.kind, act.doorId = action, p1
		extras = { p2, p3, p4, p5 }
	elseif action == "move" then
		act.kind, act.runId, act.ax, act.az, act.bx, act.bz = action, p1, p2, p3, p4, p5
		extras = {}
	else
		return result("bad_args", nil)
	end
	for i = 1, 5 do
		if extras[i] ~= nil then
			return result("bad_args", nil)
		end
	end
	local geo = geoOf(self)
	local out = WallEdit.apply({
		house = house,
		edits = self.edits,
		geo = geo,
		seeds = scope.seeds,
		placements = self.items,
	}, act)
	if not out.ok then
		return result(out.reason, out.blocking)
	end
	local before = wallStateOf(self)
	applyEdits(self, out.edits :: Types.WallEdits, out.geo :: HouseGeo.Geo)
	local after = wallStateOf(self)
	local id = out.id or "walls"
	-- door items in a removed or closed doorway go with it (refunded like a remove), same step
	local changes: { Change } = {}
	local seen: { [string]: boolean } = {}
	for _, itemId in out.removeItems or {} do
		local i = indexOf(self, itemId)
		if i ~= nil and not seen[itemId] then
			seen[itemId] = true
			local ch: Change = { kind = "item", id = itemId, before = copy(self.items[i]), after = nil }
			table.insert(changes, ch)
			for _, d in dependents(self, itemId) do
				if not seen[d.id] then
					seen[d.id] = true
					local dch: Change = { kind = "item", id = d.id, before = copy(d), after = nil }
					table.insert(changes, dch)
				end
			end
		end
	end
	-- floor items against a removed run stay where they are and lose their wall reference
	for _, free in out.detach or {} do
		local i = indexOf(self, free.id)
		if i ~= nil and not seen[free.id] then
			local ch: Change = { kind = "item", id = free.id, before = copy(self.items[i]), after = copy(free) }
			table.insert(changes, ch)
		end
	end
	local wallChange: Change = { kind = "walls", id = "walls", wallsBefore = before, wallsAfter = after }
	table.insert(changes, wallChange)
	for _, ch in changes do
		if ch.kind == "item" then
			applyTo(self, "item", ch.id, ch.after)
		end
	end
	record(self, { id = id, undoId = id, changes = changes })
	return result("ok", out.id)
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
		applyChange(self, ch, false)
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
	applyChanges(self, entry.changes)
	table.insert(self.undoStack, entry)
	return result("ok", entry.id)
end

-- True when the entry undo (redo = false) or redo (redo = true) would take next holds a wall edit.
-- HouseService charges those from the EditWall limiter, because they rebuild the house geometry.
function HouseState.topIsWalls(self: Internal, redo: boolean): boolean
	local stack = if redo then self.redoStack else self.undoStack
	local entry = stack[#stack]
	if entry == nil then
		return false
	end
	for _, ch in entry.changes do
		if ch.kind == "walls" then
			return true
		end
	end
	return false
end

-- The live zone: the scope view with the geometry of the current wall edits (rooms, walls,
-- clearances, surface info, start surfaces). Read only; the tables are replaced on every edit.
function HouseState.zone(self: Internal): ZoneDef
	return self.room
end

-- The geometry of (house, edits) the state already holds, so a caller (the shell builder) need not
-- rebuild the room graph. Nil for a state made without a house.
function HouseState.geometry(self: Internal): HouseGeo.Geo?
	if self.house == nil then
		return nil
	end
	return geoOf(self)
end

function HouseState.lock(self: Internal)
	self.locked = true
	if self.unlockedOnce then
		self.finished = true
	end
end

-- Opens a locked house again (the round service unlocks at renovate start).
function HouseState.unlock(self: Internal)
	self.locked = false
	self.unlockedOnce = true
	self.finished = false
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
	local revealed = Budget.revealed(like, self.surprises, self.room)
	-- once the house is locked, the owner learns which hidden hardwood they never found
	local missed: { string }? = nil
	if self.locked and self.finished then
		missed = {}
		for _, sp in self.surprises do
			if sp.id == Budget.HARDWOOD then
				local shown = false
				for _, r in revealed do
					shown = shown or r.id == sp.id
				end
				if not shown then
					table.insert(missed, sp.id)
				end
			end
		end
	end
	-- the picked wood option behind found_oak stays on the server
	local shownSurfaces: { Surface } = {}
	for _, s in surfaces do
		local c = copySurface(s)
		c.reno.pick = nil
		table.insert(shownSurfaces, c)
	end
	return {
		placements = list,
		surfaces = shownSurfaces,
		canUndo = #self.undoStack > 0,
		canRedo = #self.redoStack > 0,
		spent = Budget.spent(
			self.room,
			like,
			self.surprises,
			if self.house then Budget.wallCost(self.house.runs, self.edits) else 0
		),
		budget = self.room.budget or 0,
		fixes = Budget.fixStatus(self.room, like, self.edits.removed),
		revealed = revealed,
		missed = missed,
		locked = self.locked,
		walls = copyEdits(self.edits),
		startExtra = if self.house
			then StartExtra.extra(self.house.startSurfaces, self.room.startSurfaces or {})
			else nil,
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
