--!strict
local T = require("../T")
local BotPlanner = require("../../src/shared/round/BotPlanner")
local HouseState = require("../../src/shared/house/HouseState")
local Zones = require("../../src/shared/zones/Zones")
local Kitchen = Zones.get("kitchen")
local Recipe = require("../../src/shared/furniture/Recipe")
local Types = require("../../src/shared/Types")
local Grid = require("../../src/shared/placement/Grid")
local Units = require("../../src/shared/Units")
local House = require("../../src/shared/house/House1994")
local Palette = require("../../src/shared/reno/Palette")

local function lcg(seed: number): BotPlanner.Rng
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

local RENOVATE = 480
local SEEDS = 50

local function key(actions: { BotPlanner.Action }): string
	local parts: { string } = {}
	for _, a in actions do
		local args: { string } = {}
		for i = 1, 7 do
			table.insert(args, tostring(a.args[i]))
		end
		table.insert(parts, a.at .. a.op .. table.concat(args, ","))
	end
	return table.concat(parts, ";")
end

local function make(seed: number)
	local rng = lcg(seed * 7919)
	local p = BotPlanner.personality(rng)
	return p, BotPlanner.plan(Kitchen, p, rng, RENOVATE)
end

return function(t: T.Api)
	t.test("personality values are in range", function()
		for seed = 1, SEEDS do
			local p = BotPlanner.personality(lcg(seed))
			t.ok(p.thrift >= 0 and p.thrift < 1 and p.care >= 0 and p.care < 1)
			t.ok(p.appetite >= 0 and p.appetite <= 3 and p.appetite == math.floor(p.appetite))
			t.ok(p.tinker >= 0 and p.tinker <= 2)
			local ok = false
			for _, paint in Palette.paints.list do
				if paint.group == p.family then
					ok = true
				end
			end
			t.ok(ok, "family is a palette group")
		end
	end)

	t.test("every plan runs clean on a fresh house and spend spreads", function()
		local lo, hi = math.huge, 0
		local done, total = 0, 0
		for seed = 1, SEEDS do
			local _, plan = make(seed)
			local state = HouseState.new(Kitchen, Kitchen, nil, Zones.house)
			local ok = BotPlanner.run(state, plan, 0, 1e9)
			done += ok
			total += #plan
			local spent = state:snapshot().spent
			lo = math.min(lo, spent)
			hi = math.max(hi, spent)
		end
		t.ok(total > 0 and done / total >= 0.8, "success rate " .. done .. "/" .. total)
		t.ok(lo < 0.8 * 9000, "lowest spend " .. lo)
		t.ok(hi > 1.0 * 9000, "highest spend " .. hi)
	end)

	t.test("bots never lose items, and everything they buy stands against a wall or on a surface", function()
		-- door items go with their doorway when a bot takes the wall down, so they are not counted
		local function furniture(list: { Types.Placement }): number
			local n = 0
			for _, pl in list do
				local info = Recipe.mountInfo(pl.itemId)
				if info == nil or info.mount ~= "doorway" then
					n += 1
				end
			end
			return n
		end
		local startCount = furniture(Kitchen.startItems or {})
		local added, withBuys, wallItems, decor = 0, 0, 0, 0
		for seed = 1, SEEDS do
			local _, plan = make(seed)
			local state = HouseState.new(Kitchen, Kitchen, nil, Zones.house)
			BotPlanner.run(state, plan, 0, 1e9)
			local snap = state:snapshot()
			t.ok(furniture(snap.placements) >= startCount, "seed " .. seed .. " items " .. #snap.placements)
			local bought = 0
			for _, pl in snap.placements do
				if not pl.start and pl.replaces == nil then
					bought += 1
					local mount = (Recipe.get(pl.itemId) :: Types.CatalogItem).mount
					if mount == "wall" then
						wallItems += 1
					elseif mount == "surface" then
						decor += 1
						t.ok(state:get(pl.surface) ~= nil, "seed " .. seed .. " decor host exists")
					end
					local rug = mount == "rug" or mount == "ceiling" or pl.cellZ >= House.cells.z -- the deck (phase 7) lies past the grid and stands free
					t.ok(rug or pl.wall ~= nil or pl.surface ~= nil, "seed " .. seed .. " free-standing " .. pl.itemId)
				end
			end
			for _, a in plan do
				t.ok(a.op ~= "remove", "no removals")
			end
			added += bought
			if bought > 0 then
				withBuys += 1
			end
		end
		print(("bots: %d of %d add items, %.2f added on average"):format(withBuys, SEEDS, added / SEEDS))
		t.ok(withBuys >= SEEDS * 0.7, "bots that add items " .. withBuys)
		t.ok(wallItems > 0, "some bot hangs a wall item")
		t.ok(decor > 0, "some bot puts decor on a surface")
	end)

	t.test("plans differ between seeds", function()
		local seen: { [string]: boolean } = {}
		local distinct = 0
		for seed = 1, SEEDS do
			local _, plan = make(seed)
			local k = key(plan)
			if not seen[k] then
				seen[k] = true
				distinct += 1
			end
		end
		t.ok(distinct >= 45, "distinct plans " .. distinct)
	end)

	t.test("actions are sorted and timed inside the window", function()
		for seed = 1, SEEDS do
			local _, plan = make(seed)
			t.ok(#plan > 0)
			t.ok(plan[1].at >= 8 and plan[1].at <= 30, "first at " .. plan[1].at)
			local prev = 0
			for _, a in plan do
				t.ok(a.at >= prev, "sorted")
				t.ok(a.at <= RENOVATE - 15, "none in the last 15 s")
				prev = a.at
			end
		end
	end)

	t.test("split windows give the same snapshot as one window", function()
		for seed = 1, 10 do
			local _, plan = make(seed)
			local whole = HouseState.new(Kitchen, Kitchen, nil, Zones.house)
			BotPlanner.run(whole, plan, 0, 1e9)
			local split = HouseState.new(Kitchen, Kitchen, nil, Zones.house)
			local n = 0
			for from = 0, RENOVATE - 1, 37 do
				n += BotPlanner.run(split, plan, from, from + 37)
			end
			n += BotPlanner.run(split, plan, RENOVATE, 1e9)
			t.eq(n, #plan)
			t.eq(split:snapshot(), whole:snapshot())
		end
	end)

	t.test("a repainting bot paints from one family and carries ops of any kind", function()
		local ops: { [string]: boolean } = {}
		for seed = 1, SEEDS do
			local p, plan = make(seed)
			local group: { [string]: boolean } = {}
			for _, paint in Palette.paints.list do
				if paint.group == p.family then
					group[paint.id] = true
				end
			end
			for _, a in plan do
				ops[a.op] = true
				if a.op == "renovate" and a.args[2] == "repaint" then
					t.ok(group[a.args[3]], "paint " .. tostring(a.args[3]) .. " not in family " .. p.family)
				end
			end
		end
		for _, op in { "renovate", "place", "replace", "undo" } do
			t.ok(ops[op], "op " .. op .. " appears")
		end
	end)

	t.test("careful bots do every required fix", function()
		local checked = 0
		for seed = 1, SEEDS do
			local p, plan = make(seed)
			if p.care >= 0.9 then
				checked += 1
				local state = HouseState.new(Kitchen, Kitchen, nil, Zones.house)
				BotPlanner.run(state, plan, 0, 1e9)
				for _, f in state:snapshot().fixes do
					t.ok(f.done, "seed " .. seed .. " fix " .. f.id)
				end
			end
		end
		t.ok(checked >= 1)
	end)

	-- Phase 5 task 10: open plans and doorways
	local function planFor(scope: Types.ZoneId, seed: number): (Types.ZoneDef, { BotPlanner.Action })
		local zone = Zones.get(scope)
		local rng = lcg(seed * 7919 + 13)
		local p = BotPlanner.personality(rng)
		return zone, BotPlanner.plan(zone, p, rng, RENOVATE, zone.reference)
	end

	local function replay(zone: Types.ZoneDef, plan: { BotPlanner.Action }): (HouseState.State, number)
		local state = HouseState.new(zone, zone, nil, Zones.house)
		local done = BotPlanner.run(state, plan, 0, 1e9)
		return state, done
	end

	local function countDone(state: HouseState.State): number
		local n = 0
		for _, f in state:snapshot().fixes do
			if f.done then
				n += 1
			end
		end
		return n
	end

	t.test("50 seeds per scope give plans HouseState accepts in order, inside the budget", function()
		for _, scope in { "kitchen", "living", "bath" } do
			for seed = 1, SEEDS do
				local zone, plan = planFor(scope :: Types.ZoneId, seed)
				local state = HouseState.new(zone, zone, nil, Zones.house)
				local done = 0
				local cap = zone.reference * 1.12 + 1
				local fixed = countDone(state)
				for _, a in plan do
					local before = state:snapshot().spent
					done += BotPlanner.run(state, { a }, 0, 1e9)
					local snap = state:snapshot()
					local nowFixed = countDone(state)
					-- the only way past the cap is a required fix: a bot never buys past it
					if snap.spent > cap and snap.spent > before then
						t.ok(
							nowFixed > fixed,
							scope .. " seed " .. seed .. " crossed the cap on " .. a.op .. " without a fix"
						)
					end
					fixed = nowFixed
				end
				t.eq(done, #plan, scope .. " seed " .. seed .. " accepted")
				-- wall edits come before every item action
				local sawItem = false
				for _, a in plan do
					if a.op == "editWall" then
						t.ok(not sawItem, scope .. " seed " .. seed .. " wall edit after an item action")
					elseif a.op ~= "remove" then -- a bot may first take down what stands on the run
						sawItem = true
					end
				end
			end
		end
	end)

	t.test("about a third of kitchen and living rounds open the plan", function()
		for scope, runId in { kitchen = "w_dining_kitchen", living = "w_living_entry" } do
			local open = 0
			local zone = Zones.get(scope :: Types.ZoneId)
			for seed = 1, 300 do
				local rng = lcg(seed * 7919 + 13)
				local p = BotPlanner.personality(rng)
				local plan = BotPlanner.wallActions(zone, p, rng, RENOVATE, zone.reference)
				for _, a in plan do
					if a.op == "editWall" and a.args[1] == "remove" then
						t.eq(a.args[2], runId)
						open += 1
					end
				end
			end
			print(("%s: %d of 300 rounds open the plan"):format(scope, open))
			t.ok(open >= 60 and open <= 135, scope .. " open " .. open)
		end
	end)

	t.test("the kitchen opening pays the beam", function()
		for seed = 1, 100 do
			local zone, plan = planFor("kitchen", seed)
			local state = replay(zone, plan)
			if state:snapshot().walls.removed.w_dining_kitchen == true then
				local Budget = require("../../src/shared/reno/Budget")
				t.ok(Budget.wallCost(Zones.house.runs, state:snapshot().walls) >= 1, "wall edits are on the bill")
				return
			end
		end
		t.ok(false, "no kitchen seed opened the plan")
	end)

	t.test("bath rounds only edit the bath to hall run and never remove a run", function()
		local doors, edits = 0, 0
		for seed = 1, 300 do
			local zone, plan = planFor("bath", seed)
			local _, done = replay(zone, plan)
			t.eq(done, #plan, "bath seed " .. seed)
			for _, a in plan do
				if a.op == "editWall" then
					edits += 1
					t.ok(a.args[1] ~= "remove", "bath never removes a run")
					t.ok(
						a.args[2] == "w_bath_hall",
						"bath edits only the bath to hall run, got " .. tostring(a.args[2])
					)
					if a.args[1] == "door" then
						doors += 1
					end
				end
			end
		end
		print(("bath: %d wall edits, %d doorways over 300 seeds"):format(edits, doors))
	end)

	t.test("kitchen and living bots cut doorways at a rate near the intended chance", function()
		for _, scope in { "kitchen", "living" } do
			local doors = 0
			local zone = Zones.get(scope :: Types.ZoneId)
			for seed = 1, 300 do
				local rng = lcg(seed * 7919 + 13)
				local p = BotPlanner.personality(rng)
				local plan = BotPlanner.wallActions(zone, p, rng, RENOVATE, zone.reference)
				for _, a in plan do
					if a.op == "editWall" and a.args[1] == "door" then
						doors += 1
					end
				end
			end
			print(("%s: %d doorways over 300 seeds"):format(scope, doors))
			t.ok(doors > 0, scope .. " cuts no doorway")
			-- DOOR_CHANCE is 0.3 (about 90 of 300); budget and items refuse some
			t.ok(doors >= 40 and doors <= 120, scope .. " doorways " .. doors)
		end
	end)

	t.test("after an open plan, bought items stand in the merged room or where the run was", function()
		local checked, inMerged = 0, 0
		for seed = 1, 100 do
			local zone, plan = planFor("kitchen", seed)
			local state = replay(zone, plan)
			local snap = state:snapshot()
			if snap.walls.removed.w_dining_kitchen == true then
				checked += 1
				local live = state:zone()
				local function roomAtSeed(id: string): Types.RoomRect?
					for _, sd in Zones.house.seeds do
						if sd.id == id then
							local x, z = Units.cellCentre(sd.cell.x, sd.cell.z)
							return Grid.roomAt(live, { x = x, z = z })
						end
					end
					return nil
				end
				local kitchen, dining = roomAtSeed("kitchen"), roomAtSeed("dining")
				t.ok(kitchen ~= nil and dining ~= nil and kitchen.id == dining.id, "one merged room")
				for _, pl in snap.placements do
					local fp = Recipe.footprintOf(pl.itemId)
					if pl.start ~= true and pl.replaces == nil and fp ~= nil then
						local c = Grid.center(pl, fp, live)
						local room = if c then Grid.roomAt(live, c) else nil
						if room ~= nil and kitchen ~= nil and room.id == kitchen.id then
							-- the dining side of the merged room, which the old plan never reached from the kitchen scope
							local old = if c then Grid.roomAt(Zones.get("kitchen"), c) else nil
							if old ~= nil and old.id == "dining" then
								inMerged += 1
							end
						end
					end
				end
			end
		end
		t.ok(checked > 0)
		print(("open kitchens: %d of 100, %d bought items on the dining side"):format(checked, inMerged))
		t.ok(inMerged > 0, "no bought item stands on the merged dining side")
	end)

	t.test("planning 50 kitchen seeds stays near the old cost", function()
		-- before wall edits, 50 kitchen plans took about 2.0 s under Lune; allow three times that
		local zone = Zones.get("kitchen")
		local t0 = os.clock()
		for seed = 1, 50 do
			local rng = lcg(seed * 7919)
			local p = BotPlanner.personality(rng)
			BotPlanner.plan(zone, p, rng, RENOVATE)
		end
		local took = os.clock() - t0
		print(("50 kitchen plans: %.0f ms"):format(took * 1000))
		t.ok(took < 6, "50 kitchen plans took " .. took .. " s")
	end)

	t.test("bots scrape popcorn and hang ceiling lights, living most", function()
		local scrapes, lights = {}, {}
		for _, scope in { "kitchen", "living", "bath" } do
			scrapes[scope], lights[scope] = 0, 0
			for seed = 1, SEEDS do
				local zone, plan = planFor(scope :: Types.ZoneId, seed)
				local state, done = replay(zone, plan)
				t.eq(done, #plan, scope .. " seed " .. seed .. " accepted")
				for _, a in plan do
					if a.op == "renovate" and a.args[2] == "refinish" and a.args[3] == "smooth" then
						if string.sub(a.args[1], 1, 8) == "ceiling_" then
							scrapes[scope] += 1
						end
					end
					if a.op == "renovate" and a.args[2] == "refinish" and a.args[3] == "popcorn" then
						t.ok(string.sub(a.args[1], 1, 8) ~= "ceiling_", scope .. " seed " .. seed .. " popcorn ceiling")
					end
				end
				for _, pl in state:snapshot().placements do
					local info = Recipe.mountInfo(pl.itemId)
					if pl.start ~= true and info ~= nil and info.mount == "ceiling" then
						lights[scope] += 1
					end
				end
			end
			print(
				("%s: %d scrapes, %d ceiling items over %d seeds"):format(scope, scrapes[scope], lights[scope], SEEDS)
			)
		end
		t.ok(scrapes.living > 0, "living scrapes")
		t.ok(scrapes.living >= scrapes.kitchen, "living scrapes at least as often as kitchen")
		t.ok(lights.living > 0, "living ceiling items")
	end)

	t.test("no room ends with two ceiling fixtures and light purchases are only sometimes", function()
		local Scope = require("../../src/shared/zones/Scope")
		local bought: { [string]: number } = {}
		for _, scope in { "kitchen", "living", "bath" } do
			bought[scope] = 0
			for seed = 1, SEEDS do
				local zone, plan = planFor(scope :: Types.ZoneId, seed)
				local state, done = replay(zone, plan)
				t.eq(done, #plan, scope .. " seed " .. seed .. " accepted")
				local live = state:zone()
				local perRoom: { [string]: number } = {}
				local boughtHere = false
				for _, a in plan do
					local info = if a.op == "place" then Recipe.mountInfo(a.args[1]) else nil
					if info ~= nil and info.mount == "ceiling" then
						boughtHere = true
					end
				end
				for _, pl in state:snapshot().placements do
					local info = Recipe.mountInfo(pl.itemId)
					local fp = Recipe.footprintOf(pl.itemId)
					if info ~= nil and info.mount == "ceiling" and fp ~= nil and Scope.hasItem(zone, pl) then
						local c = Grid.center(pl, fp, live)
						local room = if c then Grid.roomAt(live, c) else nil
						local id = if room then room.id else "?"
						perRoom[id] = (perRoom[id] or 0) + 1
						t.ok(
							perRoom[id] <= 1,
							scope .. " seed " .. seed .. " room " .. id .. " has 2+ ceiling fixtures"
						)
					end
				end
				if boughtHere then
					bought[scope] += 1
				end
			end
		end
		print(
			("ceiling placements over %d seeds: kitchen %d, living %d, bath %d"):format(
				SEEDS,
				bought.kitchen,
				bought.living,
				bought.bath
			)
		)
		t.ok(bought.bath < SEEDS / 2, "bath ceiling lights are only sometimes: " .. bought.bath)
	end)
end
