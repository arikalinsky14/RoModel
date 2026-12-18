--!strict
local T = require("../T")
local Types = require("../../src/shared/Types")
local Zones = require("../../src/shared/zones/Zones")
local Budget = require("../../src/shared/reno/Budget")
local Palette = require("../../src/shared/reno/Palette")
local HouseState = require("../../src/shared/house/HouseState")
local ZoneSurprises = require("../../src/server/zones/ZoneSurprises")

-- small deterministic generator (Lune has no Random)
local function seeded(seed: number)
	local x = (seed * 7919 + 13) % 2147483647
	return {
		NextNumber = function(_self: any): number
			x = (x * 48271) % 2147483647
			return x / 2147483647
		end,
	}
end

local function zoneIds(): { string }
	local out: { string } = {}
	for _, id in Zones.available() do
		table.insert(out, id :: string)
	end
	return out
end

local function surfaceOf(zone: Types.ZoneDef, id: string): Types.Surface?
	for _, s in zone.startSurfaces or {} do
		if s.id == id then
			return { id = s.id, kind = s.kind, ref = s.ref, cond = s.cond, flaw = s.flaw, reno = {} }
		end
	end
	return nil
end

-- cost of the cheapest replace of a surface, which is the cheapest way to reveal its surprise
local function cheapestReveal(zone: Types.ZoneDef, surface: Types.Surface): number
	local list = if surface.kind == "wall" then Palette.surfaceReplace.wall else Palette.surfaceReplace.floor
	local best = math.huge
	for _, option in list.list do
		local s = table.clone(surface)
		s.reno = { replaced = option.id }
		best = math.min(best, Budget.surfaceCost(zone, s))
	end
	return best
end

return function(t: T.Api)
	t.test("pools: 3 to 5 entries, a good and two bad, valid ranges", function()
		t.eq(#zoneIds(), 3)
		for _, id in zoneIds() do
			local pool = ZoneSurprises.pool(id)
			t.ok(#pool >= 3 and #pool <= 5, id)
			local good, bad = 0, 0
			local seenId: { [string]: boolean } = {}
			for _, e in pool do
				t.ok(not seenId[e.id], id .. " dup id " .. e.id)
				seenId[e.id] = true
				t.ok(e.label ~= "" and not e.label:find(string.char(0xE2, 0x80, 0x94), 1, true), e.id)
				t.ok(e.min % 50 == 0 and e.max % 50 == 0 and e.min <= e.max, e.id)
				if e.good then
					good += 1
					t.ok(e.max < 0, id .. " " .. e.id .. " good is negative")
				else
					bad += 1
					t.ok(e.min > 0, id .. " " .. e.id .. " bad is positive")
				end
			end
			t.ok(good >= 1 and bad >= 2, id)
		end
		t.eq(#ZoneSurprises.pool("attic"), 0)
		t.eq(#ZoneSurprises.draw("attic", seeded(1)), 0)
	end)

	t.test("every pool target is a surface of its zone", function()
		for _, id in zoneIds() do
			local zone = Zones.get(id :: any)
			for _, e in ZoneSurprises.pool(id) do
				t.ok(surfaceOf(zone, e.target) ~= nil, id .. " " .. e.id .. " -> " .. e.target)
			end
		end
	end)

	t.test("good surprises never net below zero: the revealing action costs at least the refund", function()
		for _, id in zoneIds() do
			local zone = Zones.get(id :: any)
			for _, e in ZoneSurprises.pool(id) do
				if e.good then
					local surface = surfaceOf(zone, e.target) :: Types.Surface
					local cheapest = cheapestReveal(zone, surface)
					t.ok(cheapest >= -e.min, string.format("%s %s: %d vs %d", id, e.id, cheapest, -e.min))
				end
			end
		end
	end)

	t.test("house spend stays non-negative at the best refund and the cheapest reveal", function()
		for _, id in zoneIds() do
			local zone = Zones.get(id :: any)
			for _, e in ZoneSurprises.pool(id) do
				if e.good then
					local h = HouseState.new(zone, zone, { { id = e.id, target = e.target, cost = e.min } })
					local list = if e.target:sub(1, 5) == "floor"
						then Palette.surfaceReplace.floor
						else Palette.surfaceReplace.wall
					local cheapest: string = list.list[1].id
					local best = math.huge
					for _, option in list.list do
						local surface = surfaceOf(zone, e.target) :: Types.Surface
						surface.reno = { replaced = option.id }
						local c = Budget.surfaceCost(zone, surface)
						-- hidden hardwood shows only on a wood pick
						local fits = option.hidden ~= true and (e.id ~= Budget.HARDWOOD or option.wood == true)
						if fits and c < best then
							best = c
							cheapest = option.id
						end
					end
					t.eq(h:renovate(e.target, "replace", cheapest).ok, true)
					local snap = h:snapshot()
					t.eq(#snap.revealed, 1)
					t.ok(snap.spent >= 0, id .. " " .. e.id .. " spent " .. tostring(snap.spent))
				end
			end
		end
	end)

	t.test("draw is deterministic per seed and differs across seeds", function()
		local distinct: { [string]: boolean } = {}
		local count = 0
		for seed = 1, 60 do
			local a = ZoneSurprises.draw("kitchen", seeded(seed))
			t.eq(a, ZoneSurprises.draw("kitchen", seeded(seed)))
			local key = ""
			for _, d in a do
				key ..= d.id .. d.cost .. ","
			end
			if not distinct[key] then
				distinct[key] = true
				count += 1
			end
		end
		t.ok(count >= 10, "variety " .. count)
	end)

	t.test("500 seeds: 1 or 2 per round, one per target, in range, good share near a third", function()
		for _, id in zoneIds() do
			local roundsWithGood = 0
			local two = 0
			for seed = 1, 500 do
				local drawn = ZoneSurprises.draw(id, seeded(seed))
				t.ok(#drawn == 1 or #drawn == 2, id .. " count " .. #drawn)
				if #drawn == 2 then
					two += 1
				end
				local seenTarget: { [string]: boolean } = {}
				local anyGood = false
				for _, d in drawn do
					t.ok(not seenTarget[d.target], id .. " dup target " .. d.target)
					seenTarget[d.target] = true
					local e = ZoneSurprises.entry(id, d.id)
					t.ok(e ~= nil, d.id)
					local entry = e :: ZoneSurprises.Entry
					t.eq(entry.target, d.target)
					t.ok(d.cost >= entry.min and d.cost <= entry.max, id .. " " .. d.id .. " " .. d.cost)
					t.ok(d.cost % 50 == 0, id .. " " .. d.id .. " " .. d.cost)
					if entry.good then
						anyGood = true
					end
				end
				if anyGood then
					roundsWithGood += 1
				end
			end
			local share = roundsWithGood / 500
			t.ok(share >= 0.25 and share <= 0.42, id .. " good share " .. share)
			t.ok(two >= 100 and two <= 300, id .. " two-surprise rounds " .. two)
		end
	end)

	t.test("costs reach both ends of the range over many seeds", function()
		local lo, hi = math.huge, -math.huge
		for seed = 1, 500 do
			for _, d in ZoneSurprises.draw("kitchen", seeded(seed)) do
				if d.id == "mold" then
					lo = math.min(lo, d.cost)
					hi = math.max(hi, d.cost)
				end
			end
		end
		t.eq(lo, 1000)
		t.eq(hi, 2000)
	end)
end
