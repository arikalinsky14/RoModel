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
		-- start from the flush centre of a K_N placement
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
	t.test("rotateOffWall by 6 and 12 leaves K_N unsnapped and inside", function()
		local TestZone = require("../../src/shared/zones/TestZone")
		local Grid = require("../../src/shared/placement/Grid")
		local fp = { x = 0.9, z = 0.58 }
		local function fpOf(id: string): { x: number, z: number }?
			return if id == "c90" then fp else nil
		end
		local p: any = { id = "p1", itemId = "c90", swatch = 1, cellX = 20, cellZ = 10, rot = 0, wall = "K_N" }
		local c = Grid.center(p, fp, TestZone) :: any
		p.cellX, p.cellZ = Grid.snap(c)
		for _, d in { 6, 12 } do
			local out = PlaceMath.rotateOffWall(TestZone, fpOf, {}, p, d)
			t.ok(out ~= nil, "rotates by " .. d)
			if out then
				t.eq(out.wall, nil)
				t.eq(out.rot, PlaceMath.stepRot(0, d))
				t.eq(Grid.check(TestZone, fpOf, {}, out, nil), "ok")
			end
		end
	end)
	t.test("dragTarget keeps the current wall in a corner", function()
		local TestZone = require("../../src/shared/zones/TestZone")
		local fp = { x = 0.9, z = 0.58 }
		local _, _, _, w1 = PlaceMath.dragTarget(TestZone, { x = 0.2, z = 3.95 }, fp, 0, true, "K_N")
		local _, _, _, w2 = PlaceMath.dragTarget(TestZone, { x = 0.2, z = 3.95 }, fp, 0, true, nil)
		t.eq(w1, "K_N")
		t.eq(w2, "K_W")
	end)
	t.test("dragTarget releases the wall past the 0.1 m hysteresis", function()
		local TestZone = require("../../src/shared/zones/TestZone")
		local fp = { x = 0.9, z = 0.58 }
		-- near the K_W corner but well off K_N: keeping K_N would not be within 0.1 m of K_W
		local _, _, _, w = PlaceMath.dragTarget(TestZone, { x = 0.2, z = 3.65 }, fp, 0, true, "K_N")
		local _, _, _, wFree = PlaceMath.dragTarget(TestZone, { x = 0.2, z = 3.65 }, fp, 0, true, nil)
		t.ok(w ~= nil and wFree ~= nil, "both snap")
		local _, _, _, w2 = PlaceMath.dragTarget(TestZone, { x = 0.05, z = 3.65 }, fp, 0, true, "K_N")
		t.eq(w2, "K_W")
	end)
	t.test("dragTarget with snap suppressed still turns a front facing the wall", function()
		local TestZone = require("../../src/shared/zones/TestZone")
		local Grid = require("../../src/shared/placement/Grid")
		local fp = { x = 0.9, z = 0.58 }
		local a = Grid.wallFace(TestZone, "K_N", "kitchen") :: any
		local z = a.z - 0.2
		local _, _, r, w = PlaceMath.dragTarget(TestZone, { x = 2.7, z = z }, fp, 12, false, nil)
		t.eq(r, 0)
		t.eq(w, "K_N")
		local _, _, r2, w2 = PlaceMath.dragTarget(TestZone, { x = 2.7, z = z }, fp, 0, false, nil)
		t.eq(r2, 0)
		t.eq(w2, nil)
	end)
	t.test("rotateFree never ends with the front flush to a wall", function()
		local TestZone = require("../../src/shared/zones/TestZone")
		local Grid = require("../../src/shared/placement/Grid")
		local fp = { x = 0.6, z = 0.58 }
		local function fpOf(_: string): { x: number, z: number }?
			return fp
		end
		local p: any = { id = "p1", itemId = "c60", swatch = 1, cellX = 10, cellZ = 10, rot = 0, wall = "K_N" }
		local c = Grid.center(p, fp, TestZone) :: any
		p.cellX, p.cellZ = Grid.snap(c)
		local one = PlaceMath.rotateOffWall(TestZone, fpOf, {}, p, 6) :: any
		local two = PlaceMath.rotateFree(TestZone, one, fp, 6)
		t.eq(two.rot, 12)
		t.eq(two.wall, nil)
		t.eq(Grid.check(TestZone, fpOf, {}, two, nil), "ok")
		local ctr = Grid.cellCenter(two.cellX, two.cellZ)
		local a, _, n = Grid.wallFace(TestZone, "K_N", "kitchen")
		if not (a and n) then
			local room = Grid.roomAt(TestZone, ctr) :: any
			a, _, n = Grid.wallFace(TestZone, "K_N", room.id)
		end
		t.ok(a ~= nil and n ~= nil, "face found")
		if a and n then
			local gap = a.x * n.x + a.z * n.z - (ctr.x * n.x + ctr.z * n.z) - fp.z / 2
			t.ok(gap >= 0.45 - 1e-6, "front gap " .. gap)
		end
	end)
	t.test("rotateFree leaves middle and non axis aligned turns in place", function()
		local TestZone = require("../../src/shared/zones/TestZone")
		local fp = { x = 0.6, z = 0.58 }
		local mid: any = { id = "p1", itemId = "c60", swatch = 1, cellX = 18, cellZ = 14, rot = 0 }
		for _, d in { 6, 12, 3 } do
			local out = PlaceMath.rotateFree(TestZone, mid, fp, d)
			t.eq(out.cellX, 18)
			t.eq(out.cellZ, 14)
			t.eq(out.rot, d)
		end
		local near: any = { id = "p1", itemId = "c60", swatch = 1, cellX = 10, cellZ = 18, rot = 9 }
		local out = PlaceMath.rotateFree(TestZone, near, fp, 3)
		t.eq(out.cellX, 10)
		t.eq(out.cellZ, 18)
		t.eq(out.rot, 12 % 24)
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

	local TestZone = require("../../src/shared/zones/TestZone")
	local Grid = require("../../src/shared/placement/Grid")
	local Units = require("../../src/shared/Units")
	local fp06 = { x = 0.6, z = 0.58 }
	local fp09 = { x = 0.9, z = 0.58 }
	local function fpFor(fp: { x: number, z: number }): (string) -> { x: number, z: number }?
		return function(_: string)
			return fp
		end
	end
	local function drag(x: number, z: number, fp: { x: number, z: number }, rot: number, snap: boolean)
		local cx, cz, r, w = PlaceMath.dragTarget(TestZone, { x = x, z = z }, fp, rot, snap)
		local cand: any = { id = "g", itemId = "i", swatch = 1, cellX = cx, cellZ = cz, rot = r, wall = w }
		local reason = Grid.check(TestZone, fpFor(fp), {}, cand, nil)
		return cx, cz, r, w, reason
	end

	t.test("dragTarget keeps a kitchen middle point free", function()
		local cx, cz, r, w, reason = drag(2.7, 2.1, fp06, 0, true)
		t.eq(w, nil)
		t.eq(r, 0)
		t.eq(cx, 18)
		t.eq(cz, 14)
		t.eq(reason, "ok")
	end)
	t.test("dragTarget snaps to K_W with rot 18 from rot 0", function()
		local _, _, r, w, reason = drag(0.1, 2.0, fp06, 0, true)
		t.eq(w, "K_W")
		t.eq(r, 18)
		t.eq(reason, "ok")
	end)
	t.test("dragTarget snaps a point inside the K_N wall to K_N", function()
		local _, _, r, w, reason = drag(3, 4.3, fp06, 9, true)
		t.eq(w, "K_N")
		t.eq(r, 0)
		t.eq(reason, "ok")
	end)
	t.test("dragTarget in the doorway gap picks a room and stays in bounds", function()
		local _, _, _, _, reason = drag(5.47, 1.0, fp06, 0, true)
		t.eq(reason, "ok")
		_, _, _, _, reason = drag(5.47, 1.0, fp06, 0, false)
		t.eq(reason, "ok")
		_, _, _, _, reason = drag(5.47, 2.1, fp09, 3, true)
		t.eq(reason, "ok")
	end)
	t.test("dragTarget near a corner picks the nearer face and keeps the span", function()
		local cx, cz, r, w, reason = drag(0.2, 0.5, fp09, 0, true)
		t.eq(w, "K_W")
		t.eq(r, 18)
		t.eq(reason, "ok")
		t.ok(cz * Units.GRID - 0.45 >= -1e-6, "span stays in the face")
		cx, cz, r, w, reason = drag(0.5, 0.2, fp09, 0, true)
		t.eq(w, "K_S")
		t.eq(r, 12)
		t.eq(reason, "ok")
		t.ok(cx * Units.GRID - 0.45 >= -1e-6, "span stays in the face")
	end)
	t.test("dragTarget snaps to KD_1 from both sides", function()
		local _, _, r, w, reason = drag(5.2, 0.8, fp06, 0, true)
		t.eq(w, "KD_1")
		t.eq(r, 6)
		t.eq(reason, "ok")
		_, _, r, w, reason = drag(5.75, 0.8, fp06, 0, true)
		t.eq(w, "KD_1")
		t.eq(r, 18)
		t.eq(reason, "ok")
	end)
	t.test("dragTarget in the doorway span does not jump to a face end", function()
		for _, x in { 5.2, 5.47 } do
			local _, _, r, w, reason = drag(x, 2.1, fp06, 0, true)
			t.eq(w, nil)
			t.eq(r, 0)
			t.eq(reason, "ok")
		end
		local _, _, r, w, reason = drag(5.2, 1.6, fp06, 0, true)
		t.eq(w, "KD_1")
		t.eq(r, 6)
		t.eq(reason, "ok")
		_, _, _, w, reason = drag(-0.05, -0.05, fp06, 0, true)
		t.ok(w ~= nil, "corner still snaps")
		t.eq(reason, "ok")
	end)
	t.test("dragTarget beyond the reach stays free", function()
		local _, _, r, w, reason = drag(1.5, 2.1, fp06, 5, true)
		t.eq(w, nil)
		t.eq(r, 5)
		t.eq(reason, "ok")
	end)
	t.test("dragTarget clamps a free ghost inside the room for rot 0, 6 and 3", function()
		for _, rot in { 0, 6, 3 } do
			for _, pt in { { 0.0, 0.0 }, { 5.4, 4.2 }, { 9, 9 }, { -3, 2 }, { 7.0, 4.0 } } do
				-- a front facing a wall within 0.1 m still snaps (task 45), so w is not checked
				local _, _, _, _, reason = drag(pt[1], pt[2], fp09, rot, false)
				t.eq(reason, "ok")
			end
		end
	end)
	t.test("dragTarget allowSnap false never snaps", function()
		local _, _, r, w = drag(0.1, 2.0, fp06, 0, false)
		t.eq(w, nil)
		t.eq(r, 0)
	end)
	t.test("dragTarget results always pass Grid.check", function()
		for _, snap in { true, false } do
			for _, rot in { 0, 3, 6, 12, 18 } do
				for x = -1, 11, 0.37 do
					for z = -1, 5, 0.41 do
						local _, _, _, _, reason = drag(x, z, fp09, rot, snap)
						t.eq(reason, "ok", `x={x} z={z} rot={rot}`)
					end
				end
			end
		end
	end)

	-- Phase 4 task 5
	t.test("wallTarget snaps a wall item to the nearest face from far away", function()
		local fp = { x = 0.6, z = 0.34 }
		-- the room centre is well over 0.35 m from every wall; the floor drag would not snap
		local cx, cz, r, w = PlaceMath.wallTarget(TestZone, { x = 2.7, z = 3.0 }, fp, nil)
		t.eq(w, "K_N")
		t.eq(r, 0)
		local cand: any = { id = "g", itemId = "g", swatch = 1, cellX = cx, cellZ = cz, rot = r, wall = w }
		t.eq((Grid.check(TestZone, function(_: string)
			return fp
		end, {}, cand, nil)), "ok")
		local _, _, r2, w2 = PlaceMath.wallTarget(TestZone, { x = 0.3, z = 2.0 }, fp, nil)
		t.eq(w2, "K_W")
		t.eq(r2, 18)
	end)

	t.test("surfaceTarget picks the host under the point and keeps decor inside its top", function()
		local Recipe = require("../../src/shared/furniture/Recipe")
		local table1: any = { id = "t1", itemId = "table_dining6", swatch = 1, cellX = 20, cellZ = 14, rot = 0 }
		local chair: any = { id = "c1", itemId = "chair_dining", swatch = 1, cellX = 40, cellZ = 14, rot = 0 }
		local decor: any = { id = "d", itemId = "plant_pothos", swatch = 1, cellX = 0, cellZ = 0, rot = 0 }
		local list = { table1, chair }
		local cx, cz, host =
			PlaceMath.surfaceTarget(TestZone, Recipe.footprintOf, Recipe.mountInfo, list, decor, { x = 3.1, z = 2.1 })
		t.eq(host, "t1")
		decor.cellX, decor.cellZ, decor.surface = cx, cz, host
		t.eq((Grid.check(TestZone, Recipe.footprintOf, list, decor, nil, Recipe.mountInfo)), "ok")
		-- a point over the table's end is clamped back onto it
		local ex, ez, h2 = PlaceMath.surfaceTarget(
			TestZone,
			Recipe.footprintOf,
			Recipe.mountInfo,
			list,
			decor,
			{ x = 3.0 + 1.1, z = 2.1 }
		)
		t.eq(h2, "t1")
		decor.cellX, decor.cellZ = ex, ez
		t.eq((Grid.check(TestZone, Recipe.footprintOf, list, decor, nil, Recipe.mountInfo)), "ok")
		-- over a chair (no top) or empty floor: no host
		local _, _, none =
			PlaceMath.surfaceTarget(TestZone, Recipe.footprintOf, Recipe.mountInfo, list, decor, { x = 6.0, z = 2.1 })
		t.eq(none, nil)
	end)

	t.test("rotateOffWall follows the server mount rules", function()
		local Recipe = require("../../src/shared/furniture/Recipe")
		local function at(id: string, itemId: string, cx: number, cz: number, wall: string?): any
			return { id = id, itemId = itemId, swatch = 1, cellX = cx, cellZ = cz, rot = 0, wall = wall }
		end
		-- a sofa on a rug
		local rug, sofa = at("p1", "rug_rect", 20, 14), at("p2", "sofa_track", 20, 14)
		t.ok(PlaceMath.rotateOffWall(TestZone, Recipe.footprintOf, { rug, sofa }, sofa) ~= nil, "sofa on rug")
		-- a rug under a table
		local tbl = at("p2", "table_dining6", 20, 14)
		t.ok(PlaceMath.rotateOffWall(TestZone, Recipe.footprintOf, { rug, tbl }, rug) ~= nil, "rug under table")
		-- a base cabinet under a wall cabinet
		local base, wallCab = at("p1", "cab_base60_shaker", 24, 26, "K_N"), at("p2", "cab_wall60_shaker", 24, 26, "K_N")
		local out = PlaceMath.rotateOffWall(TestZone, Recipe.footprintOf, { base, wallCab }, base)
		t.ok(out ~= nil, "base under wall cabinet")
	end)
end
