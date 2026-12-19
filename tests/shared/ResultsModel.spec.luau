--!strict
local T = require("../T")
local ResultsModel = require("../../src/shared/ui/ResultsModel")
local Types = require("../../src/shared/Types")

local function row(slot: number, rank: number, stars: number, points: { number }): Types.ResultRow
	local lines: { Types.ReceiptLineLite } = {}
	local final = 0
	for _, p in points do
		table.insert(lines, { kind = "Design", points = p })
		final += p
	end
	return {
		slot = slot,
		name = "P" .. slot,
		stars = stars,
		votes = 5,
		rank = rank,
		receipt = { lines = lines, final = final },
	}
end

local function four(): { Types.ResultRow }
	return {
		row(1, 1, 4.2, { 800, 100, -20 }),
		row(2, 2, 3.8, { 700, 50 }),
		row(3, 3, 2.1, { 400, -30, -30 }),
		row(4, 4, 1.5, { 200, -100 }),
	}
end

local function find(m: ResultsModel.Model, slot: number): ResultsModel.RowView
	for _, r in m.rows do
		if r.slot == slot then
			return r
		end
	end
	error("missing slot")
end

return function(t: T.Api)
	t.test("stars start at 3.0 and end exactly on the adjusted value", function()
		local m0 = ResultsModel.build(four(), 40, 0)
		t.eq(find(m0, 1).stars, 3)
		t.eq(find(m0, 4).stars, 3)
		local m3 = ResultsModel.build(four(), 40, 3)
		t.near(find(m3, 1).stars, 3.6, 0.001)
		local m6 = ResultsModel.build(four(), 40, 6)
		t.eq(find(m6, 1).stars, 4.2)
		t.eq(find(m6, 4).stars, 1.5)
		t.eq(find(m6, 3).stars, 2.1)
	end)

	t.test("order follows shown stars and changes when values cross", function()
		local rows = { row(1, 1, 4, { 1 }), row(2, 2, 2, { 1 }) }
		local early = ResultsModel.build(rows, 40, 0.5)
		-- both near 3: the lower-ranked row has dipped below, the higher one is above
		t.eq(early.rows[1].slot, 1)
		local flipped = { row(1, 2, 2, { 1 }), row(2, 1, 4, { 1 }) }
		local m = ResultsModel.build(flipped, 40, 0.5)
		t.eq(m.rows[1].slot, 2)
		-- a row that ends lower but starts higher cannot exist (all start at 3), so crossing is
		-- between rows moving in opposite directions: 3.0 -> 4 passes nothing; check a mid tick
		local a = row(1, 1, 3.5, { 1 })
		local b = row(2, 2, 3.4, { 1 })
		local mid = ResultsModel.build({ b, a }, 40, 3)
		t.eq(mid.rows[1].slot, 1)
	end)

	t.test("rank order once act 2 starts", function()
		local m = ResultsModel.build(four(), 40, 9)
		t.eq(m.act, 2)
		for i, r in m.rows do
			t.eq(r.rank, i)
		end
	end)

	t.test("receipts open last place first, one row at a time", function()
		local rows = four()
		local tm = ResultsModel.timings(40, 4)
		local first = ResultsModel.build(rows, 40, tm.act1End + 0.1)
		t.ok(find(first, 4).current)
		t.ok(not find(first, 3).opened)
		local second = ResultsModel.build(rows, 40, tm.act1End + tm.rowSeconds + 0.1)
		t.ok(find(second, 4).done)
		t.ok(find(second, 3).current)
		t.ok(not find(second, 2).opened)
		t.ok(not find(second, 1).opened)
		-- only one current row at any time
		for s = 0, 40 do
			local n = 0
			for _, r in ResultsModel.build(rows, 40, s).rows do
				if r.current then
					n += 1
				end
			end
			t.ok(n <= 1)
		end
	end)

	t.test("lines appear in order and sum to the final once open", function()
		local rows = four()
		local tm = ResultsModel.timings(40, 4)
		local prev = 0
		for i = 0, 100 do
			local e = tm.act1End + tm.rowSeconds * i / 100 * 1
			local r = find(ResultsModel.build(rows, 40, e), 4)
			t.ok(#r.lines >= prev)
			prev = #r.lines
		end
		for _, r in ResultsModel.build(rows, 40, 40).rows do
			t.eq(#r.lines, r.linesTotal)
			local sum = 0
			for _, l in r.lines do
				sum += l.points
			end
			t.eq(sum, r.points)
		end
	end)

	t.test("podium starts after the last receipt", function()
		local rows = four()
		local tm = ResultsModel.timings(40, 4)
		local before = ResultsModel.build(rows, 40, tm.act2End - 0.01)
		t.ok(not before.podium)
		local m = ResultsModel.build(rows, 40, tm.act2End)
		t.ok(m.podium)
		t.eq(m.act, 3)
		t.eq(find(m, 1).podium, 1)
		t.eq(find(m, 3).podium, 3)
		t.eq(find(m, 4).podium, nil)
	end)

	t.test("one row", function()
		local rows = { row(5, 1, 4.0, { 500, 20 }) }
		t.eq(ResultsModel.build(rows, 40, 0).rows[1].stars, 3)
		t.eq(ResultsModel.build(rows, 40, 7).rows[1].stars, 4)
		local m = ResultsModel.build(rows, 12, 12)
		t.ok(m.podium)
		t.eq(m.rows[1].points, 520)
		t.eq(m.rows[1].podium, 1)
	end)

	t.test("eight rows fit both lengths", function()
		local rows: { Types.ResultRow } = {}
		for i = 1, 8 do
			table.insert(rows, row(i, i, 5 - i * 0.4, { 100, -i }))
		end
		for _, len in { 40, 12 } do
			local tm = ResultsModel.timings(len, 8)
			t.ok(tm.act2End < len, "podium time left")
			t.ok(tm.tickEnd <= tm.act1End)
			local end_ = ResultsModel.build(rows, len, len)
			t.ok(end_.podium)
			for _, r in end_.rows do
				t.ok(r.done)
				t.eq(r.points, 100 - r.rank)
			end
		end
	end)

	t.test("fast length scales the acts", function()
		local n = ResultsModel.timings(40, 4)
		local f = ResultsModel.timings(12, 4)
		t.near(f.tickEnd, n.tickEnd * 12 / 40, 0.001)
		t.near(f.act1End, 8 * 12 / 40, 0.001)
		local m = ResultsModel.build(four(), 12, f.tickEnd)
		t.eq(find(m, 1).stars, 4.2)
	end)

	t.test("twelve rows still leave podium time", function()
		local tm = ResultsModel.timings(40, 12)
		t.ok(tm.act2End <= 37.01)
	end)

	t.test("empty rows", function()
		local m = ResultsModel.build({}, 40, 10)
		t.eq(#m.rows, 0)
	end)

	t.test("missed label names the find", function()
		t.eq(ResultsModel.missedLabel("hardwood"), "Missed: Hardwood")
		t.eq(ResultsModel.missedLabel("found_oak"), "Missed: Found oak")
	end)
end
