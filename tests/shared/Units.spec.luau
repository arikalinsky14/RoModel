--!strict
local T = require("../T")
local Units = require("../../src/shared/Units")

return function(t: T.Api)
	t.test("constants", function()
		t.eq(Units.METERS_PER_STUD, 0.28)
		t.eq(Units.GRID, 0.15)
		t.eq(Units.ROT_STEP_DEG * Units.ROT_STEPS, 360)
	end)
	t.test("toStuds", function()
		t.eq(Units.toStuds(0.28), 1)
		t.near(Units.toStuds(0.28), 1)
		t.near(Units.toStuds(0), 0)
		t.near(Units.toStuds(2.8), 10)
	end)
	t.test("toMeters", function()
		t.near(Units.toMeters(1), 0.28)
		t.near(Units.toMeters(10), 2.8)
	end)
	t.test("round trip", function()
		for _, m in { 0, 0.15, 0.6, 2.4, 5.4, -1.3 } do
			t.near(Units.toMeters(Units.toStuds(m)), m)
		end
		for _, s in { 0, 1, 7.5, 400 } do
			t.near(Units.toStuds(Units.toMeters(s)), s)
		end
	end)
end
