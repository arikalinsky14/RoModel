--!strict
-- The lobby and brief walks (phase 6 task 17): the whole house, varied per loop, 0.5 to 0.7 m/s.
local T = require("../T")
local House = require("../../src/shared/house/House1994")
local HouseGeo = require("../../src/shared/house/HouseGeo")
local Zones = require("../../src/shared/zones/Zones")
local LobbyWalk = require("../../src/shared/round/LobbyWalk")
local TourPath = require("../../src/shared/round/TourPath")
local TourPlan = require("../../src/shared/round/TourPlan")

return function(t: T.Api)
	local geo = HouseGeo.build(House, nil)
	local scopes = House.scopes
	local startItems = TourPlan.startRects(Zones.get("kitchen"))

	t.test("variants cycle every scope then the whole house, shifted by the round", function()
		local v = LobbyWalk.variants(scopes)
		t.eq(v[#v], LobbyWalk.WHOLE)
		t.eq(v[#v - 1], LobbyWalk.BACK)
		t.eq(#v, 5)
		local seen: { [string]: boolean } = {}
		for count = 1, #v do
			seen[LobbyWalk.variantFor(v, 3, count)] = true
		end
		for _, id in v do
			t.ok(seen[id], "variant " .. id .. " comes up")
		end
		t.ok(LobbyWalk.variantFor(v, 1, 1) ~= LobbyWalk.variantFor(v, 2, 1), "the round shifts the start")
	end)

	t.test("the whole house variant names every room once", function()
		local all = LobbyWalk.seedsFor(scopes, geo.zone.rooms, LobbyWalk.WHOLE)
		t.eq(#all, #geo.zone.rooms)
		t.eq(LobbyWalk.seedsFor(scopes, geo.zone.rooms, "kitchen"), scopes.kitchen.seeds)
	end)

	t.test("seeds differ per loop and repeat for the same loop", function()
		t.ok(LobbyWalk.seed(4, 1) ~= LobbyWalk.seed(4, 2))
		t.ok(LobbyWalk.seed(4, 1) ~= LobbyWalk.seed(5, 1))
		t.eq(LobbyWalk.seed(4, 3), LobbyWalk.seed(4, 3))
	end)

	t.test("every loop walks 0.5 to 0.7 m/s over a route that is long enough to see", function()
		for round = 1, 6 do
			for count = 1, 8 do
				local path, variant = LobbyWalk.build(geo, scopes, round, count, startItems, false, nil)
				t.ok(path ~= nil, "a route for " .. variant)
				if path ~= nil then
					local d = LobbyWalk.durationFor(path)
					local speed = TourPath.cruiseSpeed(path, d)
					t.ok(
						speed >= 0.5 - 1e-3 and speed <= 0.7 + 1e-3,
						variant
							.. " round "
							.. round
							.. " loop "
							.. count
							.. " speed "
							.. speed
							.. " length "
							.. path.length
					)
					t.ok(d >= LobbyWalk.MIN_SECONDS and d <= LobbyWalk.MAX_SECONDS)
				end
			end
		end
	end)

	t.test("loops of one round differ", function()
		local first: { [string]: boolean } = {}
		for count = 1, 4 do
			local path = LobbyWalk.build(geo, scopes, 2, count, startItems, false, nil)
			t.ok(path ~= nil)
			if path ~= nil then
				local s = path.samples[1]
				first[string.format("%.2f,%.2f,%.2f", s.x, s.z, s.dx)] = true
			end
		end
		local n = 0
		for _ in first do
			n += 1
		end
		t.ok(n >= 3, "distinct starts " .. n)
	end)

	t.test("the walks together visit every indoor room of the house", function()
		local visited: { [string]: boolean } = {}
		for round = 1, 4 do
			for count = 1, 12 do
				local path = LobbyWalk.build(geo, scopes, round, count, startItems, false, nil)
				if path ~= nil then
					for _, r in path.rooms do
						visited[r] = true
					end
				end
			end
		end
		for _, r in geo.zone.rooms do
			if r.outdoor ~= true then
				t.ok(visited[r.id] == true, "room " .. r.id .. " is walked")
			end
		end
	end)
end
