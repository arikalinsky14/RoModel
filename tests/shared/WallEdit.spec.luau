--!strict
-- Phase 5 task 5: wall edits on the server, on the real 1994 house (kitchen, dining, bath and
-- hall scopes). Rules and thresholds of decision 9, costs of decision 10, strip patches of
-- decision 4, undo and redo on the shared history.
local T = require("../T")
local Types = require("../../src/shared/Types")
local Zones = require("../../src/shared/zones/Zones")
local HouseState = require("../../src/shared/house/HouseState")
local HouseGeo = require("../../src/shared/house/HouseGeo")
local CellMap = require("../../src/shared/house/CellMap")
local WallEdit = require("../../src/shared/house/WallEdit")
local ArgCheck = require("../../src/shared/house/ArgCheck")
local Budget = require("../../src/shared/reno/Budget")
local Ladder = require("../../src/shared/reno/Ladder")

local TILE = (Ladder.options("floor", "replace"))[1]

local function fresh(scope: Types.ZoneId?): HouseState.State
	local zone = Zones.get(scope or "kitchen")
	local s = HouseState.new(zone, zone, nil, Zones.house)
	s:unlock()
	return s
end

local function edit(s: HouseState.State, ...: any): Types.Result
	local a, b, c, d, e, f = ...
	return s:editWall(a, b, c, d, e, f)
end

local function surface(s: HouseState.State, id: string): Types.Surface?
	for _, sf in s:snapshot().surfaces do
		if sf.id == id then
			return sf
		end
	end
	return nil
end

local function surfaceIds(s: HouseState.State): { string }
	local out: { string } = {}
	for _, sf in s:snapshot().surfaces do
		table.insert(out, sf.id)
	end
	table.sort(out)
	return out
end

local function has(list: { string }, id: string): boolean
	return table.find(list, id) ~= nil
end

local function scopeHas(s: HouseState.State, room: string): boolean
	return table.find(s:zone().scopeRooms :: { string }, room) ~= nil
end

-- the start hollow core door in the dining to kitchen doorway comes out with it: 5% of $140
local DOOR = 7

return function(t: T.Api)
	t.test("add length: 1 and 61 cells are refused, 2 and 60 are fine", function()
		t.eq(edit(fresh(), "add", 33, 31, 33, 31).reason, "bad_args", "1 cell")
		local s = fresh()
		local r = edit(s, "add", 33, 31, 33, 32)
		t.eq(r.reason, "ok", "2 cells")
		t.eq(r.id, "w_add_1")
		-- 60 cells needs a long clear row: merge the dining room and the kitchen first
		local m = fresh()
		t.eq(edit(m, "remove", "w_dining_kitchen").reason, "ok")
		t.eq(edit(m, "add", 32, 35, 92, 35).reason, "bad_args", "61 cells")
		t.eq(edit(m, "add", 33, 35, 92, 35).reason, "ok", "60 cells")
		-- a vertical run counts the same way, and either end may come first
		t.eq(edit(fresh(), "add", 33, 40, 33, 31).reason, "ok", "end first")
	end)

	t.test("an added run is normalised and gets a server made id", function()
		local s = fresh()
		t.eq(edit(s, "add", 33, 40, 33, 31).id, "w_add_1")
		t.eq(edit(s, "add", 50, 35, 40, 35).id, "w_add_2")
		local added = s:snapshot().walls.added
		t.eq(added[1].a, { x = 33, z = 31 })
		t.eq(added[1].b, { x = 33, z = 40 })
		t.eq(added[2].a, { x = 40, z = 35 })
		t.eq(added[2].b, { x = 50, z = 35 })
		t.eq(edit(s, "door", "w_add_1", 1).id, "d_cut_1")
		-- a run removed again frees its id; the client never names one
		t.eq(edit(s, "remove", "w_add_1").reason, "ok")
		t.eq(edit(s, "add", 33, 31, 33, 40).id, "w_add_1")
	end)

	t.test("add refuses diagonals, the grid edge, walls and doorway cells", function()
		local s = fresh()
		t.eq(edit(s, "add", 33, 31, 34, 33).reason, "bad_args", "diagonal")
		t.eq(edit(s, "add", 33, 50, 33, 60).reason, "out_of_bounds", "off the grid")
		t.eq(edit(s, "add", -3, 40, 3, 40).reason, "out_of_bounds", "negative")
		-- the dining to kitchen wall is cell column 58, its doorway is z 40 to 45
		t.eq(edit(s, "add", 58, 30, 58, 35).reason, "overlap", "on a wall")
		t.eq(edit(s, "add", 50, 42, 60, 42).reason, "overlap", "across a doorway")
	end)

	t.test("add refuses cells with an item footprint (occupied)", function()
		local s = fresh()
		-- the trestle table is centred on cell (44, 43)
		local r = edit(s, "add", 44, 38, 44, 48)
		t.eq(r.reason, "occupied")
		t.ok(r.id ~= nil and s:get(r.id) ~= nil, "the blocking item is named")
		-- take the table and its chairs away and the run is fine
		for _, id in { "k9", "k10", "k11", "k12", "k13" } do
			s:remove(id)
		end
		t.eq(edit(s, "add", 44, 38, 44, 48).reason, "ok")
	end)

	t.test("add keeps 0.8 m clear in front of a doorway", function()
		local s = fresh()
		-- the dining side strip of the doorway (z 40 to 45) reaches about 5 cells west of x = 58
		t.eq(edit(s, "add", 53, 43, 56, 43).reason, "overlap", "inside the strip")
		t.eq(edit(s, "add", 53, 47, 56, 47).reason, "ok", "just beside it")
		-- a run that ends at the strip's edge is still outside it
		t.eq(edit(s, "add", 51, 41, 51, 44).reason, "ok")
		t.eq(edit(fresh(), "add", 52, 41, 52, 44).reason, "overlap")
	end)

	t.test("a run may not seal a room, and a doorway may not be closed on one", function()
		local s = fresh()
		s:remove("k14") -- the lamp stands where the doorway strip goes
		t.eq(edit(s, "add", 30, 50, 40, 50).reason, "ok")
		-- the region north of it needs a way in before it can be walled
		t.eq(edit(s, "add", 40, 51, 40, 56).reason, "sealed")
		local d = edit(s, "door", "w_add_1", 2)
		t.eq(d.reason, "ok")
		t.eq(edit(s, "add", 40, 51, 40, 56).reason, "ok", "the doorway is its way in")
		local r = edit(s, "close", d.id)
		t.eq(r.reason, "sealed")
		t.eq(s:snapshot().walls.closed[d.id :: string], nil, "nothing changed")
	end)

	t.test("both sides must be in scope", function()
		local s = fresh("kitchen")
		-- exterior and out of scope runs
		t.eq(edit(s, "remove", "ex_n_kitchen").reason, "out_of_scope", "exterior")
		t.eq(edit(s, "remove", "w_living_kitchen").reason, "out_of_scope", "living on one side")
		t.eq(edit(s, "remove", "w_ridge_dl").reason, "out_of_scope", "living and dining")
		t.eq(edit(s, "remove", "w_east_b").reason, "out_of_scope", "bedroom on one side")
		t.eq(edit(s, "remove", "nope").reason, "not_found")
		t.eq(edit(s, "door", "w_living_kitchen", 1).reason, "out_of_scope")
		t.eq(edit(s, "close", "d_living_dining").reason, "out_of_scope")
		t.eq(edit(s, "close", "nope").reason, "not_found")
		-- a run inside another room or scope
		t.eq(edit(s, "add", 10, 5, 10, 12).reason, "out_of_scope", "bedroom 2")
		t.eq(edit(s, "add", 40, 5, 40, 12).reason, "out_of_scope", "living room")
		-- the same wall is fine from a scope that holds both of its rooms
		t.eq(edit(fresh("bath"), "remove", "w_bed2_baths").reason, "out_of_scope", "bedroom 2 above the bath")
		-- living and entry are both in the living scope: the scope check passes (an item may still block)
		t.ok(edit(fresh("living"), "door", "w_living_entry", 1).reason ~= "out_of_scope", "living to entry")
		t.eq(edit(fresh("kitchen"), "door", "w_living_entry", 1).reason, "out_of_scope")
	end)

	t.test("remove is refused while a wall mounted item stands on the run", function()
		local s = fresh("bath")
		-- the towel bar b7 hangs on the bath face of the bath to hall wall
		local r = edit(s, "remove", "w_bath_hall")
		t.eq(r.reason, "occupied")
		t.eq(r.id, "b7")
		t.eq(s:remove("b7").reason, "ok")
		t.eq(edit(s, "remove", "w_bath_hall").reason, "ok")
	end)

	t.test("a door item goes with its doorway when the run goes or the doorway closes", function()
		local house = Zones.house
		local geo = HouseGeo.build(house)
		local seeds = (house.scopes.bath :: Types.ScopeDef).seeds
		local door: Types.Placement =
			{ id = "dr1", itemId = "door_hollow_075", swatch = 1, cellX = 0, cellZ = 0, rot = 0, wall = "d_bath_hall" }
		local out = WallEdit.apply({
			house = house,
			edits = CellMap.noEdits(),
			geo = geo,
			seeds = seeds,
			placements = { door },
		}, { kind = "remove", runId = "w_bath_hall" } :: any)
		t.eq(out.reason, "ok")
		t.eq(out.removeItems, { "dr1" })
		-- the bath's only way in is that doorway: closing it is refused (sealed)
		local sealed = WallEdit.apply(
			{ house = house, edits = CellMap.noEdits(), geo = geo, seeds = seeds, placements = {} },
			{ kind = "close", doorId = "d_bath_hall" } :: any
		)
		t.eq(sealed.reason, "sealed")
		-- the kitchen and dining room each have another way in, so their doorway closes
		local inKitchen: Types.Placement = {
			id = "dr2",
			itemId = "door_hollow_09",
			swatch = 1,
			cellX = 0,
			cellZ = 0,
			rot = 0,
			wall = "d_dining_kitchen",
		}
		local free = WallEdit.apply({
			house = house,
			edits = CellMap.noEdits(),
			geo = geo,
			seeds = (house.scopes.kitchen :: Types.ScopeDef).seeds,
			placements = { inKitchen },
		}, { kind = "close", doorId = "d_dining_kitchen" } :: any)
		t.eq(free.reason, "ok")
		t.eq(free.removeItems, { "dr2" })
	end)

	t.test("the state removes a door item with its doorway, refunds it and undoes both together", function()
		local s = fresh()
		-- the start hollow core door stands in the dining to kitchen doorway
		t.ok(s:get("dr_d_dining_kitchen") ~= nil, "start door")
		local before = s:snapshot().spent
		t.eq(edit(s, "close", "d_dining_kitchen").reason, "ok")
		t.eq(s:get("dr_d_dining_kitchen"), nil, "the door item is gone")
		t.eq(s:snapshot().spent, before + 380 + DOOR, "close fee plus the door coming out")
		t.eq(s:undo().ok, true)
		t.ok(s:get("dr_d_dining_kitchen") ~= nil, "undo brings it back with the doorway")
		t.eq(s:snapshot().spent, before)
		t.eq(s:snapshot().walls.closed.d_dining_kitchen, nil)
	end)

	t.test("a pair of rooms joined only to each other is sealed", function()
		-- edits as the rules would have built them: a nook off the dining room cut in two, the
		-- inner half reached only through the outer one
		local house = Zones.house
		local edits = CellMap.noEdits()
		table.insert(edits.added, { id = "w_add_1", a = { x = 30, z = 50 }, b = { x = 40, z = 50 } })
		table.insert(edits.added, { id = "w_add_2", a = { x = 40, z = 51 }, b = { x = 40, z = 56 } })
		table.insert(edits.added, { id = "w_add_3", a = { x = 30, z = 55 }, b = { x = 38, z = 55 } })
		table.insert(edits.added, { id = "w_add_4", a = { x = 39, z = 55 }, b = { x = 39, z = 56 } })
		table.insert(edits.doors, { id = "d_cut_1", run = "w_add_1", at = 2, width = 6 })
		table.insert(edits.doors, { id = "d_cut_2", run = "w_add_3", at = 1, width = 6 })
		local geo = HouseGeo.build(house, edits)
		local nook = 0
		for _, r in geo.zone.rooms do
			if string.sub(r.id, 1, 5) == "room_" then
				nook += 1
			end
		end
		t.eq(nook, 2, "two new rooms")
		local seeds = (house.scopes.kitchen :: Types.ScopeDef).seeds
		local out = WallEdit.apply(
			{ house = house, edits = edits, geo = geo, seeds = seeds, placements = {} },
			{ kind = "close", doorId = "d_cut_1" } :: any
		)
		t.eq(out.reason, "sealed", "both nook rooms still have a doorway, but none leads out")
		local inner = WallEdit.apply(
			{ house = house, edits = edits, geo = geo, seeds = seeds, placements = {} },
			{ kind = "close", doorId = "d_cut_2" } :: any
		)
		t.eq(inner.reason, "sealed", "the inner room alone would be cut off")
	end)

	t.test("a doorway keeps one cell from the run ends and from other doorways", function()
		-- the dining to kitchen run is cells z 29 to 56 (28 cells); its doorway is cells 11 to 16
		local function cut(at: number): string
			return edit(fresh(), "door", "w_dining_kitchen", at).reason
		end
		t.eq(cut(0), "bad_args", "touches the run end")
		t.eq(cut(1), "ok", "one cell from the end")
		t.eq(cut(4), "ok", "one cell from the doorway")
		t.eq(cut(5), "bad_args", "touches the doorway")
		t.eq(cut(9), "bad_args", "over the doorway")
		t.eq(cut(21), "ok", "one cell from the far end")
		t.eq(cut(22), "bad_args", "touches the far end")
		t.eq(cut(-1), "bad_args")
	end)

	t.test("a doorway needs floor on both sides", function()
		local s = fresh()
		-- a short run ending against the dining to kitchen wall leaves wall beside cells 33 to 38
		t.eq(edit(s, "add", 50, 35, 57, 35).reason, "ok")
		t.eq(edit(s, "door", "w_dining_kitchen", 4).reason, "overlap")
		t.eq(edit(s, "door", "w_dining_kitchen", 12).reason, "bad_args", "over the start doorway")
		-- the bath to hall run has a doorway at 2 to 6, so nothing fits between it and the end
		local bath = fresh("bath")
		t.eq(edit(bath, "door", "w_bath_hall", 7).reason, "bad_args", "touches the doorway")
		t.eq(edit(bath, "door", "w_bath_hall", 8).reason, "bad_args", "touches the run end")
	end)

	t.test("a doorway cut is refused over an item in its keep-clear strip", function()
		local s = fresh()
		-- the table stands within 0.8 m of cells 33 to 38 of a doorway at z = 50 on a row crossing it
		s:remove("k14")
		t.eq(edit(s, "add", 30, 50, 45, 50).reason, "ok")
		local r = edit(s, "door", "w_add_1", 8)
		t.eq(r.reason, "occupied")
		t.ok(r.id ~= nil and s:get(r.id) ~= nil)
	end)

	t.test("every argument the remote sends is checked", function()
		local nan, inf = 0 / 0, math.huge
		t.ok(ArgCheck.editWall("remove", "w_x"))
		t.ok(ArgCheck.editWall("close", "d_x"))
		t.ok(ArgCheck.editWall("add", 1, 2, 3, 4))
		t.ok(ArgCheck.editWall("door", "w_x", 3))
		t.ok(ArgCheck.editWall("move", "w_x", 1, 2, 3, 4))
		t.ok(not ArgCheck.editWall("explode", "w_x"))
		t.ok(not ArgCheck.editWall(nil))
		t.ok(not ArgCheck.editWall(5, "w_x"))
		t.ok(not ArgCheck.editWall({}, "w_x"))
		t.ok(not ArgCheck.editWall("remove", nil))
		t.ok(not ArgCheck.editWall("remove", 5))
		t.ok(not ArgCheck.editWall("remove", ""))
		t.ok(not ArgCheck.editWall("remove", string.rep("r", 33)))
		t.ok(not ArgCheck.editWall("remove", "w_x", 1), "extra argument")
		t.ok(not ArgCheck.editWall("remove", "w_x", nil, nil, nil, nil, 1), "extra argument past the fifth")
		t.ok(not ArgCheck.editWall("add", 1, 2, 3, 4, 5))
		t.ok(not ArgCheck.editWall("add", 1, 2, 3))
		t.ok(not ArgCheck.editWall("add", 1.5, 2, 3, 4))
		t.ok(not ArgCheck.editWall("add", nan, 2, 3, 4))
		t.ok(not ArgCheck.editWall("add", 1, inf, 3, 4))
		t.ok(not ArgCheck.editWall("add", 1, 2, -inf, 4))
		t.ok(not ArgCheck.editWall("add", 1, 2, 3, "4"))
		t.ok(not ArgCheck.editWall("add", -1, 2, 3, 4))
		t.ok(not ArgCheck.editWall("add", 1, 2, 3, 100000))
		t.ok(not ArgCheck.editWall("add", true, 2, 3, 4))
		t.ok(not ArgCheck.editWall("add", {}, 2, 3, 4))
		t.ok(not ArgCheck.editWall("door", "w_x", nan))
		t.ok(not ArgCheck.editWall("door", "w_x", inf))
		t.ok(not ArgCheck.editWall("door", "w_x", 1.25))
		t.ok(not ArgCheck.editWall("door", "w_x"))
		t.ok(not ArgCheck.editWall("close", "d_x", "extra"))
		t.ok(not ArgCheck.editWall("move", "w_x", 1, 2, 3))
		t.ok(not ArgCheck.editWall("move", "w_x", 1, 2, 3, nan))
		t.ok(not ArgCheck.editWall("move", 7, 1, 2, 3, 4))
	end)

	t.test("the state refuses bad arguments on its own too", function()
		local s = fresh()
		local nan = 0 / 0
		t.eq(edit(s, "add", nan, 2, 3, 4).reason, "bad_args")
		t.eq(edit(s, "add", 1, math.huge, 3, 4).reason, "bad_args")
		t.eq(edit(s, "add", 1.5, 2, 3, 4).reason, "bad_args")
		t.eq(edit(s, "add", "1", 2, 3, 4).reason, "bad_args")
		t.eq(edit(s, "remove", 5).reason, "bad_args")
		t.eq(edit(s, "remove", {}).reason, "bad_args")
		t.eq(edit(s, "door", "w_dining_kitchen", nan).reason, "bad_args")
		t.eq(edit(s, "door", "w_dining_kitchen", 4.5).reason, "bad_args")
		t.eq(edit(s, "close", 5).reason, "bad_args")
		t.eq(edit(s, "bogus").reason, "bad_args")
		t.eq(edit(s, nil).reason, "bad_args")
		t.eq(edit(s, "remove", "w_dining_kitchen", 1).reason, "bad_args", "extra argument")
		t.eq(s:snapshot().canUndo, false, "nothing was recorded")
	end)

	t.test("a locked house takes no wall edits", function()
		local s = fresh()
		s:lock()
		t.eq(edit(s, "remove", "w_dining_kitchen").reason, "time_up")
	end)

	t.test("costs: demolition, beam, new wall, doorway cut and close", function()
		local runs = Zones.house.runs
		local none = CellMap.noEdits()
		t.eq(Budget.wallCost(runs, none), 0)
		-- w_dining_kitchen is 28 cells = 4.2 m, load bearing: 4.2 x 120 + 1,800
		local e1 = CellMap.noEdits()
		e1.removed.w_dining_kitchen = true
		t.eq(Budget.wallCost(runs, e1), 504 + 1800)
		-- w_bath_hall is 14 cells = 2.1 m, not load bearing
		local e2 = CellMap.noEdits()
		e2.removed.w_bath_hall = true
		t.eq(Budget.wallCost(runs, e2), 252)
		-- a new wall of 11 cells = 1.65 m
		local e3 = CellMap.noEdits()
		table.insert(e3.added, { id = "w_add_1", a = { x = 30, z = 50 }, b = { x = 40, z = 50 } })
		t.eq(Budget.wallCost(runs, e3), 363)
		table.insert(e3.doors, { id = "d_cut_1", run = "w_add_1", at = 2, width = 6 })
		t.eq(Budget.wallCost(runs, e3), 363 + 450)
		e3.closed.d_cut_1 = true
		e3.closed.d_dining_kitchen = true
		t.eq(Budget.wallCost(runs, e3), 363 + 450 + 380 * 2)
	end)

	t.test("the state's spend follows each edit and undo refunds it exactly", function()
		local s = fresh()
		t.eq(s:snapshot().spent, 0)
		t.eq(edit(s, "remove", "w_dining_kitchen").cost, nil)
		t.eq(s:snapshot().spent, 2304 + DOOR)
		t.eq(edit(s, "add", 33, 35, 40, 35).reason, "ok")
		t.eq(s:snapshot().spent, 2304 + DOOR + 264, "8 cells = 1.2 m")
		t.eq(edit(s, "add", 33, 31, 33, 32).reason, "ok")
		t.eq(s:snapshot().spent, 2304 + DOOR + 264 + 66)
		t.eq(s:undo().ok, true)
		t.eq(s:snapshot().spent, 2304 + DOOR + 264)
		t.eq(s:undo().ok, true)
		t.eq(s:snapshot().spent, 2304 + DOOR)
		t.eq(s:undo().ok, true)
		t.eq(s:snapshot().spent, 0)
		t.eq(s:redo().ok, true)
		t.eq(s:snapshot().spent, 2304 + DOOR)
		-- the edit's own cost line comes from WallEdit
		local house = Zones.house
		local geo = HouseGeo.build(house)
		local out = WallEdit.apply({
			house = house,
			edits = CellMap.noEdits(),
			geo = geo,
			seeds = (house.scopes.kitchen :: Types.ScopeDef).seeds,
			placements = {},
		}, { kind = "remove", runId = "w_dining_kitchen" } :: any)
		t.eq(out.cost, 2304)
	end)

	t.test("removing a run leaves a damaged strip patch that costs $40 per metre to patch", function()
		local s = fresh()
		t.ok(surface(s, "floor_strip_w_dining_kitchen") == nil)
		t.eq(edit(s, "remove", "w_dining_kitchen").reason, "ok")
		local strip = surface(s, "floor_strip_w_dining_kitchen")
		t.ok(strip ~= nil, "the strip is a surface")
		t.eq((strip :: Types.Surface).cond, "damaged")
		t.eq((strip :: Types.Surface).flaw, "crack")
		t.eq((strip :: Types.Surface).kind, "floor")
		local info = (s:zone().surfaceInfo :: { [string]: Types.SurfaceInfo }).floor_strip_w_dining_kitchen
		t.eq(info.room, "kitchen", "part of the merged room")
		-- the strip is 28 cells long: 4.2 m x $40
		local before = s:snapshot().spent
		t.eq(s:renovate("floor_strip_w_dining_kitchen", "replace", TILE).reason, "ok")
		t.eq(s:snapshot().spent - before, 168)
		-- the faces of the removed run are gone with their reno
		local ids = surfaceIds(s)
		t.ok(not has(ids, "wall_w_dining_kitchen_a") and not has(ids, "wall_w_dining_kitchen_b"))
		t.ok(has(ids, "floor_kitchen") and has(ids, "floor_dining"), "the two patches keep their ids")
	end)

	t.test("a strip is free once the whole floor of its room is replaced", function()
		local function spendAfter(withStrip: boolean): number
			local s = fresh()
			edit(s, "remove", "w_dining_kitchen")
			if withStrip then
				s:renovate("floor_strip_w_dining_kitchen", "replace", TILE)
			end
			s:renovate("floor_kitchen", "replace", TILE)
			s:renovate("floor_dining", "replace", TILE)
			return s:snapshot().spent
		end
		t.eq(spendAfter(true), spendAfter(false))
		-- with only one patch replaced the strip still costs
		local s = fresh()
		edit(s, "remove", "w_dining_kitchen")
		s:renovate("floor_kitchen", "replace", TILE)
		local base = s:snapshot().spent
		s:renovate("floor_strip_w_dining_kitchen", "replace", TILE)
		t.eq(s:snapshot().spent - base, 168)
	end)

	t.test("the merged kitchen and dining room is one room in scope", function()
		local s = fresh()
		t.ok(scopeHas(s, "dining") and scopeHas(s, "kitchen"))
		t.eq(edit(s, "remove", "w_dining_kitchen").reason, "ok")
		t.ok(scopeHas(s, "kitchen"))
		t.ok(not scopeHas(s, "dining"), "the dining id is gone")
		-- a table across the old wall line is one room now
		t.eq(s:place("table_dining6", 1, 58, 45, 0).reason, "ok")
		-- finishes stay with their patches
		t.eq((surface(s, "floor_dining") :: Types.Surface).cond, "damaged")
		t.eq((surface(s, "floor_kitchen") :: Types.Surface).cond, "worn")
		-- and the merged room is still refused to another scope
		local living = fresh("living")
		t.eq(edit(living, "remove", "w_dining_kitchen").reason, "out_of_scope")
	end)

	t.test("splitting a room carries the floor finish to both halves", function()
		local s = fresh()
		t.eq(s:renovate("floor_kitchen", "replace", TILE).reason, "ok")
		t.eq(edit(s, "add", 59, 47, 92, 47).reason, "ok")
		t.eq(edit(s, "door", "w_add_1", 2).reason, "ok")
		t.eq(edit(s, "add", 93, 47, 94, 47).reason, "ok")
		local pieces: { Types.Surface } = {}
		for _, sf in s:snapshot().surfaces do
			if string.sub(sf.id, 1, 14) == "floor_kitchen@" then
				table.insert(pieces, sf)
			end
		end
		t.eq(#pieces, 2, "one piece per half")
		for _, sf in pieces do
			t.eq(sf.reno.replaced, TILE)
		end
		t.ok(surface(s, "floor_kitchen") == nil, "no piece keeps the whole patch id")
		-- both halves are in the kitchen scope (origins), so the new part takes edits too
		t.eq(#s:zone().scopeRooms :: { string }, 4) -- both kitchen halves, dining and the deck
		-- the new wall's own faces are surfaces of the two halves
		t.ok(has(surfaceIds(s), "wall_w_add_1_a") and has(surfaceIds(s), "wall_w_add_1_b"))
		-- money is the same as before the split plus the walls (area is split, not changed)
		local cost = Budget.wallCost(Zones.house.runs, s:snapshot().walls)
		t.eq(cost, 1122 + 450 + 66, "34 + 2 cells at $220 per metre, a doorway")
		-- undo all three edits: the whole patch is back with its finish
		for _ = 1, 3 do
			t.eq(s:undo().ok, true)
		end
		t.eq((surface(s, "floor_kitchen") :: Types.Surface).reno.replaced, TILE)
		t.ok(surface(s, "wall_w_add_1_a") == nil)
	end)

	t.test("undo and redo of an edit restore surfaces and money exactly", function()
		local s = fresh()
		local base = s:snapshot()
		t.eq(edit(s, "remove", "w_dining_kitchen").reason, "ok")
		t.eq(s:renovate("floor_strip_w_dining_kitchen", "replace", TILE).reason, "ok")
		t.eq(s:renovate("floor_dining", "replace", TILE).reason, "ok")
		t.eq(s:undo().ok, true)
		t.eq(s:undo().ok, true)
		t.eq(s:undo().ok, true)
		local back = s:snapshot()
		t.eq(back.surfaces, base.surfaces)
		t.eq(back.spent, base.spent)
		t.eq(back.walls, base.walls)
		t.eq(back.canUndo, false)
		t.eq(back.canRedo, true)
		-- geometry is back too: the old wall blocks a table again
		t.eq(s:place("table_dining6", 1, 58, 45, 0).reason, "out_of_bounds")
		t.eq(s:redo().ok, true)
	end)

	t.test("redo replays the edit and its surfaces", function()
		local s = fresh()
		local base = s:snapshot()
		edit(s, "remove", "w_dining_kitchen")
		s:renovate("floor_strip_w_dining_kitchen", "replace", TILE)
		local after = s:snapshot()
		s:undo()
		s:undo()
		t.eq(s:snapshot().surfaces, base.surfaces)
		t.eq(s:redo().ok, true)
		t.eq(s:redo().ok, true)
		local again = s:snapshot()
		t.eq(again.surfaces, after.surfaces)
		t.eq(again.spent, after.spent)
		t.eq(again.walls, after.walls)
		-- a new edit clears the redo stack as usual
		s:undo()
		t.eq(edit(s, "add", 33, 31, 33, 40).reason, "ok")
		t.eq(s:redo().reason, "nothing_to_redo")
	end)

	t.test("move is remove plus add in one undo step", function()
		local s = fresh()
		t.eq(edit(s, "add", 33, 31, 33, 40).reason, "ok")
		local before = s:snapshot()
		local r = edit(s, "move", "w_add_1", 36, 31, 36, 40)
		t.eq(r.reason, "ok")
		local moved = s:snapshot().walls
		t.eq(#moved.added, 1)
		t.eq(moved.added[1].a, { x = 36, z = 31 })
		t.eq(s:undo().ok, true)
		local back = s:snapshot()
		t.eq(back.walls, before.walls, "one undo returns to the run's first place")
		t.eq(back.spent, before.spent)
		t.eq(back.surfaces, before.surfaces)
		-- moving a start run: remove plus new wall, still one step
		local m = fresh()
		local base = m:snapshot().spent
		t.eq(edit(m, "move", "w_dining_kitchen", 62, 29, 62, 56).reason, "ok")
		local w = m:snapshot().walls
		t.eq(w.removed.w_dining_kitchen, true)
		t.eq(#w.added, 1)
		t.eq(m:snapshot().spent, base + 2304 + DOOR + 924, "demolition and beam, then 28 cells at $220 per metre")
		t.eq(m:undo().ok, true)
		t.eq(m:snapshot().spent, base)
		t.eq(m:snapshot().canUndo, false)
	end)

	t.test("move refuses what remove or add would refuse", function()
		local s = fresh()
		t.eq(edit(s, "move", "w_living_kitchen", 60, 30, 60, 36).reason, "out_of_scope")
		t.eq(edit(s, "move", "w_dining_kitchen", 62, 29, 62, 29).reason, "bad_args", "1 cell")
		t.eq(edit(s, "move", "w_dining_kitchen", 62, 29, 63, 30).reason, "bad_args", "diagonal")
		t.eq(edit(s, "move", "w_dining_kitchen", 10, 5, 10, 12).reason, "out_of_scope", "into the bedroom")
		t.eq(s:snapshot().canUndo, false, "a refused move changes nothing")
		t.eq(s:snapshot().walls.removed.w_dining_kitchen, nil)
	end)

	t.test("cut then close a doorway", function()
		local s = fresh()
		local cut = edit(s, "door", "w_dining_kitchen", 4)
		t.eq(cut.reason, "ok")
		t.eq(cut.id, "d_cut_1")
		t.eq(s:snapshot().spent, 450)
		local d = s:snapshot().walls.doors[1]
		t.eq(d.width, 6)
		t.eq(d.at, 4)
		-- the new doorway is a doorway: it takes a keep-clear strip
		local clear = false
		for _, c in s:zone().clearances :: { Types.Clearance } do
			clear = clear or c.id == "clear/d_cut_1/a"
		end
		t.ok(clear)
		-- closing a doorway cut this round just takes the cut back: no $450, no $380
		t.eq(edit(s, "close", "d_cut_1").reason, "ok")
		t.eq(s:snapshot().spent, 0)
		t.eq(#s:snapshot().walls.doors, 0)
		t.eq(s:snapshot().walls.closed.d_cut_1, nil)
		t.eq(edit(s, "close", "d_cut_1").reason, "not_found", "already gone")
		-- the start doorway closes for $380
		t.eq(edit(s, "close", "d_dining_kitchen").reason, "ok")
		t.eq(s:snapshot().spent, 380 + DOOR)
		t.eq(s:undo().ok, true)
		t.eq(s:undo().ok, true)
		t.eq(s:snapshot().spent, 450)
		t.eq(s:undo().ok, true)
		t.eq(s:snapshot().spent, 0)
	end)

	t.test("removing a run takes its doorways and their edits with it", function()
		local s = fresh()
		t.eq(edit(s, "door", "w_dining_kitchen", 4).reason, "ok")
		t.eq(edit(s, "close", "d_dining_kitchen").reason, "ok")
		t.eq(edit(s, "remove", "w_dining_kitchen").reason, "ok")
		local w = s:snapshot().walls
		t.eq(#w.doors, 0)
		t.eq(w.closed.d_dining_kitchen, nil)
		t.eq(s:snapshot().spent, 2304 + DOOR)
		-- removing a run the player added just drops it
		local a = fresh()
		edit(a, "add", 33, 31, 33, 40)
		t.eq(edit(a, "remove", "w_add_1").reason, "ok")
		t.eq(#a:snapshot().walls.added, 0)
		t.eq(a:snapshot().spent, 0)
	end)

	t.test("setEdits re-checks placed items and leaves the state alone when one is hit", function()
		local s = fresh("bath")
		local edits = CellMap.noEdits()
		edits.removed.w_bath_hall = true
		local r = HouseState.setEdits(s, edits)
		t.eq(r.reason, "occupied")
		t.eq(r.id, "b7")
		t.eq(s:snapshot().walls.removed.w_bath_hall, nil)
		s:remove("b7")
		t.eq(HouseState.setEdits(s, edits).reason, "ok")
		t.eq(s:snapshot().walls.removed.w_bath_hall, true)
		t.ok(surface(s, "floor_strip_w_bath_hall") ~= nil)
	end)

	t.test("the live zone follows the edits", function()
		local s = fresh()
		local walls, rooms = s:zone().walls, s:zone().rooms
		edit(s, "remove", "w_dining_kitchen")
		local after = s:zone()
		t.ok(after.rooms ~= rooms, "new room list")
		t.ok(after.walls ~= walls, "new wall list")
		local ss = after.startSurfaces :: { Types.StartSurface }
		local found = false
		for _, st in ss do
			found = found or st.id == "floor_strip_w_dining_kitchen"
		end
		t.ok(found, "the strip has a start look the painter can read")
	end)

	t.test("a fix on a wall that a split renames still counts once all its pieces are good", function()
		local s = fresh()
		local function done(id: string): boolean
			for _, f in s:snapshot().fixes do
				if f.id == id then
					return f.done
				end
			end
			return false
		end
		t.eq(done("floor"), false)
		s:renovate("floor_dining", "replace", TILE)
		t.eq(done("floor"), true)
		edit(s, "remove", "w_dining_kitchen")
		t.eq(done("floor"), true, "the floor patch keeps its id and finish through a merge")
	end)

	-- a kitchen wall split by a new wall into two rooms, then merged again
	local function splitKitchen(): HouseState.State
		local s = fresh()
		t.eq(edit(s, "add", 59, 36, 90, 36).reason, "ok")
		t.eq(edit(s, "door", "w_add_1", 1).reason, "ok")
		t.eq(edit(s, "add", 91, 36, 94, 36).reason, "ok")
		return s
	end

	t.test("a merged wall piece takes the worst condition among the pieces it covers", function()
		local s = splitKitchen()
		local halves: { string } = {}
		for _, id in surfaceIds(s) do
			if string.sub(id, 1, 24) == "wall_w_dining_kitchen_b@" then
				table.insert(halves, id)
			end
		end
		t.eq(#halves, 2, "the wall face split in two")
		-- replace the finish of the half that keeps the kitchen id; the other stays worn
		local kitchenHalf = "wall_w_dining_kitchen_b@kitchen"
		t.ok(has(halves, kitchenHalf))
		local WALL_NEW = (Ladder.options("wall", "replace"))[1]
		t.eq(s:renovate(kitchenHalf, "replace", WALL_NEW).reason, "ok")
		t.eq(edit(s, "remove", "w_add_1").reason, "ok")
		local merged = surface(s, "wall_w_dining_kitchen_b")
		t.ok(merged ~= nil, "one piece again")
		local m = merged :: Types.Surface
		t.eq(m.cond, "worn")
		t.eq(m.reno.replaced, nil, "the replaced half does not hide the worn one")
	end)

	t.test("wall history entries hold no geometry", function()
		local s = splitKitchen()
		local internal: any = s
		local n = 0
		for _, entry in internal.undoStack do
			for _, ch in entry.changes do
				if ch.kind == "walls" then
					n += 1
					t.eq(ch.wallsBefore.geo, nil)
					t.eq(ch.wallsAfter.geo, nil)
				end
			end
		end
		t.eq(n, 3)
		-- undo and redo still rebuild the live geometry
		local rooms = #(s:zone().rooms :: { Types.RoomRect })
		t.eq(s:undo().ok, true)
		t.ok(#(s:zone().rooms :: { Types.RoomRect }) ~= rooms)
		t.eq(s:redo().ok, true)
		t.eq(#(s:zone().rooms :: { Types.RoomRect }), rooms)
		t.eq(s:undo().ok, true)
		t.eq(s:undo().ok, true)
		t.eq(s:undo().ok, true)
		t.eq(#s:snapshot().walls.added, 0)
		t.eq(s:zone().surfaceInfo ~= nil, true)
	end)

	t.test("fixes follow the base of their target: removed towel, removed wall, mildew still damaged", function()
		local s = fresh("bath")
		local function done(id: string): boolean
			for _, f in s:snapshot().fixes do
				if f.id == id then
					return f.done
				end
			end
			return false
		end
		t.eq(s:remove("b7").reason, "ok")
		t.eq(edit(s, "remove", "w_bath_hall").reason, "ok")
		t.ok(surface(s, "wall_w_baths_bed3_a") ~= nil, "the face piece lost its @room suffix")
		t.eq(done("mildew"), false, "the mildew wall is still there, still damaged")
		t.eq(done("towel"), true)
		-- clean the renamed piece and the fix is done
		t.eq(s:renovate("wall_w_baths_bed3_a", "replace", (Ladder.options("wall", "replace"))[1]).reason, "ok")
		t.eq(done("mildew"), true)
	end)

	t.test("a fix whose wall the player took down is done only when that run was removed", function()
		local zone: Types.ZoneDef = {
			id = "z",
			zoneId = "bath",
			reference = 0,
			icon = "",
			size = { x = 1, z = 1 },
			rooms = {},
			walls = {},
			wallHeight = 2,
			wallThickness = 0.1,
			fixes = { { id = "m", target = "wall_w_x_a@bath", icon = "stain" } },
		} :: any
		local like = { placements = {}, surfaces = {} }
		t.eq(Budget.fixStatus(zone, like)[1].done, false, "no pieces and no removal")
		t.eq(Budget.fixStatus(zone, like, {})[1].done, false)
		t.eq(Budget.fixStatus(zone, like, { w_y = true })[1].done, false, "another run")
		t.eq(Budget.fixStatus(zone, like, { w_x = true })[1].done, true)
	end)

	t.test("a surprise on a face reveals through the renamed piece", function()
		local like = {
			placements = {},
			surfaces = {
				{
					id = "wall_w_baths_bed3_a",
					kind = "wall",
					ref = "w_baths_bed3_a",
					cond = "damaged",
					flaw = "water",
					reno = { replaced = (Ladder.options("wall", "replace"))[1] },
				},
			},
		}
		local drawn = { { id = "sx", target = "wall_w_baths_bed3_a@bath", cost = 100 } }
		t.eq(#Budget.revealed(like :: any, drawn), 1)
	end)

	t.test("a floor item against a removed run goes free standing; undo restores its wall ref", function()
		local l = fresh("living")
		local before = l:get("l4") :: Types.Placement
		t.eq(before.wall, "w_living_entry")
		local r = edit(l, "remove", "w_living_entry")
		t.eq(r.reason, "ok")
		local now = l:get("l4") :: Types.Placement
		t.eq(now.wall, nil)
		t.eq(now.face, nil)
		t.ok(math.abs(now.cellX - before.cellX) <= 1 and math.abs(now.cellZ - before.cellZ) <= 1, "stays put")
		t.eq(l:undo().ok, true)
		local back = l:get("l4") :: Types.Placement
		t.eq(back.wall, "w_living_entry")
		t.eq(back.face, before.face)
		t.eq(back.cellX, before.cellX)
		t.eq(back.cellZ, before.cellZ)
		t.eq(edit(l, "remove", "w_living_entry").reason, "ok")
		t.eq((l:get("l4") :: Types.Placement).wall, nil)
		t.eq(l:undo().ok, true)
		t.eq(l:redo().ok, true)
		t.eq((l:get("l4") :: Types.Placement).wall, nil, "redo detaches again")
	end)

	t.test("exterior walls follow their room through a merge", function()
		local k = fresh("kitchen")
		t.eq(edit(k, "remove", "w_dining_kitchen").reason, "ok")
		local info = (k:zone().surfaceInfo :: any)["wall_ex_n_dining"]
		t.ok(table.find(k:zone().scopeRooms :: { string }, info.room) ~= nil, "a live room in scope")
		t.ok(k:renovate("wall_ex_n_dining", "clean", nil).reason ~= "out_of_scope")
		local l = fresh("living")
		t.eq(edit(l, "remove", "w_living_entry").reason, "ok") -- l4 is a floor item: it just goes free
		t.ok(l:renovate("wall_ex_s_entry", "clean", nil).reason ~= "out_of_scope")
		-- and back again after undo
		t.eq(k:undo().ok, true)
		t.eq(((k:zone().surfaceInfo :: any)["wall_ex_n_dining"]).room, "dining")
	end)

	t.test("after a split an exterior wall keeps its room while that room still borders it", function()
		local s = splitKitchen()
		local live: { [string]: boolean } = {}
		for _, r in s:zone().rooms :: { Types.RoomRect } do
			live[r.id] = true
		end
		for id, info in s:zone().surfaceInfo :: { [string]: Types.SurfaceInfo } do
			if string.sub(id, 1, 8) == "wall_ex_" then
				t.ok(live[info.room], id .. " has a live room")
			end
		end
		t.eq((s:zone().surfaceInfo :: any)["wall_ex_n_dining"].room, "dining", "untouched room keeps its wall")
	end)
end
