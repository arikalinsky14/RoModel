--!strict
-- A house seen through the phase 2 placement math (phase 5 tasks 3b and 4a). Pure.
--
-- Grid.check reads a ZoneDef (rooms as rectangles, walls as inner-face segments). This module
-- turns a house and its wall edits into one: every room rectangle becomes a RoomRect (a merged
-- or L shaped room is several rects with one id), every exterior wall is kept, and every exposed
-- stretch of a run face becomes a virtual Wall (one per run, side and room, split at doorways
-- and corners). Virtual wall ids are `<runId>/<face>/<roomId>/<startCell>` (startCell is the
-- first cell of the stretch along the run): deterministic for a given (house, edits), but a
-- stretch's id changes when the edits move its room or cells. So placements never store one: they
-- keep `wall = <runId>` plus `face` (saved and sent over the remotes that way), and Grid resolves
-- the virtual wall holding the along cell only inside a check. Doorways add a keep-clear
-- strip on both sides, like exterior doors (`Clearance`); so do the posts and column left by a
-- removed load bearing run.

local Types = require("../Types")
local Units = require("../Units")
local Grid = require("../placement/Grid")
local Recipe = require("../furniture/Recipe")
local Openings = require("../zones/Openings")
local CeilingId = require("../zones/CeilingId")
local CellMap = require("./CellMap")
local RoomGraph = require("./RoomGraph")

local GRID = Units.GRID
local EPS = 1e-6

-- What a house needs to expose to be read this way (House1994Shell and HouseDef both fit).
export type Source = {
	id: string,
	cells: Types.Cell,
	runs: { Types.RunDef },
	doors: { Types.DoorDef },
	seeds: { Types.RoomSeed },
	exterior: { Types.Wall },
	wallHeight: number,
	stubHeight: number,
	wallThickness: number,
	interiorThickness: number,
	defaultScope: Types.ScopeId,
}

-- lo and hi are metres along the segment's axis (x for horizontal faces, z for vertical ones)
export type Seg = { id: string, lo: number, hi: number, wall: Types.Wall }

export type Geo = {
	zone: Types.ZoneDef,
	graph: RoomGraph.Graph,
	segs: { [string]: { Seg } }, -- key: runId .. "/" .. face
	exterior: { [string]: Types.Wall },
}

local HouseGeo = {}

-- Openings longer than this many cells get a mid column under their beam (decision 1).
HouseGeo.COLUMN_SPAN_CELLS = 28

-- A post or column left standing where a load bearing run was removed.
export type Support = { run: string, role: "post" | "column", x: number, z: number }

-- The end posts and mid column of every removed load bearing start run, minus the cells a wall or
-- doorway now covers (a wall added back over the strip). HouseBuilder builds exactly these and
-- `clearances` keeps items out of them, so the two never disagree.
function HouseGeo.supports(src: Source, edits: Types.WallEdits, map: CellMap.Map): { Support }
	local out: { Support } = {}
	for _, def in src.runs do
		if def.loadBearing == true and edits.removed[def.id] == true then
			local run = CellMap.normalise(def, true)
			local len = CellMap.runLength(run)
			local at: { [number]: string } = { [0] = "post", [len - 1] = "post" }
			if len > HouseGeo.COLUMN_SPAN_CELLS then
				at[len // 2] = "column"
			end
			local order: { number } = {}
			for i in at do
				table.insert(order, i)
			end
			table.sort(order)
			for _, i in order do
				local x = if run.horizontal then run.x0 + i else run.x0
				local z = if run.horizontal then run.z0 else run.z0 + i
				local kind = CellMap.kindAt(map, x, z)
				if kind ~= "wall" and kind ~= "door" then
					table.insert(out, { run = run.id, role = at[i] :: any, x = x, z = z })
				end
			end
		end
	end
	return out
end

-- The open doorways of a cell map: id order, the along range of each in cells, and the effective run.
type Spans = {
	order: { string },
	lo: { [string]: number },
	hi: { [string]: number },
	runOf: { [string]: CellMap.EffRun },
}

local function doorSpans(src: Source, edits: Types.WallEdits, map: CellMap.Map): Spans
	local runOfDoor: { [string]: string } = {}
	for _, d in src.doors do
		runOfDoor[d.id] = d.run
	end
	for _, d in edits.doors do
		runOfDoor[d.id] = d.run
	end
	local runById: { [string]: CellMap.EffRun } = {}
	for _, r in map.runs do
		runById[r.id] = r
	end
	local lo: { [string]: number } = {}
	local hi: { [string]: number } = {}
	local runOf: { [string]: CellMap.EffRun } = {}
	local order: { string } = {}
	for idx, id in map.doorOf do
		local run = runById[runOfDoor[id]]
		if run ~= nil then
			local f = idx - 1
			local x, z = f % map.w, f // map.w
			local along = if run.horizontal then x else z
			if lo[id] == nil then
				table.insert(order, id)
				lo[id], hi[id] = along, along
				runOf[id] = run
			else
				lo[id], hi[id] = math.min(lo[id], along), math.max(hi[id], along)
			end
		end
	end
	table.sort(order)
	return { order = order, lo = lo, hi = hi, runOf = runOf }
end

-- Keep-clear strips in front of every doorway cell group, on both sides of its run.
local function clearances(src: Source, edits: Types.WallEdits, map: CellMap.Map): { Types.Clearance }
	local spans = doorSpans(src, edits, map)
	local lo, hi, order = spans.lo, spans.hi, spans.order
	local out: { Types.Clearance } = {}
	for _, sp in HouseGeo.supports(src, edits, map) do
		local x0, z0, x1, z1 = sp.x * GRID, sp.z * GRID, (sp.x + 1) * GRID, (sp.z + 1) * GRID
		table.insert(out, {
			id = ("support/%s/%d,%d"):format(sp.run, sp.x, sp.z),
			poly = { { x = x0, z = z0 }, { x = x1, z = z0 }, { x = x1, z = z1 }, { x = x0, z = z1 } },
		})
	end
	local depth = Openings.DOOR_DEPTH
	for _, id in order do
		local run = spans.runOf[id]
		local a, b = lo[id] * GRID, (hi[id] + 1) * GRID
		for _, side in { "a", "b" } do
			local poly: { Types.Vec2 }
			if run.horizontal then
				local plane = (if side == "a" then run.z0 else run.z0 + 1) * GRID
				local far = plane + (if side == "a" then -depth else depth)
				poly = { { x = a, z = plane }, { x = b, z = plane }, { x = b, z = far }, { x = a, z = far } }
			else
				local plane = (if side == "a" then run.x0 else run.x0 + 1) * GRID
				local far = plane + (if side == "a" then -depth else depth)
				poly = { { x = plane, z = a }, { x = plane, z = b }, { x = far, z = b }, { x = far, z = a } }
			end
			table.insert(out, { id = ("clear/%s/%s"):format(id, side), poly = poly })
		end
	end
	return out
end

-- Every open doorway (start or cut) as a Doorway: its middle on the run's mid plane, its width and
-- the rooms on its two sides. Door items stand in these.
local function doorwaysOf(
	src: Source,
	edits: Types.WallEdits,
	map: CellMap.Map,
	graph: RoomGraph.Graph
): { [string]: Types.Doorway }
	local spans = doorSpans(src, edits, map)
	local out: { [string]: Types.Doorway } = {}
	for _, id in spans.order do
		local run = spans.runOf[id]
		local a, b = spans.lo[id], spans.hi[id]
		local mid = (a + b + 1) / 2 * GRID
		local center: Types.Vec2
		if run.horizontal then
			center = { x = mid, z = (run.z0 + 0.5) * GRID }
		else
			center = { x = (run.x0 + 0.5) * GRID, z = mid }
		end
		local rooms: { string } = {}
		local along = (a + b) // 2
		for _, d in { -1, 1 } do
			local cx = if run.horizontal then along else run.x0 + d
			local cz = if run.horizontal then run.z0 + d else along
			local room = RoomGraph.roomAt(graph, cx, cz)
			if room ~= nil and not table.find(rooms, room) then
				table.insert(rooms, room)
			end
		end
		out[id] = {
			id = id,
			center = center,
			horizontal = run.horizontal,
			width = (b - a + 1) * GRID,
			rooms = rooms,
			run = run.id,
		}
	end
	return out
end

-- Builds the geometry of a house with the player's wall edits applied (none when nil).
function HouseGeo.build(src: Source, edits: Types.WallEdits?): Geo
	local appliedEdits = edits or CellMap.noEdits()
	local graph = RoomGraph.build(src, appliedEdits)
	local map = graph.map
	local rooms: { Types.RoomRect } = {}
	local seedOf: { [string]: Types.RoomSeed } = {}
	for _, s in src.seeds do
		seedOf[s.id] = s
	end
	for _, r in graph.rooms do
		local seed = seedOf[r.id]
		for _, rc in r.rects do
			table.insert(rooms, {
				id = r.id,
				name = if seed then seed.name else r.id,
				category = if seed then seed.category else nil,
				outdoor = if r.outdoor == true then true else nil,
				min = { x = rc.x0 * GRID, z = rc.z0 * GRID },
				size = { x = (rc.x1 - rc.x0 + 1) * GRID, z = (rc.z1 - rc.z0 + 1) * GRID },
			})
		end
	end

	local walls: { Types.Wall } = {}
	local exterior: { [string]: Types.Wall } = {}
	-- An exterior wall keeps its start room while that room still borders it; otherwise (a merge
	-- or split took the room away) it belongs to the room beside its midpoint. Wall edits merge and
	-- split rooms, and Grid wants the wall's room to be the item's room.
	for _, w in src.exterior do
		local dx, dz = w.b.x - w.a.x, w.b.z - w.a.z
		local len = math.sqrt(dx * dx + dz * dz)
		local cellsAlong = math.max(1, math.floor(len / GRID + 0.5))
		local room: string? = nil
		local borders = false
		for i = 0, cellsAlong - 1 do
			local t = (i + 0.5) * GRID / len
			local cx, cz = Units.cellAt(w.a.x + dx * t - w.normal.x * GRID / 2, w.a.z + dz * t - w.normal.z * GRID / 2)
			if RoomGraph.roomAt(graph, cx, cz) == w.room then
				borders = true
				break
			end
		end
		if not borders then
			local mx, mz = (w.a.x + w.b.x) / 2 - w.normal.x * GRID / 2, (w.a.z + w.b.z) / 2 - w.normal.z * GRID / 2
			local cx, cz = Units.cellAt(mx, mz)
			room = RoomGraph.roomAt(graph, cx, cz)
		end
		local wall = w
		if room ~= nil and room ~= w.room then
			wall = table.clone(w)
			wall.room = room
		end
		table.insert(walls, wall)
		exterior[w.id] = wall
	end

	local segs: { [string]: { Seg } } = {}
	local sides: { "a" | "b" } = { "a", "b" }
	for _, run in map.runs do
		local len = CellMap.runLength(run)
		for _, side in sides do
			local list: { Seg } = {}
			local curRoom: string? = nil
			local from = 0
			local function flush(to: number)
				if curRoom == nil then
					return
				end
				local startCell = if run.horizontal then run.x0 + from else run.z0 + from
				local id = ("%s/%s/%s/%d"):format(run.id, side, curRoom, startCell)
				local a, b, n
				if run.horizontal then
					local plane = (if side == "a" then run.z0 else run.z0 + 1) * GRID
					a = { x = (run.x0 + from) * GRID, z = plane }
					b = { x = (run.x0 + to + 1) * GRID, z = plane }
					n = { x = 0, z = if side == "a" then 1 else -1 }
				else
					local plane = (if side == "a" then run.x0 else run.x0 + 1) * GRID
					a = { x = plane, z = (run.z0 + from) * GRID }
					b = { x = plane, z = (run.z0 + to + 1) * GRID }
					n = { x = if side == "a" then 1 else -1, z = 0 }
				end
				local wall: Types.Wall =
					{ id = id, a = a, b = b, normal = n, room = curRoom, run = run.id, face = side }
				table.insert(walls, wall)
				local lo = if run.horizontal then a.x else a.z
				local hi = if run.horizontal then b.x else b.z
				table.insert(list, { id = id, lo = lo, hi = hi, wall = wall })
			end
			for i = 0, len - 1 do
				local x = if run.horizontal then run.x0 + i else run.x0
				local z = if run.horizontal then run.z0 else run.z0 + i
				local nx, nz = x, z
				if run.horizontal then
					nz = if side == "a" then z - 1 else z + 1
				else
					nx = if side == "a" then x - 1 else x + 1
				end
				local room: string? = nil
				if CellMap.kindAt(map, x, z) == "wall" and CellMap.kindAt(map, nx, nz) == "floor" then
					room = RoomGraph.roomAt(graph, nx, nz)
				end
				if room ~= curRoom then
					flush(i - 1)
					curRoom = room
					from = i
				end
			end
			flush(len - 1)
			segs[run.id .. "/" .. side] = list
		end
	end

	local zone: Types.ZoneDef = {
		id = src.id,
		zoneId = src.defaultScope,
		reference = 0,
		icon = "",
		size = { x = src.cells.x * GRID, z = src.cells.z * GRID },
		rooms = rooms,
		walls = walls,
		wallHeight = src.wallHeight,
		wallThickness = src.wallThickness,
		interiorThickness = src.interiorThickness,
		stubHeight = src.stubHeight,
		clearances = clearances(src, appliedEdits, map),
		doorways = doorwaysOf(src, appliedEdits, map, graph),
	}
	return { zone = zone, graph = graph, segs = segs, exterior = exterior }
end

-- A key for the edits (order independent), so equal edits share one built geometry.
local function editsKey(e: Types.WallEdits): string
	local parts: { string } = {}
	for id, v in e.removed do
		if v then
			table.insert(parts, "r" .. id)
		end
	end
	for id, v in e.closed do
		if v then
			table.insert(parts, "c" .. id)
		end
	end
	for _, r in e.added do
		table.insert(parts, ("a%s:%d,%d,%d,%d:%s"):format(r.id, r.a.x, r.a.z, r.b.x, r.b.z, tostring(r.loadBearing)))
	end
	for _, d in e.doors do
		table.insert(parts, ("d%s:%s:%s:%s"):format(d.id, d.run, tostring(d.at), tostring(d.width)))
	end
	table.sort(parts)
	return table.concat(parts, "|")
end

-- One LRU for the whole server (the shared house is one source), SHARED_CAP geometries in total.
local SHARED_CAP = 24
local sharedCache: { [string]: Geo? } = {}
local sharedOrder: { string } = {} -- least recently used first
local sharedSrc: any = nil

local function freezeGeo(geo: Geo)
	table.freeze(geo.zone.walls)
	table.freeze(geo.zone.rooms)
	if geo.zone.doorways ~= nil then
		table.freeze(geo.zone.doorways)
	end
	table.freeze(geo.zone)
	table.freeze(geo.segs)
	table.freeze(geo.exterior)
	table.freeze(geo)
end

-- Same as `build`, but equal (house, edits) return the same Geo (read only: never edit it). Replays
-- of the same wall edit (bot planning, voters reading snapshots, undo) skip the build, and the
-- walls array stays the same table so Grid's per-array caches stay warm.
function HouseGeo.shared(src: Source, edits: Types.WallEdits?): Geo
	if edits == nil then
		return HouseGeo.build(src, nil)
	end
	if sharedSrc ~= src then
		sharedSrc = src
		sharedCache = {}
		sharedOrder = {}
	end
	local key = editsKey(edits)
	local hit = sharedCache[key]
	if hit ~= nil then
		local at = table.find(sharedOrder, key)
		if at then
			table.remove(sharedOrder, at)
		end
		table.insert(sharedOrder, key)
		return hit
	end
	if #sharedOrder >= SHARED_CAP then
		local old = table.remove(sharedOrder, 1) :: string
		sharedCache[old] = nil
	end
	local geo = HouseGeo.build(src, edits)
	freezeGeo(geo)
	sharedCache[key] = geo
	table.insert(sharedOrder, key)
	return geo
end

-- Area (m2) and room of every surface piece of the house with its edits: floor pieces by their
-- cells (each with a ceiling piece of the same area above it), wall pieces by their wall cells
-- (doorway cells are openings) times the wall height, exterior walls by length times height.
-- A new table per call, keyed by piece id.
function HouseGeo.surfaceInfo(src: Source, geo: Geo): { [string]: Types.SurfaceInfo }
	local graph = geo.graph
	local out: { [string]: Types.SurfaceInfo } = {}
	for room, list in graph.floorPieces do
		for _, piece in list do
			local cells = 0
			for _, r in piece.rects do
				cells += (r.x1 - r.x0 + 1) * (r.z1 - r.z0 + 1)
			end
			out[piece.id] = { room = room, area = cells * GRID * GRID }
			-- the ceiling above it: same patch, same room split, same area (phase 6 decision 1).
			-- Floor pieces are rooms only, so door thresholds (floor_door_*) never get one.
			local ceiling = if piece.outdoor == true then nil else CeilingId.fromFloor(piece.id)
			if ceiling ~= nil then
				out[ceiling] = { room = room, area = cells * GRID * GRID }
			end
		end
	end
	local runs: { [string]: CellMap.EffRun } = {}
	for _, run in graph.map.runs do
		runs[run.id] = run
	end
	for id, piece in RoomGraph.allFacePieces(graph) do
		local run = runs[piece.run]
		local wallCells = 0
		for _, sp in piece.spans do
			for i = sp.from, sp.to do
				local x = if run.horizontal then run.x0 + i else run.x0
				local z = if run.horizontal then run.z0 else run.z0 + i
				if CellMap.kindAt(graph.map, x, z) == "wall" then
					wallCells += 1
				end
			end
		end
		out[id] = { room = piece.room, area = wallCells * GRID * src.wallHeight }
	end
	for _, w in src.exterior do
		local len = math.sqrt((w.b.x - w.a.x) ^ 2 + (w.b.z - w.a.z) ^ 2)
		local placed = geo.exterior[w.id]
		out["wall_" .. w.id] = { room = if placed then placed.room else w.room, area = len * src.wallHeight }
	end
	return out
end

-- The ids of the rooms a scope may touch (decision 5a: every origin in the scope's seed list),
-- sorted. A new table per call.
function HouseGeo.scopeRooms(geo: Geo, seeds: { string }): { string }
	local out: { string } = {}
	for _, room in geo.graph.rooms do
		if RoomGraph.inScope(room, seeds) then
			table.insert(out, room.id)
		end
	end
	table.sort(out)
	return out
end

-- The along coordinate (metres) of a wall item: cellX on horizontal faces, cellZ on vertical ones.
local function alongOf(p: Types.Placement, horizontal: boolean): number
	return (if horizontal then p.cellX else p.cellZ) * GRID
end

-- The virtual wall a house wall mount sits on, or nil when it names no wall or no exposed stretch.
function HouseGeo.segmentFor(geo: Geo, p: Types.Placement): Seg?
	local wallId: any = p.wall
	local face: any = p.face
	if type(wallId) ~= "string" or (face ~= "a" and face ~= "b") then
		return nil
	end
	local list = geo.segs[wallId .. "/" .. face]
	if list == nil then
		return nil
	end
	for _, s in list do
		local horizontal = s.wall.normal.x == 0
		local along = alongOf(p, horizontal)
		if along >= s.lo - EPS and along <= s.hi + EPS then
			return s
		end
	end
	return nil
end

-- A copy of the placement for Grid.check: house wall mounts name their virtual wall; exterior
-- wall mounts and everything else pass through. Nil when a wall mount resolves to nothing.
function HouseGeo.localise(geo: Geo, p: Types.Placement): Types.Placement?
	if p.wall == nil then
		return p
	end
	if geo.exterior[p.wall] ~= nil then
		return p
	end
	local doorways = geo.zone.doorways
	if doorways ~= nil and doorways[p.wall] ~= nil then
		return p -- a door item names its doorway, which Grid resolves itself
	end
	local seg = HouseGeo.segmentFor(geo, p)
	if seg == nil then
		return nil
	end
	local out = table.clone(p)
	out.wall = seg.id
	out.face = nil
	return out
end

-- A start door item standing in the open doorway `doorId`, hinge on the low side of the run (rot 0
-- on a run along x, 6 on a run along z), cell on the doorway centre. Errors when the doorway is not
-- open, which is a data bug.
function HouseGeo.onDoor(geo: Geo, id: string, itemId: string, doorId: string): Types.Placement
	local doorways = geo.zone.doorways
	local doorway = if doorways ~= nil then doorways[doorId] else nil
	assert(doorway ~= nil, "HouseGeo: no open doorway " .. doorId)
	local cx, cz = Grid.snap(doorway.center)
	return {
		id = id,
		itemId = itemId,
		swatch = 1,
		cellX = cx,
		cellZ = cz,
		rot = if doorway.horizontal then 0 else 6,
		wall = doorId,
		start = true,
	}
end

-- A start item with its back flush to a run face (`face` "a" or "b") or an exterior wall
-- (`face` nil), centred `along` metres from the house origin along the wall. Errors when the
-- spot has no wall, which is a data bug.
function HouseGeo.onWall(
	geo: Geo,
	id: string,
	itemId: string,
	wallId: string,
	face: ("a" | "b")?,
	along: number,
	damage: { Types.PieceDamage }?
): Types.Placement
	local fp = Recipe.footprintOf(itemId)
	assert(fp ~= nil, "HouseGeo: unknown item " .. itemId)
	local alongCell = math.floor(along / GRID + 0.5)
	local wall: Types.Wall
	local p: Types.Placement = {
		id = id,
		itemId = itemId,
		swatch = 1,
		cellX = alongCell,
		cellZ = alongCell,
		rot = 0,
		wall = wallId,
		face = face,
		start = true,
		damage = damage,
	}
	local ext = geo.exterior[wallId]
	if ext ~= nil then
		wall = ext
	else
		local seg = HouseGeo.segmentFor(geo, p)
		assert(seg ~= nil, ("HouseGeo: %s is not on a stretch of %s %s"):format(id, wallId, tostring(face)))
		wall = seg.wall
	end
	local n = wall.normal
	p.rot = Grid.facingRot(n)
	if n.x == 0 then
		p.cellX = alongCell
		p.cellZ = math.floor((wall.a.z - n.z * fp.z / 2) / GRID + 0.5)
	else
		p.cellZ = alongCell
		p.cellX = math.floor((wall.a.x - n.x * fp.z / 2) / GRID + 0.5)
	end
	return p
end

-- A free standing start item centred near (x, z) metres.
function HouseGeo.free(
	id: string,
	itemId: string,
	x: number,
	z: number,
	rot: number,
	damage: { Types.PieceDamage }?
): Types.Placement
	return {
		id = id,
		itemId = itemId,
		swatch = 1,
		cellX = math.floor(x / GRID + 0.5),
		cellZ = math.floor(z / GRID + 0.5),
		rot = rot,
		start = true,
		damage = damage,
	}
end

-- A decor piece resting on a placed host item (its centre follows the host's cell).
function HouseGeo.onTop(
	id: string,
	itemId: string,
	host: Types.Placement,
	damage: { Types.PieceDamage }?
): Types.Placement
	return {
		id = id,
		itemId = itemId,
		swatch = 1,
		cellX = host.cellX,
		cellZ = host.cellZ,
		rot = host.rot,
		surface = host.id,
		start = true,
		damage = damage,
	}
end

return HouseGeo
