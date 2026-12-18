--!strict
-- Phase 4 task 5: wall, surface and rug mounts through HouseState on the real kitchen geometry.
local T = require("../T")
local HouseState = require("../../src/shared/house/HouseState")
local Recipe = require("../../src/shared/furniture/Recipe")
local Types = require("../../src/shared/Types")
local TestZone = require("../fixtures/TestZone")

local BASE = "cab_base60_shaker"
local WALL = "cab_wall60_shaker"
local TABLE = "table_dining6"
local PLANT = "plant_pothos"

local function empty()
	return HouseState.new(TestZone)
end

local function find(s: HouseState.State, id: string): Types.Placement
	return s:get(id) :: Types.Placement
end

return function(t: T.Api)
	-- wall
	t.test("a wall item needs a wall", function()
		local s = empty()
		t.eq(s:place(WALL, 1, 24, 26, 0, nil).reason, "bad_args")
		t.eq(s:place(WALL, 1, 24, 26, 0, "K_N").reason, "ok")
	end)

	t.test("a wall cabinet hangs over a base cabinet, both orders", function()
		local s = empty()
		t.eq(s:place(BASE, 1, 24, 26, 0, "K_N").ok, true)
		t.eq(s:place(WALL, 1, 24, 26, 0, "K_N").ok, true)
		local s2 = empty()
		t.eq(s2:place(WALL, 1, 24, 26, 0, "K_N").ok, true)
		t.eq(s2:place(BASE, 1, 24, 26, 0, "K_N").ok, true)
	end)

	t.test("wall items touch but do not overlap on one wall", function()
		local s = empty()
		t.eq(s:place(WALL, 1, 24, 26, 0, "K_N").ok, true)
		t.eq(s:place(WALL, 1, 28, 26, 0, "K_N").ok, true) -- 0.6 apart: edges touch
		local r = s:place(WALL, 1, 32, 26, 0, "K_N")
		t.eq(r.ok, true)
		t.eq(s:place(WALL, 1, 31, 26, 0, "K_N").reason, "overlap")
	end)

	t.test("wall items at different heights share a span", function()
		local s = empty()
		t.eq(s:place("towel_bar_slim", 1, 24, 26, 0, "K_N").ok, true) -- 1.10 to 1.15
		t.eq(s:place("print_black", 1, 24, 26, 0, "K_N").ok, true) -- from 1.25
		t.eq(s:place("mirror_round", 1, 24, 26, 0, "K_N").reason, "overlap") -- 1.15 to 1.81
	end)

	t.test("a wall item may not run past a wall end", function()
		local s = empty()
		-- K_N ends at x 5.4; a 0.6 item centred at 5.1 spans 4.8 to 5.4
		t.eq(s:place(WALL, 1, 34, 26, 0, "K_N").ok, true)
		t.eq(s:place(WALL, 1, 35, 26, 0, "K_N").reason, "bad_args")
		t.eq(s:place(WALL, 1, 1, 26, 0, "K_N").reason, "bad_args") -- 0.15 centre: spans before x 0
	end)

	t.test("a wall item may not cross the doorway gap", function()
		local s = empty()
		-- KD_1 face runs z 0 to 1.65; the cabinet is 0.6 wide
		t.eq(s:place(WALL, 1, 36, 9, 6, "KD_1").ok, true) -- spans 1.05 to 1.65, touching the end
		t.eq(s:place(WALL, 1, 36, 10, 6, "KD_1").reason, "bad_args") -- 1.2 to 1.8, into the gap
	end)

	t.test("wall item with the wrong facing or a surface is refused", function()
		local s = empty()
		t.eq(s:place(WALL, 1, 20, 26, 12, "K_N").reason, "bad_args")
		t.eq(s:place(WALL, 1, 20, 26, 0, "K_N", nil, "p1").reason, "bad_args")
	end)

	t.test("every wall mount fits under every zone wall", function()
		for _, item in require("../../src/shared/furniture/Catalog").items do
			if item.mount == "wall" then
				local info = Recipe.mountInfo(item.id) :: Types.MountInfo
				t.ok(item.mountHeight ~= nil and item.mountHeight > 0, item.id .. " mountHeight")
				t.ok(info.mountHeight + info.height <= TestZone.wallHeight, item.id .. " height")
			end
		end
	end)

	-- floor
	t.test("floor items ignore wall, rug and surface items", function()
		local s = empty()
		t.eq(s:place("rug_rect", 1, 20, 14, 0).ok, true)
		t.eq(s:place(TABLE, 1, 20, 14, 0).ok, true) -- on the rug
		t.eq(s:place(PLANT, 1, 20, 14, 0, nil, nil, "p2").ok, true)
		t.eq(s:place("floor_lamp_arc", 1, 20, 14, 0).reason, "overlap") -- the table
		local s2 = empty()
		t.eq(s2:place("vanity60_float", 1, 20, 26, 0, "K_N").ok, true)
		t.eq(s2:place(PLANT, 1, 20, 26, 0, nil, nil, "p1").ok, true) -- decor on a wall item's top
		t.eq(s2:place(BASE, 1, 20, 26, 0, "K_N").reason, "overlap") -- under the hanging vanity
		t.eq(s2:place(BASE, 1, 30, 26, 0, "K_N").ok, true)
		t.eq(s2:place(BASE, 1, 30, 26, 0, "K_N").reason, "overlap")
	end)

	-- rug
	t.test("rugs overlap only other rugs", function()
		local s = empty()
		t.eq(s:place(TABLE, 1, 20, 14, 0).ok, true)
		t.eq(s:place("rug_rect", 1, 20, 14, 0).ok, true) -- under the table
		t.eq(s:place("rug_round", 1, 20, 14, 0).reason, "overlap")
		t.eq(s:place("rug_round", 1, 60, 14, 0).reason, "out_of_bounds")
	end)

	-- surface
	local function fits(cx: number): boolean
		local s = empty()
		s:place(TABLE, 1, 20, 14, 0)
		return s:place(PLANT, 1, cx, 14, 0, nil, nil, "p1").ok
	end

	-- the cells along x where the pothos fits on the table centred on cell 20
	local function decorRange(): (number, number)
		local lo, hi = 20, 20
		while fits(hi + 1) do
			hi += 1
		end
		while fits(lo - 1) do
			lo -= 1
		end
		return lo, hi
	end

	t.test("surface decor stays inside the top footprint, edge cells included", function()
		local top = (Recipe.mountInfo(TABLE) :: Types.MountInfo).top :: Types.TopRect
		local pl = Recipe.footprintOf(PLANT) :: Types.Vec2
		local lo, hi = decorRange()
		local reach = (top.sx - pl.x) / 2 -- how far the decor centre may stand from the table centre
		t.ok(hi > 20 and lo < 20)
		t.ok((hi - 20) * 0.15 <= reach + 1e-4, "last cell inside")
		t.ok((hi + 1 - 20) * 0.15 > reach + 1e-4, "next cell out")
		t.ok((20 - lo) * 0.15 <= reach + 1e-4)
		t.ok((20 - lo + 1) * 0.15 > reach + 1e-4)
		local s = empty()
		s:place(TABLE, 1, 20, 14, 0)
		t.eq(s:place(PLANT, 1, hi + 1, 14, 0, nil, nil, "p1").reason, "out_of_bounds")
	end)

	t.test("surface rules refuse bad hosts and bad arguments", function()
		local s = empty()
		s:place(TABLE, 1, 20, 14, 0) -- p1
		s:place("chair_dining", 1, 40, 14, 0) -- p2, no top
		s:place("rug_rect", 1, 20, 6, 0) -- p3
		s:place(PLANT, 1, 20, 14, 0, nil, nil, "p1") -- p4
		t.eq(s:place(PLANT, 1, 20, 14, 0).reason, "bad_args") -- decor with no surface
		t.eq(s:place(PLANT, 1, 20, 14, 0, nil, nil, "p2").reason, "bad_args")
		t.eq(s:place(PLANT, 1, 20, 6, 0, nil, nil, "p3").reason, "bad_args")
		t.eq(s:place(PLANT, 1, 20, 14, 0, nil, nil, "p4").reason, "bad_args") -- decor on decor
		t.eq(s:place(PLANT, 1, 20, 14, 0, nil, nil, "p99").reason, "bad_args")
		t.eq(s:place(PLANT, 1, 20, 14, 0, nil, nil, 5).reason, "bad_args")
		t.eq(s:place(PLANT, 1, 20, 14, 0, nil, nil, 0 / 0).reason, "bad_args")
		t.eq(s:place(PLANT, 1, 20, 14, 0, nil, nil, math.huge).reason, "bad_args")
		t.eq(s:place(PLANT, 1, 20, 14, 0, nil, nil, {}).reason, "bad_args")
		t.eq(s:place(PLANT, 1, 20, 14, 0, "K_N", nil, "p1").reason, "bad_args")
		t.eq(s:place(BASE, 1, 30, 14, 0, nil, nil, "p1").reason, "bad_args") -- a floor item with a surface
		t.eq(#s:snapshot().placements, 4)
	end)

	t.test("decor overlaps only decor on the same surface", function()
		local s = empty()
		s:place(TABLE, 1, 20, 14, 0) -- p1
		t.eq(s:place("books_vase", 1, 20, 14, 0, nil, nil, "p1").ok, true) -- 0.30 x 0.22
		t.eq(s:place(PLANT, 1, 21, 14, 0, nil, nil, "p1").reason, "overlap")
		t.eq(s:place(PLANT, 1, 23, 14, 0, nil, nil, "p1").ok, true) -- clear of the books
		t.eq(find(s, "p3").surface, "p1")
		t.eq(s:snapshot().placements[3].surface, "p1")
	end)

	t.test("decor on a console and a bookshelf (no top piece)", function()
		local s = empty()
		s:place("console_media", 1, 20, 14, 0)
		t.eq(s:place(PLANT, 1, 20, 14, 0, nil, nil, "p1").ok, true)
		s:place("bookshelf_open", 1, 40, 14, 0)
		t.eq(s:place(PLANT, 1, 40, 14, 0, nil, nil, "p3").ok, true)
	end)

	-- carry
	local function seeded()
		local s = empty()
		s:place(TABLE, 1, 20, 14, 0) -- p1
		s:place(PLANT, 1, 20, 14, 0, nil, nil, "p1") -- p2 at the centre
		s:place("books_vase", 1, 22, 14, 0, nil, nil, "p1") -- p3 offset 0.3
		return s
	end

	t.test("moving the host carries the decor", function()
		local s = seeded()
		t.eq(s:move("p1", 30, 20, 0, nil).ok, true)
		t.eq(find(s, "p2").cellX, 30)
		t.eq(find(s, "p2").cellZ, 20)
		t.eq(find(s, "p3").cellX, 32)
		t.eq(find(s, "p3").surface, "p1")
		t.eq(s:undo().ok, true)
		t.eq(find(s, "p1").cellX, 20)
		t.eq(find(s, "p2").cellX, 20)
		t.eq(find(s, "p3").cellX, 22)
		t.eq(s:redo().ok, true)
		t.eq(find(s, "p3").cellX, 32)
	end)

	t.test("turning the host a quarter turn turns the decor with it", function()
		local s = seeded()
		t.eq(s:move("p1", 20, 14, 6, nil).ok, true)
		-- the offset (0.3, 0) turns to (0, -0.3): two cells toward -z
		t.eq(find(s, "p3").cellX, 20)
		t.eq(find(s, "p3").cellZ, 12)
		t.eq(find(s, "p3").rot, 6)
	end)

	t.test("a carry either keeps every decor piece valid or refuses and changes nothing", function()
		local _, hi = decorRange()
		local refused = 0
		for rot = 1, 23 do
			local s = empty()
			s:place(TABLE, 1, 20, 14, 0) -- p1
			s:place(PLANT, 1, hi, 14, 0, nil, nil, "p1") -- p2 at the far end
			local before = s:snapshot()
			local r = s:move("p1", 20, 14, rot, nil)
			if r.ok then
				-- the same decor placed fresh at its new cell must pass the server rules
				local d = find(s, "p2")
				local probe = empty()
				probe:place(TABLE, 1, 20, 14, rot)
				t.eq(probe:place(PLANT, 1, d.cellX, d.cellZ, d.rot, nil, nil, "p1").ok, true, "rot " .. rot)
			else
				refused += 1
				t.eq(r.id, "p2")
				t.eq(s:snapshot().placements, before.placements)
				t.eq(s:snapshot().canUndo, before.canUndo)
			end
		end
	end)

	t.test("removing the host removes its decor in one undo step", function()
		local s = seeded()
		t.eq(s:remove("p1").ok, true)
		t.eq(#s:snapshot().placements, 0)
		t.eq(s:undo().ok, true)
		t.eq(#s:snapshot().placements, 3)
		t.eq(find(s, "p3").surface, "p1")
		t.eq(s:redo().ok, true)
		t.eq(#s:snapshot().placements, 0)
	end)

	t.test("replacing the host moves the decor that fits and drops the rest", function()
		local s = seeded()
		t.eq(s:replace("p1", "table_pedestal", 1, 20, 14, 0).id, "p4")
		t.eq(find(s, "p2").surface, "p4")
		t.eq(find(s, "p3").surface, "p4")
		local s2 = seeded()
		t.eq(s2:replace("p1", "chair_dining", 1, 20, 14, 0).ok, true) -- no top: decor goes
		t.eq(#s2:snapshot().placements, 1)
		t.eq(s2:undo().ok, true)
		t.eq(#s2:snapshot().placements, 3)
	end)

	t.test("decor moves to another host or stays; never to the floor", function()
		local s = seeded()
		s:place("side_table", 1, 40, 14, 0) -- p4
		t.eq(s:move("p2", 40, 14, 0, nil, nil, "p4").ok, true)
		t.eq(find(s, "p2").surface, "p4")
		t.eq(s:move("p2", 40, 14, 0, nil).reason, "bad_args")
		t.eq(s:move("p2", 40, 14, 0, nil, nil, "p4").ok, true)
	end)
end
