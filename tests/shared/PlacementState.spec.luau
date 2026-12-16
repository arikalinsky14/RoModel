--!strict
local T = require("../T")
local PlacementState = require("../../src/shared/placement/PlacementState")
local Types = require("../../src/shared/Types")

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

local ITEM = "cab_base60_oak"

local function fresh()
	return PlacementState.new(room)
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
		}
		local s = PlacementState.new(r)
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
		local TestZone = require("../../src/shared/zones/TestZone")
		local s = PlacementState.new(TestZone)
		local r = s:place(ITEM, 1, 20, 10, 0, "K_N")
		t.eq(r.ok, true)
		local p = s:get("p1") :: Types.Placement
		t.eq(p.wall, "K_N")
		t.eq(p.cellZ, 26) -- 3.91 m nearest cell is 3.9
		t.eq(p.cellX, 20)
		-- the same spot from another starting cell gives an equal placement
		local s2 = PlacementState.new(TestZone)
		s2:place(ITEM, 1, 20, 3, 0, "K_N")
		t.eq(s2:get("p1"), p)
	end)
	t.test("wall argument must be nil or a string", function()
		local TestZone = require("../../src/shared/zones/TestZone")
		local s = PlacementState.new(TestZone)
		t.eq(s:place(ITEM, 1, 20, 26, 0, 5).reason, "bad_args")
		t.eq(s:place(ITEM, 1, 20, 26, 0, 0 / 0).reason, "bad_args")
		t.eq(s:place(ITEM, 1, 20, 26, 0, math.huge).reason, "bad_args")
		t.eq(s:place(ITEM, 1, 20, 26, 0, {}).reason, "bad_args")
		t.eq(s:place(ITEM, 1, 20, 26, 12, "K_N").reason, "bad_args")
		t.eq(s:place(ITEM, 1, 20, 26, 0, "nope").reason, "bad_args")
		t.eq(#s:snapshot().placements, 0)
		s:place(ITEM, 1, 20, 26, 0, "K_N")
		t.eq(s:move("p1", 20, 26, 0, 7).reason, "bad_args")
		t.eq(s:move("p1", 20, 26, 0, 0 / 0).reason, "bad_args")
	end)
	t.test("move carries wall, snapshot and undo keep it", function()
		local TestZone = require("../../src/shared/zones/TestZone")
		local s = PlacementState.new(TestZone)
		s:place(ITEM, 1, 20, 20, 3, nil)
		t.eq((s:get("p1") :: Types.Placement).wall, nil)
		t.eq(s:move("p1", 30, 10, 0, "K_N").ok, true)
		local p = s:get("p1") :: Types.Placement
		t.eq(p.wall, "K_N")
		t.eq(p.cellZ, 26)
		t.eq(s:snapshot().placements[1].wall, "K_N")
		s:undo()
		t.eq((s:get("p1") :: Types.Placement).wall, nil)
		s:redo()
		t.eq((s:get("p1") :: Types.Placement).wall, "K_N")
		-- clearing the wall is a change
		t.eq(s:move("p1", 30, 26, 0, nil).ok, true)
		t.eq((s:get("p1") :: Types.Placement).wall, nil)
	end)
end
