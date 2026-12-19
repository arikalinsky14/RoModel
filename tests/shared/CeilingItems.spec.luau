--!strict
-- Phase 6 task 3: ceiling items (mount "ceiling"). Footprint on the ceiling plane of the room under
-- it, 0.3 m from walls (fans 0.45 m), no overlap with other ceiling items, scope, server argument
-- checks, start fixtures, and the wall edit rules (a wall across the footprint refuses `occupied`,
-- removing a wall never blocks on a ceiling item).
-- Dining room (kitchen scope): x 4.5 to 8.7 m, z 4.35 to 8.55 m, i.e. cells 30 to 58 and 29 to 57.
local T = require("../T")
local Types = require("../../src/shared/Types")
local Units = require("../../src/shared/Units")
local Grid = require("../../src/shared/placement/Grid")
local PlaceMath = require("../../src/shared/placement/PlaceMath")
local Recipe = require("../../src/shared/furniture/Recipe")
local Catalog = require("../../src/shared/furniture/Catalog")
local HouseState = require("../../src/shared/house/HouseState")
local Shell = require("../../src/shared/house/House1994Shell")
local Scope = require("../../src/shared/zones/Scope")
local Zones = require("../../src/shared/zones/Zones")

local KITCHEN = Zones.get("kitchen")
local CZ = 43 -- a row near the middle of the dining room
local DRUM = "flush_drum" -- 0.44 m square, not a fan
local PENDANT = "pendant_glass" -- buyable ceiling item for the wall edit cases
local IDS = { "flush_brass", "fan_oak_brass", "flush_drum", "pendant_glass", "can_trim", "chandelier_brass" }

local function fresh(): HouseState.State
	local s = HouseState.new(KITCHEN, nil, nil, Zones.house)
	s:unlock()
	return s
end

local function cand(itemId: string, cx: number, cz: number, id: string?): Types.Placement
	return { id = id or "x", itemId = itemId, swatch = 1, cellX = cx, cellZ = cz, rot = 0 }
end

local function check(placements: { Types.Placement }, c: Types.Placement, ignore: string?): string
	local reason = Grid.check(KITCHEN, Recipe.footprintOf, placements, c, ignore, Recipe.mountInfo)
	return reason
end

-- A synthetic ceiling item for exact thresholds: a 0.3 m square, optionally a fan.
local function synthetic(fan: boolean): (Types.Placement, (string) -> Types.Vec2?, Grid.MountOf)
	local info: Types.MountInfo = { mount = "ceiling", mountHeight = 2.2, height = 0.2, top = nil, fan = fan }
	return cand("syn", 0, CZ),
		function(_: string): Types.Vec2?
			return { x = 0.3, z = 0.3 }
		end,
		function(_: string): Types.MountInfo?
			return info
		end
end

return function(t: T.Api)
	local nan, inf = 0 / 0, math.huge

	t.test("the ceiling height matches the shell and the catalog entries are ceiling mounts", function()
		t.eq(Units.WALL_HEIGHT, Shell.wallHeight)
		for _, id in IDS do
			local item = Catalog.byId[id]
			t.ok(item ~= nil, id)
			t.eq(item.mount, "ceiling", id)
			t.eq(item.category, "light", id)
			t.ok(item.light ~= nil, id .. " light")
			t.ok(#item.parts <= 6, id .. " parts")
			local info = Recipe.mountInfo(id) :: Types.MountInfo
			t.eq(info.mount, "ceiling")
			t.ok(math.abs(info.mountHeight + info.height - Units.WALL_HEIGHT) < 1e-9, id .. " hangs from the ceiling")
			t.eq(info.fan, if id == "fan_oak_brass" then true else nil, id .. " fan flag")
		end
		t.eq(Catalog.byId.flush_brass.dated, true)
		t.eq(Catalog.byId.fan_oak_brass.dated, true)
		t.ok(Catalog.byId.flush_drum.dated ~= true)
		t.eq(
			Grid.elevation(cand(DRUM, 0, 0), Recipe.mountInfo, {}),
			(Recipe.mountInfo(DRUM) :: Types.MountInfo).mountHeight
		)
	end)

	t.test("wall clearance 0.3 m: the threshold is exact", function()
		-- room min x 4.5, footprint 0.3: centre x >= 4.5 + 0.15 + 0.3 = 4.95 = cell 33
		local _, fp, mount = synthetic(false)
		local function at(cx: number, cz: number): string
			return (Grid.check(KITCHEN, fp, {}, cand("syn", cx, cz), nil, mount))
		end
		t.eq(at(33, CZ), "ok")
		t.eq(at(32, CZ), "out_of_bounds")
		-- the east edge: 8.7 - 0.45 = 8.25 = cell 55
		t.eq(at(55, CZ), "ok")
		t.eq(at(56, CZ), "out_of_bounds")
		-- the north and south edges: z 4.35 + 0.45 = 4.8 = cell 32, 8.55 - 0.45 = 8.1 = cell 54
		t.eq(at(44, 32), "ok")
		t.eq(at(44, 31), "out_of_bounds")
		t.eq(at(44, 54), "ok")
		t.eq(at(44, 55), "out_of_bounds")
	end)

	t.test("fan clearance 0.45 m: the threshold is exact", function()
		-- centre x >= 4.5 + 0.15 + 0.45 = 5.1 = cell 34
		local _, fp, mount = synthetic(true)
		local function at(cx: number, cz: number): string
			return (Grid.check(KITCHEN, fp, {}, cand("syn", cx, cz), nil, mount))
		end
		t.eq(at(34, CZ), "ok")
		t.eq(at(33, CZ), "out_of_bounds") -- fine for a plain fixture, too close for a fan
		t.eq(at(54, CZ), "ok") -- 8.7 - 0.6 = 8.1
		t.eq(at(55, CZ), "out_of_bounds")
		t.eq(Grid.CEILING_CLEAR, 0.3)
		t.eq(Grid.FAN_CLEAR, 0.45)
	end)

	t.test("real items: the drum light needs 0.52 m, the oak fan 1.0 m from the wall", function()
		-- drum 0.40: 4.5 + 0.2 + 0.3 = 5.0, so cell 34 (5.1) and not cell 33 (4.95)
		t.eq(check({}, cand(DRUM, 34, CZ)), "ok")
		t.eq(check({}, cand(DRUM, 33, CZ)), "out_of_bounds")
		-- fan 1.32: 4.5 + 0.66 + 0.45 = 5.61, so cell 38 (5.7) and not cell 37 (5.55)
		t.eq(check({}, cand("fan_oak_brass", 38, CZ)), "ok")
		t.eq(check({}, cand("fan_oak_brass", 37, CZ)), "out_of_bounds")
	end)

	t.test("the clearance counts across rotation", function()
		-- a 1.1 square fan turned 45 degrees (rot 3) reaches further: the grown square's corner
		local c = cand("fan_oak_brass", 37, CZ)
		c.rot = 3
		t.eq(check({}, c), "out_of_bounds")
		c.cellX, c.cellZ = 41, CZ
		t.eq(check({}, c), "ok")
	end)

	t.test("ceiling items overlap only ceiling items", function()
		local a = cand(DRUM, 44, CZ, "a")
		t.eq(check({ a }, cand(DRUM, 44, CZ, "b")), "overlap")
		-- 0.44 m footprints: 3 cells (0.45 m) apart touch free, 2 cells (0.3 m) overlap
		t.eq(check({ a }, cand(DRUM, 47, CZ, "b")), "ok")
		local reason, other =
			Grid.check(KITCHEN, Recipe.footprintOf, { a }, cand(DRUM, 46, CZ, "b"), nil, Recipe.mountInfo)
		t.eq(reason, "overlap")
		t.eq(other, "a")
		-- a move ignores itself
		t.eq(check({ a }, cand(DRUM, 45, CZ, "a"), "a"), "ok")
		-- a floor item and a ceiling item under it never conflict, in either order
		local table6 = cand("table_dining6", 44, CZ, "t")
		t.eq(check({ table6 }, cand(DRUM, 44, CZ, "c")), "ok")
		t.eq(check({ cand(DRUM, 44, CZ, "c") }, table6), "ok")
	end)

	t.test("a wall item at ceiling height never conflicts with a ceiling item, in either order", function()
		local infos: { [string]: Types.MountInfo } = {
			ceil = { mount = "ceiling", mountHeight = 2.2, height = 0.2, top = nil },
			wallhi = { mount = "wall", mountHeight = 2.0, height = 0.4, top = nil },
		}
		local function fp(_: string): Types.Vec2?
			return { x = 0.3, z = 0.3 }
		end
		local function mountOf(id: string): Types.MountInfo?
			return infos[id]
		end
		local c = cand("ceil", 44, CZ, "c")
		local w: Types.Placement = cand("wallhi", 44, CZ, "w")
		w.wall = "w_dining_kitchen"
		t.eq((Grid.check(KITCHEN, fp, { w }, c, nil, mountOf)), "ok")
		local reason = Grid.check(KITCHEN, fp, { c }, w, nil, mountOf)
		t.ok(reason ~= "overlap", "the wall candidate is not blocked by the ceiling item")
	end)

	t.test("a ceiling item takes no wall, face or surface", function()
		local c = cand(DRUM, 44, CZ)
		c.wall = "w_dining_kitchen"
		t.eq(check({}, c), "bad_args")
		c = cand(DRUM, 44, CZ)
		c.face = "a"
		t.eq(check({}, c), "bad_args")
		c = cand(DRUM, 44, CZ)
		c.surface = "p1"
		t.eq(check({}, c), "bad_args")
	end)

	t.test("outside every room or in the doorway gap is out of bounds", function()
		t.eq(check({}, cand(DRUM, 0, 0)), "out_of_bounds")
		t.eq(check({}, cand(DRUM, 5000, CZ)), "bad_args")
		t.eq(check({}, cand(DRUM, nan, CZ)), "bad_args")
		t.eq(check({}, cand(DRUM, 44, inf)), "bad_args")
	end)

	t.test("place: ok in scope, a start only fixture is unknown, bad types refused", function()
		local s = fresh()
		local r = s:place(DRUM, 1, 44, CZ, 0, nil)
		t.eq(r.reason, "ok")
		t.eq((s:get(r.id) :: Types.Placement).itemId, DRUM)
		t.eq(s:place("flush_brass", 1, 44, CZ, 0, nil).reason, "unknown_item")
		t.eq(s:place("fan_oak_brass", 1, 44, CZ, 0, nil).reason, "unknown_item")
		t.eq(s:place(DRUM, 1, 44, CZ, 0, nil).reason, "overlap")
		t.eq(s:place(DRUM, 1, 33, CZ, 0, nil).reason, "out_of_bounds")
		t.eq(s:place(DRUM, 1, 50, CZ, 0, "w_dining_kitchen").reason, "bad_args")
		t.eq(s:place(DRUM, 1, 50, CZ, 0, nil, nil, "p1").reason, "bad_args")
		t.eq(s:place(DRUM, 1, 50, CZ, 0, nil, "a").reason, "bad_args")
		for _, v in { nan, inf, -inf, 1.5, "44", true, {} } do
			t.eq(s:place(DRUM, 1, v :: any, CZ, 0, nil).reason, "bad_args")
			t.eq(s:place(DRUM, 1, 50, v :: any, 0, nil).reason, "bad_args")
			t.eq(s:place(DRUM, 1, 50, CZ, v :: any, nil).reason, "bad_args")
		end
		t.eq(s:place(DRUM, 1, 50, CZ, 24, nil).reason, "bad_args")
		t.eq(#s:snapshot().placements, 1)
	end)

	t.test("scope: a ceiling item over a room outside the scope is refused", function()
		local s = fresh()
		-- the living room (x 4.5 to 9.9, z 0 to 4.2) is not in the kitchen scope
		t.eq(s:place(DRUM, 1, 50, 14, 0, nil).reason, "out_of_scope")
		local bath = Zones.get("bath")
		local pl = cand(DRUM, 14, 14)
		t.eq(Scope.hasItem(KITCHEN, pl), false)
		t.eq(Scope.hasItem(KITCHEN, cand(DRUM, 44, CZ)), true)
		t.eq(Scope.hasItem(bath, cand(DRUM, 44, CZ)), false)
		-- a move into or out of the scope
		local ok = s:place(DRUM, 1, 44, CZ, 0, nil)
		t.eq(ok.reason, "ok")
		t.eq(s:move(ok.id, 50, 14, 0, nil).reason, "out_of_scope")
		t.eq(s:move(ok.id, 47, CZ, 0, nil).reason, "ok")
		t.eq((s:get(ok.id) :: Types.Placement).cellX, 47)
		t.eq(s:move(ok.id, 33, CZ, 0, nil).reason, "out_of_bounds")
		t.eq(s:move(ok.id, nan, CZ, 0, nil).reason, "bad_args")
		t.eq(s:move(ok.id, 47, inf, 0, nil).reason, "bad_args")
		t.eq(s:move(ok.id, 47, CZ, nan, nil).reason, "bad_args")
		t.eq(s:move(ok.id, 47, CZ, 0, "w_dining_kitchen").reason, "bad_args")
		t.eq(s:undo().reason, "ok") -- the move
		t.eq((s:get(ok.id) :: Types.Placement).cellX, 44)
	end)

	t.test("the start house has dated brass flush mounts, and a fan in the living room", function()
		local byRoom: { [string]: string } = {}
		for _, p in Zones.house.startItems do
			local info = Recipe.mountInfo(p.itemId)
			if info ~= nil and info.mount == "ceiling" then
				t.eq(p.start, true)
				byRoom[Scope.itemRoom(KITCHEN, p) :: string] = p.itemId
			end
		end
		for _, room in { "hall", "hall_main", "bed_2", "bed_3", "bed_main" } do
			t.eq(byRoom[room], "flush_brass", room)
		end
		t.eq(byRoom.living, "fan_oak_brass")
		t.eq(byRoom.kitchen, nil)
	end)

	t.test("PlaceMath.ceilingTarget keeps the clearance and refuses NaN and inf", function()
		local fp = { x = 0.44, z = 0.44 }
		-- near the dining west wall the cell slides in to cell 34
		local cx, cz = PlaceMath.ceilingTarget(KITCHEN, { x = 4.6, z = 6.45 }, fp, 0, Grid.CEILING_CLEAR)
		t.eq(cx, 34)
		t.eq(cz, CZ)
		t.eq(check({}, cand(DRUM, cx :: number, cz :: number)), "ok")
		-- a fan slides further, to cell 37 with a 1.1 m footprint
		local fx = PlaceMath.ceilingTarget(KITCHEN, { x = 4.6, z = 6.45 }, { x = 1.1, z = 1.1 }, 0, Grid.FAN_CLEAR)
		t.eq(fx, 37)
		-- the middle of the room stays put
		local mx = PlaceMath.ceilingTarget(KITCHEN, { x = 6.6, z = 6.45 }, fp, 0, Grid.CEILING_CLEAR)
		t.eq(mx, 44)
		local a = PlaceMath.ceilingTarget(KITCHEN, { x = nan, z = 6.45 }, fp, 0, Grid.CEILING_CLEAR)
		t.eq(a, nil)
		local b = PlaceMath.ceilingTarget(KITCHEN, { x = 6.6, z = inf }, fp, 0, Grid.CEILING_CLEAR)
		t.eq(b, nil)
		-- a room too small for the footprint and clearance
		local c = PlaceMath.ceilingTarget(KITCHEN, { x = 6.6, z = 6.45 }, { x = 5, z = 5 }, 0, Grid.CEILING_CLEAR)
		t.eq(c, nil)
	end)

	-- Wall edits. A vertical run at cell column X spans x = X * 0.15 to (X + 1) * 0.15.
	t.test("adding a wall across a ceiling item is occupied, near it is fine", function()
		local s = fresh()
		-- pendant 0.26 m at cell 44 (x 6.6): spans x 6.47 to 6.73, z 6.32 to 6.58
		local placed = s:place(PENDANT, 1, 44, CZ, 0, nil)
		t.eq(placed.reason, "ok")
		-- the run at column 44 (x 6.6 to 6.75) cuts through it
		local across = s:editWall("add", 44, 31, 44, 43)
		t.eq(across.reason, "occupied")
		t.eq(across.id, placed.id)
		-- column 46 (x 6.9 to 7.05) is 0.17 m from the footprint, inside the 0.3 m clearance: allowed
		local near = s:editWall("add", 46, 31, 46, 43)
		t.eq(near.reason, "ok")
		-- the item stands where it was
		t.eq((s:get(placed.id) :: Types.Placement).cellX, 44)
		-- and a wall well away is fine too
		t.eq(s:editWall("add", 50, 31, 50, 43).reason, "ok")
	end)

	t.test("a wall beside a ceiling fixture on a horizontal run follows the same rule", function()
		local s = fresh()
		local placed = s:place(PENDANT, 1, 44, CZ, 0, nil)
		-- row 43 (z 6.45 to 6.6) runs through the footprint z 6.28 to 6.62
		local across = s:editWall("add", 38, CZ, 50, CZ)
		t.eq(across.reason, "occupied")
		t.eq(across.id, placed.id)
		t.eq(s:editWall("add", 38, 47, 50, 47).reason, "ok") -- z 7.05, 0.43 m off the footprint
	end)

	t.test("removing a wall never blocks on a ceiling item", function()
		local s = fresh()
		local a = s:place(PENDANT, 1, 44, CZ, 0, nil)
		-- the dining room's east side, hard against the dining and kitchen wall
		local b = s:place(PENDANT, 1, 52, CZ, 0, nil)
		t.eq(a.reason, "ok")
		t.eq(b.reason, "ok")
		local r = s:editWall("remove", "w_dining_kitchen")
		t.eq(r.reason, "ok")
		-- both fixtures stand, and the merged room still takes them
		for _, id in { a.id, b.id } do
			local p = s:get(id) :: Types.Placement
			t.eq(check(s:snapshot().placements, p, p.id), "ok")
		end
		-- and one now fits where the wall was (the merged room has no clearance there)
		local gap = s:place(DRUM, 1, 58, CZ, 0, nil)
		t.eq(gap.reason, "ok")
		t.eq(s:undo().reason, "ok")
		t.eq(s:undo().reason, "ok") -- the wall removal
		t.eq(s:redo().reason, "ok")
	end)

	t.test("ceiling lights are tuned down and the pendant hangs no lower than 2 m", function()
		for _, id in IDS do
			local item = Catalog.byId[id]
			t.ok(item.light ~= nil and item.light.brightness <= 0.8 and item.light.range <= 14, id)
		end
		local info = Recipe.mountInfo("pendant_glass") :: Recipe.MountInfo
		t.ok(Units.WALL_HEIGHT - info.height >= 2.0 - 1e-6, "pendant bottom " .. (Units.WALL_HEIGHT - info.height))
	end)
end
