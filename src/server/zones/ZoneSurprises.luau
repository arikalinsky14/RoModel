--!strict
-- Server-only surprise pools per zone id (phase 4 decision 14). No Roblox requires, so Lune can
-- load it by relative path. A surprise is revealed when its target surface is replaced
-- (Budget.revealed), so every target is a surface id of that zone. Clients never see these
-- tables; the snapshot lists revealed surprises only.
--
-- Money: a negative cost is a saving. A good entry's largest refund stays at or below the cost
-- of the cheapest replace of its target, so the action that reveals it never nets below zero
-- (spec: tests/shared/ZoneSurprises.spec.luau).

export type Entry = {
	id: string,
	target: string, -- surface id that exists in the zone
	good: boolean,
	min: number, -- cost range in whole dollars, multiples of 50; good entries are negative
	max: number,
	label: string, -- headline noun phrase for the reveal notice
}

-- A drawn surprise, the shape Budget and HouseState take.
export type Drawn = { id: string, target: string, cost: number }

export type Rng = { NextNumber: (self: any) -> number }

local STEP = 50
local GOOD_CHANCE = 0.33 -- share of rounds with one good surprise
local TWO_CHANCE = 0.4 -- share of rounds with two surprises

local pools: { [string]: { Entry } } = {
	kitchen = {
		{ id = "mold", target = "wall_K_W", good = false, min = 1000, max = 2000, label = "Mold behind the wall" },
		{ id = "leak", target = "wall_K_S", good = false, min = 600, max = 1400, label = "Leak in the sink wall" },
		{
			id = "wiring",
			target = "wall_K_N",
			good = false,
			min = 800,
			max = 1600,
			label = "Old wiring behind the cabinets",
		},
		{
			id = "hardwood",
			target = "floor_kitchen",
			good = true,
			min = -650,
			max = -300,
			label = "Hardwood under the vinyl",
		},
	},
	living = {
		{
			id = "hardwood",
			target = "floor_living",
			good = true,
			min = -700,
			max = -350,
			label = "Hardwood under the carpet",
		},
		{
			id = "joist",
			target = "floor_entry",
			good = false,
			min = 700,
			max = 1500,
			label = "Cracked joist under the entry floor",
		},
		{
			id = "stain",
			target = "wall_L_S",
			good = false,
			min = 500,
			max = 1200,
			label = "Water stain behind the window wall",
		},
		{
			id = "trim",
			target = "wall_L_W",
			good = true,
			min = -250,
			max = -100,
			label = "Solid oak trim worth keeping",
		},
	},
	bath = {
		{ id = "subfloor", target = "floor_bath", good = false, min = 600, max = 1400, label = "Rotten subfloor" },
		{ id = "leak", target = "wall_B_N", good = false, min = 700, max = 1500, label = "Leak in the tub wall" },
		{ id = "mold", target = "wall_B_S", good = false, min = 600, max = 1300, label = "Mold behind the vanity" },
		{
			id = "tile",
			target = "floor_bath",
			good = true,
			min = -200,
			max = -100,
			label = "Original tile under the vinyl",
		},
	},
}

local ZoneSurprises = {}

-- Every possible entry for a zone (read only by specs and the notice lookup). Unknown zones
-- have none.
function ZoneSurprises.pool(zoneId: string): { Entry }
	return pools[zoneId] or {}
end

function ZoneSurprises.entry(zoneId: string, id: string): Entry?
	for _, e in ZoneSurprises.pool(zoneId) do
		if e.id == id then
			return e
		end
	end
	return nil
end

local function pick(list: { Entry }, rng: Rng): Entry
	return list[math.min(#list, 1 + math.floor(rng:NextNumber() * #list))]
end

local function cost(e: Entry, rng: Rng): number
	local steps = math.floor((e.max - e.min) / STEP)
	return e.min + math.min(steps, math.floor(rng:NextNumber() * (steps + 1))) * STEP
end

-- Draw 1 or 2 surprises for a round, at most one per target. About GOOD_CHANCE of rounds carry
-- one good entry; the rest are bad. Deterministic for a given rng sequence; uses NextNumber
-- only. Zones with no pool draw nothing.
function ZoneSurprises.draw(zoneId: string, rng: Rng): { Drawn }
	local good: { Entry } = {}
	local bad: { Entry } = {}
	for _, e in ZoneSurprises.pool(zoneId) do
		table.insert(if e.good then good else bad, e)
	end
	local wantGood = rng:NextNumber() < GOOD_CHANCE
	local count = if rng:NextNumber() < TWO_CHANCE then 2 else 1
	local chosen: { Entry } = {}
	local used: { [string]: boolean } = {}
	local function take(list: { Entry }, r: Rng)
		local open: { Entry } = {}
		for _, e in list do
			if not used[e.target] then
				table.insert(open, e)
			end
		end
		if #open == 0 then
			return
		end
		local e = pick(open, r)
		used[e.target] = true
		table.insert(chosen, e)
	end
	if wantGood and #good > 0 then
		take(good, rng)
	end
	while #chosen < count do
		local before = #chosen
		take(bad, rng)
		if #chosen == before then
			break
		end
	end
	local out: { Drawn } = {}
	for _, e in chosen do
		table.insert(out, { id = e.id, target = e.target, cost = cost(e, rng) })
	end
	return out
end

return ZoneSurprises
