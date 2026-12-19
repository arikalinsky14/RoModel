--!strict
-- Phase 5 task 4b: HouseState refuses everything outside the scope (out_of_scope, server
-- authoritative), the scope helpers fail closed, and wall edits rebuild the geometry.
local T = require("../T")
local Types = require("../../src/shared/Types")
local Zones = require("../../src/shared/zones/Zones")
local Scope = require("../../src/shared/zones/Scope")
local HouseState = require("../../src/shared/house/HouseState")
local HouseGeo = require("../../src/shared/house/HouseGeo")
local CellMap = require("../../src/shared/house/CellMap")
local Grid = require("../../src/shared/placement/Grid")
local PlaceMath = require("../../src/shared/placement/PlaceMath")
local Recipe = require("../../src/shared/furniture/Recipe")

local ITEM = "cab_base60_shaker"

local function stateOf(scope: Types.ZoneId): HouseState.State
	local zone = Zones.get(scope)
	return HouseState.new(zone, zone, nil, Zones.house)
end

-- The first start item standing in `room`.
local function itemIn(zone: Types.ZoneDef, room: string): Types.Placement
	for _, p in zone.startItems or {} do
		if Scope.itemRoom(zone, p) == room then
			return p
		end
	end
	error("no start item in " .. room)
end

return function(t: T.Api)
	t.test("placing in bedroom 2 from the kitchen scope is refused", function()
		local s = stateOf("kitchen")
		local r = s:place(ITEM, 1, 10, 10, 0)
		t.eq(r.reason, "out_of_scope")
		t.eq(r.ok, false)
		t.eq(s:snapshot().canUndo, false)
		-- the kitchen and dining room take it
		t.eq(s:place(ITEM, 1, 75, 44, 0).reason, "ok")
		t.eq(s:place(ITEM, 1, 34, 38, 0).reason, "ok", "dining")
		-- the same cell is fine from the scope that holds it (bed_2 is in no scope, so use the living room)
		t.eq(stateOf("living"):place(ITEM, 1, 40, 10, 0).reason, "ok")
		t.eq(stateOf("kitchen"):place(ITEM, 1, 40, 10, 0).reason, "out_of_scope", "living room from the kitchen")
	end)

	t.test("an overlap in a room outside the scope reads out_of_scope, not overlap", function()
		local zone = Zones.get("kitchen")
		local s = HouseState.new(zone, zone, nil, Zones.house)
		local sofa = itemIn(Zones.get("living"), "living")
		local r = s:place(ITEM, 1, sofa.cellX, sofa.cellZ, sofa.rot)
		t.eq(r.reason, "out_of_scope")
	end)

	t.test("wall items are scoped by the room their face looks into", function()
		local s = stateOf("kitchen")
		-- the kitchen face of the living to kitchen wall is the kitchen's, the living face is not
		t.eq(s:place(ITEM, 1, 64, 31, 12, "w_living_kitchen", "b").reason, "ok")
		t.eq(s:place(ITEM, 1, 64, 27, 0, "w_living_kitchen", "a").reason, "out_of_scope")
		-- exterior wall of a bedroom
		t.eq(s:place(ITEM, 1, 110, 56, 0, "ex_n_bed_main").reason, "out_of_scope")
	end)

	t.test("renovate, remove, move and replace on a bath item from the kitchen scope are refused", function()
		local bathZone = Zones.get("bath")
		local bathItem = itemIn(bathZone, "bath")
		local s = stateOf("kitchen")
		-- start items are the whole house's, so the bath item is in the state but not in this scope
		t.ok(s:get(bathItem.id) ~= nil)
		t.eq(s:renovate(bathItem.id, "clean", nil).reason, "out_of_scope")
		t.eq(s:remove(bathItem.id).reason, "out_of_scope")
		t.eq(
			s:move(bathItem.id, bathItem.cellX, bathItem.cellZ, bathItem.rot, bathItem.wall, bathItem.face).reason,
			"out_of_scope"
		)
		t.eq(s:replace(bathItem.id, ITEM, 1, 75, 44, 0).reason, "out_of_scope")
		t.eq(s:snapshot().canUndo, false)
		t.ok(s:get(bathItem.id) ~= nil)
		-- decor on the bath item is out of scope as well, not bad_args or overlap
		local vanity = s:get("b2")
		t.ok(vanity ~= nil)
		if vanity then
			t.eq(s:place("plant_pothos", 1, vanity.cellX, vanity.cellZ, 0, nil, nil, "b2").reason, "out_of_scope")
		end
		-- the same item from the bath scope is renovated
		t.eq(stateOf("bath"):renovate(bathItem.id, "clean", nil).reason, "ok")
		-- and a kitchen item from the kitchen scope
		t.eq(s:renovate("k1", "clean", nil).reason, "ok")
		-- moving a kitchen item into the living room is refused too
		t.eq(s:move("k9", 40, 20, 0).reason, "out_of_scope")
		t.eq(s:replace("k9", ITEM, 1, 40, 20, 0).reason, "out_of_scope")
	end)

	t.test("surfaces: a face piece is scoped by its own room, whatever the other side is", function()
		local living = stateOf("living")
		t.eq(living:renovate("wall_w_wing_b_b@living", "repaint", "clay").reason, "ok")
		t.eq(living:renovate("wall_w_wing_b_b@dining", "repaint", "clay").reason, "out_of_scope")
		local kitchen = stateOf("kitchen")
		t.eq(kitchen:renovate("wall_w_wing_b_b@dining", "repaint", "clay").reason, "ok")
		t.eq(kitchen:renovate("wall_w_wing_b_b@living", "repaint", "clay").reason, "out_of_scope")
		-- a floor piece of another room, an exterior wall of another room
		t.eq(kitchen:renovate("floor_living", "clean", nil).reason, "out_of_scope")
		t.eq(kitchen:renovate("wall_ex_s_living", "clean", nil).reason, "out_of_scope")
		t.eq(kitchen:renovate("floor_kitchen", "clean", nil).reason, "ok")
	end)

	t.test("a surface the view knows nothing about is out of scope", function()
		local zone = Zones.get("kitchen")
		local content: HouseState.Content = {
			startSurfaces = {
				{
					id = "wall_mystery",
					kind = "wall",
					ref = "mystery",
					color = "#FFFFFF",
					material = "SmoothPlastic",
					cond = "worn",
				},
			},
		}
		local s = HouseState.new(zone, content, nil, Zones.house)
		t.eq(s:renovate("wall_mystery", "clean", nil).reason, "out_of_scope")
		t.eq(s:renovate("wall_nope", "clean", nil).reason, "not_found")
	end)

	t.test("a zone without scopeRooms refuses everything", function()
		local zone = table.clone(Zones.get("kitchen"))
		zone.scopeRooms = nil
		local s = HouseState.new(zone, zone, nil)
		t.eq(s:place(ITEM, 1, 75, 44, 0).reason, "out_of_scope")
		t.eq(s:renovate("k1", "clean", nil).reason, "out_of_scope")
		t.eq(s:renovate("floor_kitchen", "clean", nil).reason, "out_of_scope")
		t.eq(s:remove("k1").reason, "out_of_scope")
		t.eq(s:move("k9", 44, 43, 0).reason, "out_of_scope")
		t.eq(s:replace("k9", ITEM, 1, 44, 43, 0).reason, "out_of_scope")
		t.eq(s:snapshot().canUndo, false)
	end)

	t.test("undo and redo carry no scope check (they restore valid states)", function()
		local s = stateOf("kitchen")
		local r = s:place(ITEM, 1, 75, 44, 0)
		t.eq(s:undo().ok, true)
		t.eq(s:redo().ok, true)
		t.ok(s:get(r.id :: string) ~= nil)
	end)

	t.test("snapshot carries the wall edits and setEdits rebuilds the geometry", function()
		local s = stateOf("kitchen")
		local snap = s:snapshot()
		t.eq(snap.walls, CellMap.noEdits())
		-- a table across the dining to kitchen wall (cell 58 is the wall cell)
		t.eq(s:place("table_dining6", 1, 58, 43, 0).reason, "out_of_bounds")
		local edits = CellMap.noEdits()
		edits.removed.w_dining_kitchen = true
		HouseState.setEdits(s, edits)
		t.eq(s:snapshot().walls.removed.w_dining_kitchen, true)
		-- the snapshot's edits are a copy
		s:snapshot().walls.removed.w_dining_kitchen = nil
		t.eq(s:snapshot().walls.removed.w_dining_kitchen, true)
		edits.removed.w_dining_kitchen = nil
		t.eq(s:snapshot().walls.removed.w_dining_kitchen, true, "the state kept its own copy")
		-- the merged room is one room, still in scope
		t.eq(s:place("table_dining6", 1, 58, 45, 0).reason, "ok")
		-- a wall mount by run and face still resolves after the rebuild
		t.eq(s:place(ITEM, 1, 64, 31, 12, "w_living_kitchen", "b").reason, "ok")
		-- the same edits to an unedited state's twin leave it alone
		t.eq(stateOf("kitchen"):place("table_dining6", 1, 58, 43, 0).reason, "out_of_bounds")
	end)

	t.test("setEdits needs a house", function()
		local zone = Zones.get("kitchen")
		local s = HouseState.new(zone, zone, nil)
		local ok = pcall(function()
			HouseState.setEdits(s, CellMap.noEdits())
		end)
		t.eq(ok, false)
	end)

	t.test("setEdits builds new arrays and keeps scope by origins", function()
		local zone = Zones.get("kitchen")
		local edits = CellMap.noEdits()
		edits.removed.w_dining_kitchen = true
		local a = HouseGeo.build(Zones.house, edits)
		local b = HouseGeo.build(Zones.house, edits)
		t.ok(a.zone.walls ~= b.zone.walls, "each build gives new arrays")
		t.ok(a.zone.rooms ~= b.zone.rooms)
		local info = HouseGeo.surfaceInfo(Zones.house, a)
		t.ok(info ~= zone.surfaceInfo)
		-- the merged room is `kitchen` with the dining origin, so both are in the kitchen scope
		local seeds = (Zones.house.scopes.kitchen :: Types.ScopeDef).seeds
		local rooms = HouseGeo.scopeRooms(a, seeds)
		t.ok(table.find(rooms, "kitchen") ~= nil)
		t.eq(table.find(rooms, "dining"), nil, "the dining room id is gone")
		-- the strip left by the wall is a surface of the merged room
		t.eq((info.floor_strip_w_dining_kitchen :: Types.SurfaceInfo).room, "kitchen")
	end)

	t.test("an L shaped merged room takes a drag across the old wall line too", function()
		-- the living to kitchen wall (z cell 28) over their shared x stretch (cells 59 to 66)
		local edits = CellMap.noEdits()
		edits.removed.w_living_kitchen = true
		local merged = HouseGeo.build(Zones.house, edits).zone
		local plain = HouseGeo.build(Zones.house).zone
		local fp = Recipe.footprintOf("table_dining6") :: Types.Vec2
		local p = { x = 62 * 0.15, z = 28 * 0.15 }
		local cx, cz = PlaceMath.dragTarget(merged, p, fp, 6, false, nil)
		t.eq(cx, 62)
		t.eq(cz, 28)
		local cand: Types.Placement =
			{ id = "d", itemId = "table_dining6", swatch = 1, cellX = cx, cellZ = cz, rot = 6 }
		t.eq((Grid.check(merged, Recipe.footprintOf, {}, cand, nil)), "ok")
		local _, pz = PlaceMath.dragTarget(plain, p, fp, 6, false, nil)
		t.ok(math.abs(pz - 28) > 3, "before the merge the table clamps into one room")
	end)

	t.test("a free drag clamps to the whole merged room, not one rect", function()
		local edits = CellMap.noEdits()
		edits.removed.w_dining_kitchen = true
		local merged = HouseGeo.build(Zones.house, edits).zone
		local plain = HouseGeo.build(Zones.house).zone
		local fp = Recipe.footprintOf("table_dining6") :: Types.Vec2
		-- the old wall line: cell 58, centre x = 8.7 m; the drag point sits right on it
		local p = { x = 58 * 0.15, z = 43 * 0.15 }
		local cx, cz = PlaceMath.dragTarget(merged, p, fp, 0, false, nil)
		t.eq(cx, 58, "the table follows the pointer across the old wall line")
		t.eq(cz, 43)
		t.eq(
			(
				Grid.check(
					merged,
					Recipe.footprintOf,
					{},
					{ id = "d", itemId = "table_dining6", swatch = 1, cellX = cx, cellZ = cz, rot = 0 },
					nil
				)
			),
			"ok"
		)
		-- before the merge the same drag clamps off the wall line to one room
		local px = PlaceMath.dragTarget(plain, p, fp, 0, false, nil)
		t.ok(px ~= 58)
		-- a drag past the room's far edge still clamps inside the union
		local ex = PlaceMath.dragTarget(merged, { x = 14, z = 6.45 }, fp, 0, false, nil)
		local c = Grid.cellCenter(ex, 43)
		t.ok(Grid.inBounds(Grid.corners(c, fp, 0), merged))
		-- and in a room of one rect nothing changed: the rect clamp
		local single = PlaceMath.dragTarget(plain, { x = 14, z = 6.45 }, fp, 0, false, nil)
		t.eq(single, ex)
	end)
end
