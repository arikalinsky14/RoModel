--!strict
-- Phase 4 task 5, ported in phase 5 task 7 from the TestZone fixture to the kitchen scope of
-- House1994: wall, surface and rug mounts through HouseState on the real house. The kitchen scope
-- holds the kitchen (x 8.85 to 14.25 m) and the dining room (x 4.5 to 8.7 m, z 4.35 to 8.55 m).
-- Coordinates: the north exterior wall is run "ex_n_kitchen" (cellZ 55, window at cells 73 to 81,
-- wall from cell 59 to 96); the dining room floor is the free area for the floor and surface
-- specs, with the table at (TX, TZ).
local T = require("../T")
local HouseState = require("../../src/shared/house/HouseState")
local Recipe = require("../../src/shared/furniture/Recipe")
local Types = require("../../src/shared/Types")
local Zones = require("../../src/shared/zones/Zones")

local BASE = "cab_base60_shaker"
local WALL = "cab_wall60_shaker"
local TABLE = "table_dining6"
local PLANT = "plant_pothos"

local KITCHEN = Zones.get("kitchen")
local NORTH = "ex_n_kitchen"
local NZ = 55 -- cellZ of items on the north wall
local TX, TZ = 44, 43 -- the dining table cell, near the middle of the dining room

local function empty()
	return HouseState.new(KITCHEN, nil, nil, Zones.house)
end

local function find(s: HouseState.State, id: string): Types.Placement
	return s:get(id) :: Types.Placement
end

return function(t: T.Api)
	-- wall
	t.test("a wall item needs a wall", function()
		local s = empty()
		t.eq(s:place(WALL, 1, 83, NZ, 0, nil).reason, "bad_args")
		t.eq(s:place(WALL, 1, 83, NZ, 0, NORTH).reason, "ok")
	end)

	t.test("a wall cabinet hangs over a base cabinet, both orders", function()
		local s = empty()
		t.eq(s:place(BASE, 1, 83, NZ, 0, NORTH).ok, true)
		t.eq(s:place(WALL, 1, 83, NZ, 0, NORTH).ok, true)
		local s2 = empty()
		t.eq(s2:place(WALL, 1, 83, NZ, 0, NORTH).ok, true)
		t.eq(s2:place(BASE, 1, 83, NZ, 0, NORTH).ok, true)
	end)

	t.test("wall items touch but do not overlap on one wall", function()
		local s = empty()
		-- east of the window (it ends at cell 81), 0.6 m apart: edges touch
		t.eq(s:place(WALL, 1, 83, NZ, 0, NORTH).ok, true)
		t.eq(s:place(WALL, 1, 87, NZ, 0, NORTH).ok, true)
		local r = s:place(WALL, 1, 91, NZ, 0, NORTH)
		t.eq(r.ok, true)
		t.eq(s:place(WALL, 1, 90, NZ, 0, NORTH).reason, "overlap")
	end)

	t.test("wall items at different heights share a span", function()
		local s = empty()
		t.eq(s:place("towel_bar_slim", 1, 83, NZ, 0, NORTH).ok, true) -- 1.10 to 1.15
		t.eq(s:place("print_black", 1, 83, NZ, 0, NORTH).ok, true) -- from 1.25
		t.eq(s:place("mirror_round", 1, 83, NZ, 0, NORTH).reason, "overlap") -- 1.15 to 1.81
	end)

	t.test("a wall item may not run past a wall end", function()
		local s = empty()
		-- the north wall ends at x 14.4 (cell 96) and begins at x 8.85 (cell 59); the kitchen floor
		-- ends first at x 14.25, so cell 93 is the last that fits (touching the room edge), 94 is
		-- past the room (out_of_bounds) and 95 runs past the wall end (bad_args)
		t.eq(s:place(WALL, 1, 93, NZ, 0, NORTH).ok, true)
		t.eq(s:place(WALL, 1, 94, NZ, 0, NORTH).reason, "out_of_bounds")
		t.eq(s:place(WALL, 1, 95, NZ, 0, NORTH).reason, "bad_args")
		t.eq(s:place(WALL, 1, 60, NZ, 0, NORTH).reason, "bad_args") -- spans past the west end
		t.eq(s:place(WALL, 1, 61, NZ, 0, NORTH).ok, true) -- cells 59 to 63, touching it
	end)

	t.test("a wall item may not cross the doorway gap", function()
		local s = empty()
		-- the kitchen face of the dining wall runs z 4.35 to 6.0 m, then the doorway to 6.9 m;
		-- the cabinet is 0.6 wide and faces west (rot 18)
		t.eq(s:place(WALL, 1, 61, 38, 18, "w_dining_kitchen", "b").ok, true) -- spans 5.4 to 6.0, touching the end
		t.eq(s:place(WALL, 1, 61, 39, 18, "w_dining_kitchen", "b").reason, "bad_args") -- into the gap
	end)

	t.test("wall item with the wrong facing or a surface is refused", function()
		local s = empty()
		t.eq(s:place(WALL, 1, 83, NZ, 12, NORTH).reason, "bad_args")
		t.eq(s:place(WALL, 1, 83, NZ, 0, NORTH, nil, "p1").reason, "bad_args")
	end)

	t.test("every wall mount fits under every zone wall", function()
		for _, item in require("../../src/shared/furniture/Catalog").items do
			if item.mount == "wall" then
				local info = Recipe.mountInfo(item.id) :: Types.MountInfo
				t.ok(item.mountHeight ~= nil and item.mountHeight > 0, item.id .. " mountHeight")
				t.ok(info.mountHeight + info.height <= KITCHEN.wallHeight, item.id .. " height")
			end
		end
	end)

	-- floor
	t.test("floor items ignore wall, rug and surface items", function()
		local s = empty()
		t.eq(s:place("rug_rect", 1, TX, TZ, 0).ok, true)
		t.eq(s:place(TABLE, 1, TX, TZ, 0).ok, true) -- on the rug
		t.eq(s:place(PLANT, 1, TX, TZ, 0, nil, nil, "p2").ok, true)
		t.eq(s:place("floor_lamp_arc", 1, TX, TZ, 0).reason, "overlap") -- the table
		local s2 = empty()
		t.eq(s2:place("vanity60_float", 1, 83, NZ, 0, NORTH).ok, true)
		t.eq(s2:place(PLANT, 1, 83, NZ, 0, nil, nil, "p1").ok, true) -- decor on a wall item's top
		t.eq(s2:place(BASE, 1, 83, NZ, 0, NORTH).reason, "overlap") -- under the hanging vanity
		t.eq(s2:place(BASE, 1, 91, NZ, 0, NORTH).ok, true)
		t.eq(s2:place(BASE, 1, 91, NZ, 0, NORTH).reason, "overlap")
	end)

	-- rug
	t.test("rugs overlap only other rugs", function()
		local s = empty()
		t.eq(s:place(TABLE, 1, TX, TZ, 0).ok, true)
		t.eq(s:place("rug_rect", 1, TX, TZ, 0).ok, true) -- under the table
		t.eq(s:place("rug_round", 1, TX, TZ, 0).reason, "overlap")
		t.eq(s:place("rug_round", 1, 300, TZ, 0).reason, "out_of_bounds")
	end)

	-- surface
	local function fits(cx: number): boolean
		local s = empty()
		s:place(TABLE, 1, TX, TZ, 0)
		return s:place(PLANT, 1, cx, TZ, 0, nil, nil, "p1").ok
	end

	-- the cells along x where the pothos fits on the table centred on cell TX
	local function decorRange(): (number, number)
		local lo, hi = TX, TX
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
		t.ok(hi > TX and lo < TX)
		t.ok((hi - TX) * 0.15 <= reach + 1e-4, "last cell inside")
		t.ok((hi + 1 - TX) * 0.15 > reach + 1e-4, "next cell out")
		t.ok((TX - lo) * 0.15 <= reach + 1e-4)
		t.ok((TX - lo + 1) * 0.15 > reach + 1e-4)
		local s = empty()
		s:place(TABLE, 1, TX, TZ, 0)
		t.eq(s:place(PLANT, 1, hi + 1, TZ, 0, nil, nil, "p1").reason, "out_of_bounds")
	end)

	t.test("surface rules refuse bad hosts and bad arguments", function()
		local s = empty()
		s:place(TABLE, 1, TX, TZ, 0) -- p1
		s:place("chair_dining", 1, TX - 12, TZ, 0) -- p2, no top
		s:place("rug_rect", 1, TX, TZ - 8, 0) -- p3
		s:place(PLANT, 1, TX, TZ, 0, nil, nil, "p1") -- p4
		t.eq(s:place(PLANT, 1, TX, TZ, 0).reason, "bad_args") -- decor with no surface
		t.eq(s:place(PLANT, 1, TX - 12, TZ, 0, nil, nil, "p2").reason, "bad_args")
		t.eq(s:place(PLANT, 1, TX, TZ - 8, 0, nil, nil, "p3").reason, "bad_args")
		t.eq(s:place(PLANT, 1, TX, TZ, 0, nil, nil, "p4").reason, "bad_args") -- decor on decor
		t.eq(s:place(PLANT, 1, TX, TZ, 0, nil, nil, "p99").reason, "bad_args")
		t.eq(s:place(PLANT, 1, TX, TZ, 0, nil, nil, 5).reason, "bad_args")
		t.eq(s:place(PLANT, 1, TX, TZ, 0, nil, nil, 0 / 0).reason, "bad_args")
		t.eq(s:place(PLANT, 1, TX, TZ, 0, nil, nil, math.huge).reason, "bad_args")
		t.eq(s:place(PLANT, 1, TX, TZ, 0, nil, nil, {}).reason, "bad_args")
		t.eq(s:place(PLANT, 1, TX, TZ, 0, NORTH, nil, "p1").reason, "bad_args")
		t.eq(s:place(BASE, 1, TX - 12, TZ, 0, nil, nil, "p1").reason, "bad_args") -- a floor item with a surface
		t.eq(#s:snapshot().placements, 4)
	end)

	t.test("decor overlaps only decor on the same surface", function()
		local s = empty()
		s:place(TABLE, 1, TX, TZ, 0) -- p1
		t.eq(s:place("books_vase", 1, TX, TZ, 0, nil, nil, "p1").ok, true) -- 0.30 x 0.22
		t.eq(s:place(PLANT, 1, TX + 1, TZ, 0, nil, nil, "p1").reason, "overlap")
		t.eq(s:place(PLANT, 1, TX + 3, TZ, 0, nil, nil, "p1").ok, true) -- clear of the books
		t.eq(find(s, "p3").surface, "p1")
		t.eq(s:snapshot().placements[3].surface, "p1")
	end)

	t.test("decor on a console and a bookshelf (no top piece)", function()
		local s = empty()
		s:place("console_media", 1, TX, TZ, 0)
		t.eq(s:place(PLANT, 1, TX, TZ, 0, nil, nil, "p1").ok, true)
		s:place("bookshelf_open", 1, TX - 10, TZ, 0)
		t.eq(s:place(PLANT, 1, TX - 10, TZ, 0, nil, nil, "p3").ok, true)
	end)

	-- carry
	local function seeded()
		local s = empty()
		s:place(TABLE, 1, TX, TZ, 0) -- p1
		s:place(PLANT, 1, TX, TZ, 0, nil, nil, "p1") -- p2 at the centre
		s:place("books_vase", 1, TX + 2, TZ, 0, nil, nil, "p1") -- p3 offset 0.3
		return s
	end

	t.test("moving the host carries the decor", function()
		local s = seeded()
		-- east of the table the doorway keep-clear strip of the dining room is too close, so go west
		t.eq(s:move("p1", TX - 4, TZ + 4, 0, nil).ok, true)
		t.eq(find(s, "p2").cellX, TX - 4)
		t.eq(find(s, "p2").cellZ, TZ + 4)
		t.eq(find(s, "p3").cellX, TX - 2)
		t.eq(find(s, "p3").surface, "p1")
		t.eq(s:undo().ok, true)
		t.eq(find(s, "p1").cellX, TX)
		t.eq(find(s, "p2").cellX, TX)
		t.eq(find(s, "p3").cellX, TX + 2)
		t.eq(s:redo().ok, true)
		t.eq(find(s, "p3").cellX, TX - 2)
	end)

	t.test("turning the host a quarter turn turns the decor with it", function()
		local s = seeded()
		t.eq(s:move("p1", TX, TZ, 6, nil).ok, true)
		-- the offset (0.3, 0) turns to (0, -0.3): two cells toward -z
		t.eq(find(s, "p3").cellX, TX)
		t.eq(find(s, "p3").cellZ, TZ - 2)
		t.eq(find(s, "p3").rot, 6)
	end)

	t.test("a carry either keeps every decor piece valid or refuses and changes nothing", function()
		local _, hi = decorRange()
		local refused = 0
		for rot = 1, 23 do
			local s = empty()
			s:place(TABLE, 1, TX, TZ, 0) -- p1
			s:place(PLANT, 1, hi, TZ, 0, nil, nil, "p1") -- p2 at the far end
			local before = s:snapshot()
			local r = s:move("p1", TX, TZ, rot, nil)
			if r.ok then
				-- the same decor placed fresh at its new cell must pass the server rules
				local d = find(s, "p2")
				local probe = empty()
				probe:place(TABLE, 1, TX, TZ, rot)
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
		t.eq(s:replace("p1", "table_pedestal", 1, TX, TZ, 0).id, "p4")
		t.eq(find(s, "p2").surface, "p4")
		t.eq(find(s, "p3").surface, "p4")
		local s2 = seeded()
		t.eq(s2:replace("p1", "chair_dining", 1, TX, TZ, 0).ok, true) -- no top: decor goes
		t.eq(#s2:snapshot().placements, 1)
		t.eq(s2:undo().ok, true)
		t.eq(#s2:snapshot().placements, 3)
	end)

	t.test("decor moves to another host or stays; never to the floor", function()
		local s = seeded()
		s:place("side_table", 1, TX - 12, TZ, 0) -- p4
		t.eq(s:move("p2", TX - 12, TZ, 0, nil, nil, "p4").ok, true)
		t.eq(find(s, "p2").surface, "p4")
		t.eq(s:move("p2", TX - 12, TZ, 0, nil).reason, "bad_args")
		t.eq(s:move("p2", TX - 12, TZ, 0, nil, nil, "p4").ok, true)
	end)
end
