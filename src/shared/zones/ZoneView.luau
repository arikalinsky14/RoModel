--!strict
-- The live view of a scope (phase 5 task 8). `Zones.get` is the scope on the start house; once the
-- player edits walls, rooms, wall segments, keep-clear strips, surface info and the scope's rooms
-- change. The client rebuilds its zone from `snapshot.walls` with this, so ghosts, snapping and
-- room checks read the rooms the server sees. Pure; the server uses the same HouseGeo.

local Types = require("../Types")
local CellMap = require("../house/CellMap")
local EditsCodec = require("../house/EditsCodec")
local HouseGeo = require("../house/HouseGeo")
local Zones = require("./Zones")

local ZoneView = {}

local function wellFormed(e: any): boolean
	return type(e) == "table"
		and type(e.removed) == "table"
		and type(e.added) == "table"
		and type(e.doors) == "table"
		and type(e.closed) == "table"
end

-- A string that is equal for equal edits (order does not matter).
function ZoneView.key(e: Types.WallEdits): string
	local parts: { string } = {}
	for id in e.removed do
		table.insert(parts, "r:" .. id)
	end
	for _, r in e.added do
		table.insert(parts, ("a:%s:%d,%d,%d,%d"):format(r.id, r.a.x, r.a.z, r.b.x, r.b.z))
	end
	for _, d in e.doors do
		table.insert(parts, ("d:%s:%s:%d:%d"):format(d.id, d.run, d.at, d.width))
	end
	for id in e.closed do
		table.insert(parts, "c:" .. id)
	end
	table.sort(parts)
	return table.concat(parts, "|")
end

-- The scope's zone view with the geometry of the house after `edits`: new rooms, walls, clearances,
-- surfaceInfo and scopeRooms arrays (Grid caches per walls array); everything else is the start
-- view's. Nil when the edits are malformed or the geometry cannot be built.
function ZoneView.build(scopeId: Types.ZoneId, edits: Types.WallEdits): Types.ZoneDef?
	if not wellFormed(edits) then
		return nil
	end
	local house = Zones.house
	local scope = house.scopes[scopeId]
	if scope == nil then
		return nil
	end
	-- shared: WallDraw's context reads the same geometry for the same edits
	local ok, geo = pcall(HouseGeo.shared, house, edits)
	if not ok then
		return nil
	end
	local g = geo :: HouseGeo.Geo
	local view = table.clone(Zones.get(scopeId))
	view.rooms = g.zone.rooms
	view.walls = g.zone.walls
	view.clearances = g.zone.clearances
	view.doorways = g.zone.doorways
	view.surfaceInfo = HouseGeo.surfaceInfo(house, g)
	view.scopeRooms = HouseGeo.scopeRooms(g, scope.seeds)
	return view
end

-- The zone for another plot's encoded wall edits (its Room attribute, EditsCodec). The start zone
-- when there are no edits, the string is missing or malformed, or the geometry cannot be built.
function ZoneView.forEncoded(scopeId: Types.ZoneId, encoded: any): Types.ZoneDef
	local edits = EditsCodec.decode(encoded)
	if edits == nil or ZoneView.key(edits) == ZoneView.key(CellMap.noEdits()) then
		return Zones.get(scopeId)
	end
	return ZoneView.build(scopeId, edits) or Zones.get(scopeId)
end

ZoneView.noEdits = CellMap.noEdits

return ZoneView
