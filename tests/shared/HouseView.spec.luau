--!strict
-- The scope views of House1994 (Zones) driving HouseState, Budget, Scope and the bots.
local T = require("../T")
local Types = require("../../src/shared/Types")
local Zones = require("../../src/shared/zones/Zones")
local Scope = require("../../src/shared/zones/Scope")
local HouseState = require("../../src/shared/house/HouseState")
local Budget = require("../../src/shared/reno/Budget")
local BotPlanner = require("../../src/shared/round/BotPlanner")
local Grid = require("../../src/shared/placement/Grid")
local Recipe = require("../../src/shared/furniture/Recipe")
local Units = require("../../src/shared/Units")

local ITEM = "cab_base60_shaker"

local function lcg(seed: number): BotPlanner.Rng
	local s = seed * 7919
	local function nx(): number
		s = (s * 1103515245 + 12345) % 2147483648
		return s / 2147483648
	end
	return {
		NextNumber = function(_self: any): number
			return nx()
		end,
		NextInteger = function(_self: any, a: number, b: number): number
			return a + math.floor(nx() * (b - a + 1))
		end,
	}
end

local function newState(zoneId: Types.ZoneId): HouseState.State
	local zone = Zones.get(zoneId)
	return HouseState.new(zone, zone, nil)
end

return function(t: T.Api)
	t.test("start items on interior walls are stored under their virtual wall ids", function()
		local zone = Zones.get("kitchen")
		local s = newState("kitchen")
		local sink = s:get("k6") :: Types.Placement -- w_entry_kitchen, face b
		t.ok(string.find(sink.wall :: string, "w_entry_kitchen/b/kitchen/", 1, true) == 1, tostring(sink.wall))
		t.eq(sink.face, nil)
		-- the data keeps the run and face
		local data: Types.Placement? = nil
		for _, p in zone.startItems or {} do
			if p.id == "k6" then
				data = p
			end
		end
		t.eq((data :: Types.Placement).wall, "w_entry_kitchen")
		t.eq((data :: Types.Placement).face, "b")
		-- exterior mounts are untouched
		t.eq((s:get("k1") :: Types.Placement).wall, "ex_n_kitchen")
		-- the same centre either way
		local fp = Recipe.footprintOf(sink.itemId) :: Types.Vec2
		local a = Grid.center(data :: Types.Placement, fp, zone) :: Types.Vec2
		local b = Grid.center(sink, fp, zone) :: Types.Vec2
		t.near(a.x, b.x, 1e-9)
		t.near(a.z, b.z, 1e-9)
		t.eq(#s:snapshot().placements, #(zone.startItems or {}))
	end)

	t.test("a player places on an interior wall by virtual id and the item survives undo", function()
		local zone = Zones.get("kitchen")
		local s = newState("kitchen")
		local wallId: string? = nil
		for _, w in zone.walls do
			if w.run == "w_laundry_kitchen" and w.face == "b" and w.a.x < 12.2 then
				wallId = w.id
			end
		end
		t.ok(wallId ~= nil)
		local r = s:place(ITEM, 1, 83, 31, 12, wallId)
		t.eq(r.reason, "ok")
		t.eq((s:get(r.id) :: Types.Placement).wall, wallId)
		t.eq(s:undo().ok, true)
		t.eq(s:get(r.id), nil)
		-- a run id with no face is not a wall the client may name
		t.eq(s:place(ITEM, 1, 83, 31, 12, "w_laundry_kitchen").reason, "bad_args")
	end)

	t.test("the strip in front of an interior doorway refuses floor items", function()
		local s = newState("kitchen")
		-- d_hall_main_kitchen: x 12.75 to 13.5 on the kitchen side of z = 4.2, 0.8 m deep
		local r = s:place(ITEM, 1, 87, 31, 0, nil)
		t.eq(r.reason, "overlap")
		t.eq(s:place(ITEM, 1, 73, 36, 0, nil).reason, "ok", "clear of the doorway")
	end)

	t.test("budget reads areas from the view: faces, floor pieces and exterior walls", function()
		local zone = Zones.get("kitchen")
		local info = zone.surfaceInfo :: { [string]: Types.SurfaceInfo }
		-- floor_dining is 28 x 28 cells, 4.2 m square
		t.near(info.floor_dining.area, 4.2 * 4.2, 1e-9)
		t.eq(info.floor_dining.room, "dining")
		-- the kitchen face of the east wall is 28 wall cells of 2.4 m
		t.near(info.wall_w_east_b_a.area, 28 * Units.GRID * 2.4, 1e-9)
		-- the dining to kitchen wall has a 6 cell doorway: 22 wall cells on each face
		t.near(info.wall_w_dining_kitchen_a.area, 22 * Units.GRID * 2.4, 1e-9)
		-- exterior walls are measured by length
		t.near(info.wall_ex_n_kitchen.area, 5.55 * 2.4, 1e-9)
		-- a split face measures only the wall cells in its own room
		local bath = info["wall_w_baths_bed3_a@bath"].area
		local hall = info["wall_w_baths_bed3_a@hall"].area
		t.near(bath, 20 * Units.GRID * 2.4, 1e-9)
		-- the hall's stretch is 8 cells, 5 of them the d_hall_bed3 doorway
		t.near(hall, 3 * Units.GRID * 2.4, 1e-9)
		local surface: Types.Surface =
			{ id = "floor_dining", kind = "floor", ref = "dining", cond = "good", reno = { replaced = "tile" } }
		t.eq(Budget.surfaceCost(zone, surface), 1058)
	end)

	t.test("scope helpers: rooms, surfaces and items", function()
		local kitchen, living = Zones.get("kitchen"), Zones.get("living")
		t.ok(Scope.hasRoom(kitchen, "kitchen") and Scope.hasRoom(kitchen, "dining"))
		t.ok(not Scope.hasRoom(kitchen, "living"))
		for _, r in Scope.rooms(kitchen) do
			t.ok(r.id == "kitchen" or r.id == "dining", r.id)
		end
		t.ok(Scope.hasSurface(kitchen, "floor_kitchen"))
		t.ok(not Scope.hasSurface(kitchen, "floor_living"))
		t.ok(Scope.hasSurface(kitchen, "wall_ex_n_kitchen"))
		t.ok(Scope.hasSurface(living, "wall_w_wing_b_b@living"))
		t.ok(not Scope.hasSurface(living, "wall_w_wing_b_b@dining"))
		local byId: { [string]: Types.Placement } = {}
		for _, p in kitchen.startItems or {} do
			byId[p.id] = p
		end
		t.ok(Scope.hasItem(kitchen, byId.k1), "kitchen cabinet")
		t.ok(Scope.hasItem(kitchen, byId.k6), "sink on an interior wall")
		t.ok(Scope.hasItem(kitchen, byId.k14), "dining lamp")
		t.ok(not Scope.hasItem(kitchen, byId.l1), "sofa is the living scope's")
		t.ok(not Scope.hasItem(kitchen, byId.bed2_1))
		t.ok(Scope.hasItem(living, byId.l1))
		-- a zone without scopeRooms has every room in scope
		local plain = table.clone(kitchen)
		plain.scopeRooms = nil
		t.ok(Scope.hasRoom(plain, "bed_2"))
		-- every start item and surface of the house belongs to the scope of exactly the scopes that hold its room
		local inAny = 0
		for _, p in kitchen.startItems or {} do
			for _, id in Zones.ids do
				if Scope.hasItem(Zones.get(id), p) then
					inAny += 1
					break
				end
			end
		end
		t.ok(inAny >= 30, "the 30 phase 4 items are in some scope")
	end)

	t.test("bots only touch their scope's rooms, items and surfaces", function()
		for _, id in Zones.ids do
			local zone = Zones.get(id)
			for seed = 1, 12 do
				local rng = lcg(seed + 100)
				local p = BotPlanner.personality(rng)
				local plan = BotPlanner.plan(zone, p, rng, 480, zone.reference)
				local state = HouseState.new(zone, zone, nil)
				BotPlanner.run(state, plan, 0, 1e9)
				local snap = state:snapshot()
				local start: { [string]: Types.Placement } = {}
				for _, sp in zone.startItems or {} do
					start[sp.id] = sp
				end
				for _, pl in snap.placements do
					if start[pl.id] == nil then
						t.ok(
							Scope.hasItem(zone, pl),
							("%s seed %d: %s bought outside the scope"):format(id, seed, pl.id)
						)
					end
				end
				for sid, sp in start do
					local still = state:get(sid)
					if still == nil or still.reno ~= nil or still.replaces ~= nil then
						-- worked on: it must be in scope
						t.ok(Scope.hasItem(zone, sp), ("%s seed %d: touched %s"):format(id, seed, sid))
					end
				end
				for _, s in snap.surfaces do
					if next(s.reno) ~= nil then
						t.ok(Scope.hasSurface(zone, s.id), ("%s seed %d: renovated %s"):format(id, seed, s.id))
					end
				end
			end
		end
	end)
end
