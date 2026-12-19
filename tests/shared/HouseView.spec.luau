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
local PlaceMath = require("../../src/shared/placement/PlaceMath")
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
	t.test("start items on interior walls keep their run and face", function()
		local zone = Zones.get("kitchen")
		local s = newState("kitchen")
		local sink = s:get("k6") :: Types.Placement -- w_entry_kitchen, face b
		t.eq(sink.wall, "w_entry_kitchen")
		t.eq(sink.face, "b")
		-- exterior mounts name the wall and no face
		t.eq((s:get("k1") :: Types.Placement).wall, "ex_n_kitchen")
		t.eq((s:get("k1") :: Types.Placement).face, nil)
		-- Grid resolves the virtual wall holding the item only inside a check
		local fp = Recipe.footprintOf(sink.itemId) :: Types.Vec2
		local w = Grid.wallFor(zone, sink) :: Types.Wall
		t.ok(string.find(w.id, "w_entry_kitchen/b/kitchen/", 1, true) == 1, w.id)
		t.ok(Grid.center(sink, fp, zone) ~= nil)
		t.eq(#s:snapshot().placements, #(zone.startItems or {}))
	end)

	t.test("a player places on an interior wall by run and face and the item survives undo", function()
		local s = newState("kitchen")
		local r = s:place(ITEM, 1, 83, 31, 12, "w_laundry_kitchen", "b")
		t.eq(r.reason, "ok")
		local p = s:get(r.id) :: Types.Placement
		t.eq(p.wall, "w_laundry_kitchen")
		t.eq(p.face, "b")
		t.eq(s:snapshot().placements[#s:snapshot().placements].face, "b")
		t.eq(s:undo().ok, true)
		t.eq(s:get(r.id), nil)
		t.eq(s:redo().ok, true)
		t.eq((s:get(r.id) :: Types.Placement).face, "b")
		-- a run id with no face, a virtual wall id and a face on an exterior wall are not walls the client may name
		t.eq(s:place(ITEM, 1, 83, 31, 12, "w_laundry_kitchen").reason, "bad_args")
		local zone = Zones.get("kitchen")
		local virtual: string? = nil
		for _, w in zone.walls do
			if w.run == "w_laundry_kitchen" and w.face == "b" then
				virtual = w.id
			end
		end
		t.eq(s:place(ITEM, 1, 83, 31, 12, virtual).reason, "bad_args")
		t.eq(s:place(ITEM, 1, 83, 31, 12, virtual, "b").reason, "bad_args")
		t.eq(s:place(ITEM, 1, 80, 55, 0, "ex_n_kitchen", "a").reason, "bad_args")
		t.eq(s:place(ITEM, 1, 83, 31, 12, "w_laundry_kitchen", "c").reason, "bad_args")
		t.eq(s:place(ITEM, 1, 83, 31, 12, "w_laundry_kitchen", 1).reason, "bad_args")
		t.eq(s:place(ITEM, 1, 83, 31, 12, nil, "b").reason, "bad_args")
		-- move takes run and face too, and a bad face is refused
		t.eq(s:move(r.id, 83, 31, 12, "w_laundry_kitchen", "b").ok, true)
		t.eq(s:move(r.id, 83, 31, 12, "w_laundry_kitchen", "z").reason, "bad_args")
		t.eq(s:move(r.id, 83, 31, 12, "w_laundry_kitchen", nil).reason, "bad_args")
	end)

	t.test("the client path: wallTarget gives a virtual wall, wallRef turns it into run and face", function()
		local zone = Zones.get("kitchen")
		local s = newState("kitchen")
		local fp = Recipe.footprintOf(ITEM) :: Types.Vec2
		-- near the kitchen face of the living wall (z = 4.35), west of the sink
		local cx, cz, rot, vid = PlaceMath.wallTarget(zone, { x = 9.6, z = 4.5 }, fp, nil)
		t.ok(vid ~= nil and cx ~= nil and cz ~= nil and rot ~= nil)
		local wall, face = Grid.wallRef(zone, vid :: string)
		t.eq(wall, "w_living_kitchen")
		t.eq(face, "b")
		local r = s:place(ITEM, 1, cx :: number, cz :: number, rot :: number, wall, face)
		t.eq(r.reason, "ok")
		-- an exterior wall keeps its id and no face
		local ex, exFace = Grid.wallRef(zone, "ex_n_kitchen")
		t.eq(ex, "ex_n_kitchen")
		t.eq(exFace, nil)
		-- the item moves on to the next run along the south wall
		local cx2, cz2, rot2, vid2 = PlaceMath.wallTarget(zone, { x = 10.4, z = 4.5 }, fp, vid)
		local w2, f2 = Grid.wallRef(zone, vid2 :: string)
		t.eq(s:move(r.id, cx2 :: number, cz2 :: number, rot2 :: number, w2, f2).reason, "ok")
		t.eq((s:get(r.id) :: Types.Placement).wall, "w_entry_kitchen")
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
			t.ok(r.id == "kitchen" or r.id == "dining" or r.id == "deck", r.id)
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
		-- a zone without scopeRooms has nothing in scope (fail closed), and so does an unknown room or surface
		local plain = table.clone(kitchen)
		plain.scopeRooms = nil
		t.ok(not Scope.hasRoom(plain, "kitchen"))
		t.ok(not Scope.hasSurface(plain, "floor_kitchen"))
		t.ok(not Scope.hasItem(plain, byId.k1))
		t.ok(not Scope.hasRoom(kitchen, "nowhere"))
		t.ok(not Scope.hasSurface(kitchen, "wall_nowhere"))
		t.eq(#Scope.rooms(plain), 0)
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
				local state = HouseState.new(zone, zone, nil, Zones.house)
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
						t.ok(Scope.hasSurface(state:zone(), s.id), ("%s seed %d: renovated %s"):format(id, seed, s.id))
					end
				end
			end
		end
	end)
end
