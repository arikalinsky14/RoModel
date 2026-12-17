--!strict
local T = require("../T")
local Types = require("../../src/shared/Types")
local Zones = require("../../src/shared/zones/Zones")
local ZoneCheck = require("../../src/shared/zones/ZoneCheck")
local Catalog = require("../../src/shared/furniture/Catalog")
local Recipe = require("../../src/shared/furniture/Recipe")
local Grid = require("../../src/shared/placement/Grid")
local HouseState = require("../../src/shared/house/HouseState")
local BotPlanner = require("../../src/shared/round/BotPlanner")
local Budget = require("../../src/shared/reno/Budget")
local RoundTuning = require("../../src/shared/round/RoundTuning")
local Units = require("../../src/shared/Units")
local ZoneSurprises = require("../../src/server/zones/ZoneSurprises")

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

		t.test(id .. ": passes the RoomBuilder and grid rules", function()
			t.eq(ZoneCheck.problems(zone), {})
			t.eq(zone.zoneId, id)
			t.ok(zone.reference > 0)
			t.eq(zone.budget, zone.reference)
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
				t.ok(Grid.roomAt(zone, c) ~= nil, p.id .. " centre in a room")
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
			for _, w in zone.walls do
				t.ok(surfaces["wall_" .. w.id], w.id)
			end
			for _, r in zone.rooms do
				t.ok(surfaces["floor_" .. r.id], r.id)
				t.ok(r.category ~= nil, r.id .. " category")
			end
			local items: { [string]: Types.Placement } = {}
			for _, p in zone.startItems or {} do
				items[p.id] = p
			end
			local fixes = zone.fixes or {}
			t.ok(#fixes >= 3 and #fixes <= 4)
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
			local house = HouseState.new(zone, zone, ZoneSurprises.get(id))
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
						ok = house:replace(f.target, item.id, 1, p.cellX, p.cellZ, p.rot, p.wall, p.surface).ok
					end
					t.ok(ok, f.id .. " has a sold item that fits")
				else
					local floor = string.sub(f.target, 1, 6) == "floor_"
					local r = house:renovate(f.target, "replace", if floor then "plank" else "drywall")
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
				local state = HouseState.new(zone, zone, ZoneSurprises.get(id))
				BotPlanner.run(state, plan, 0, 1e9)
				ran += 1
				t.ok(state:snapshot().spent >= -600)
			end
			t.eq(ran, 50)
		end)

		t.test(id .. ": a plot fits its slot", function()
			-- PlotService ground: 3 m margin and 1.5 m spawn offset each side, in studs
			local widthStuds = Units.toStuds(zone.size.x + 2 * (3 + 1.5))
			t.ok(widthStuds < RoundTuning.SLOT_SPACING, id .. " " .. widthStuds)
		end)
	end

	t.test("living and bath surprises: replacing the floor reveals them", function()
		local living = Zones.get("living")
		local h = HouseState.new(living, living, ZoneSurprises.get("living"))
		t.eq(#h:snapshot().revealed, 0)
		t.eq(h:renovate("floor_living", "replace", "carpet").ok, true)
		local snap = h:snapshot()
		t.eq(snap.revealed[1].id, "hardwood")
		local lfloor
		for _, sf in snap.surfaces do
			if sf.id == "floor_living" then
				lfloor = sf
			end
		end
		t.eq(snap.spent, Budget.surfaceCost(living, lfloor) - 600)
		local bath = Zones.get("bath")
		local b = HouseState.new(bath, bath, ZoneSurprises.get("bath"))
		t.eq(b:renovate("floor_bath", "replace", "tile").ok, true)
		t.eq(b:snapshot().revealed[1].id, "subfloor")
		local floor
		for _, sf in b:snapshot().surfaces do
			if sf.id == "floor_bath" then
				floor = sf
			end
		end
		t.eq(b:snapshot().spent, Budget.surfaceCost(bath, floor) + 900)
	end)

	t.test("a sagging sink base door can be refaced", function()
		local zone = Zones.get("kitchen")
		local h = HouseState.new(zone, zone, ZoneSurprises.get("kitchen"))
		t.eq(h:renovate("s6", "reface", "shaker_bar").ok, true)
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
		t.eq(count("kitchen", "cab_wall60_oak", "K_N"), 2)
		t.eq(count("living", "print_brass", "L_N"), 1)
		t.eq(count("bath", "mirror_plate", "B_S"), 1)
		t.eq(count("bath", "light_bar", "B_S"), 1)
		t.eq(count("bath", "towel_bar_brass", "BH_2"), 1)
		local ids: { string } = {}
		for _, f in Zones.get("bath").fixes or {} do
			table.insert(ids, f.id)
		end
		t.eq(ids, { "tap", "mildew", "towel" })
	end)
end
