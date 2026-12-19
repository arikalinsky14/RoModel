--!strict
local T = require("../T")
local RoundMachine = require("../../src/shared/round/RoundMachine")
local RoundTuning = require("../../src/shared/round/RoundTuning")

local function make(lengths: RoundTuning.Lengths?)
	local clock = { t = 100 }
	local m = RoundMachine.new(lengths or RoundTuning.normal, function()
		return clock.t
	end)
	return m, clock
end

local LEAD = RoundTuning.normal.showcaseLead
local FAST_LEAD = RoundTuning.fast.showcaseLead

local function identity(n: number): number
	return n
end

return function(t: T.Api)
	t.test("lobby waits with 0 humans, counts down when one joins", function()
		local m, c = make()
		t.eq(m:tick(0), nil)
		t.eq(m:endsAt(), 0)
		c.t = 110
		t.eq(m:tick(1), nil)
		t.eq(m:endsAt(), 140)
		t.eq(m:phase(), "lobby")
		t.eq(m:round(), 0)
	end)

	t.test("lobby returns to waiting when the last human leaves", function()
		local m, c = make()
		m:tick(2)
		t.eq(m:endsAt(), 130)
		c.t = 120
		m:tick(0)
		t.eq(m:endsAt(), 0)
		c.t = 125
		m:tick(1)
		t.eq(m:endsAt(), 155)
	end)

	t.test("full cycle lobby to lobby, round counts at each brief", function()
		local m, c = make()
		m:tick(1)
		c.t += 30
		t.eq(m:tick(1), "brief")
		t.eq(m:round(), 1)
		t.eq(m:endsAt(), c.t + 12)
		c.t += 12
		t.eq(m:tick(1), "renovate")
		t.eq(m:endsAt(), c.t + 480)
		c.t += 480
		t.eq(m:tick(1), "showcase")
		m:beginShowcase({ 1, 2, 3, 4 }, identity)
		t.eq(m:endsAt(), c.t + LEAD + 60)
		c.t += LEAD + 60
		t.eq(m:tick(1), "results")
		t.eq(m:endsAt(), c.t + 40)
		c.t += 40
		t.eq(m:tick(1), "lobby")
		t.eq(m:endsAt(), 0)
		t.eq(m:tick(1), nil)
		t.eq(m:endsAt(), c.t + 30)
		c.t += 30
		t.eq(m:tick(1), "brief")
		t.eq(m:round(), 2)
	end)

	t.test("tick advances one phase at most, nothing before endsAt", function()
		local m, c = make()
		m:tick(1)
		c.t += 29.9
		t.eq(m:tick(1), nil)
		c.t += 10000
		t.eq(m:tick(1), "brief")
		t.eq(m:phase(), "brief")
	end)

	t.test("phases after the lobby run out with 0 humans", function()
		local m, c = make()
		m:tick(1)
		c.t += 30
		m:tick(1)
		c.t += 12
		t.eq(m:tick(0), "renovate")
		c.t += 480
		t.eq(m:tick(0), "showcase")
		m:beginShowcase({ 1 }, identity)
		c.t += LEAD + 15
		t.eq(m:tick(0), "results")
		c.t += 40
		t.eq(m:tick(0), "lobby")
		t.eq(m:tick(0), nil)
		t.eq(m:endsAt(), 0)
	end)

	local function toShowcase(m: any, c: { t: number })
		m:tick(1)
		c.t += 30
		m:tick(1)
		c.t += 12
		m:tick(1)
		c.t += 480
		t.eq(m:tick(1), "showcase")
	end

	t.test("showcase schedule exact values and length", function()
		local m, c = make()
		toShowcase(m, c)
		local start = c.t
		local show = m:beginShowcase({ 5, 6, 7 }, identity)
		t.eq(#show, 3)
		t.eq(m:endsAt(), start + LEAD + 45)
		t.eq(show[2], {
			slot = 6,
			startsAt = start + LEAD + 15,
			afterAt = start + LEAD + 18,
			unlockAt = start + LEAD + 20,
			endsAt = start + LEAD + 30,
		})
		t.eq(m:currentShow(start + LEAD).slot, 5)
		t.eq((m:currentShow(start + LEAD + 15) :: any).startsAt, start + LEAD + 15)
		t.eq((m:currentShow(start + LEAD + 15) :: any).slot, 6)
		t.eq((m:currentShow(start + LEAD + 14.999) :: any).slot, 5)
		t.eq((m:currentShow(start + LEAD + 20) :: any).unlockAt, start + LEAD + 20)
		t.eq(m:currentShow(start + LEAD + 45), nil)
		t.eq(m:currentShow(start + LEAD - 1), nil)
	end)

	t.test("a showcase with no houses has no lead", function()
		local m, c = make()
		toShowcase(m, c)
		local start = c.t
		t.eq(#m:beginShowcase({}, identity), 0)
		t.eq(m:endsAt(), start)
	end)

	t.test("shuffle is Fisher-Yates and does not mutate input", function()
		local m, c = make()
		toShowcase(m, c)
		local slots = { 1, 2, 3, 4 }
		local calls = {}
		local show = m:beginShowcase(slots, function(n)
			table.insert(calls, n)
			return 1
		end)
		t.eq(calls, { 4, 3, 2 })
		t.eq(slots, { 1, 2, 3, 4 })
		-- swaps: i=4 with 1 -> 4,2,3,1; i=3 with 1 -> 3,2,4,1; i=2 with 1 -> 2,3,4,1
		t.eq({ show[1].slot, show[2].slot, show[3].slot, show[4].slot }, { 2, 3, 4, 1 })
	end)

	t.test("showcase with 1 house", function()
		local m, c = make()
		toShowcase(m, c)
		local start = c.t
		local show = m:beginShowcase({ 9 }, identity)
		t.eq(#show, 1)
		t.eq(m:endsAt(), start + LEAD + 15)
		t.eq((m:currentShow(start + LEAD + 14.5) :: any).slot, 9)
		t.eq(m:currentShow(start + LEAD + 15), nil)
	end)

	t.test("showcase without beginShowcase ends at once", function()
		local m, c = make()
		toShowcase(m, c)
		t.eq(m:tick(1), "results")
	end)

	t.test("currentShow is nil outside showcase", function()
		local m = make()
		t.eq(m:currentShow(100), nil)
	end)

	t.test("fast lengths", function()
		local m, c = make(RoundTuning.fast)
		m:tick(1)
		t.eq(m:endsAt(), 105)
		c.t += 5
		m:tick(1)
		t.eq(m:endsAt(), c.t + 3)
		c.t += 3
		m:tick(1)
		t.eq(m:endsAt(), c.t + 30)
		c.t += 30
		m:tick(1)
		local start = c.t
		local show = m:beginShowcase({ 1, 2 }, identity)
		t.eq(m:endsAt(), start + FAST_LEAD + 12)
		t.eq(show[1].startsAt, start + FAST_LEAD)
		t.eq(show[1].afterAt, start + FAST_LEAD + 1)
		t.eq(show[1].unlockAt, start + FAST_LEAD + 2)
		t.eq(show[1].endsAt, start + FAST_LEAD + 6)
		c.t += FAST_LEAD + 12
		m:tick(1)
		t.eq(m:endsAt(), c.t + 12)
	end)

	t.test("setLengths applies from the next phase", function()
		local m, c = make()
		m:tick(1)
		m:setLengths(RoundTuning.fast)
		t.eq(m:endsAt(), 130)
		c.t += 30
		m:tick(1)
		t.eq(m:endsAt(), c.t + 3)
	end)
end
