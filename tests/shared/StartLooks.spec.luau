--!strict
local T = require("../T")
local HouseState = require("../../src/shared/house/HouseState")
local StartExtra = require("../../src/shared/house/StartExtra")
local StartLooks = require("../../src/shared/zones/StartLooks")
local Types = require("../../src/shared/Types")
local Zones = require("../../src/shared/zones/Zones")

local Kitchen = Zones.get("kitchen")

local function opened(): HouseState.State
	local s = HouseState.new(Kitchen, {
		budget = Kitchen.reference,
		startItems = Kitchen.startItems,
		startSurfaces = Kitchen.startSurfaces,
		fixes = Kitchen.fixes,
	}, {}, Zones.house)
	s:unlock()
	return s
end

return function(t: T.Api)
	t.test("the start zone carries the unedited house for the before view", function()
		-- Zones.get is the scope on the start house whatever the live (edited) view says
		t.ok(#(Kitchen.startItems or {}) > 0)
		local byId = StartLooks.byId("kitchen")
		for _, ss in Kitchen.startSurfaces or {} do
			t.eq(byId[ss.id], ss, ss.id)
		end
	end)

	t.test("a start house has no extra looks", function()
		t.eq(#StartExtra.extra(Zones.house.startSurfaces, Zones.house.startSurfaces), 0)
		t.eq(#((opened():snapshot()).startExtra :: { Types.StartSurface }), 0)
	end)

	t.test("surfaces a wall edit creates get a start look in the snapshot", function()
		local s = opened()
		t.eq(s:editWall("remove", "w_dining_kitchen").ok, true)
		local snap = s:snapshot()
		local extra = snap.startExtra :: { Types.StartSurface }
		t.ok(#extra > 0)
		local strip = false
		local known: { [string]: boolean } = {}
		for _, x in Zones.house.startSurfaces do
			known[x.id] = true
		end
		for _, x in extra do
			t.ok(not known[x.id], x.id)
			if x.id == "floor_strip_w_dining_kitchen" then
				strip = true
			end
		end
		t.ok(strip, "strip look")
		-- every surface of the edited house has a look, start or extra
		local byId = StartLooks.byId("kitchen", extra)
		for _, surface in snap.surfaces do
			t.ok(byId[surface.id] ~= nil, surface.id)
		end
	end)

	t.test("clean drops malformed entries", function()
		t.eq(#StartLooks.clean(nil), 0)
		t.eq(#StartLooks.clean({ { id = 1 } }), 0)
		local good = { id = "x", kind = "floor", ref = "r", color = "#fff", material = "Wood", cond = "good" }
		t.eq(#StartLooks.clean({ good, { id = "y" } }), 1)
	end)

	t.test("start popcorn ceilings wear the popcorn variant, smooth ones none", function()
		local House = require("../../src/shared/house/House1994")
		local popcorn, smooth = 0, 0
		for _, s in House.startSurfaces or {} do
			if s.kind == "ceiling" then
				if s.material == "Pebble" then
					t.eq(s.materialId, "popcorn_ceiling", s.id)
					popcorn += 1
				else
					t.eq(s.materialId, nil, s.id)
					smooth += 1
				end
			end
		end
		t.ok(popcorn > 0 and smooth > 0)
	end)
end
