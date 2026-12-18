--!nonstrict
local Zones = require("../src/shared/zones/Zones")
local HouseState = require("../src/shared/house/HouseState")
local zone = Zones.get("kitchen")
local s = HouseState.new(zone, zone, nil, Zones.house)
s:unlock()
local function show(label, r)
	print(label, r.ok, r.reason, r.id)
end
show("a", s:editWall("add", 59, 47, 92, 47))
show("d", s:editWall("door", "w_add_1", 2))
show("f", s:editWall("add", 93, 47, 94, 47))
local p = s:get("k7")
print(p.cellX, p.cellZ, s:get(s:editWall("add", 93, 47, 94, 47).id or "k7").itemId)
