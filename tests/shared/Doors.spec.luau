--!strict
-- Phase 5 task 11b: door items (mount "doorway") on the real 1994 house. One door per doorway, the
-- slab matches the doorway, scope follows the doorway's rooms, and a door goes with its doorway.
local T = require("../T")
local Types = require("../../src/shared/Types")
local Zones = require("../../src/shared/zones/Zones")
local Catalog = require("../../src/shared/furniture/Catalog")
local Recipe = require("../../src/shared/furniture/Recipe")
local Grid = require("../../src/shared/placement/Grid")
local PlaceMath = require("../../src/shared/placement/PlaceMath")
local Scope = require("../../src/shared/zones/Scope")
local RoomFit = require("../../src/shared/round/RoomFit")
local CatalogTabs = require("../../src/shared/ui/CatalogTabs")
local HouseState = require("../../src/shared/house/HouseState")
local HouseGeo = require("../../src/shared/house/HouseGeo")
local House = require("../../src/shared/house/House1994")
local Budget = require("../../src/shared/reno/Budget")
local WallEdit = require("../../src/shared/house/WallEdit")
local WallDraw = require("../../src/shared/house/WallDraw")

local function fresh(scope: Types.ZoneId): HouseState.State
	local zone = Zones.get(scope)
	local s = HouseState.new(zone, zone, nil, Zones.house)
	s:unlock()
	return s
end

-- A door placement for a doorway of the house: the cell and rot the client would send.
local function door(itemId: string, doorId: string, id: string?): Types.Placement
	local doorway = (Zones.get("kitchen").doorways :: any)[doorId] :: Types.Doorway
	local cx, cz = Grid.snap(doorway.center)
	return {
		id = id or "ghost",
		itemId = itemId,
		swatch = 1,
		cellX = cx,
		cellZ = cz,
		rot = if doorway.horizontal then 0 else 6,
		wall = doorId,
	}
end

local function check(placed: { Types.Placement }, p: Types.Placement, ignore: string?): (Types.Reason, string?)
	return Grid.check(Zones.get("kitchen"), Recipe.footprintOf, placed, p, ignore, Recipe.mountInfo)
end

return function(t: T.Api)
	t.test("door items: a hollow core pair is dated, a six panel pair is sold, all hinged doorway mounts", function()
		for _, id in { "door_hollow_075", "door_hollow_09" } do
			t.eq((Catalog.byId[id] :: Types.CatalogItem).dated, true, id)
		end
		for _, id in { "door_sixpanel_075", "door_sixpanel_09" } do
			local item = Catalog.byId[id] :: Types.CatalogItem
			t.ok(item.dated ~= true, id)
			t.eq(item.category, "door")
			t.eq(item.mount, "doorway")
			t.eq(#item.swatches, 2, "honey oak and white")
		end
		local tabs = CatalogTabs.tabs(Catalog.items)
		t.ok(table.find(tabs, "structure") ~= nil, "doors sit on the structure tab")
		t.eq(table.find(tabs, "door"), nil, "no tab of their own")
		t.ok(table.find(tabs, "bedroom") ~= nil, "bedroom items are sold, so bedroom has a tab")
		for _, category in { "laundry", "closet" } do
			t.eq(table.find(tabs, category), nil, category .. " has no sold items, so no tab")
		end
	end)

	t.test("the slab is the doorway minus its casing, so only the matching width fits", function()
		t.eq(Recipe.footprintOf("door_hollow_075").x + 2 * Grid.DOOR_CASING, 0.75)
		t.eq(Recipe.footprintOf("door_sixpanel_09").x + 2 * Grid.DOOR_CASING, 0.9)
		t.eq((check({}, door("door_sixpanel_075", "d_bath_hall"))), "ok")
		t.eq((check({}, door("door_sixpanel_09", "d_dining_kitchen"))), "ok")
		t.eq((check({}, door("door_sixpanel_09", "d_bath_hall"))), "bad_args", "0.9 slab in a 0.75 doorway")
		t.eq((check({}, door("door_sixpanel_075", "d_dining_kitchen"))), "bad_args", "0.75 slab in a 0.9 doorway")
		t.eq((check({}, door("door_sixpanel_075", "d_living_entry"))), "bad_args", "the cased opening takes no door")
		t.eq((check({}, door("door_sixpanel_09", "d_living_entry"))), "bad_args")
	end)

	t.test("a door names an open doorway and a legal turn", function()
		local p = door("door_sixpanel_075", "d_bath_hall")
		t.eq(p.rot, 6, "the bath wall runs along z")
		t.eq((check({}, p)), "ok")
		p.rot = 18
		t.eq((check({}, p)), "ok", "the other swing")
		p.rot = 0
		t.eq((check({}, p)), "bad_args", "across the doorway")
		local q = door("door_sixpanel_09", "d_dining_kitchen")
		t.eq(q.rot, 6)
		q.rot = 12
		t.eq((check({}, q)), "bad_args")
		local nowhere = door("door_sixpanel_075", "d_bath_hall")
		nowhere.wall = "d_nope"
		t.eq((check({}, nowhere)), "bad_args")
		local run = door("door_sixpanel_075", "d_bath_hall")
		run.wall = "w_bath_hall"
		t.eq((check({}, run)), "bad_args", "a run id is not a doorway")
		local faced = door("door_sixpanel_075", "d_bath_hall")
		faced.face = "a"
		t.eq((check({}, faced)), "bad_args")
		local onTop = door("door_sixpanel_075", "d_bath_hall")
		onTop.surface = "k1"
		t.eq((check({}, onTop)), "bad_args")
		-- a floor item cannot take a doorway, and an item with no door mount cannot be named in one
		local sofa = door("door_sixpanel_075", "d_bath_hall")
		sofa.itemId = "sofa_floral"
		t.ok((check({}, sofa)) ~= "ok")
	end)

	t.test("a doorway holds one door", function()
		local first = door("door_hollow_075", "d_bath_hall", "a1")
		local second = door("door_sixpanel_075", "d_bath_hall", "a2")
		local reason, other = check({ first }, second)
		t.eq(reason, "overlap")
		t.eq(other, "a1")
		t.eq((check({ first }, second, "a1")), "ok", "a swap ignores the door it replaces")
		t.eq((check({ first }, door("door_sixpanel_075", "d_hall_living"))), "ok", "another doorway is free")
	end)

	t.test("a door never blocks furniture and furniture never blocks a door", function()
		local zone = Zones.get("kitchen")
		for _, p in House.startItems do
			local info = Recipe.mountInfo(p.itemId)
			if info ~= nil and info.mount ~= "doorway" then
				for _, d in zone.doorways or {} do
					local dp = door("door_hollow_075", d.id, "probe")
					if d.width == 0.75 then
						t.ok((check({ p }, dp)) == "ok", p.id .. " vs " .. d.id)
					end
				end
			end
		end
	end)

	t.test("the doorway centre and its rooms come from the geometry", function()
		local geo = HouseGeo.build(House)
		local d = (geo.zone.doorways :: any).d_bath_hall :: Types.Doorway
		t.eq(d.horizontal, false)
		t.near(d.width, 0.75, 1e-9)
		t.ok(table.find(d.rooms, "bath") ~= nil and table.find(d.rooms, "hall") ~= nil, "bath and hall")
		local entry = (geo.zone.doorways :: any).d_living_entry :: Types.Doorway
		t.near(entry.width, 1.2, 1e-9)
		local c =
			Grid.center(door("door_hollow_075", "d_bath_hall"), Recipe.footprintOf("door_hollow_075") :: any, geo.zone)
		t.eq(c, d.center)
	end)

	t.test("scope: a door counts when its doorway borders a scope room", function()
		local bath = Zones.get("bath")
		t.ok(Scope.hasItem(bath, door("door_hollow_075", "d_bath_hall")), "bath to hall")
		t.ok(Scope.hasItem(bath, door("door_hollow_075", "d_hall_living")), "hall to living, hall is in scope")
		t.ok(not Scope.hasItem(bath, door("door_hollow_075", "d_hall_main_ensuite")), "main hall to ensuite")
		t.ok(not Scope.hasItem(bath, door("door_hollow_09", "d_dining_kitchen")), "dining to kitchen")
		t.ok(Scope.hasItem(Zones.get("kitchen"), door("door_hollow_09", "d_dining_kitchen")))
		-- an unknown doorway is out of scope (fail closed)
		local ghost = door("door_hollow_075", "d_bath_hall")
		ghost.wall = "d_nope"
		t.ok(not Scope.hasItem(bath, ghost))
	end)

	t.test("rooms: a door fits any room; furniture categories still need their own", function()
		for _, room in Zones.get("kitchen").rooms do
			-- the deck (phase 7) has no doorway: it takes patio and outdoor items only
			t.eq(RoomFit.fits("door", room), room.outdoor ~= true, room.id)
		end
		t.ok(
			not RoomFit.fits(
				"bedroom",
				{ id = "k", name = "k", min = { x = 0, z = 0 }, size = { x = 1, z = 1 }, category = "kitchen" }
			)
		)
	end)

	t.test("the state places a six panel door, one per doorway, inside its scope", function()
		local s = fresh("bath")
		local start = s:get("dr_d_bath_hall") :: Types.Placement
		t.eq(start.itemId, "door_hollow_075")
		-- the start door is in the way, and the dated door cannot be bought
		t.eq(
			s:place("door_sixpanel_075", 1, start.cellX, start.cellZ, 6, "d_bath_hall", nil, nil, nil).reason,
			"overlap"
		)
		t.eq(
			s:place("door_hollow_075", 1, start.cellX, start.cellZ, 6, "d_bath_hall", nil, nil, nil).reason,
			"unknown_item"
		)
		t.eq(s:remove("dr_d_bath_hall").reason, "ok")
		local before = s:snapshot().spent
		local placed = s:place("door_sixpanel_075", 1, 0, 0, 6, "d_bath_hall", nil, nil, nil)
		t.eq(placed.reason, "ok")
		local snap = s:snapshot()
		t.eq(snap.spent, before + Recipe.resolved("door_sixpanel_075").price)
		local p = s:get(placed.id :: string) :: Types.Placement
		t.eq(p.wall, "d_bath_hall")
		t.eq(
			Grid.center(p, Recipe.footprintOf(p.itemId) :: any, s:zone()),
			((s:zone().doorways :: any).d_bath_hall :: Types.Doorway).center
		)
		local again = s:place("door_sixpanel_075", 2, 0, 0, 6, "d_bath_hall", nil, nil, nil)
		t.eq(again.reason, "overlap")
		-- a doorway outside the scope, and a width that does not fit
		t.eq(s:place("door_sixpanel_09", 1, 0, 0, 6, "d_dining_kitchen", nil, nil, nil).reason, "out_of_scope")
		t.eq(s:place("door_sixpanel_09", 1, 0, 0, 6, "d_bath_hall", nil, nil, nil).reason, "bad_args")
		t.eq(
			s:place("door_sixpanel_075", 3, 0, 0, 6, "d_bath_hall", nil, nil, nil).reason,
			"bad_args",
			"no such swatch"
		)
	end)

	t.test("a start door swaps for a six panel and swaps back with undo", function()
		local s = fresh("kitchen")
		local start = s:get("dr_d_dining_kitchen") :: Types.Placement
		local out = s:replace(
			"dr_d_dining_kitchen",
			"door_sixpanel_09",
			2,
			start.cellX,
			start.cellZ,
			start.rot,
			start.wall,
			nil,
			nil,
			nil
		)
		t.eq(out.reason, "ok")
		t.eq(s:get("dr_d_dining_kitchen"), nil)
		local swapped = s:get(out.id :: string) :: Types.Placement
		t.eq(swapped.itemId, "door_sixpanel_09")
		t.eq(swapped.replaces, "dr_d_dining_kitchen")
		t.eq(s:undo().ok, true)
		t.ok(s:get("dr_d_dining_kitchen") ~= nil)
	end)

	t.test("closing the doorway removes the door, refunded, and undo brings both back", function()
		local s = fresh("kitchen")
		local start = s:get("dr_d_dining_kitchen") :: Types.Placement
		local out = s:replace(
			"dr_d_dining_kitchen",
			"door_sixpanel_09",
			1,
			start.cellX,
			start.cellZ,
			start.rot,
			start.wall,
			nil,
			nil,
			nil
		)
		t.eq(out.reason, "ok")
		local bought = s:snapshot().spent
		t.ok(bought > 0)
		-- the doorway closes for $380 and the door comes out: its price is refunded, not charged
		t.eq(s:editWall("close", "d_dining_kitchen").reason, "ok")
		t.eq(s:get(out.id :: string), nil, "the door item is gone")
		local snap = s:snapshot()
		local price = Recipe.resolved("door_sixpanel_09").price
		local fee = Budget.demolition("door_hollow_09")
		t.eq(snap.spent, bought + 380 - price + fee, "refund the door, the start door comes back as a removal fee")
		for _, p in snap.placements do
			t.ok(p.wall ~= "d_dining_kitchen", "nothing stands in the closed doorway")
		end
		t.eq(s:undo().ok, true)
		t.eq(s:snapshot().spent, bought)
		t.ok(s:get(out.id :: string) ~= nil, "undo restores the door with the doorway")
		-- a closed doorway takes no door any more
		t.eq(s:editWall("close", "d_dining_kitchen").reason, "ok")
		t.eq(
			s:place("door_sixpanel_09", 1, start.cellX, start.cellZ, start.rot, "d_dining_kitchen", nil, nil, nil).reason,
			"bad_args"
		)
	end)

	t.test("the wall tool cost includes the door that goes with the doorway", function()
		local s = fresh("kitchen")
		local snap = s:snapshot()
		local ctx = WallDraw.context(Zones.house, "kitchen", snap.walls, snap.placements) :: WallEdit.Context
		local fee = Budget.demolition("door_hollow_09")
		t.ok(fee > 0)
		local close = WallEdit.apply(ctx, { kind = "close", doorId = "d_dining_kitchen" } :: any)
		t.eq(close.cost, 380 + fee, "doorway close plus the start door removal fee")
		local label = WallDraw.actions(ctx, "w_dining_kitchen", "d_dining_kitchen")
		t.eq((label.close :: any).cost, 380 + fee, "the button label matches")
		-- what the server charges
		local before = snap.spent
		t.eq(s:editWall("close", "d_dining_kitchen").reason, "ok")
		t.eq(s:snapshot().spent, before + 380 + fee)
	end)

	t.test("a wall edit that would take a door out of scope is refused", function()
		-- the door item stands in a doorway of the bath scope; asking from the kitchen scope
		-- (where neither room is in scope) is refused before any door is touched
		local s = fresh("kitchen")
		t.eq(s:editWall("close", "d_bath_hall").reason, "out_of_scope")
		t.ok(s:get("dr_d_bath_hall") ~= nil)
	end)

	t.test("the PlaceMath target picks the nearest doorway of the right width", function()
		local zone = Zones.get("kitchen")
		local fp = Recipe.footprintOf("door_sixpanel_075") :: Types.Vec2
		local doorway = (zone.doorways :: any).d_bath_hall :: Types.Doorway
		local cx, _, rot, id =
			PlaceMath.doorwayTarget(zone, { x = doorway.center.x + 0.2, z = doorway.center.z }, fp, 0)
		t.eq(id, "d_bath_hall")
		t.eq(rot, 6, "a vertical run turns the slab to face along x")
		t.eq(cx, (Grid.snap(doorway.center)))
		local _, _, keep = PlaceMath.doorwayTarget(zone, doorway.center, fp, 18)
		t.eq(keep, 18, "a legal swing is kept")
		local none = PlaceMath.doorwayTarget(zone, { x = 40, z = 40 }, fp, 0)
		t.eq(none, nil)
	end)

	t.test("a door from the drawer snaps to the nearest free in-scope doorway of its width", function()
		local zone = Zones.get("bath")
		local fp = Recipe.footprintOf("door_sixpanel_075") :: Types.Vec2
		local far = { x = 0.5, z = 0.5 }
		-- with no doors placed the nearest free 0.75 doorway of the bath scope wins, however far
		local _, _, _, id = PlaceMath.freeDoorwayTarget(zone, {}, far, fp, 0, nil)
		t.ok(id ~= nil)
		local doorway = (zone.doorways :: any)[id :: string] :: Types.Doorway
		t.eq(doorway.width - 2 * Grid.DOOR_CASING, fp.x)
		local inScope = false
		for _, r in doorway.rooms do
			inScope = inScope or Scope.hasRoom(zone, r)
		end
		t.ok(inScope, "in scope")
		-- once a door stands there it is taken, and the next one is another doorway
		local taken = door("door_hollow_075", id :: string, "d1")
		local _, _, _, next = PlaceMath.freeDoorwayTarget(zone, { taken }, far, fp, 0, nil)
		t.ok(next ~= id)
		local _, _, _, again = PlaceMath.freeDoorwayTarget(zone, { taken }, far, fp, 0, "d1")
		t.eq(again, id, "a door being moved does not block its own doorway")
		-- every doorway of that width taken: nothing, no floor fallback
		local all: { Types.Placement } = {}
		for _, d in zone.doorways :: any do
			table.insert(all, door("door_hollow_075", (d :: Types.Doorway).id, "x_" .. (d :: Types.Doorway).id))
		end
		local nx = PlaceMath.freeDoorwayTarget(zone, all, far, fp, 0, nil)
		t.eq(nx, nil)
	end)
end
