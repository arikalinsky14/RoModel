--!strict
local T = require("../T")
local VoteBarModel = require("../../src/shared/ui/VoteBarModel")

local show = {
	{ slot = 3, startsAt = 100, afterAt = 103, unlockAt = 105, endsAt = 115 },
	{ slot = 0, startsAt = 115, afterAt = 118, unlockAt = 120, endsAt = 130 },
	{ slot = 2, startsAt = 130, afterAt = 133, unlockAt = 135, endsAt = 145 },
}

return function(t: T.Api)
	t.test("empty tour has no model", function()
		t.eq(VoteBarModel.build({}, 1, 5, {}), nil)
	end)

	t.test("a house whose plot is gone is never active", function()
		local gone = function(slot: number): boolean
			return slot == 3
		end
		local m = VoteBarModel.build(show, 1, 110, {}, gone) :: VoteBarModel.Model
		t.eq(m.unlocked, true)
		t.eq(m.active, false)
		local other = VoteBarModel.build(show, 1, 125, {}, gone) :: VoteBarModel.Model
		t.eq(other.active, true)
	end)

	t.test("dimmed and inactive before unlock", function()
		local m = VoteBarModel.build(show, 1, 104.9, {}) :: VoteBarModel.Model
		t.eq(m.slot, 3)
		t.eq(m.unlocked, false)
		t.eq(m.active, false)
	end)

	t.test("active from the unlock time", function()
		local m = VoteBarModel.build(show, 1, 105, {}) :: VoteBarModel.Model
		t.eq(m.unlocked, true)
		t.eq(m.active, true)
	end)

	t.test("own house is never active and shows no stars", function()
		local m = VoteBarModel.build(show, 3, 110, { [3] = 4 }) :: VoteBarModel.Model
		t.eq(m.own, true)
		t.eq(m.unlocked, true)
		t.eq(m.active, false)
		t.eq(m.lit, 0)
	end)

	t.test("the pick fills stars up to it, per house", function()
		local picks = { [3] = 4, [0] = 2 }
		local m = VoteBarModel.build(show, 1, 110, picks) :: VoteBarModel.Model
		t.eq(m.lit, 4)
		t.ok(VoteBarModel.isLit(m, 4))
		t.ok(not VoteBarModel.isLit(m, 5))
		local m2 = VoteBarModel.build(show, 1, 125, picks) :: VoteBarModel.Model
		t.eq(m2.slot, 0)
		t.eq(m2.lit, 2)
	end)

	t.test("a house with no pick lights nothing and bad picks clamp", function()
		t.eq((VoteBarModel.build(show, 1, 137, {}) :: VoteBarModel.Model).lit, 0)
		t.eq((VoteBarModel.build(show, 1, 110, { [3] = 9 }) :: VoteBarModel.Model).lit, 5)
	end)

	t.test("dots follow the tour position", function()
		local m = VoteBarModel.build(show, 1, 125, {}) :: VoteBarModel.Model
		t.eq(m.dots, {
			{ slot = 3, state = "past" },
			{ slot = 0, state = "current" },
			{ slot = 2, state = "ahead" },
		})
	end)

	t.test("before the tour starts the first house is current and locked", function()
		local m = VoteBarModel.build(show, 1, 50, {}) :: VoteBarModel.Model
		t.eq(m.index, 1)
		t.eq(m.active, false)
	end)
end
