--!strict
-- A house seen through the phase 2 placement math (phase 5 task 3b). Pure.
--
-- Grid.check reads a ZoneDef (rooms as rectangles, walls as inner-face segments). This module
-- turns a house into one: every room rectangle becomes a RoomRect, every exterior wall is kept,
-- and every exposed stretch of a run face becomes a virtual Wall (one per run, side and room,
-- split at doorways and corners). Placements keep `wall = <runId>` plus `face`; `localise`
-- swaps in the virtual wall id for the check. Task 4 replaces this with RoomGraph-native rules.

local Types = require("../Types")
local Units = require("../Units")
local Grid = require("../placement/Grid")
local Recipe = require("../furniture/Recipe")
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

function HouseGeo.build(src: Source): Geo
	local graph = RoomGraph.build(src, CellMap.noEdits())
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
				min = { x = rc.x0 * GRID, z = rc.z0 * GRID },
				size = { x = (rc.x1 - rc.x0 + 1) * GRID, z = (rc.z1 - rc.z0 + 1) * GRID },
			})
		end
	end

	local walls: { Types.Wall } = {}
	local exterior: { [string]: Types.Wall } = {}
	for _, w in src.exterior do
		table.insert(walls, w)
		exterior[w.id] = w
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
				local id = ("%s/%s/%d"):format(run.id, side, #list + 1)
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
				local wall: Types.Wall = { id = id, a = a, b = b, normal = n, room = curRoom }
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
		zoneId = "kitchen",
		reference = 0,
		icon = "",
		size = { x = src.cells.x * GRID, z = src.cells.z * GRID },
		rooms = rooms,
		walls = walls,
		wallHeight = src.wallHeight,
		wallThickness = 0.12,
		interiorThickness = GRID,
		stubHeight = 0.45,
	}
	return { zone = zone, graph = graph, segs = segs, exterior = exterior }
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
	local seg = HouseGeo.segmentFor(geo, p)
	if seg == nil then
		return nil
	end
	local out = table.clone(p)
	out.wall = seg.id
	return out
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
