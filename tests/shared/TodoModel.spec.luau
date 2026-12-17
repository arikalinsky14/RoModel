--!strict
local T = require("../T")
local Budget = require("../../src/shared/reno/Budget")
local TestZone = require("../../src/shared/zones/TestZone")
local Types = require("../../src/shared/Types")
local TodoModel = require("../../src/shared/ui/TodoModel")

local function statuses(done: boolean): { Types.FixStatus }
	local out: { Types.FixStatus } = {}
	for _, f in TestZone.fixes or {} do
		table.insert(out, { id = f.id, done = done })
	end
	return out
end

return function(t: T.Api)
	t.test("one row per fix left, all positive, no design line or base", function()
		local m = TodoModel.build(TestZone, 9000, 9000, statuses(false))
		t.eq(#m.rows, #(TestZone.fixes or {}))
		for _, r in m.rows do
			t.ok(r.points > 0, "points to earn")
			t.ok(r.points < 800, "never the base")
		end
	end)
	t.test("header equals the sum of rows", function()
		local fixes = statuses(false)
		fixes[2].done = true
		local m = TodoModel.build(TestZone, 9000, 9000, fixes)
		local sum = 0
		for _, r in m.rows do
			sum += r.points
		end
		t.eq(m.header, sum)
		t.eq(#m.rows, #fixes - 1)
	end)
	t.test("row values are the receipt's whole numbers, absolute", function()
		local fixes = statuses(false)
		local m = TodoModel.build(TestZone, 9000, 9000, fixes)
		local receipt = Budget.draftReceipt(TestZone, 9000, 9000, fixes)
		local k = 0
		for _, line in receipt.lines do
			if line.kind == "UnfixedFix" then
				k += 1
				t.eq(m.rows[k].points, -line.points)
			end
		end
	end)
	t.test("all done gives no rows and +0", function()
		local m = TodoModel.build(TestZone, 9000, 9000, statuses(true))
		t.eq(#m.rows, 0)
		t.eq(m.header, 0)
	end)
	t.test("budget tag: nil in grace, negative over, positive under", function()
		t.eq(TodoModel.build(TestZone, 9000, 9000, statuses(true)).tag, nil)
		local over = TodoModel.build(TestZone, 9900, 9000, statuses(true)).tag
		t.ok(over ~= nil and over < 0, "over")
		local under = TodoModel.build(TestZone, 6000, 9000, statuses(true)).tag
		t.ok(under ~= nil and under > 0, "under")
	end)
	t.test("values react to the spend shown", function()
		local a = TodoModel.build(TestZone, 9000, 9000, statuses(false)).header
		local b = TodoModel.build(TestZone, 12000, 9000, statuses(false)).header
		t.ok(a ~= b)
	end)
	t.test("fixing one fix drops the header by exactly that row, others unchanged", function()
		local fixes = statuses(false)
		local before = TodoModel.build(TestZone, 9900, 9000, fixes)
		for idx = 1, #fixes do
			local after = statuses(false)
			after[idx].done = true
			local m = TodoModel.build(TestZone, 9900, 9000, after)
			local gone = before.rows[idx]
			t.eq(m.header, before.header - gone.points)
			local byId: { [string]: number } = {}
			for _, r in m.rows do
				byId[r.id] = r.points
			end
			for _, r in before.rows do
				if r.id ~= gone.id then
					t.eq(byId[r.id], r.points)
				end
			end
		end
	end)
end
