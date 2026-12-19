--!strict
local T = require("../T")
local HouseState = require("../../src/shared/house/HouseState")
local Types = require("../../src/shared/Types")
local Zones = require("../../src/shared/zones/Zones")
-- Phase 5 task 7: ported from the TestZone fixture to the kitchen scope of House1994. Item ids
-- s1 to s5 became k1 to k5 (the same cabinets, now on the north wall "ex_n_kitchen", cellZ 55),
-- wall K_N is wall_ex_n_kitchen, K_W is the stained wall_w_east_b_a, and the whole house is in
-- every snapshot (58 items, 71 surfaces). Free spots are re-derived for the real room.
local Kitchen = Zones.get("kitchen")
local NORTH = "ex_n_kitchen"
local CONTENT: HouseState.Content = {
	budget = Kitchen.reference,
	startItems = Kitchen.startItems,
	startSurfaces = Kitchen.startSurfaces,
	fixes = Kitchen.fixes,
}
local Surprises = { { id = "mold", target = "wall_w_east_b_a", cost = 1500 } }

local room: Types.ZoneDef = {
	id = "r",
	size = { x = 5.4, z = 4.2 },
	rooms = { { id = "r", name = "R", min = { x = 0, z = 0 }, size = { x = 5.4, z = 4.2 } } },
	wallHeight = 2.4,
	wallThickness = 0.12,
	interiorThickness = 0.15,
	stubHeight = 0.45,
	walls = {},
	scopeRooms = { "r" },
}

local ITEM = "cab_base60_shaker"

local function house()
	return HouseState.new(Kitchen, CONTENT, Surprises, Zones.house)
end

local function fixDone(snap: Types.Snapshot, id: string): boolean
	for _, f in snap.fixes do
		if f.id == id then
			return f.done
		end
	end
	error("no fix " .. id)
end

local walled: Types.ZoneDef = {
	id = "w",
	zoneId = "kitchen",
	reference = 1,
	icon = "",
	size = { x = 5.4, z = 4.2 },
	rooms = { { id = "r", name = "R", category = "kitchen", min = { x = 0, z = 0 }, size = { x = 5.4, z = 4.2 } } },
	wallHeight = 2.4,
	wallThickness = 0.12,
	interiorThickness = 0.15,
	stubHeight = 0.45,
	scopeRooms = { "r" },
	walls = {
		{
			id = "S",
			a = { x = 0, z = 0 },
			b = { x = 5.4, z = 0 },
			normal = { x = 0, z = -1 },
			room = "r",
			openings = {
				{ kind = "door", along = 2.0, width = 0.9, sill = 0, height = 2.0 },
				{ kind = "window", along = 4.0, width = 1.0, sill = 1.0, height = 1.0 },
			},
		},
	},
}

local function fresh()
	return HouseState.new(room)
end

return function(t: T.Api)
	t.test("place returns id and stores a placement", function()
		local s = fresh()
		local r = s:place(ITEM, 1, 10, 10, 0)
		t.eq(r.ok, true)
		t.eq(r.reason, "ok")
		t.eq(r.id, "p1")
		t.eq(s:get("p1"), { id = "p1", itemId = ITEM, swatch = 1, cellX = 10, cellZ = 10, rot = 0 })
		t.eq(s:place(ITEM, 1, 20, 20, 0).id, "p2")
	end)

	t.test("overlap rejected and consumes no id", function()
		local s = fresh()
		s:place(ITEM, 1, 10, 10, 0)
		local r = s:place(ITEM, 1, 11, 10, 0)
		t.eq(r.ok, false)
		t.eq(r.reason, "overlap")
		t.eq(s:place(ITEM, 1, 30, 10, 0).id, "p2")
		t.eq(#s:snapshot().placements, 2)
	end)

	t.test("snapshot carries phase 2 defaults", function()
		local snap = fresh():snapshot()
		t.eq(type(snap.surfaces), "table")
		t.eq(#snap.surfaces, 0)
		t.eq(snap.spent, 0)
		t.eq(snap.budget, 0)
		t.eq(#snap.fixes, 0)
		t.eq(#snap.revealed, 0)
		t.eq(snap.locked, false)
	end)

	t.test("dated items cannot be bought", function()
		local s = fresh()
		t.eq(s:place("cab_base60_oak", 1, 75, 55, 0, NORTH).reason, "unknown_item")
		t.eq(s:replace("k3", "cab_base60_oak", 1, 79, 55, 0, NORTH).reason, "unknown_item")
	end)

	t.test("out of bounds and unknown item", function()
		local s = fresh()
		t.eq(s:place(ITEM, 1, 0, 0, 0).reason, "out_of_bounds")
		t.eq(s:place("nope", 1, 10, 10, 0).reason, "unknown_item")
		t.eq(s:snapshot().canUndo, false)
	end)

	t.test("bad args fail closed", function()
		local s = fresh()
		local nan = 0 / 0
		local inf = math.huge
		local bad: { { any } } = {
			{ 5, 1, 10, 10, 0 },
			{ nil, 1, 10, 10, 0 },
			{ {}, 1, 10, 10, 0 },
			{ ITEM, nan, 10, 10, 0 },
			{ ITEM, inf, 10, 10, 0 },
			{ ITEM, 1.5, 10, 10, 0 },
			{ ITEM, "1", 10, 10, 0 },
			{ ITEM, 0, 10, 10, 0 },
			{ ITEM, 99, 10, 10, 0 },
			{ ITEM, -1, 10, 10, 0 },
			{ ITEM, 1, nan, 10, 0 },
			{ ITEM, 1, 10, inf, 0 },
			{ ITEM, 1, 10.5, 10, 0 },
			{ ITEM, 1, 10, 10, nan },
			{ ITEM, 1, 10, 10, 1.5 },
			{ ITEM, 1, 10, 10, 24 },
			{ ITEM, 1, 10, 10, -1 },
			{ ITEM, 1, "10", 10, 0 },
			{ ITEM, 1, 10, 10, nil },
		}
		for i, a in bad do
			local r = s:place(a[1], a[2], a[3], a[4], a[5])
			t.eq(r.reason, "bad_args", "place case " .. i)
			t.eq(r.ok, false)
		end
		t.eq(#s:snapshot().placements, 0)
		s:place(ITEM, 1, 10, 10, 0)
		local badMove: { { any } } = {
			{ 1, 10, 10, 0 },
			{ nil, 10, 10, 0 },
			{ "p1", nan, 10, 0 },
			{ "p1", 10, 10.5, 0 },
			{ "p1", 10, 10, inf },
			{ "p1", 10, 10, 24 },
			{ "p1", 10, 10, nil },
		}
		for i, a in badMove do
			t.eq(s:move(a[1], a[2], a[3], a[4]).reason, "bad_args", "move case " .. i)
		end
		t.eq(s:remove(nil).reason, "bad_args")
		t.eq(s:remove(1).reason, "bad_args")
		t.eq(s:remove({}).reason, "bad_args")
		t.eq(s:get(nil), nil)
		t.eq(#s:snapshot().placements, 1)
	end)

	t.test("move onto itself is allowed and adds no history", function()
		local s = fresh()
		s:place(ITEM, 1, 10, 10, 0)
		local r = s:move("p1", 10, 10, 0)
		t.eq(r.ok, true)
		t.eq(r.id, "p1")
		-- a nudge that overlaps only itself
		t.eq(s:move("p1", 11, 10, 0).ok, true)
		t.eq(s:get("p1").cellX, 11)
		t.eq(s:undo().ok, true)
		t.eq(s:get("p1").cellX, 10)
		t.eq(s:undo().ok, true) -- the place
		t.eq(s:undo().reason, "nothing_to_undo")
	end)

	t.test("move into overlap or out of bounds is rejected with id", function()
		local s = fresh()
		s:place(ITEM, 1, 10, 10, 0)
		s:place(ITEM, 1, 30, 10, 0)
		local r = s:move("p2", 11, 10, 0)
		t.eq(r.reason, "overlap")
		t.eq(r.id, "p2")
		t.eq(s:get("p2").cellX, 30)
		t.eq(s:move("p2", -5, 10, 0).reason, "out_of_bounds")
		t.eq(s:move("zzz", 10, 10, 0).reason, "not_found")
	end)

	t.test("remove unknown id", function()
		local s = fresh()
		local r = s:remove("p9")
		t.eq(r.reason, "not_found")
		t.eq(r.ok, false)
		t.eq(s:snapshot().canUndo, false)
	end)

	t.test("undo and redo chain across place, move, remove", function()
		local s = fresh()
		s:place(ITEM, 2, 10, 10, 0) -- p1
		s:move("p1", 20, 10, 6)
		s:remove("p1")
		t.eq(#s:snapshot().placements, 0)
		t.eq(s:undo().id, "p1") -- remove undone
		t.eq(s:get("p1"), { id = "p1", itemId = ITEM, swatch = 2, cellX = 20, cellZ = 10, rot = 6 })
		t.eq(s:undo().ok, true) -- move undone
		t.eq(s:get("p1").cellX, 10)
		t.eq(s:get("p1").rot, 0)
		t.eq(s:undo().ok, true) -- place undone
		t.eq(s:get("p1"), nil)
		t.eq(s:undo().reason, "nothing_to_undo")
		t.eq(s:snapshot().canUndo, false)
		t.eq(s:snapshot().canRedo, true)
		t.eq(s:redo().id, "p1")
		t.eq(s:get("p1").cellX, 10)
		t.eq(s:redo().ok, true)
		t.eq(s:get("p1").cellX, 20)
		t.eq(s:redo().ok, true)
		t.eq(s:get("p1"), nil)
		t.eq(s:redo().reason, "nothing_to_redo")
		t.eq(s:place(ITEM, 1, 30, 10, 0).id, "p2") -- ids never reused
	end)

	t.test("redo is cleared by a new change", function()
		local s = fresh()
		s:place(ITEM, 1, 10, 10, 0)
		s:undo()
		t.eq(s:snapshot().canRedo, true)
		s:place(ITEM, 1, 10, 10, 0)
		t.eq(s:snapshot().canRedo, false)
		t.eq(s:redo().reason, "nothing_to_redo")
	end)

	t.test("move and remove clear redo", function()
		local s = fresh()
		s:place(ITEM, 1, 10, 10, 0)
		s:place(ITEM, 1, 30, 10, 0)
		s:undo()
		t.eq(s:snapshot().canRedo, true)
		t.eq(s:move("p1", 12, 10, 0).ok, true)
		t.eq(s:snapshot().canRedo, false)
		s:undo()
		t.eq(s:snapshot().canRedo, true)
		t.eq(s:remove("p1").ok, true)
		t.eq(s:snapshot().canRedo, false)
		t.eq(s:redo().reason, "nothing_to_redo")
	end)

	t.test("room is copied on construction", function()
		local r: Types.ZoneDef = {
			id = "r",
			size = { x = 5.4, z = 4.2 },
			rooms = { { id = "r", name = "R", min = { x = 0, z = 0 }, size = { x = 5.4, z = 4.2 } } },
			wallHeight = 2.4,
			wallThickness = 0.12,
			interiorThickness = 0.15,
			stubHeight = 0.45,
			walls = {},
			scopeRooms = { "r" },
		}
		local s = HouseState.new(r)
		r.size.x = 100
		r.rooms[1].size.x = 100
		t.eq(s:place(ITEM, 1, 100, 10, 0).reason, "out_of_bounds")
	end)

	t.test("history is capped at 100", function()
		local s = fresh()
		s:place(ITEM, 1, 10, 10, 0)
		for i = 1, 109 do
			s:move("p1", 10 + (i % 2) * 20, 10, 0)
		end
		local n = 0
		while s:undo().ok do
			n += 1
		end
		t.eq(n, 100)
		-- 109 moves alternate 30,10,30...; the last move (i=109) went to 30. 100 undos
		-- rewind moves 10..109, leaving the state after move 9, which is at cellX 30.
		t.eq(s:get("p1").cellX, 30, "oldest 9 moves are not undoable")
	end)

	t.test("snapshot and get return copies", function()
		local s = fresh()
		s:place(ITEM, 1, 10, 10, 0)
		local snap = s:snapshot()
		snap.placements[1].cellX = 99
		table.insert(snap.placements, snap.placements[1])
		local g = s:get("p1")
		g.cellX = 77
		t.eq(s:get("p1").cellX, 10)
		t.eq(#s:snapshot().placements, 1)
		s:remove("p1")
		s:undo()
		local g2 = s:get("p1")
		g2.rot = 5
		t.eq(s:get("p1").rot, 0)
	end)

	t.test("wall placement stores wall and normalized cell", function()
		local s = HouseState.new(Kitchen, nil, nil, Zones.house)
		local r = s:place(ITEM, 1, 88, 40, 0, NORTH)
		t.eq(r.ok, true)
		local p = s:get("p1") :: Types.Placement
		t.eq(p.wall, NORTH)
		t.eq(p.cellZ, 55) -- 8.26 m nearest cell is 8.25
		t.eq(p.cellX, 88)
		-- the same spot from another starting cell gives an equal placement
		local s2 = HouseState.new(Kitchen, nil, nil, Zones.house)
		s2:place(ITEM, 1, 88, 35, 0, NORTH)
		t.eq(s2:get("p1"), p)
	end)
	t.test("wall argument must be nil or a string", function()
		local s = HouseState.new(Kitchen, nil, nil, Zones.house)
		t.eq(s:place(ITEM, 1, 88, 55, 0, 5).reason, "bad_args")
		t.eq(s:place(ITEM, 1, 88, 55, 0, 0 / 0).reason, "bad_args")
		t.eq(s:place(ITEM, 1, 88, 55, 0, math.huge).reason, "bad_args")
		t.eq(s:place(ITEM, 1, 88, 55, 0, {}).reason, "bad_args")
		t.eq(s:place(ITEM, 1, 88, 55, 12, NORTH).reason, "bad_args")
		t.eq(s:place(ITEM, 1, 88, 55, 0, "nope").reason, "bad_args")
		t.eq(#s:snapshot().placements, 0)
		s:place(ITEM, 1, 88, 55, 0, NORTH)
		t.eq(s:move("p1", 88, 55, 0, 7).reason, "bad_args")
		t.eq(s:move("p1", 88, 55, 0, 0 / 0).reason, "bad_args")
	end)
	t.test("move carries wall, snapshot and undo keep it", function()
		local s = HouseState.new(Kitchen, nil, nil, Zones.house)
		s:place(ITEM, 1, 80, 45, 3, nil)
		t.eq((s:get("p1") :: Types.Placement).wall, nil)
		t.eq(s:move("p1", 75, 35, 0, NORTH).ok, true)
		local p = s:get("p1") :: Types.Placement
		t.eq(p.wall, NORTH)
		t.eq(p.cellZ, 55)
		t.eq(s:snapshot().placements[1].wall, NORTH)
		s:undo()
		t.eq((s:get("p1") :: Types.Placement).wall, nil)
		s:redo()
		t.eq((s:get("p1") :: Types.Placement).wall, NORTH)
		-- clearing the wall is a change
		t.eq(s:move("p1", 88, 55, 0, nil).ok, true)
		t.eq((s:get("p1") :: Types.Placement).wall, nil)
	end)

	t.test("new house seeds start items, surfaces, budget and fixes", function()
		local snap = house():snapshot()
		t.eq(#snap.placements, 87)
		t.eq(#snap.surfaces, 85) -- 58 walls and floors plus 13 ceilings (phase 6), plus the deck floor (phase 7)
		t.eq(snap.budget, 10000)
		t.eq(snap.spent, 0)
		t.eq(#snap.fixes, 5) -- four plus the deck floor (phase 7)
		t.eq(fixDone(snap, "door"), false)
		t.eq(#snap.revealed, 0)
		t.eq(snap.locked, false)
		t.eq(snap.canUndo, false)
		t.eq(
			snap.placements[3].damage,
			{ { part = 1, cond = "worn", flaw = "grime" }, { part = 2, cond = "broken", flaw = "sag" } }
		)
	end)

	t.test("content may differ from the zone", function()
		local s =
			HouseState.new(room, { budget = 100, startItems = { (Kitchen.startItems :: { Types.Placement })[1] } }, nil)
		local snap = s:snapshot()
		t.eq(#snap.placements, 1)
		t.eq(snap.budget, 100)
		t.eq(#snap.surfaces, 0)
	end)

	t.test("renovate every tier on an item", function()
		local s = house()
		t.eq(s:renovate("k1", "clean", nil).ok, true)
		t.eq((s:get("k1") :: Types.Placement).reno, { cleaned = true })
		t.eq(s:renovate("k1", "repaint", "sage").ok, true)
		t.eq((s:get("k1") :: Types.Placement).reno.paint, "sage")
		t.eq(s:renovate("k1", "refinish", "walnut").ok, true)
		local reno = (s:get("k1") :: Types.Placement).reno :: Types.Reno
		t.eq(reno.finish, "walnut")
		t.eq(reno.paint, nil)
		t.eq(s:renovate("k1", "reface", "shaker_bar").ok, true)
		t.eq(((s:get("k1") :: Types.Placement).reno :: Types.Reno).front, "shaker_bar")
		t.eq(s:renovate("k1", "keep", nil).ok, true)
		t.eq(next((s:get("k1") :: Types.Placement).reno or {}), nil)
		t.eq(s:snapshot().spent, 0)
		-- keep, reface, refinish, repaint, clean are five undoable entries
		for _ = 1, 5 do
			t.eq(s:undo().ok, true)
		end
		t.eq(s:undo().reason, "nothing_to_undo")
	end)

	t.test("renovate every tier on a surface", function()
		local s = house()
		t.eq(s:renovate("wall_ex_n_kitchen", "clean", nil).ok, true)
		t.eq(s:renovate("wall_ex_n_kitchen", "repaint", "clay").ok, true)
		t.eq(s:renovate("wall_ex_n_kitchen", "refinish", "linen").ok, true)
		t.eq(s:renovate("floor_kitchen", "refinish", "dark_stain").ok, true)
		t.eq(s:renovate("floor_dining", "replace", "tile").ok, true)
		local byId: { [string]: Types.Surface } = {}
		for _, sf in s:snapshot().surfaces do
			byId[sf.id] = sf
		end
		t.eq(byId.wall_ex_n_kitchen.reno.finish, "linen")
		t.eq(byId.wall_ex_n_kitchen.reno.paint, nil)
		t.eq(byId.floor_dining.reno.replaced, "tile")
		t.eq(s:renovate("wall_ex_n_kitchen", "keep", nil).ok, true)
		local after: { [string]: Types.Surface } = {}
		for _, sf in s:snapshot().surfaces do
			after[sf.id] = sf
		end
		t.eq(after.wall_ex_n_kitchen.reno, {})
		t.ok(s:snapshot().spent > 0)
	end)

	t.test("locked tiers are refused with the target id", function()
		local s = house()
		local r = s:renovate("k3", "repaint", "sage") -- sagging door
		t.eq(r.reason, "locked")
		t.eq(r.id, "k3")
		t.eq(s:renovate("k3", "refinish", "walnut").reason, "locked")
		t.eq(s:renovate("k4", "clean", nil).reason, "locked") -- nothing worn
		t.eq(s:renovate("floor_kitchen", "repaint", "sage").reason, "locked")
		t.eq(s:renovate("wall_ex_n_kitchen", "remove", nil).reason, "locked")
		t.eq(s:renovate("k3", "reface", "shaker_bar").ok, true)
		t.eq(s:renovate("k3", "repaint", "sage").ok, true) -- unlocked by reface
		t.eq(s:snapshot().canUndo, true)
	end)

	t.test("renovate arguments from a remote", function()
		local s = house()
		local nan, inf = 0 / 0, math.huge
		local bad: { { any } } = {
			{ "k1", "paint", "sage" },
			{ "k1", nil, nil },
			{ "k1", 5, nil },
			{ "k1", nan, nil },
			{ "k1", inf, nil },
			{ "k1", {}, nil },
			{ "k1", "repaint", nil },
			{ "k1", "repaint", "walnut" },
			{ "k1", "repaint", nan },
			{ "k1", "repaint", 3 },
			{ "k1", "clean", "sage" },
			{ "k1", "keep", "sage" },
			{ "k1", "replace", nil },
			{ "k1", "remove", nil },
			{ "k1", "replace", "drywall" },
			{ 5, "clean", nil },
			{ nil, "clean", nil },
			{ {}, "clean", nil },
			{ nan, "clean", nil },
			{ "wall_ex_n_kitchen", "replace", "tile" },
			{ "wall_ex_n_kitchen", "reface", "raised_oak" },
		}
		for i, a in bad do
			local r = s:renovate(a[1], a[2], a[3])
			t.ok(r.reason == "bad_args" or r.reason == "locked", "case " .. i .. " " .. r.reason)
			t.eq(r.ok, false, "case " .. i)
		end
		-- Cases 1 to 20 expect bad_args (case 20 is a wall replace option the surface kind does
		-- not offer). Case 21 is a well-formed ask the ladder refuses, so it expects "locked".
		for _, i in { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20 } do
			t.eq(s:renovate(bad[i][1], bad[i][2], bad[i][3]).reason, "bad_args", "case " .. i)
		end
		t.eq(s:renovate(bad[21][1], bad[21][2], bad[21][3]).reason, "locked", "case 21")
		t.eq(s:renovate("zz", "clean", nil).reason, "not_found")
		t.eq(s:renovate("p9", "clean", nil).reason, "not_found")
		t.eq(s:snapshot().canUndo, false)
		t.eq(s:snapshot().spent, 0)
	end)

	t.test("renovate that changes nothing adds no history", function()
		local s = house()
		t.eq(s:renovate("k1", "keep", nil).ok, true)
		t.eq(s:snapshot().canUndo, false)
		s:renovate("k1", "repaint", "sage")
		s:renovate("k1", "repaint", "sage")
		t.eq(s:undo().ok, true)
		t.eq(s:undo().reason, "nothing_to_undo")
	end)

	t.test("renovate undo and redo refund exactly", function()
		local s = house()
		s:renovate("k5", "refinish", "walnut")
		t.eq(s:snapshot().spent, 358)
		t.eq(fixDone(s:snapshot(), "top"), true)
		t.eq(s:undo().id, "k5")
		t.eq(s:snapshot().spent, 0)
		t.eq(fixDone(s:snapshot(), "top"), false)
		t.eq(s:redo().id, "k5")
		t.eq(s:snapshot().spent, 358)
	end)

	t.test("replace a start item", function()
		local s = house()
		local before = s:snapshot().spent
		t.eq(before, 0)
		local r = s:replace("k3", "cab_base60_shaker", 1, 79, 55, 0, NORTH)
		t.eq(r.ok, true)
		t.eq(r.id, "p1")
		local p = s:get("p1") :: Types.Placement
		t.eq(p.replaces, "k3")
		t.eq(p.start, nil)
		t.eq(p.damage, nil)
		t.eq(s:get("k3"), nil)
		local snap = s:snapshot()
		t.eq(snap.spent, 1880) -- new price, no demolition fee for s3
		t.eq(fixDone(snap, "door"), true)
		t.eq(#snap.placements, 87)
		-- undo restores the old item and its spend
		local u = s:undo()
		t.eq(u.ok, true)
		t.eq(u.id, "k3")
		t.eq(s:get("p1"), nil)
		local s3 = s:get("k3") :: Types.Placement
		t.eq(s3.start, true)
		t.eq(#(s3.damage :: any), 2)
		t.eq(s:snapshot().spent, 0)
		t.eq(fixDone(s:snapshot(), "door"), false)
		-- redo replays it with the same id
		t.eq(s:redo().id, "p1")
		t.eq(s:snapshot().spent, 1880)
		-- ids never reused
		t.eq(s:undo().ok, true)
		t.eq(s:place(ITEM, 1, 63, 55, 0, NORTH).id, "p2")
	end)

	t.test("replace a bought item inherits replaces", function()
		local s = house()
		s:replace("k3", "cab_base60_shaker", 1, 79, 55, 0, NORTH)
		local r = s:replace("p1", "cab_base60_shaker", 1, 79, 55, 0, NORTH)
		t.eq(r.id, "p2")
		t.eq((s:get("p2") :: Types.Placement).replaces, "k3")
		t.eq(s:get("p1"), nil)
		-- a bought item never replaced a start item
		local b = house()
		b:place(ITEM, 1, 63, 55, 0, NORTH)
		b:replace("p1", "cab_base60_shaker", 1, 63, 55, 0, NORTH)
		t.eq((b:get("p2") :: Types.Placement).replaces, nil)
		t.eq(b:snapshot().spent, 1880)
	end)

	t.test("replace arguments and errors", function()
		local s = house()
		local nan, inf = 0 / 0, math.huge
		local bad: { { any } } = {
			{ 1, "cab_base60_shaker", 1, 79, 55, 0, NORTH },
			{ nil, "cab_base60_shaker", 1, 79, 55, 0, NORTH },
			{ "k3", 5, 1, 79, 55, 0, NORTH },
			{ "k3", "cab_base60_shaker", nan, 79, 55, 0, NORTH },
			{ "k3", "cab_base60_shaker", 9, 79, 55, 0, NORTH },
			{ "k3", "cab_base60_shaker", 1, nan, 55, 0, NORTH },
			{ "k3", "cab_base60_shaker", 1, 79, inf, 0, NORTH },
			{ "k3", "cab_base60_shaker", 1, 79.5, 55, 0, NORTH },
			{ "k3", "cab_base60_shaker", 1, 79, 55, nan, NORTH },
			{ "k3", "cab_base60_shaker", 1, 79, 55, 0, 5 },
			{ "k3", "cab_base60_shaker", 1, 79, 55, 0, "nope" },
		}
		for i, a in bad do
			t.eq(s:replace(a[1], a[2], a[3], a[4], a[5], a[6], a[7]).reason, "bad_args", "case " .. i)
		end
		t.eq(s:replace("zz", "cab_base60_shaker", 1, 79, 55, 0, NORTH).reason, "not_found")
		t.eq(s:replace("k3", "nope", 1, 79, 55, 0, NORTH).reason, "unknown_item")
		-- overlaps another item (k2 is at cellX 83)
		t.eq(s:replace("k3", "cab_base60_shaker", 1, 82, 55, 0, NORTH).reason, "overlap")
		t.eq(s:snapshot().canUndo, false)
		t.eq(s:get("k3") ~= nil, true)
		t.eq(s:snapshot().spent, 0)
		-- the old item is ignored for overlap
		t.eq(s:replace("k3", "cab_base60_shaker", 2, 79, 55, 0, NORTH).ok, true)
	end)

	t.test("remove then undo a start item keeps id, damage and reno", function()
		local s = house()
		s:renovate("k3", "reface", "shaker_bar")
		local before = s:get("k3") :: Types.Placement
		t.eq(s:remove("k3").ok, true)
		t.ok(s:snapshot().spent > 0) -- demolition fee
		t.eq(fixDone(s:snapshot(), "door"), true)
		t.eq(s:undo().id, "k3")
		t.eq(s:get("k3"), before)
		t.eq(
			s:get("k3").damage,
			{ { part = 1, cond = "worn", flaw = "grime" }, { part = 2, cond = "broken", flaw = "sag" } }
		)
		t.eq(s:get("k3").reno.front, "shaker_bar")
		t.eq(s:renovate("k3", "keep", nil).ok, true)
		t.eq(s:snapshot().spent, 0)
	end)

	t.test("a surprise appears when the stained wall is replaced and leaves on undo", function()
		local s = house()
		t.eq(#s:snapshot().revealed, 0)
		t.eq(s:renovate("wall_w_east_b_a", "replace", "drywall").ok, true)
		local snap = s:snapshot()
		t.eq(snap.revealed, { { id = "mold", target = "wall_w_east_b_a", cost = 1500 } })
		t.eq(snap.spent, 302 + 1500)
		t.eq(fixDone(snap, "stain"), true)
		s:undo()
		snap = s:snapshot()
		t.eq(#snap.revealed, 0)
		t.eq(snap.spent, 0)
		t.eq(fixDone(snap, "stain"), false)
		-- treating the stain does not open the wall
		s:renovate("wall_w_east_b_a", "refinish", "plaster_warm")
		snap = s:snapshot()
		t.eq(#snap.revealed, 0)
		t.eq(fixDone(snap, "stain"), true)
	end)

	t.test("snapshot does not leak hidden surprise data", function()
		local s = house()
		local snap = s:snapshot() :: any
		for k in snap do
			t.ok(k ~= "surprises" and k ~= "hidden", k)
		end
		t.eq(#snap.revealed, 0)
		t.eq(s:renovate("wall_w_east_b_a", "replace", "drywall").ok, true)
		local rv = s:snapshot().revealed[1]
		local keys = 0
		for _ in rv do
			keys += 1
		end
		t.eq(keys, 3)
	end)

	t.test("surprises passed in are copied", function()
		local list = { { id = "x", target = "wall_w_east_b_a", cost = 10 } }
		local s = HouseState.new(Kitchen, CONTENT, list, Zones.house)
		list[1].cost = 99999
		s:renovate("wall_w_east_b_a", "replace", "drywall")
		t.eq(s:snapshot().revealed[1].cost, 10)
	end)

	t.test("lock blocks every mutation and undo and redo", function()
		local s = house()
		s:renovate("k1", "clean", nil)
		s:place(ITEM, 1, 63, 55, 0, NORTH)
		s:undo()
		t.eq(s:isLocked(), false)
		s:lock()
		t.eq(s:isLocked(), true)
		t.eq(s:place(ITEM, 1, 63, 55, 0, NORTH).reason, "time_up")
		t.eq(s:move("p1", 63, 55, 0, NORTH).reason, "time_up")
		t.eq(s:remove("k1").reason, "time_up")
		t.eq(s:renovate("k1", "repaint", "sage").reason, "time_up")
		t.eq(s:renovate("zz", "clean", nil).reason, "time_up")
		t.eq(s:replace("k3", "cab_base60_shaker", 1, 79, 55, 0, NORTH).reason, "time_up")
		t.eq(s:undo().reason, "time_up")
		t.eq(s:redo().reason, "time_up")
		local snap = s:snapshot()
		t.eq(snap.locked, true)
		t.eq(#snap.placements, 87)
		t.eq(s:get("k1") ~= nil, true)
		t.eq(snap.canUndo, true)
	end)

	t.test("unlock reopens a locked house", function()
		local s = house()
		s:lock()
		t.eq(s:renovate("k1", "clean", nil).reason, "time_up")
		s:unlock()
		t.eq(s:isLocked(), false)
		t.eq(s:renovate("k1", "clean", nil).ok, true)
	end)

	t.test("snapshot copies cannot mutate state", function()
		local s = house()
		s:renovate("k3", "reface", "shaker_bar")
		local snap = s:snapshot()
		snap.placements[3].damage[1].cond = "good"
		(snap.placements[3].reno :: Types.Reno).front = "raised_oak"
		snap.surfaces[1].reno.paint = "sage"
		snap.surfaces[1].cond = "good"
		table.insert(snap.revealed, { id = "x", target = "y", cost = 1 })
		snap.fixes[1].done = true
		local g = s:get("k3") :: Types.Placement
		(g.damage :: any)[2].cond = "good"
		(g.reno :: Types.Reno).front = nil
		local again = s:snapshot()
		t.eq(again.placements[3].damage[1].cond, "worn")
		t.eq((again.placements[3].reno :: Types.Reno).front, "shaker_bar")
		t.eq(again.surfaces[1].reno, {})
		t.eq(again.surfaces[1].cond, "worn")
		t.eq(#again.revealed, 0)
		t.eq(again.fixes[1].done, true) -- reface fixed the door; the snapshot copy was only written true
		t.eq(s:get("k3").damage[2].cond, "broken")
	end)

	t.test("start items are not shared with the zone", function()
		local s = house()
		s:renovate("k3", "reface", "shaker_bar")
		t.eq((Kitchen.startItems :: { Types.Placement })[3].reno, nil)
		local g = s:get("k3") :: Types.Placement
		t.ok(g.damage ~= (Kitchen.startItems :: { Types.Placement })[3].damage)
	end)

	t.test("moving a start item keeps its damage and start flag", function()
		local s = house()
		t.eq(s:move("k4", 63, 55, 0, NORTH).ok, true)
		local p = s:get("k4") :: Types.Placement
		t.eq(p.start, true)
		t.eq(p.cellX, 63)
		t.eq(s:snapshot().spent, 0)
		s:undo()
		t.eq((s:get("k4") :: Types.Placement).cellX, 74)
	end)

	t.test("history cap holds with mixed entries", function()
		local s = house()
		for i = 1, 60 do
			s:renovate("wall_ex_n_kitchen", "repaint", if i % 2 == 0 then "sage" else "clay")
			s:renovate("wall_ex_n_kitchen", "keep", nil)
		end
		local n = 0
		while s:undo().ok do
			n += 1
		end
		t.eq(n, 100)
	end)

	t.test("history cap with item, replace and surface entries leaves a consistent state", function()
		local s = house()
		local function byId(): { [string]: Types.Surface }
			local out: { [string]: Types.Surface } = {}
			for _, sf in s:snapshot().surfaces do
				out[sf.id] = sf
			end
			return out
		end
		local startPlacements = #s:snapshot().placements
		-- mixed entries: place, item clean and reface, item replace, move, surface repaint,
		-- surface keep and surface replace
		local made = 0
		local function count(r: Types.Result)
			if r.ok then
				made += 1
			end
		end
		local placed = s:place(ITEM, 1, 70, 46, 0, nil)
		count(placed)
		local lastId = placed.id :: string
		local replaces = 0
		for i = 1, 20 do
			local rep = s:replace(lastId, ITEM, 1 + (i % 2), 70, 46, 0, nil)
			if rep.ok then
				replaces += 1
				lastId = rep.id :: string
			end
			count(rep)
			count(s:renovate("k1", "clean", nil))
			count(s:renovate("wall_ex_n_kitchen", "repaint", if i % 2 == 0 then "sage" else "clay"))
			count(s:renovate("wall_ex_n_kitchen", "keep", nil))
			count(s:renovate("k3", "reface", "shaker_bar"))
			count(s:move("k4", 80 + (i % 2), 44, 0, nil))
			count(s:renovate("floor_dining", "replace", "tile"))
			count(s:renovate("floor_dining", "keep", nil))
		end
		local snapBefore = s:snapshot()
		t.ok(made >= 100, "made " .. made)
		t.ok(replaces >= 1, "replaces " .. replaces)
		local n = 0
		while s:undo().ok do
			n += 1
		end
		t.eq(n, 100)
		-- every item still exists once, ids are unique, nothing overlaps or loses its fields
		local seen: { [string]: boolean } = {}
		local snap = s:snapshot()
		for _, p in snap.placements do
			t.eq(seen[p.id], nil, "duplicate " .. p.id)
			seen[p.id] = true
		end
		t.ok(#snap.placements >= startPlacements)
		for _, id in { "wall_ex_n_kitchen", "floor_dining", "floor_kitchen" } do
			t.ok(byId()[id] ~= nil, id)
		end
		-- redo walks forward again to the state before the undos
		local m = 0
		while s:redo().ok do
			m += 1
		end
		t.eq(m, 100)
		local snapAfter = s:snapshot()
		t.eq(#snapAfter.placements, #snapBefore.placements)
		t.eq(snapAfter.spent, snapBefore.spent)
		local beforeById: { [string]: Types.Surface } = {}
		for _, sf in snapBefore.surfaces do
			beforeById[sf.id] = sf
		end
		for id, sf in byId() do
			t.eq(sf.reno, beforeById[id].reno, id)
		end
	end)

	t.test("server refuses items blocking a door or a window", function()
		local s = HouseState.new(walled)
		local door = s:place("sofa_track", 1, 13, 6, 0)
		t.eq(door.ok, false)
		t.eq(door.reason, "overlap")
		local win = s:place("cab_wall60_shaker", 1, 27, 2, 12, "S")
		t.eq(win.ok, false)
		t.eq(win.reason, "overlap")
		t.eq(s:place(ITEM, 1, 4, 3, 0).ok, true)
	end)

	t.test("moving a run onto its own cells is a no-op for firstBlocked and the geo is frozen", function()
		local WallEdit = require("../../src/shared/house/WallEdit")
		do
			local zone = Zones.get("kitchen")
			local s = HouseState.new(zone, zone, nil, Zones.house)
			s:unlock()
			t.eq(s:editWall("add", 33, 40, 33, 31).reason, "ok")
			local g1 = s:geometry()
			t.eq(s:editWall("move", "w_add_1", 33, 40, 33, 31).reason, "ok")
			local g2 = s:geometry()
			t.eq(rawequal(g1, g2), true)
			t.eq(WallEdit.firstBlocked({}, g1, g2), nil)
			t.eq(table.isfrozen(g1), true)
		end
	end)
end
