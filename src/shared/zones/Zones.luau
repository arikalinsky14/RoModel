--!strict
-- Zone registry (phase 5 task 4a). A zone id is now a scope id of the one house, House1994, and
-- `Zones.get` returns a scope VIEW: a ZoneDef whose geometry is the whole house (all rooms, every
-- virtual wall and exterior wall, every start item and surface), with the scope's id, fixes,
-- reference and icon. `scopeRooms` lists the rooms the scope may touch (decision 5a origins);
-- HouseState refuses everything outside them (`out_of_scope`). HouseState, Grid, PlaceMath, Budget,
-- bots and the client keep their ZoneDef based API; HouseState rebuilds the geometry on edits.

local Types = require("../Types")
local Freeze = require("../furniture/Freeze")
local House1994 = require("../house/House1994")
local HouseGeo = require("../house/HouseGeo")

type ZoneId = Types.ZoneId

local idList: { ZoneId } = { "kitchen", "living", "bath" }
local ids = table.freeze(idList)

local house = House1994
local geo = HouseGeo.build(house)

local info = HouseGeo.surfaceInfo(house, geo)

local function viewOf(scope: Types.ScopeDef): Types.ZoneDef
	local scopeRooms = HouseGeo.scopeRooms(geo, scope.seeds)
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
		doorways = base.doorways,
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

-- True when `zone` is one of the registered scope views of the one house (same geometry tables),
-- so wall edits can rebuild it from `Zones.house`. A zone with edited geometry is not one.
function Zones.isScopeView(zone: Types.ZoneDef): boolean
	local id = zone.zoneId
	if id == nil or not Zones.isZoneId(id) then
		return false
	end
	local def = registry[id :: string]
	return def ~= nil and def.rooms == zone.rooms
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
