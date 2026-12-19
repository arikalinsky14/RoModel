--!strict
local T = require("../T")
local Types = require("../../src/shared/Types")
local Zones = require("../../src/shared/zones/Zones")
local HouseCheck = require("../../src/shared/house/HouseCheck")
local Scope = require("../../src/shared/zones/Scope")
local Catalog = require("../../src/shared/furniture/Catalog")
local Recipe = require("../../src/shared/furniture/Recipe")
local Grid = require("../../src/shared/placement/Grid")
local HouseState = require("../../src/shared/house/HouseState")
local BotPlanner = require("../../src/shared/round/BotPlanner")
local RoundTuning = require("../../src/shared/round/RoundTuning")
local Units = require("../../src/shared/Units")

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

return function(t: T.Api)
	for _, id in Zones.ids do
		local zone = Zones.get(id)

		t.test(id .. ": is a scope view of the whole house", function()
			t.eq(HouseCheck.problems(Zones.house), {})
			t.eq(zone.zoneId, id)
			t.ok(zone.reference > 0)
			t.eq(zone.reference, Zones.house.scopes[id].reference)
			t.eq(#zone.rooms, #Zones.get("kitchen").rooms, "every view has every room")
			t.eq(#(zone.startItems or {}), #Zones.house.startItems, "the whole house's start items")
			t.eq(#(zone.startSurfaces or {}), #Zones.house.startSurfaces, "the whole house's start surfaces")
			t.near(zone.size.x, Zones.house.cells.x * Units.GRID, 1e-9)
			t.near(zone.size.z, Zones.house.cells.z * Units.GRID, 1e-9)
			t.ok(#(zone.scopeRooms or {}) >= 2, "scope rooms")
		end)

		t.test(id .. ": start items are catalog ids, inside their rooms, not overlapping", function()
			local items = zone.startItems or {}
			t.ok(#items > 0)
			local ids: { [string]: boolean } = {}
			for _, p in items do
				t.ok(not ids[p.id], "duplicate " .. p.id)
				ids[p.id] = true
				local item = Catalog.byId[p.itemId]
				t.ok(item ~= nil, p.itemId)
				t.ok(item.dated == true or item.mount ~= "wall", p.itemId)
				t.ok(item.mount ~= "wall" or p.wall ~= nil, p.itemId .. " hangs on a wall")
				t.eq(p.start, true)
				local others = {}
				for _, o in items do
					if o.id ~= p.id then
						table.insert(others, o)
					end
				end
				t.eq((Grid.check(zone, Recipe.footprintOf, others, p, nil, Recipe.mountInfo)), "ok", p.id)
				local fp = Recipe.footprintOf(p.itemId) :: any
				local c = Grid.center(p, fp, zone) :: any
				if item.mount == "doorway" then
					t.ok(Grid.doorwayOf(zone, p) ~= nil, p.id .. " stands in an open doorway")
				else
					t.ok(Grid.roomAt(zone, c) ~= nil, p.id .. " centre in a room")
				end
				for _, d in p.damage or {} do
					t.ok(d.part >= 1 and d.part <= #item.parts, p.id .. " damage part")
				end
			end
		end)

		t.test(id .. ": every wall and floor has a start surface, fixes reference real targets", function()
			local surfaces: { [string]: boolean } = {}
			for _, s in zone.startSurfaces or {} do
				surfaces[s.id] = true
			end
			-- every surface the view measures exists, and every start surface is measured
			for sid, info in zone.surfaceInfo or {} do
				t.ok(surfaces[sid], sid)
				t.ok(info.area > 0, sid .. " area")
			end
			for sid in surfaces do
				t.ok((zone.surfaceInfo or {})[sid] ~= nil, sid .. " is measured")
			end
			for _, r in zone.rooms do
				t.ok(surfaces["floor_" .. r.id], r.id)
				if Scope.hasRoom(zone, r.id) then
					t.ok(r.category ~= nil, r.id .. " category")
				end
			end
			local items: { [string]: Types.Placement } = {}
			for _, p in zone.startItems or {} do
				items[p.id] = p
			end
			local fixes = zone.fixes or {}
			t.ok(#fixes >= 3 and #fixes <= 5)
			for _, f in fixes do
				local target = items[f.target]
				if target ~= nil then
					t.ok(f.part ~= nil, f.id)
					local damaged = false
					for _, d in target.damage or {} do
						if d.part == f.part and d.cond ~= "good" then
							damaged = true
						end
					end
					t.ok(damaged, f.id .. " names a damaged part")
				else
					t.ok(surfaces[f.target], f.id)
				end
			end
		end)

		t.test(id .. ": every required fix can be fixed", function()
			local house = HouseState.new(zone, zone, nil)
			for _, f in house:snapshot().fixes do
				t.ok(not f.done, f.id .. " starts undone")
			end
			for _, f in zone.fixes or {} do
				local p = house:get(f.target)
				if p ~= nil then
					-- replacing the item always mends it (a cushion or a tap has no cheaper tier)
					local same = Catalog.byId[p.itemId].category
					local ok = false
					for _, item in Catalog.items do
						if ok or item.dated or item.mount ~= Catalog.byId[p.itemId].mount or item.category ~= same then
							continue
						end
						ok = house:replace(f.target, item.id, 1, p.cellX, p.cellZ, p.rot, p.wall, p.face, p.surface).ok
					end
					t.ok(ok, f.id .. " has a sold item that fits")
				else
					local floor = string.sub(f.target, 1, 6) == "floor_"
					local r = house:renovate(
						f.target,
						"replace",
						if f.target == "floor_deck" then "deck_cedar" elseif floor then "plank" else "drywall"
					)
					t.ok(r.ok, f.id .. " replace surface: " .. tostring(r.reason))
				end
			end
			for _, f in house:snapshot().fixes do
				t.ok(f.done, f.id .. " done")
			end
		end)

		t.test(id .. ": bots plan and run on it for 50 seeds", function()
			local ran = 0
			for seed = 1, 50 do
				local rng = lcg(seed)
				local p = BotPlanner.personality(rng)
				local plan = BotPlanner.plan(zone, p, rng, 480, zone.reference)
				local state = HouseState.new(zone, zone, nil, Zones.house)
				BotPlanner.run(state, plan, 0, 1e9)
				ran += 1
				t.ok(state:snapshot().spent >= 0)
			end
			t.eq(ran, 50)
		end)

		t.test(id .. ": a plot fits its slot", function()
			-- the lot (house, yards, street) must fit its slot; the lot is wider than the house
			local widthStuds = Units.toStuds(Zones.house.lot.width)
			t.ok(widthStuds < RoundTuning.SLOT_SPACING, id .. " " .. widthStuds)
		end)
	end

	t.test("a sagging sink base door can be refaced", function()
		local zone = Zones.get("kitchen")
		local h = HouseState.new(zone, zone, nil)
		t.eq(h:renovate("k6", "reface", "shaker_bar").ok, true)
	end)

	t.test("start wall mounts from the design doc hang on their walls", function()
		local function count(zoneId: string, itemId: string, wall: string): number
			local n = 0
			for _, p in (Zones.get(zoneId :: any).startItems or {}) do
				if p.itemId == itemId and p.wall == wall then
					n += 1
				end
			end
			return n
		end
		t.eq(count("kitchen", "cab_wall60_oak", "ex_n_kitchen"), 2)
		t.eq(count("living", "print_brass", "w_ridge_dl"), 1)
		t.eq(count("bath", "mirror_plate", "w_bed2_baths"), 1)
		t.eq(count("bath", "light_bar", "w_bed2_baths"), 1)
		t.eq(count("bath", "towel_bar_brass", "w_bath_hall"), 1)
		local ids: { string } = {}
		for _, f in Zones.get("bath").fixes or {} do
			table.insert(ids, f.id)
		end
		t.eq(ids, { "tap", "mildew", "towel" })
	end)
end
