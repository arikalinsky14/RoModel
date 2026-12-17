--!strict
local T = require("../T")
local BotPlanner = require("../../src/shared/round/BotPlanner")
local HouseState = require("../../src/shared/house/HouseState")
local TestZone = require("../../src/shared/zones/TestZone")
local Recipe = require("../../src/shared/furniture/Recipe")
local Types = require("../../src/shared/Types")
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
	return p, BotPlanner.plan(TestZone, p, rng, RENOVATE)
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
			local state = HouseState.new(TestZone, TestZone)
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
		local startCount = #(TestZone.startItems or {})
		local added, withBuys, wallItems, decor = 0, 0, 0, 0
		for seed = 1, SEEDS do
			local _, plan = make(seed)
			local state = HouseState.new(TestZone, TestZone)
			BotPlanner.run(state, plan, 0, 1e9)
			local snap = state:snapshot()
			t.ok(#snap.placements >= startCount, "seed " .. seed .. " items " .. #snap.placements)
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
					local rug = mount == "rug"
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
			local whole = HouseState.new(TestZone, TestZone)
			BotPlanner.run(whole, plan, 0, 1e9)
			local split = HouseState.new(TestZone, TestZone)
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
				local state = HouseState.new(TestZone, TestZone)
				BotPlanner.run(state, plan, 0, 1e9)
				for _, f in state:snapshot().fixes do
					t.ok(f.done, "seed " .. seed .. " fix " .. f.id)
				end
			end
		end
		t.ok(checked >= 1)
	end)
end
