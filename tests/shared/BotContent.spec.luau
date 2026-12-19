--!strict
-- Phase 4 task 19: bots on the new content. 50 seeds per zone: no errors, every action valid on a
-- fresh house, spend near the drawn budget, rooms furnished by category, joined counter runs,
-- reupholstering, textured finishes and varied houses.
local T = require("../T")
local BotPlanner = require("../../src/shared/round/BotPlanner")
local BotVoter = require("../../src/shared/round/BotVoter")
local HouseState = require("../../src/shared/house/HouseState")
local Zones = require("../../src/shared/zones/Zones")
local Scope = require("../../src/shared/zones/Scope")
local Catalog = require("../../src/shared/furniture/Catalog")
local CounterJoin = require("../../src/shared/furniture/CounterJoin")
local Recipe = require("../../src/shared/furniture/Recipe")
local Palette = require("../../src/shared/reno/Palette")
local Grid = require("../../src/shared/placement/Grid")
local RoomFit = require("../../src/shared/round/RoomFit")
local Types = require("../../src/shared/Types")

local function lcg(seed: number): BotPlanner.Rng
	local s = seed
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

local SEEDS = 50
local RENOVATE = 480

type Result = {
	seed: number,
	budget: number,
	plan: { BotPlanner.Action },
	state: HouseState.State,
	ok: number,
}

local function build(zone: Types.ZoneDef, seed: number): Result
	local rng = lcg(seed * 104729 + 17)
	local budget = (zone.budget or zone.reference) * (0.75 + 0.5 * rng:NextNumber())
	local p = BotPlanner.personality(rng)
	local plan = BotPlanner.plan(zone, p, rng, RENOVATE, budget)
	local state = HouseState.new(zone, zone, nil, Zones.house)
	local ok = BotPlanner.run(state, plan, 0, 1e9)
	return { seed = seed, budget = budget, plan = plan, state = state, ok = ok }
end

-- What a house is made of: bought item ids and the finishes it uses, as a set of tokens.
local function tokens(r: Result): { [string]: boolean }
	local set: { [string]: boolean } = {}
	local snap = r.state:snapshot()
	local function reno(prefix: string, rn: Types.Reno?)
		if rn == nil then
			return
		end
		if rn.paint then
			set[prefix .. ":paint:" .. rn.paint] = true
		end
		if rn.finish then
			set[prefix .. ":finish:" .. rn.finish] = true
		end
		if rn.front then
			set[prefix .. ":front:" .. rn.front] = true
		end
		if rn.replaced then
			set[prefix .. ":replaced:" .. rn.replaced] = true
		end
	end
	for _, pl in snap.placements do
		if pl.start ~= true then
			set["item:" .. pl.itemId] = true
		end
		reno(pl.itemId, pl.reno)
	end
	for _, s in snap.surfaces do
		reno(s.id, s.reno)
	end
	return set
end

local function jaccard(a: { [string]: boolean }, b: { [string]: boolean }): number
	local inter, union = 0, 0
	for k in a do
		union += 1
		if b[k] then
			inter += 1
		end
	end
	for k in b do
		if not a[k] then
			union += 1
		end
	end
	if union == 0 then
		return 1
	end
	return inter / union
end

return function(t: T.Api)
	for _, zoneId in Zones.ids do
		local zone = Zones.get(zoneId)
		local results: { Result } = {}
		for seed = 1, SEEDS do
			table.insert(results, build(zone, seed))
		end

		t.test(zoneId .. ": 50 seeds plan without errors and every action is valid", function()
			for _, r in results do
				t.ok(#r.plan > 0, "seed " .. r.seed .. " has a plan")
				t.eq(r.ok, #r.plan, "seed " .. r.seed .. " actions applied")
			end
		end)

		t.test(zoneId .. ": most bots stay within 15 percent of the drawn budget", function()
			local within, over = 0, 0
			for _, r in results do
				local spent = r.state:snapshot().spent
				if spent <= r.budget * 1.15 then
					within += 1
				end
				if spent > r.budget then
					over += 1
				end
			end
			t.ok(within >= SEEDS * 0.8, "within " .. within .. " of " .. SEEDS)
			t.ok(over >= 1, "some bot overspends a little")
		end)

		t.test(
			zoneId .. ": purchases fit their rooms, rooms with category nil or decor only get decor and lights",
			function()
				local bought, fits = 0, 0
				for _, r in results do
					for _, pl in r.state:snapshot().placements do
						local item = Catalog.byId[pl.itemId]
						local fp = Recipe.footprintOf(pl.itemId)
						if pl.start ~= true and pl.replaces == nil and item ~= nil and fp ~= nil then
							local live = r.state:zone()
							local c = Grid.center(pl, fp, live)
							local room = if c then Grid.roomAt(live, c) else nil
							if room ~= nil then
								bought += 1
								if RoomFit.fits(item.category, room, item.outdoor) then
									fits += 1
								end
								if RoomFit.lightRoom(room) then
									t.ok(
										item.category == "decor" or item.category == "light",
										"seed " .. r.seed .. " " .. pl.itemId .. " in " .. room.id
									)
								end
							end
						end
					end
				end
				t.ok(bought > 0)
				t.ok(fits / bought >= 0.85, ("fit %d of %d"):format(fits, bought))
			end
		)

		t.test(zoneId .. ": every category of the zone is used across seeds", function()
			local want: { [string]: boolean } = { light = true, decor = true }
			for _, room in Scope.rooms(zone) do
				if room.category ~= nil and not RoomFit.lightRoom(room) then
					want[room.category] = true
				end
			end
			local used: { [string]: boolean } = {}
			for _, r in results do
				for _, pl in r.state:snapshot().placements do
					local item = Catalog.byId[pl.itemId]
					if pl.start ~= true and item ~= nil then
						used[item.category] = true
					end
				end
			end
			for cat in want do
				t.ok(used[cat], "category " .. cat .. " is never bought")
			end
		end)

		t.test(zoneId .. ": replacements keep mount and a similar footprint", function()
			local startItem: { [string]: string } = {}
			for _, st in zone.startItems or {} do
				startItem[st.id] = st.itemId
			end
			for _, r in results do
				for _, pl in r.state:snapshot().placements do
					local oldId = if pl.replaces then startItem[pl.replaces] else nil
					local ofp = if oldId then Recipe.footprintOf(oldId) else nil
					local nfp = Recipe.footprintOf(pl.itemId)
					local oldMount = if oldId then Recipe.mountInfo(oldId) else nil
					local newMount = Recipe.mountInfo(pl.itemId)
					if oldId ~= nil and ofp ~= nil and nfp ~= nil and oldMount ~= nil and newMount ~= nil then
						local label = "seed " .. r.seed .. " " .. oldId .. " to " .. pl.itemId
						t.ok(math.abs(ofp.x - nfp.x) <= 0.3 + 1e-9, label)
						t.eq(newMount.mount, oldMount.mount, label)
						t.eq(Catalog.byId[pl.itemId].category, Catalog.byId[oldId].category, label)
						t.ok(not (string.find(oldId, "linen") and string.find(pl.itemId, "toilet")), label)
					end
				end
			end
		end)

		t.test(zoneId .. ": houses differ (item and finish sets)", function()
			local sets: { { [string]: boolean } } = {}
			for _, r in results do
				table.insert(sets, tokens(r))
			end
			local pairsTotal, similar, identical = 0, 0, 0
			for i = 1, #sets - 1 do
				for j = i + 1, #sets do
					pairsTotal += 1
					local j2 = jaccard(sets[i], sets[j])
					if j2 >= 0.6 then
						similar += 1
					end
					if j2 >= 0.999 then
						identical += 1
					end
				end
			end
			t.ok(similar / pairsTotal <= 0.1, ("similar pairs %d of %d"):format(similar, pairsTotal))
			t.ok(identical <= 2, "identical houses " .. identical)
		end)

		t.test(zoneId .. ": houses differ by bought items alone", function()
			local sets: { { [string]: boolean } } = {}
			for _, r in results do
				local items: { [string]: boolean } = {}
				for k in tokens(r) do
					if string.sub(k, 1, 5) == "item:" then
						items[k] = true
					end
				end
				table.insert(sets, items)
			end
			local pairsTotal, similar = 0, 0
			for i = 1, #sets - 1 do
				for j = i + 1, #sets do
					pairsTotal += 1
					if jaccard(sets[i], sets[j]) >= 0.6 then
						similar += 1
					end
				end
			end
			t.ok(similar / pairsTotal <= 0.2, ("item-only similar pairs %d of %d"):format(similar, pairsTotal))
		end)

		t.test(zoneId .. ": content term is zero untouched and negative when everything is misfit", function()
			-- untouched, the only term is the popcorn dock (the start house keeps its dated ceilings)
			local fresh = HouseState.new(zone, zone):snapshot()
			t.eq(BotVoter.content(fresh, zone), BotVoter.popcornTerm(fresh, zone))
			-- a house of lone mismatched items: take the first room with a category and buy an
			-- item of a different category from the catalog into it
			local misfit = HouseState.new(zone, zone)
			local snap = misfit:snapshot()
			local placements: { Types.Placement } = {}
			for _, room in zone.rooms do
				if not RoomFit.lightRoom(room) then
					for _, item in Catalog.items do
						local fp = Recipe.footprintOf(item.id)
						if
							item.category ~= room.category
							and item.category ~= "decor"
							and item.category ~= "light"
							and fp ~= nil
						then
							local cellX, cellZ =
								Grid.snap({ x = room.min.x + room.size.x / 2, z = room.min.z + room.size.z / 2 })
							local pl: Types.Placement = {
								id = "misfit_" .. room.id,
								itemId = item.id,
								swatch = 1,
								cellX = cellX,
								cellZ = cellZ,
								rot = 0,
							}
							local c = Grid.center(pl, fp, zone)
							local at = if c then Grid.roomAt(zone, c) else nil
							if at ~= nil and at.id == room.id and Recipe.mountInfo(item.id).mount == "floor" then
								table.insert(placements, pl)
								break
							end
						end
					end
				end
			end
			t.ok(#placements > 0, "built a misfit house")
			snap.placements = placements
			t.ok(BotVoter.roomFit(snap, zone) == 0, "no item fits")
			t.ok(BotVoter.content(snap, zone) < 0, "content is negative")
		end)

		t.test(zoneId .. ": voters see the content signals and keep their noise", function()
			local stars: { [number]: boolean } = {}
			for _, r in results do
				local snap = r.state:snapshot()
				stars[BotVoter.rate(snap, zone, lcg(r.seed))] = true
			end
			local kinds = 0
			for _ in stars do
				kinds += 1
			end
			t.ok(kinds >= 2, "ratings vary")
		end)
	end

	t.test("kitchen bots build joined counter runs and reupholster and use textured finishes", function()
		local zone = Zones.get("kitchen")
		local joinedRuns, joinedNew = 0, 0
		for seed = 1, SEEDS do
			local r = build(zone, seed)
			local placements = r.state:snapshot().placements
			local ext = CounterJoin.compute(zone, placements)
			for _, pl in placements do
				local e = ext[pl.id]
				if e ~= nil and (e.joinedLeft or e.joinedRight) then
					joinedRuns += 1
					if pl.start ~= true then
						joinedNew += 1
					end
				end
			end
		end
		t.ok(joinedNew >= 10, "bought counters that join: " .. joinedNew)
		t.ok(joinedRuns > joinedNew, "runs include start cabinets")
	end)

	t.test("living bots reupholster upholstered items", function()
		local zone = Zones.get("living")
		local upholstered = 0
		for seed = 1, SEEDS do
			local r = build(zone, seed)
			for _, a in r.plan do
				if a.op == "renovate" and a.args[2] == "reface" then
					local pl = r.state:get(a.args[1])
					local item = if pl then Catalog.byId[pl.itemId] else nil
					if item ~= nil and not Recipe.hasFronts(item) then
						upholstered += 1
					end
				end
			end
		end
		t.ok(upholstered >= 3, "reupholstered " .. upholstered)
	end)

	t.test("bots use wallpaper, plank and tile finishes", function()
		local kinds: { [string]: boolean } = {}
		for _, zoneId in Zones.ids do
			local zone = Zones.get(zoneId)
			for seed = 1, SEEDS do
				local r = build(zone, seed)
				for _, s in r.state:snapshot().surfaces do
					local reno = s.reno
					local wall = if reno.finish then Palette.wallFinishes.byId[reno.finish] else nil
					local floor = if reno.finish then Palette.floorFinishes.byId[reno.finish] else nil
					local repl = if reno.replaced then Palette.surfaceReplace.floor.byId[reno.replaced] else nil
					if wall ~= nil and wall.materialId ~= nil then
						kinds[wall.materialId] = true
					end
					if floor ~= nil and floor.materialId ~= nil then
						kinds[floor.materialId] = true
					end
					if repl ~= nil and repl.materialId ~= nil then
						kinds[repl.materialId] = true
					end
				end
			end
		end
		t.ok(kinds.wallpaper_stripe or kinds.wallpaper_floral, "wallpaper")
		t.ok(kinds.plank_oak, "plank")
		t.ok(kinds.tile_ceramic, "tile")
	end)
end
