--!strict
local T = require("../T")
local RoundBrief = require("../../src/shared/round/RoundBrief")
local Zones = require("../../src/shared/zones/Zones")

local function fake(values: { number })
	local i = 0
	return {
		NextNumber = function(_self: any): number
			i += 1
			return values[i] or 0
		end,
	}
end

-- small deterministic generator (Lune has no Random)
local function seeded(seed: number)
	local x = seed * 7919 % 2147483647
	return {
		NextNumber = function(_self: any): number
			x = (x * 48271) % 2147483647
			return x / 2147483647
		end,
	}
end

local function tierAt(r: number): string
	return RoundBrief.draw(9000, fake({ r, 0.5, 0, 0, 0 })).tier
end

return function(t: T.Api)
	t.test("tier thresholds", function()
		t.eq(tierAt(0.0), "tight")
		t.eq(tierAt(0.2999), "tight")
		t.eq(tierAt(0.30), "standard")
		t.eq(tierAt(0.7999), "standard")
		t.eq(tierAt(0.80), "generous")
		t.eq(tierAt(0.9999), "generous")
	end)

	t.test("jitter extremes", function()
		t.eq(RoundBrief.draw(9000, fake({ 0, 0, 0, 0, 0 })).budget, 7000)
		t.eq(RoundBrief.draw(9000, fake({ 0.9, 1, 0, 0, 0 })).budget, 12000)
		t.eq(RoundBrief.draw(9000, fake({ 0.5, 0.5, 0, 0, 0 })).budget, 9000)
	end)

	t.test("rounds half up at x250", function()
		t.eq(RoundBrief.draw(9250, fake({ 0.5, 0.5, 0, 0, 0 })).budget, 9500)
		t.eq(RoundBrief.draw(9249, fake({ 0.5, 0.5, 0, 0, 0 })).budget, 9000)
	end)

	t.test("draw order picks client and two different styles", function()
		local b = RoundBrief.draw(9000, fake({ 0.5, 0.5, 0.999, 0, 0 }))
		t.eq(b.client, RoundBrief.CLIENTS[#RoundBrief.CLIENTS].id)
		t.eq(b.style[1], RoundBrief.STYLES[1].id)
		t.eq(b.style[2], RoundBrief.STYLES[2].id)
	end)

	t.test("styles always differ and budget is a positive multiple of 500", function()
		local n = #RoundBrief.STYLES
		for a = 0, n - 1 do
			for b = 0, n - 2 do
				local br = RoundBrief.draw(9000, fake({ 0.5, 0.5, 0, (a + 0.5) / n, (b + 0.5) / (n - 1) }))
				t.ok(br.style[1] ~= br.style[2])
			end
		end
		for i = 0, 99 do
			for _, tr in { 0, 0.5, 0.9 } do
				local br = RoundBrief.draw(7300, fake({ tr, i / 100, i / 100, i / 100, i / 100 }))
				t.ok(br.budget > 0 and br.budget % 500 == 0)
			end
		end
	end)

	t.test("lists are big enough and have no em dash", function()
		t.ok(#RoundBrief.CLIENTS >= 5)
		t.ok(#RoundBrief.STYLES >= 8)
		local all = {}
		for _, e in RoundBrief.CLIENTS do
			table.insert(all, e.id .. e.text)
		end
		for _, e in RoundBrief.STYLES do
			table.insert(all, e.id .. e.text)
		end
		for _, w in RoundBrief.TIER_WORD do
			table.insert(all, w)
		end
		for _, s in all do
			t.ok(not string.find(s, utf8.char(8212)))
		end
		t.eq(RoundBrief.TIER_WORD.tight, "Tight")
	end)

	local function refOf(id: string): number
		return Zones.get(id :: any).reference
	end

	t.test("drawRound picks only available zones, deterministic per seed", function()
		local avail = Zones.available()
		t.ok(#avail >= 1)
		for seed = 1, 50 do
			local a = RoundBrief.drawRound(seeded(seed), avail, refOf :: any)
			local b = RoundBrief.drawRound(seeded(seed), avail, refOf :: any)
			t.ok(table.find(avail, a.zone) ~= nil)
			t.eq(a.zone, b.zone)
			t.eq(a.budget, b.budget)
			t.eq(a.client, b.client)
		end
	end)

	t.test("the real zone draw reaches all three zones", function()
		local seen: { [string]: boolean } = {}
		for seed = 1, 60 do
			seen[RoundBrief.drawRound(seeded(seed), Zones.available(), function(id)
				return Zones.get(id).reference
			end).zone] =
				true
		end
		t.ok(seen.kitchen and seen.living and seen.bath)
	end)

	t.test("drawZone reaches every id of a longer list and stays inside it", function()
		local list: { any } = { "kitchen", "living", "bath" }
		local seen: { [string]: boolean } = {}
		for seed = 1, 60 do
			local z = RoundBrief.drawZone(seeded(seed), list)
			t.ok(table.find(list, z) ~= nil)
			seen[z] = true
		end
		t.ok(seen.kitchen and seen.living and seen.bath)
		t.eq(RoundBrief.drawZone(fake({ 0.999 }), { "kitchen" }), "kitchen")
		t.eq(RoundBrief.drawZone(fake({ 0.999 }), list), "bath")
	end)

	t.test("drawRound uses the drawn zone's reference cost", function()
		local b = RoundBrief.drawRound(fake({ 0, 0.5, 0.5, 0, 0, 0 }), { "kitchen", "bath" }, function(id)
			return if id == "bath" then 5000 else 9000
		end)
		t.eq(b.zone, "kitchen")
		t.eq(b.budget, 9000)
		local c = RoundBrief.drawRound(fake({ 0.9, 0.5, 0.5, 0, 0, 0 }), { "kitchen", "bath" }, function(id)
			return if id == "bath" then 5000 else 9000
		end)
		t.eq(c.zone, "bath")
		t.eq(c.budget, 5000)
	end)

	t.test("the scope draw is spread evenly over kitchen, living and bath", function()
		local counts: { [string]: number } = { kitchen = 0, living = 0, bath = 0 }
		local n = 600
		local rng = seeded(4242)
		for _ = 1, n do
			local scope = RoundBrief.drawScope(rng, Zones.available())
			t.ok(counts[scope] ~= nil, "unknown scope " .. tostring(scope))
			counts[scope] += 1
		end
		for id, c in counts do
			-- a third each, within 20 percent of the mean
			t.ok(c >= n / 3 * 0.8 and c <= n / 3 * 1.2, id .. " drawn " .. c)
		end
	end)

	t.test("the brief carries the drawn scope as its zone and the scope's reference budget", function()
		for seed = 1, 30 do
			local b = RoundBrief.drawRound(seeded(seed), Zones.available(), refOf :: any)
			local ref = refOf(b.zone)
			t.ok(b.budget >= 500 and b.budget <= ref * 1.25 * 1.05 + 250, b.zone .. " budget " .. b.budget)
		end
	end)
end
