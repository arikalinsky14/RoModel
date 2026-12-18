--!strict
-- Zone registry (phase 5 task 4a). A zone id is now a scope id of the one house, House1994, and
-- `Zones.get` returns a scope VIEW: a ZoneDef whose geometry is the whole house (all rooms, every
-- virtual wall and exterior wall, every start item and surface), with the scope's id, fixes,
-- reference and icon. `scopeRooms` lists the rooms the scope may touch (decision 5a origins), so
-- later tasks can refuse out of scope work; nothing refuses it yet. HouseState, Grid, PlaceMath,
-- Budget, bots and the client keep their ZoneDef based API until task 4b moves state onto WallEdits.

local Types = require("../Types")
local Units = require("../Units")
local Freeze = require("../furniture/Freeze")
local House1994 = require("../house/House1994")
local HouseGeo = require("../house/HouseGeo")
local RoomGraph = require("../house/RoomGraph")
local CellMap = require("../house/CellMap")

type ZoneId = Types.ZoneId

local GRID = Units.GRID

local idList: { ZoneId } = { "kitchen", "living", "bath" }
local ids = table.freeze(idList)

local house = House1994
local geo = HouseGeo.build(house)

-- Area (m2) and room of every start surface: floor pieces by their cells, wall pieces by their
-- wall cells (doorway cells are openings) times the wall height, exterior walls by length.
local function surfaceInfo(): { [string]: Types.SurfaceInfo }
	local graph = geo.graph
	local out: { [string]: Types.SurfaceInfo } = {}
	for room, list in graph.floorPieces do
		for _, piece in list do
			local cells = 0
			for _, r in piece.rects do
				cells += (r.x1 - r.x0 + 1) * (r.z1 - r.z0 + 1)
			end
			out[piece.id] = { room = room, area = cells * GRID * GRID }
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
		out[id] = { room = piece.room, area = wallCells * GRID * house.wallHeight }
	end
	for _, w in house.exterior do
		local len = math.sqrt((w.b.x - w.a.x) ^ 2 + (w.b.z - w.a.z) ^ 2)
		out["wall_" .. w.id] = { room = w.room, area = len * house.wallHeight }
	end
	return out
end

local info = surfaceInfo()

local function viewOf(scope: Types.ScopeDef): Types.ZoneDef
	local scopeRooms: { string } = {}
	for _, room in geo.graph.rooms do
		if RoomGraph.inScope(room, scope.seeds) then
			table.insert(scopeRooms, room.id)
		end
	end
	table.sort(scopeRooms)
	local base = geo.zone
	return {
		id = house.id .. "_" .. scope.scopeId,
		zoneId = scope.scopeId,
		reference = scope.reference,
		icon = scope.icon,
		size = base.size,
		rooms = base.rooms,
		walls = base.walls,
		wallHeight = house.wallHeight,
		wallThickness = house.wallThickness,
		interiorThickness = house.interiorThickness,
		stubHeight = house.stubHeight,
		startItems = house.startItems,
		startSurfaces = house.startSurfaces,
		fixes = scope.fixes,
		scopeRooms = scopeRooms,
		surfaceInfo = info,
		clearances = base.clearances,
	}
end

local registry: { [string]: Types.ZoneDef } = {}
for _, id in ids do
	local scope = house.scopes[id]
	assert(scope ~= nil, "Zones: House1994 has no scope " .. id)
	registry[id] = Freeze(viewOf(scope))
end

local Zones = {}

Zones.ids = ids

-- The house every zone view is a scope of.
Zones.house = house

function Zones.isZoneId(x: any): boolean
	if type(x) ~= "string" then
		return false
	end
	for _, id in ids do
		if id == x then
			return true
		end
	end
	return false
end

function Zones.get(id: ZoneId): Types.ZoneDef
	local def = registry[id :: string]
	if def == nil then
		if Zones.isZoneId(id) then
			error(("zone '%s' is not registered yet"):format(id), 2)
		end
		error(("unknown zone id '%s'"):format(tostring(id)), 2)
	end
	return def
end

-- registered ids, in Zones.ids order
function Zones.available(): { ZoneId }
	local out: { ZoneId } = {}
	for _, id in ids do
		if registry[id] ~= nil then
			table.insert(out, id)
		end
	end
	return out
end

return Zones
