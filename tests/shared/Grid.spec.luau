--!strict
local T = require("../T")
local Grid = require("../../src/shared/placement/Grid")
local Types = require("../../src/shared/Types")
local TestZone = require("../../src/shared/zones/TestZone")

local room: Types.ZoneDef = {
	id = "r",
	size = { x = 5.4, z = 4.2 },
	rooms = { { id = "r", name = "R", min = { x = 0, z = 0 }, size = { x = 5.4, z = 4.2 } } },
	wallHeight = 2.4,
	wallThickness = 0.12,
	interiorThickness = 0.15,
	stubHeight = 0.45,
	walls = {},
}

local function footprintOf(id: string): Types.Vec2?
	if id == "sq" then
		return { x = 0.6, z = 0.6 }
	elseif id == "wide" then
		return { x = 0.9, z = 0.58 }
	end
	return nil
end

local function pl(id: string, item: string, cx: number, cz: number, rot: number): Types.Placement
	return { id = id, itemId = item, swatch = 1, cellX = cx, cellZ = cz, rot = rot }
end

return function(t: T.Api)
	t.test("cellCenter", function()
		t.near(Grid.cellCenter(4, -2).x, 0.6)
		t.near(Grid.cellCenter(4, -2).z, -0.3)
	end)
	t.test("snap at cell edges", function()
		local x, z = Grid.snap({ x = 0.074, z = 0.076 })
		t.eq(x, 0)
		t.eq(z, 1)
		x, z = Grid.snap({ x = 0.2249, z = -0.0749 })
		t.eq(x, 1)
		t.eq(z, 0)
		x, z = Grid.snap({ x = -0.1, z = 1.5 })
		t.eq(x, -1)
		t.eq(z, 10)
	end)
	t.test("rotate quarter turns", function()
		local v = { x = 1, z = 0 }
		local r6 = Grid.rotate(v, 6)
		t.near(r6.x, 0, 1e-9)
		t.near(r6.z, -1, 1e-9)
		local r12 = Grid.rotate(v, 12)
		t.near(r12.x, -1, 1e-9)
		t.near(r12.z, 0, 1e-9)
		local r18 = Grid.rotate(v, 18)
		t.near(r18.x, 0, 1e-9)
		t.near(r18.z, 1, 1e-9)
		local r0 = Grid.rotate(v, 0)
		t.near(r0.x, 1, 1e-9)
	end)
	t.test("rotate one 15 degree step", function()
		local r = Grid.rotate({ x = 1, z = 0 }, 1)
		t.near(r.x, math.cos(math.rad(15)), 1e-9)
		t.near(r.z, -math.sin(math.rad(15)), 1e-9)
		t.near(Grid.angle(6), math.pi / 2, 1e-9)
	end)
	t.test("corners", function()
		local c = Grid.corners({ x = 1, z = 1 }, { x = 0.6, z = 0.4 }, 0)
		t.eq(#c, 4)
		t.near(c[1].x, 0.7)
		t.near(c[1].z, 0.8)
		t.near(c[3].x, 1.3)
		t.near(c[3].z, 1.2)
		local r = Grid.corners({ x = 1, z = 1 }, { x = 0.6, z = 0.4 }, 6)
		local minX, maxX = math.huge, -math.huge
		for _, p in r do
			minX = math.min(minX, p.x)
			maxX = math.max(maxX, p.x)
		end
		t.near(maxX - minX, 0.4, 1e-9)
	end)
	t.test("touching squares do not overlap", function()
		local a = Grid.corners(Grid.cellCenter(10, 10), { x = 0.6, z = 0.6 }, 0)
		local b = Grid.corners(Grid.cellCenter(14, 10), { x = 0.6, z = 0.6 }, 0)
		t.ok(not Grid.overlaps(a, b))
		t.ok(not Grid.overlaps(b, a))
	end)
	t.test("overlap by 1 cm", function()
		local a = Grid.corners({ x = 1, z = 1 }, { x = 0.6, z = 0.6 }, 0)
		local b = Grid.corners({ x = 1.59, z = 1 }, { x = 0.6, z = 0.6 }, 0)
		t.ok(Grid.overlaps(a, b))
		t.ok(Grid.overlaps(b, a))
	end)
	t.test("45 degree item clipping a corner", function()
		local a = Grid.corners({ x = 1, z = 1 }, { x = 0.6, z = 0.6 }, 0)
		-- diamond half-diagonal is 0.424, so its bounding box reaches 1.076
		local hit = Grid.corners({ x = 1.5, z = 1.5 }, { x = 0.6, z = 0.6 }, 3)
		t.ok(Grid.overlaps(a, hit))
		-- bounding boxes overlap here but the shapes do not, so SAT must say no
		local miss = Grid.corners({ x = 1.6, z = 1.6 }, { x = 0.6, z = 0.6 }, 3)
		t.ok(not Grid.overlaps(a, miss))
	end)
	t.test("inBounds", function()
		local ok = Grid.corners(Grid.cellCenter(2, 2), { x = 0.6, z = 0.6 }, 0)
		t.ok(Grid.inBounds(ok, room))
		local flush = Grid.corners({ x = 0.3, z = 0.3 }, { x = 0.6, z = 0.6 }, 0)
		t.ok(Grid.inBounds(flush, room))
		local out = Grid.corners(Grid.cellCenter(1, 2), { x = 0.6, z = 0.6 }, 0)
		t.ok(not Grid.inBounds(out, room))
		local far = Grid.corners(Grid.cellCenter(36, 10), { x = 0.6, z = 0.6 }, 0)
		t.ok(not Grid.inBounds(far, room))
	end)
	t.test("two-room zone bounds", function()
		local function box(cx: number, cz: number, w: number, d: number): { Types.Vec2 }
			return Grid.corners({ x = cx, z = cz }, { x = w, z = d }, 0)
		end
		t.ok(Grid.inBounds(box(2.7, 2.1, 0.6, 0.6), TestZone), "kitchen")
		t.ok(Grid.inBounds(box(7.65, 2.1, 0.6, 0.6), TestZone), "dining")
		t.ok(not Grid.inBounds(box(5.475, 2.1, 0.6, 0.6), TestZone), "straddles both rooms")
		t.ok(not Grid.inBounds(box(5.475, 2.1, 0.1, 0.6), TestZone), "inside the gap")
		-- flush to every room edge
		t.ok(Grid.inBounds(box(0.3, 0.3, 0.6, 0.6), TestZone), "kitchen SW")
		t.ok(Grid.inBounds(box(5.1, 3.9, 0.6, 0.6), TestZone), "kitchen NE")
		t.ok(Grid.inBounds(box(5.85, 0.3, 0.6, 0.6), TestZone), "dining SW")
		t.ok(Grid.inBounds(box(9.45, 3.9, 0.6, 0.6), TestZone), "dining NE")
		t.ok(not Grid.inBounds(box(9.9, 2.1, 0.6, 0.6), TestZone), "past the east wall")
		t.ok(not Grid.inBounds({}, TestZone), "no corners")
	end)
	t.test("roomAt", function()
		local k = Grid.roomAt(TestZone, { x = 1, z = 1 })
		t.ok(k ~= nil and k.id == "kitchen")
		local d = Grid.roomAt(TestZone, { x = 8, z = 2 })
		t.ok(d ~= nil and d.id == "dining")
		t.eq(Grid.roomAt(TestZone, { x = 5.475, z = 2 }), nil, "gap")
		t.eq(Grid.roomAt(TestZone, { x = -1, z = 2 }), nil, "outside")
		t.eq(Grid.roomAt(TestZone, { x = 2, z = 5 }), nil, "outside north")
		local edge = Grid.roomAt(TestZone, { x = 5.4, z = 2 })
		t.ok(edge ~= nil and edge.id == "kitchen", "kitchen edge")
	end)
	t.test("check", function()
		local existing = { pl("p1", "sq", 10, 10, 0) }
		local r, id = Grid.check(room, footprintOf, existing, pl("", "sq", 20, 10, 0), nil)
		t.eq(r, "ok")
		t.eq(id, nil)
		r, id = Grid.check(room, footprintOf, existing, pl("", "sq", 14, 10, 0), nil)
		t.eq(r, "ok", "touching")
		r, id = Grid.check(room, footprintOf, existing, pl("", "sq", 13, 10, 0), nil)
		t.eq(r, "overlap")
		t.eq(id, "p1")
		r, id = Grid.check(room, footprintOf, existing, pl("", "nope", 20, 10, 0), nil)
		t.eq(r, "unknown_item")
		r = Grid.check(room, footprintOf, existing, pl("", "sq", 1, 10, 0), nil)
		t.eq(r, "out_of_bounds")
		r = Grid.check(room, footprintOf, existing, pl("", "sq", 2, 10, 0), nil)
		t.eq(r, "ok", "flush with wall")
	end)
	t.test("check bad args", function()
		local function bad(c: any)
			local r = Grid.check(room, footprintOf, {}, c, nil)
			t.eq(r, "bad_args")
		end
		bad(pl("", "sq", 0 / 0, 10, 0))
		bad(pl("", "sq", 10, 10, 0 / 0))
		bad(pl("", "sq", 10, 10, math.huge))
		bad(pl("", "sq", math.huge, 10, 0))
		bad({ id = "", itemId = 5, swatch = 1, cellX = 10, cellZ = 10, rot = 0 })
	end)
	t.test("check ignoreId and rotation", function()
		local existing = { pl("p1", "wide", 10, 10, 0) }
		local r = Grid.check(room, footprintOf, existing, pl("p1", "wide", 10, 10, 6), "p1")
		t.eq(r, "ok")
		r = Grid.check(room, footprintOf, existing, pl("p1", "wide", 10, 10, 6), nil)
		t.eq(r, "overlap")
		-- rotated wide item is 0.58 in x, 0.9 in z
		r = Grid.check(room, footprintOf, {}, pl("", "wide", 1, 3, 6), nil)
		t.eq(r, "out_of_bounds")
		r = Grid.check(room, footprintOf, {}, pl("", "wide", 2, 3, 6), nil)
		t.eq(r, "ok")
	end)
	t.test("validArgs", function()
		t.ok(Grid.validArgs(0, 0, 0))
		t.ok(Grid.validArgs(-1000, 1000, 23))
		t.ok(not Grid.validArgs(0 / 0, 0, 0))
		t.ok(not Grid.validArgs(0, 0 / 0, 0))
		t.ok(not Grid.validArgs(1.5, 0, 0))
		t.ok(not Grid.validArgs(0, 0, 0.5))
		t.ok(not Grid.validArgs(1001, 0, 0))
		t.ok(not Grid.validArgs(0, -1001, 0))
		t.ok(not Grid.validArgs(math.huge, 0, 0))
		t.ok(not Grid.validArgs(0, 0, -1))
		t.ok(not Grid.validArgs(0, 0, 24))
		t.ok(not Grid.validArgs("1", 0, 0))
	end)

	local function fpw(id: string): Types.Vec2?
		if id == "c60" then
			return { x = 0.6, z = 0.58 }
		elseif id == "c90" then
			return { x = 0.9, z = 0.58 }
		end
		return nil
	end
	local function wp(id: string, item: string, cx: number, cz: number, rot: number, wall: any): Types.Placement
		return { id = id, itemId = item, swatch = 1, cellX = cx, cellZ = cz, rot = rot, wall = wall }
	end
	t.test("spanInFace", function()
		local fp = { x = 0.6, z = 0.58 }
		local a, b = { x = 0, z = 4 }, { x = 5, z = 4 }
		local n = { x = 0, z = 1 }
		t.ok(Grid.spanInFace({ x = 0.3, z = 3.7 }, fp, a, b, n), "flush at the start")
		t.ok(not Grid.spanInFace({ x = 0.29, z = 3.7 }, fp, a, b, n), "sticks out the start")
		t.ok(Grid.spanInFace({ x = 4.7, z = 3.7 }, fp, a, b, n), "flush at the end")
		t.ok(not Grid.spanInFace({ x = 4.71, z = 3.7 }, fp, a, b, n), "sticks out the end")
		-- x-facing wall runs along z, and the segment may be given in either order
		t.ok(Grid.spanInFace({ x = 5, z = 1 }, fp, { x = 5, z = 3 }, { x = 5, z = 0 }, { x = 1, z = 0 }))
		t.ok(not Grid.spanInFace({ x = 5, z = 2.8 }, fp, { x = 5, z = 3 }, { x = 5, z = 0 }, { x = 1, z = 0 }))
	end)
	t.test("facingRot for all four normals", function()
		t.eq(Grid.facingRot({ x = 0, z = 1 }), 0)
		t.eq(Grid.facingRot({ x = 0, z = -1 }), 12)
		t.eq(Grid.facingRot({ x = 1, z = 0 }), 6)
		t.eq(Grid.facingRot({ x = -1, z = 0 }), 18)
		t.fails(function()
			Grid.facingRot({ x = 0.7, z = 0.7 })
		end)
	end)
	t.test("wallFace sides", function()
		local a, b, n = Grid.wallFace(TestZone, "KD_1", "kitchen")
		t.near((a :: Types.Vec2).x, 5.4)
		t.eq((n :: Types.Vec2).x, 1)
		a, b, n = Grid.wallFace(TestZone, "KD_1", "dining")
		t.near((a :: Types.Vec2).x, 5.55)
		t.near((b :: Types.Vec2).z, 1.65)
		t.eq((n :: Types.Vec2).x, -1)
		t.eq(Grid.wallFace(TestZone, "K_N", "dining"), nil)
		t.eq(Grid.wallFace(TestZone, "nope", "kitchen"), nil)
	end)
	t.test("center flush to K_N and K_W", function()
		local c = Grid.center(wp("a", "c60", 20, 0, 0, "K_N"), { x = 0.6, z = 0.58 }, TestZone) :: Types.Vec2
		t.near(c.z, 3.91)
		t.near(c.x, 3.0)
		c = Grid.center(wp("a", "c90", 0, 20, 18, "K_W"), { x = 0.9, z = 0.58 }, TestZone) :: Types.Vec2
		t.near(c.x, 0.29)
		t.near(c.z, 3.0)
		t.eq(Grid.center(wp("a", "c60", 20, 0, 0, "zzz"), { x = 0.6, z = 0.58 }, TestZone), nil)
		local plain = Grid.center(wp("a", "c60", 20, 4, 3, nil), { x = 0.6, z = 0.58 }, TestZone) :: Types.Vec2
		t.near(plain.x, 3.0)
		t.near(plain.z, 0.6)
	end)
	t.test("KD_1 from kitchen and dining", function()
		local k = Grid.center(wp("a", "c60", 20, 10, 6, "KD_1"), { x = 0.6, z = 0.58 }, TestZone) :: Types.Vec2
		t.near(k.x, 5.4 - 0.29)
		local d = Grid.center(wp("a", "c60", 40, 10, 18, "KD_1"), { x = 0.6, z = 0.58 }, TestZone) :: Types.Vec2
		t.near(d.x, 5.55 + 0.29)
		-- the kitchen face is at x 5.4, so the 0.6 item at z 0.3 spans 0 to 0.6 and passes
		t.eq((Grid.check(TestZone, fpw, {}, wp("a", "c60", 34, 2, 6, "KD_1"), nil)), "ok")
		t.eq((Grid.check(TestZone, fpw, {}, wp("a", "c60", 39, 2, 18, "KD_1"), nil)), "ok")
	end)
	t.test("flush cabinets side by side touch and pass", function()
		local list = { wp("a", "c60", 20, 26, 0, "K_N") }
		t.eq((Grid.check(TestZone, fpw, list, wp("b", "c90", 25, 26, 0, "K_N"), nil)), "ok")
		list = { wp("a", "c60", 20, 26, 0, "K_N") }
		t.eq((Grid.check(TestZone, fpw, list, wp("b", "c90", 22, 26, 0, "K_N"), nil)), "overlap")
	end)
	t.test("wall placements reject bad input", function()
		local function r(p: Types.Placement): string
			return (Grid.check(TestZone, fpw, {}, p, nil))
		end
		t.eq(r(wp("a", "c60", 20, 26, 12, "K_N")), "bad_args")
		t.eq(r(wp("a", "c60", 20, 26, 0, "ZZZ")), "bad_args")
		t.eq(r(wp("a", "c60", 20, 26, 0, 5)), "bad_args")
		t.eq(r(wp("a", "c60", 20, 26, 0, 0 / 0)), "bad_args")
		t.eq(r(wp("a", "c60", 20, 26, 0, math.huge)), "bad_args")
		t.eq(r(wp("a", "c60", 20, 26, 0, "")), "bad_args")
		t.eq(r(wp("a", "c60", 0 / 0, 26, 0, "K_N")), "bad_args")
		-- cell centre in the gap between rooms
		t.eq(r(wp("a", "c60", 36, 2, 6, "KD_1")), "ok") -- 5.4 is kitchen
		t.eq(r(wp("a", "c60", 36, 26, 0, "D_N")), "out_of_bounds") -- kitchen cell, dining wall
	end)
	t.test("span crossing the doorway gap is rejected", function()
		-- KD_1 runs z 0 to 1.65; a 0.9 item centred at z 1.35 spans 0.9 to 1.8
		t.eq((Grid.check(TestZone, fpw, {}, wp("a", "c90", 34, 9, 6, "KD_1"), nil)), "bad_args")
		-- KD_2 runs z 2.55 to 4.2; centred at 2.7 spans 2.25 to 3.15
		t.eq((Grid.check(TestZone, fpw, {}, wp("a", "c90", 34, 18, 6, "KD_2"), nil)), "bad_args")
		t.eq((Grid.check(TestZone, fpw, {}, wp("a", "c90", 34, 22, 6, "KD_2"), nil)), "ok")
	end)
end
