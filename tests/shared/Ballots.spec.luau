--!strict
local T = require("../T")
local Ballots = require("../../src/shared/round/Ballots")
local Scoring = require("../../src/shared/Scoring")

local show = { slot = 2, startsAt = 10, afterAt = 13, unlockAt = 15, endsAt = 25 }

local function info(spent: number, unfixed: { string }?)
	return { name = "n", bot = false, spent = spent, budget = 100, unfixed = unfixed or {} }
end

return function(t: T.Api)
	t.test("accepts a valid vote and re-vote replaces", function()
		local b = Ballots.new()
		t.eq(b:vote(1, 1, show, 15, 2, 4), "ok")
		t.eq(b:vote(1, 1, show, 20, 2, 2), "ok")
		t.eq(b:counted({ 1, 2 })[1][2], 2)
	end)

	t.test("rejects bad types, NaN, inf, non-integers and range", function()
		local b = Ballots.new()
		local nan = 0 / 0
		for _, bad in { "2", nan, math.huge, -math.huge, true } do
			t.eq(b:vote(1, 1, show, 20, bad, 3), "bad_args")
			t.eq(b:vote(1, 1, show, 20, 2, bad), "bad_args")
		end
		for _, bad in { 2.5, 0, 6, -1 } do
			t.eq(b:vote(1, 1, show, 20, 2, bad), "bad_args")
		end
		t.eq(b:vote(1, 1, show, 20, nil, 3), "bad_args")
		t.eq(b:vote(1, 1, show, 20, 2, nil), "bad_args")
	end)

	t.test("check order is pinned", function()
		local b = Ballots.new()
		-- types before phase
		t.eq(b:vote(1, 1, nil, 20, "x", 3), "bad_args")
		t.eq(b:vote(1, 1, show, 0, 2, 2.5), "bad_args")
		-- phase before slot equality
		t.eq(b:vote(1, 1, nil, 20, 2, 3), "wrong_phase")
		t.eq(b:vote(1, 1, show, 14, 3, 3), "wrong_phase")
		-- slot equality before own house
		t.eq(b:vote(2, 2, show, 20, 3, 3), "bad_args")
		t.eq(b:vote(2, 2, show, 20, 2, 3), "own_house")
	end)

	t.test("timing window is unlockAt inclusive to endsAt exclusive", function()
		local b = Ballots.new()
		t.eq(b:vote(1, 1, show, 14.99, 2, 3), "wrong_phase")
		t.eq(b:vote(1, 1, show, 15, 2, 3), "ok")
		t.eq(b:vote(1, 1, show, 25, 2, 3), "wrong_phase")
	end)

	t.test("spectator votes on any house and drop removes", function()
		local b = Ballots.new()
		t.eq(b:vote(-7, nil, show, 20, 2, 5), "ok")
		t.ok(b:counted({ 2 })[-7] ~= nil)
		b:drop(-7)
		t.eq(next(b:counted({ 2 })), nil)
	end)

	t.test("dry-run exploit: one rival rated 1, others skipped, is not counted", function()
		local b = Ballots.new()
		local s = { slot = 2, startsAt = 0, afterAt = 1, unlockAt = 2, endsAt = 9 }
		t.eq(b:vote(1, 1, s, 5, 2, 1), "ok")
		t.eq(next(b:counted({ 1, 2, 3 })), nil)
	end)

	t.test("owner ballot complete without own slot; spectator needs every house", function()
		local b = Ballots.new()
		local function rate(key: number, own: number?, slot: number, stars: number)
			b:vote(key, own, { slot = slot, startsAt = 0, afterAt = 1, unlockAt = 2, endsAt = 9 }, 5, slot, stars)
		end
		rate(1, 1, 2, 4)
		rate(1, 1, 3, 2)
		rate(-5, nil, 2, 4)
		rate(-5, nil, 3, 2)
		local c = b:counted({ 1, 2, 3 })
		t.ok(c[1] ~= nil, "owner counted")
		t.eq(c[-5], nil, "spectator missing house 1")
		rate(-5, nil, 1, 5)
		t.ok(b:counted({ 1, 2, 3 })[-5] ~= nil)
	end)

	t.test("flat voter is ignored in stars and votes", function()
		local counted = { [-1] = { [1] = 5, [2] = 5 }, [-2] = { [1] = 4, [2] = 2 } }
		local rows = Ballots.results({ 1, 2 }, counted, { [1] = info(100), [2] = info(100) })
		local r1 = rows[1].slot == 1 and rows[1] or rows[2]
		t.eq(r1.votes, 1)
		t.near(r1.stars, math.floor((9 + 4) / 4 * 10 + 0.5) / 10, 1e-9)
	end)

	t.test("house with no votes gets 3.0 and zero votes", function()
		local rows = Ballots.results({ 1 }, {}, { [1] = info(100) })
		t.eq(rows[1].stars, 3.0)
		t.eq(rows[1].votes, 0)
		t.eq(rows[1].receipt.lines[1].points, 600)
	end)

	t.test("skips slots without a houses entry", function()
		local rows = Ballots.results({ 1, 2 }, {}, { [2] = info(100) })
		t.eq(#rows, 1)
		t.eq(rows[1].slot, 2)
	end)

	t.test("rank ties: final, then stars, then lower spend, then slot", function()
		-- all unvoted: stars equal, final equal when spend equal (on budget)
		local rows = Ballots.results({ 3, 1, 2 }, {}, { [1] = info(100), [2] = info(100), [3] = info(100) })
		t.eq(rows[1].slot, 1)
		t.eq(rows[2].slot, 2)
		t.eq(rows[3].slot, 3)
		t.eq(rows[3].rank, 3)
		-- under budget by a hair: both 600 points? lower spend wins when final ties
		local r2 = Ballots.results({ 1, 2 }, {}, { [1] = info(99.9), [2] = info(99.8) })
		t.eq(r2[1].receipt.final, r2[2].receipt.final)
		t.eq(r2[1].slot, 2)
		-- stars break a final tie: higher stars, but lower final dominates
		local counted = { [-1] = { [1] = 5, [2] = 1 } }
		local r3 = Ballots.results({ 1, 2 }, counted, { [1] = info(100), [2] = info(100) })
		t.eq(r3[1].slot, 1)
		t.eq(r3[1].rank, 1)
	end)

	t.test("worked receipt round-trips through rows", function()
		local counted: Scoring.Ballots = {}
		for i = 1, 17 do
			counted[-i] = { [1] = if i <= 2 then 4 else 5, [2] = 1 }
		end
		local rows = Ballots.results({ 1, 2 }, counted, { [1] = info(120, { "leak" }), [2] = info(100) })
		local r = rows[1].slot == 1 and rows[1] or rows[2]
		t.eq(r.stars, 4.6)
		t.eq(r.votes, 17)
		local rc = Scoring.buildReceipt(83 / 17 * 0 + (9 + 83) / 20, 120, 100, { "leak" })
		t.eq(r.receipt.final, rc.final)
		t.eq(#r.receipt.lines, #rc.lines)
		t.eq(r.receipt.lines[1].points, 920)
		t.eq(r.receipt.lines[2].kind, "OverBudget")
		t.eq(r.receipt.lines[2].percent, 20)
		t.eq(r.receipt.lines[3].kind, "UnfixedFix")
		t.eq(r.receipt.lines[3].fixId, "leak")
	end)
end
