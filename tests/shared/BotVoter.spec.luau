--!strict
local T = require("../T")
local BotVoter = require("../../src/shared/round/BotVoter")
local BotPlanner = require("../../src/shared/round/BotPlanner")
local HouseState = require("../../src/shared/house/HouseState")
local Zones = require("../../src/shared/zones/Zones")
local Scope = require("../../src/shared/zones/Scope")
local Catalog = require("../../src/shared/furniture/Catalog")
local Recipe = require("../../src/shared/furniture/Recipe")
local Grid = require("../../src/shared/placement/Grid")
local PlaceMath = require("../../src/shared/placement/PlaceMath")
local Kitchen = Zones.get("kitchen")

local function lcg(seed: number): BotVoter.Rng
	local s = seed
	local function nx(): number
		s = (s * 1103515245 + 12345) % 2147483648
		return s / 2147483648
	end
	return {
		NextNumber = function(_self: any): number
			return nx()
		end,
		NextInteger = function(_self: any, a: number, b: number): number
			return a + math.floor(nx() * (b - a + 1))
		end,
	}
end

-- A fake rng that always returns the same NextNumber.
local function fixed(v: number): BotVoter.Rng
	return {
		NextNumber = function(_self: any): number
			return v
		end,
		NextInteger = function(_self: any, a: number, _b: number): number
			return a
		end,
	}
end

local function fresh()
	return HouseState.new(Kitchen, Kitchen):snapshot()
end

local function done()
	local state = HouseState.new(Kitchen, Kitchen)
	local rng = lcg(5)
	local p = BotPlanner.personality(rng)
	p.care = 1
	p.thrift = 0.2
	BotPlanner.run(state, BotPlanner.plan(Kitchen, p, rng, 480), 0, 1e9)
	return state:snapshot()
end

return function(t: T.Api)
	t.test("untouched house changes nothing", function()
		t.eq(BotVoter.changed(fresh(), Kitchen), 0)
	end)

	t.test("changed counts reno, removal, replace and purchases", function()
		local s = HouseState.new(Kitchen, Kitchen)
		t.eq(s:renovate("wall_w_entry_kitchen_b", "clean", nil).ok, true)
		t.eq(BotVoter.changed(s:snapshot(), Kitchen), 1)
		t.eq(s:remove("k4").ok, true)
		t.eq(BotVoter.changed(s:snapshot(), Kitchen), 2)
		t.eq(s:place("cab_base60_shaker", 1, 63, 55, 0, "ex_n_kitchen").ok, true)
		t.eq(BotVoter.changed(s:snapshot(), Kitchen), 3)
		t.eq(s:renovate("k1", "clean", nil).ok, true)
		t.eq(BotVoter.changed(s:snapshot(), Kitchen), 4)
	end)

	t.test("rate floors at 1 and caps at 5", function()
		t.eq(BotVoter.rate(fresh(), Kitchen, fixed(0)), 1) -- noise -0.75; 1.5 + 0 - 0.75 rounds to 1
		local snap = done()
		local full = snap.fixes
		for _, f in full do
			t.ok(f.done)
		end
		-- all fixes plus at least 8 changes, noise +0.75 (NextNumber just under 1)
		t.ok(BotVoter.changed(snap, Kitchen) >= 8)
		t.eq(BotVoter.rate(snap, Kitchen, fixed(0.9999999)), 5)
	end)

	t.test("rate follows the formula with zero noise", function()
		local snap = fresh()
		-- 1.5 plus the popcorn dock (the start kitchen ceiling is popcorn) rounds down to 1
		t.eq(BotVoter.starsFor(snap, Kitchen, 0), if BotVoter.popcornTerm(snap, Kitchen) < 0 then 1 else 2)
		t.eq(BotVoter.starsFor(done(), Kitchen, 0), 5)
	end)

	t.test("rate stays within noise bounds", function()
		local rng = lcg(3)
		for _ = 1, 200 do
			local s = BotVoter.rate(fresh(), Kitchen, rng)
			t.ok(s >= 1 and s <= 2)
		end
	end)

	t.test("ballot skips own slot, rates all others, never flat", function()
		local snaps: { [number]: any } = {}
		for slot = 1, 5 do
			snaps[slot] = fresh() -- identical houses make flat votes likely
		end
		for seed = 1, 100 do
			local order = { 3, 1, 5, 2, 4 }
			local b = BotVoter.ballot(snaps, 2, order, Kitchen, lcg(seed))
			t.eq(b[2], nil)
			local first: number? = nil
			local flat = true
			local n = 0
			for _, slot in order do
				if slot ~= 2 then
					t.ok(b[slot] ~= nil and b[slot] >= 1 and b[slot] <= 5 and b[slot] == math.floor(b[slot]))
					n += 1
					if first == nil then
						first = b[slot]
					elseif b[slot] ~= first then
						flat = false
					end
				end
			end
			t.eq(n, 4)
			t.ok(not flat, "flat ballot at seed " .. seed)
		end
	end)

	t.test("ballot with two rated houses is not flat even when saturated", function()
		local snaps: { [number]: any } = { [1] = done(), [2] = done(), [3] = done() }
		for seed = 1, 50 do
			local b = BotVoter.ballot(snaps, 3, { 1, 2, 3 }, Kitchen, lcg(seed))
			t.ok(b[1] ~= b[2])
		end
	end)

	t.test("ballot of one rival is fine", function()
		local b = BotVoter.ballot({ [1] = fresh() }, 2, { 1, 2 }, Kitchen, lcg(1))
		t.ok(b[1] ~= nil and b[2] == nil)
	end)

	t.test("an open plan scores slightly higher and nothing else changes", function()
		local zone = Kitchen
		local closed = fresh()
		local open = HouseState.new(zone, zone, nil, Zones.house)
		open:unlock()
		t.eq(open:editWall("remove", "w_dining_kitchen").ok, true)
		local snap = open:snapshot()
		t.eq(BotVoter.openPlan(closed, zone), false)
		t.eq(BotVoter.openPlan(snap, zone), true)
		local gain = BotVoter.content(snap, zone) - BotVoter.content(closed, zone)
		t.ok(gain > 0 and gain <= 0.2, "gain " .. gain)
		t.ok(BotVoter.starsFor(snap, zone, 0.3) >= BotVoter.starsFor(closed, zone, 0.3))
		-- over many noises the open house never rates lower and sometimes rates higher
		local higher = 0
		for i = 0, 40 do
			local noise = -0.75 + 1.5 * i / 40
			local a, b = BotVoter.starsFor(snap, zone, noise), BotVoter.starsFor(closed, zone, noise)
			t.ok(a >= b)
			if a > b then
				higher += 1
			end
		end
		t.ok(higher > 0)
	end)

	t.test("updated ceilings and lit rooms add a small plus inside the content term", function()
		local zone = Zones.get("living")
		local function house()
			local h = HouseState.new(zone, zone, nil, Zones.house)
			return h
		end
		local base = house()
		local baseContent = BotVoter.content(base:snapshot(), zone)
		t.eq(BotVoter.updatedCeilings(base:snapshot()), 0)
		t.eq(BotVoter.litRooms(base:snapshot(), zone), 0)
		local ceilingId: string? = nil
		for _, s in zone.startSurfaces or {} do
			if s.kind == "ceiling" and Scope.hasSurface(zone, s.id) then
				ceilingId = s.id
				break
			end
		end
		t.ok(ceilingId ~= nil, "living scope has a ceiling")
		local painted = house()
		t.eq(painted:renovate(ceilingId :: string, "refinish", "smooth").ok, true)
		t.eq(BotVoter.updatedCeilings(painted:snapshot()), 1)
		local gain = BotVoter.content(painted:snapshot(), zone) - baseContent
		t.ok(gain > 0 and gain <= 0.06 + 1e-9, "ceiling gain " .. gain)
		-- the ceiling term alone: 0, 0.03, 0.06, 0.06 for 0 to 3 updated ceilings
		local ceilings: { string } = {}
		for _, s2 in zone.startSurfaces or {} do
			if s2.kind == "ceiling" and Scope.hasSurface(zone, s2.id) then
				table.insert(ceilings, s2.id)
			end
		end
		local want = { 0, 0.03, 0.06, 0.06 }
		local multi = house()
		for n = 0, math.min(3, #ceilings) do
			if n > 0 then
				t.eq(multi:renovate(ceilings[n], "refinish", "smooth").ok, true)
			end
			t.eq(BotVoter.updatedCeilings(multi:snapshot()), n)
			t.ok(math.abs(BotVoter.ceilingTerm(multi:snapshot()) - want[n + 1]) < 1e-9, "ceiling term at " .. n)
		end
		t.ok(#ceilings >= 2, "living scope has two ceilings to update")
		-- a lamp or ceiling light lights its room
		local lit = house()
		local placed = false
		for _, item in Catalog.items do
			local fp = Recipe.footprintOf(item.id)
			local info = Recipe.mountInfo(item.id)
			if item.light ~= nil and item.mount == "ceiling" and fp ~= nil and info ~= nil then
				for _, room in Scope.rooms(zone) do
					for k = 1, 9 do
						if not placed then
							local p = {
								x = room.min.x + room.size.x * (k % 3 + 1) / 4,
								z = room.min.z + room.size.z * (math.floor(k / 3) % 3 + 1) / 4,
							}
							local cx, cz = PlaceMath.ceilingTarget(lit:zone(), p, fp, 0, Grid.ceilingClearance(info))
							if cx ~= nil and cz ~= nil then
								placed = lit:place(item.id, 1, cx, cz, 0, nil, nil, nil, nil).ok
							end
						end
					end
				end
			end
		end
		t.ok(placed, "ceiling light placed")
		t.eq(BotVoter.litRooms(lit:snapshot(), zone), 1)
		local litGain = BotVoter.content(lit:snapshot(), zone) - baseContent
		t.ok(litGain >= 0.06, "lit gain " .. litGain)
		-- the lit term alone: 0, 0.03, 0.06 for 0 to 2 lit rooms (more stay at 0.06)
		local kitchen = Zones.get("kitchen")
		local function litTermWith(n: number): number
			local h = HouseState.new(kitchen, kitchen, nil, Zones.house)
			local placedN = 0
			for _, room in Scope.rooms(kitchen) do
				local before = placedN
				if placedN < n then
					for _, item in Catalog.items do
						local fp = Recipe.footprintOf(item.id)
						local info = Recipe.mountInfo(item.id)
						if
							placedN == before
							and placedN < n
							and item.light ~= nil
							and item.mount == "ceiling"
							and fp ~= nil
							and info ~= nil
						then
							for k = 1, 9 do
								local c = {
									x = room.min.x + room.size.x * (k % 3 + 1) / 4,
									z = room.min.z + room.size.z * (math.floor(k / 3) % 3 + 1) / 4,
								}
								local cx, cz = PlaceMath.ceilingTarget(h:zone(), c, fp, 0, Grid.ceilingClearance(info))
								if
									placedN == before
									and cx ~= nil
									and cz ~= nil
									and h:place(item.id, 1, cx, cz, 0, nil, nil, nil, nil).ok
								then
									placedN += 1
								end
							end
						end
					end
				end
			end
			t.eq(BotVoter.litRooms(h:snapshot(), kitchen), n)
			return BotVoter.litTerm(h:snapshot(), kitchen)
		end
		local litWant = { 0, 0.03, 0.06 }
		for n = 0, math.min(2, #Scope.rooms(kitchen)) do
			t.ok(math.abs(litTermWith(n) - litWant[n + 1]) < 1e-9, "lit term at " .. n)
		end
	end)

	t.test("popcorn ceilings left in scope rooms dock the content, a refinish lifts it", function()
		local zone = Zones.get("living")
		local ceilings: { string } = {}
		for _, s2 in zone.startSurfaces or {} do
			if s2.kind == "ceiling" and Scope.hasSurface(zone, s2.id) then
				table.insert(ceilings, s2.id)
			end
		end
		local house = HouseState.new(zone, zone, nil, Zones.house)
		local snap = house:snapshot()
		local n = BotVoter.popcornCeilings(snap, zone)
		local term = BotVoter.popcornTerm(snap, zone)
		t.ok(term <= 0 and term >= -0.06 - 1e-9, "term within the cap " .. term)
		t.eq(n > 0, term < 0)
		for _, id in ceilings do
			house:renovate(id, "refinish", "smooth")
		end
		t.eq(BotVoter.popcornCeilings(house:snapshot(), zone), 0)
		t.eq(BotVoter.popcornTerm(house:snapshot(), zone), 0)
	end)

	t.test("the popcorn dock survives a wall edit", function()
		local zone = Kitchen
		local closed = fresh()
		local open = HouseState.new(zone, zone, nil, Zones.house)
		open:unlock()
		t.eq(open:editWall("remove", "w_dining_kitchen").ok, true)
		local snap = open:snapshot()
		t.eq(BotVoter.popcornCeilings(snap, zone), BotVoter.popcornCeilings(closed, zone))
		t.ok(BotVoter.popcornTerm(snap, zone) < 0, "dock stays after a wall edit")
		-- the open plan plus is 0.15; losing the dock would add up to 0.06 on top
		local gain = BotVoter.content(snap, zone) - BotVoter.content(closed, zone)
		t.ok(gain <= 0.15 + 1e-9, "content keeps the dock, gain " .. gain)
	end)

	t.test("a bot planner never refinishes a ceiling to popcorn", function()
		local ladder = require("../../src/shared/reno/Ladder")
		local opts = ladder.options("ceiling", "refinish", nil, "smooth", false)
		t.eq(opts[#opts], "popcorn")
	end)
end
