--!strict
local T = require("../T")
local Zones = require("../../src/shared/zones/Zones")
local TestZone = require("../../src/shared/zones/TestZone")

return function(t: T.Api)
	t.test("ids are in order", function()
		t.eq(table.concat(Zones.ids, ","), "kitchen,living,bath")
	end)

	t.test("get returns the kitchen from TestZone", function()
		t.ok(Zones.get("kitchen") == TestZone)
	end)

	t.test("get errors on unregistered and unknown ids", function()
		t.fails(function()
			Zones.get("living")
		end, "living not registered yet")
		t.fails(function()
			Zones.get("bath")
		end, "bath not registered yet")
		t.fails(function()
			Zones.get("attic" :: any)
		end, "unknown id")
	end)

	t.test("available lists only registered zones", function()
		t.eq(table.concat(Zones.available(), ","), "kitchen")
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
