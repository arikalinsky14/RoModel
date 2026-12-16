--!strict
local T = require("../T")
local Report = require("../../src/shared/ui/Report")

local defs = {
	{ id = "door", target = "s3", part = 2, icon = "door" },
	{ id = "top", target = "s5", part = 4, icon = "counter" },
	{ id = "floor", target = "floor_dining", icon = "floor" },
	{ id = "stain", target = "wall_K_W", icon = "stain" },
}

return function(t: T.Api)
	t.test("rows follow zone order with one-word labels", function()
		local rows = Report.rows(defs, {})
		t.eq(#rows, 4)
		t.eq(rows[1].label, "Door")
		t.eq(rows[2].label, "Countertop")
		t.eq(rows[3].label, "Floor")
		t.eq(rows[4].label, "Stain")
		t.eq(rows[2].icon, "counter")
		t.eq(Report.doneCount(rows), 0)
	end)
	t.test("ticks come from the snapshot statuses", function()
		local rows = Report.rows(defs, {
			{ id = "door", done = true },
			{ id = "top", done = false },
			{ id = "stain", done = true },
		})
		t.ok(rows[1].done)
		t.ok(not rows[2].done)
		t.ok(not rows[3].done, "missing status is not done")
		t.ok(rows[4].done)
		t.eq(Report.doneCount(rows), 2)
	end)
	t.test("unknown fix id falls back to the icon name", function()
		t.eq(Report.label({ id = "x", target = "y", icon = "window" }), "Window")
	end)
	t.test("reveal plays once, not again after undo and redo", function()
		local seen: { [string]: boolean } = {}
		local mold = { id = "mold", target = "wall_K_W", cost = 1500 }
		t.eq(#Report.takeNew(seen, {}), 0)
		local first = Report.takeNew(seen, { mold })
		t.eq(#first, 1)
		t.eq(first[1].id, "mold")
		t.eq(#Report.takeNew(seen, { mold }), 0, "same snapshot again")
		t.eq(#Report.takeNew(seen, {}), 0, "undo")
		t.eq(#Report.takeNew(seen, { mold }), 0, "redo")
	end)
	t.test("two reveals at once report only the unseen one", function()
		local seen: { [string]: boolean } = { a = true }
		local fresh = Report.takeNew(seen, {
			{ id = "a", target = "wall_A", cost = 1 },
			{ id = "b", target = "wall_B", cost = 2 },
		})
		t.eq(#fresh, 1)
		t.eq(fresh[1].id, "b")
	end)
end
