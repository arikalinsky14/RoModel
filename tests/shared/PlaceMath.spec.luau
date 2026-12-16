--!strict
local T = require("../T")
local PlaceMath = require("../../src/shared/placement/PlaceMath")

return function(t: T.Api)
	t.test("rotateOffWall steps a wide cabinet off K_N and KD_1", function()
		local TestZone = require("../../src/shared/zones/TestZone")
		local function fpOf(id: string): { x: number, z: number }?
			return if id == "c90" then { x = 0.9, z = 0.58 } else nil
		end
		local function mk(cx: number, cz: number, rot: number, wall: string): any
			return { id = "p1", itemId = "c90", swatch = 1, cellX = cx, cellZ = cz, rot = rot, wall = wall }
		end
		-- K_N: back face z = 4.2 - 0.12 ... flush centre from Grid.center
		local Grid = require("../../src/shared/placement/Grid")
		local p = mk(20, 10, 0, "K_N")
		local c = Grid.center(p, { x = 0.9, z = 0.58 }, TestZone) :: any
		p.cellX, p.cellZ = Grid.snap(c)
		local out = PlaceMath.rotateOffWall(TestZone, fpOf, { p }, p)
		t.ok(out ~= nil, "K_N rotates")
		if out then
			t.eq(out.wall, nil)
			t.eq(out.rot, 6)
		end
		local q = mk(20, 3, 6, "KD_1")
		local c2 = Grid.center(q, { x = 0.9, z = 0.58 }, TestZone)
		if c2 then
			q.cellX, q.cellZ = Grid.snap(c2)
		end
		local out2 = PlaceMath.rotateOffWall(TestZone, fpOf, { q }, q)
		t.ok(out2 ~= nil, "KD_1 rotates")
		-- an unknown item cannot rotate
		t.eq(
			PlaceMath.rotateOffWall(
				TestZone,
				fpOf,
				{},
				{ id = "x", itemId = "zz", swatch = 1, cellX = 1, cellZ = 1, rot = 0 }
			),
			nil
		)
	end)
	local square = { { x = 0, z = 0 }, { x = 1, z = 0 }, { x = 1, z = 1 }, { x = 0, z = 1 } }
	t.test("insideGrown", function()
		t.ok(PlaceMath.insideGrown({ x = 0.5, z = 0.5 }, square, 0))
		t.ok(not PlaceMath.insideGrown({ x = 1.1, z = 0.5 }, square, 0))
		t.ok(PlaceMath.insideGrown({ x = 1.1, z = 0.5 }, square, 0.15))
		t.ok(not PlaceMath.insideGrown({ x = 1.2, z = 0.5 }, square, 0.15))
		t.ok(not PlaceMath.insideGrown({ x = 1.15, z = 1.15 }, square, 0.15))
		t.ok(not PlaceMath.insideGrown({ x = 0, z = 0 }, {}, 1))
	end)
	t.test("nudgeAxis yaw 0 looks along +Z", function()
		-- forward (0, 1), right (-1, 0), screen down is -Z
		local x, z = PlaceMath.nudgeAxis(0, -1, 0, 1)
		t.eq(x, 0)
		t.eq(z, 1)
		x, z = PlaceMath.nudgeAxis(1, 0, 0, 1)
		t.eq(x, -1)
		t.eq(z, 0)
		x, z = PlaceMath.nudgeAxis(0, 1, 0, 1)
		t.eq(z, -1)
	end)
	t.test("nudgeAxis is perpendicular and stable at diagonal yaws", function()
		for _, yaw in { 45, 135, 225, 315 } do
			for _, e in { -1e-6, 0, 1e-6 } do
				local a = math.rad(yaw + e)
				local fx, fz = math.sin(a), math.cos(a)
				local ux, uz = PlaceMath.nudgeAxis(0, -1, fx, fz)
				local rx, rz = PlaceMath.nudgeAxis(1, 0, fx, fz)
				t.eq(math.abs(ux) + math.abs(uz), 1)
				t.eq(ux * rx + uz * rz, 0)
				local bx, bz = PlaceMath.nudgeAxis(0, -1, math.sin(math.rad(yaw)), math.cos(math.rad(yaw)))
				t.eq(ux, bx)
				t.eq(uz, bz)
			end
		end
	end)
	t.test("nudgeAxis yaw 80 and 100", function()
		local a = math.rad(80)
		local x, z = PlaceMath.nudgeAxis(0, -1, math.sin(a), math.cos(a))
		t.eq(x, 1)
		t.eq(z, 0)
		x, z = PlaceMath.nudgeAxis(1, 0, math.sin(a), math.cos(a))
		t.eq(x, 0)
		t.eq(z, 1)
	end)
	t.test("stepRot wraps", function()
		t.eq(PlaceMath.stepRot(20, 6), 2)
		t.eq(PlaceMath.stepRot(0, -1), 23)
		t.eq(PlaceMath.stepRot(5, 1), 6)
	end)

	t.test("wallSnap distance threshold", function()
		local TestZone = require("../../src/shared/zones/TestZone")
		local fp = { x = 0.6, z = 0.58 }
		-- back edge at z = cz + 0.29; K_N face at 4.2
		local id, rot = PlaceMath.wallSnap({ x = 3, z = 4.2 - 0.29 - 0.24 }, 0, fp, TestZone)
		t.eq(id, "K_N")
		t.eq(rot, 0)
		id, rot = PlaceMath.wallSnap({ x = 3, z = 4.2 - 0.29 - 0.26 }, 0, fp, TestZone)
		t.eq(id, nil)
		t.eq(rot, 0)
	end)
	t.test("wallSnap rotation window uses circular distance", function()
		local TestZone = require("../../src/shared/zones/TestZone")
		local fp = { x = 0.6, z = 0.58 }
		local c = { x = 3, z = 4.2 - 0.29 }
		t.eq((PlaceMath.wallSnap(c, 3, fp, TestZone)), "K_N")
		t.eq((PlaceMath.wallSnap(c, 21, fp, TestZone)), "K_N")
		local id, rot = PlaceMath.wallSnap(c, 4, fp, TestZone)
		t.eq(id, nil)
		t.eq(rot, 4)
		t.eq((PlaceMath.wallSnap(c, 20, fp, TestZone)), nil)
	end)
	t.test("wallSnap picks the nearest wall in a corner", function()
		local TestZone = require("../../src/shared/zones/TestZone")
		local fp = { x = 0.6, z = 0.58 }
		-- rot 21 is 3 steps from K_N (0) and 3 from K_W (18), and 9 from K_S (12)
		local id, rot = PlaceMath.wallSnap({ x = 0.29 + 0.1, z = 4.2 - 0.5 }, 21, fp, TestZone)
		t.eq(id, "K_W")
		t.eq(rot, 18)
		id, rot = PlaceMath.wallSnap({ x = 0.9, z = 4.2 - 0.29 - 0.02 }, 21, fp, TestZone)
		t.eq(id, "K_N")
		t.eq(rot, 0)
	end)
	t.test("wallSnap uses the item's side of an interior wall", function()
		local TestZone = require("../../src/shared/zones/TestZone")
		local fp = { x = 0.6, z = 0.58 }
		local id, rot = PlaceMath.wallSnap({ x = 5.4 - 0.29, z = 0.5 }, 6, fp, TestZone)
		t.eq(id, "KD_1")
		t.eq(rot, 6)
		id, rot = PlaceMath.wallSnap({ x = 5.55 + 0.29, z = 0.5 }, 18, fp, TestZone)
		t.eq(id, "KD_1")
		t.eq(rot, 18)
		-- beside the doorway the span leaves the segment
		t.eq((PlaceMath.wallSnap({ x = 5.4 - 0.29, z = 1.5 }, 6, fp, TestZone)), nil)
	end)
end
