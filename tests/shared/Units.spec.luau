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
	t.test("cell centre and corner", function()
		local cx, cz = Units.cellCentre(2, 4)
		t.near(cx, 0.375)
		t.near(cz, 0.675)
		local x, z = Units.cellCorner(2, 4)
		t.near(x, 0.3)
		t.near(z, 0.6)
	end)
	t.test("cellAt inverts cellCentre and floors", function()
		for _, c in { { 0, 0 }, { 3, 7 }, { 100, 59 } } do
			local px, pz = Units.cellCentre(c[1], c[2])
			local x, z = Units.cellAt(px, pz)
			t.eq(x, c[1])
			t.eq(z, c[2])
		end
		local x, z = Units.cellAt(-0.01, 0.149)
		t.eq(x, -1)
		t.eq(z, 0)
	end)
	t.test("cell key round trip", function()
		for _, c in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 4095, 0 }, { 4095, 4095 }, { 17, 63 } } do
			local x, z = Units.keyCell(Units.cellKey(c[1], c[2]))
			t.eq(x, c[1])
			t.eq(z, c[2])
		end
		t.eq(Units.cellKey(3, 2), 2 * Units.KEY_STRIDE + 3)
	end)
	t.test("cell keys are unique", function()
		local seen: { [number]: boolean } = {}
		for x = 0, 20 do
			for z = 0, 20 do
				local k = Units.cellKey(x, z)
				t.eq(seen[k], nil)
				seen[k] = true
			end
		end
	end)
	t.test("cellKey rejects bad cells", function()
		t.eq((pcall(Units.cellKey, 0.5, 1)), false)
		t.eq((pcall(Units.cellKey, -1, 1)), false)
		t.eq((pcall(Units.cellKey, 4096, 1)), false)
		t.eq((pcall(Units.cellKey, 1, -1)), false)
	end)
	t.test("neighbours", function()
		local n = Units.neighbours(5, 5)
		t.eq(#n, 4)
		t.eq(n[1].x, 4)
		t.eq(n[2].x, 6)
		t.eq(n[3].z, 4)
		t.eq(n[4].z, 6)
	end)
end
