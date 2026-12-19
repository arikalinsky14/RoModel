--!strict
local T = require("../T")
local Zones = require("../../src/shared/zones/Zones")
local House1994 = require("../../src/shared/house/House1994")

return function(t: T.Api)
	t.test("ids are in order", function()
		t.eq(table.concat(Zones.ids, ","), "kitchen,living,bath")
	end)

	t.test("get returns a scope view of House1994", function()
		t.eq(Zones.house, House1994)
		t.ok(Zones.get("kitchen") == Zones.get("kitchen"), "stable table")
		t.eq(Zones.get("kitchen").id, "house1994_kitchen")
		t.eq(Zones.get("living").id, "house1994_living")
		t.eq(Zones.get("bath").id, "house1994_bath")
		for _, id in Zones.ids do
			local z = Zones.get(id)
			local scope = House1994.scopes[id]
			t.ok(z.fixes == scope.fixes, id .. " fixes from the scope")
			t.eq(z.reference, scope.reference)
			t.eq(z.icon, scope.icon)
			t.ok(z.startItems == House1994.startItems, id .. " whole house items")
			t.ok(z.startSurfaces == House1994.startSurfaces, id .. " whole house surfaces")
			t.ok(z.rooms == Zones.get("kitchen").rooms, id .. " shares the house geometry")
			t.eq(z.wallHeight, House1994.wallHeight)
			t.eq(z.stubHeight, House1994.stubHeight)
			t.eq(z.wallThickness, House1994.wallThickness)
		end
	end)

	t.test("scopeRooms follow decision 5a origins", function()
		t.eq(Zones.get("kitchen").scopeRooms, { "deck", "dining", "kitchen" })
		t.eq(Zones.get("living").scopeRooms, { "entry", "living" })
		t.eq(Zones.get("bath").scopeRooms, { "bath", "hall" })
	end)

	t.test("get errors on unknown ids", function()
		t.fails(function()
			Zones.get("attic" :: any)
		end, "unknown id")
	end)

	t.test("available lists only registered zones", function()
		t.eq(table.concat(Zones.available(), ","), "kitchen,living,bath")
	end)

	t.test("isZoneId accepts ids and rejects everything else", function()
		for _, id in Zones.ids do
			t.ok(Zones.isZoneId(id), id)
		end
		local bad: { any } = { "attic", "", "Kitchen", 1, 0 / 0, math.huge, -math.huge, true, false, {}, {} :: any }
		for _, v in bad do
			t.ok(not Zones.isZoneId(v), tostring(v))
		end
		t.ok(not Zones.isZoneId(nil))
	end)

	t.test("registered zones match their key and have a positive reference", function()
		for _, id in Zones.available() do
			local z = Zones.get(id)
			t.eq(z.zoneId, id)
			t.ok(z.reference > 0, id .. " reference")
			t.eq(type(z.icon), "string")
		end
	end)
end
