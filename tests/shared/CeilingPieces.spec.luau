--!strict
-- Phase 6 task 2: ceiling pieces mirror floor pieces, start data, pricing, scope, surprise.
local T = require("../T")
local serde = require("@lune/serde")
local Types = require("../../src/shared/Types")
local Budget = require("../../src/shared/reno/Budget")
local CellMap = require("../../src/shared/house/CellMap")
local CeilingId = require("../../src/shared/zones/CeilingId")
local House = require("../../src/shared/house/House1994")
local HouseCheck = require("../../src/shared/house/HouseCheck")
local HouseGeo = require("../../src/shared/house/HouseGeo")
local HouseState = require("../../src/shared/house/HouseState")
local Palette = require("../../src/shared/reno/Palette")
local ZoneSurprises = require("../../src/server/zones/ZoneSurprises")
local Zones = require("../../src/shared/zones/Zones")

local function opened(scope: Types.ZoneId): HouseState.State
	local zone = Zones.get(scope)
	local s = HouseState.new(zone, {
		budget = zone.reference,
		startItems = zone.startItems,
		startSurfaces = zone.startSurfaces,
		fixes = zone.fixes,
	}, {}, Zones.house)
	s:unlock()
	return s
end

local function surfaceOf(list: { Types.Surface }, id: string): Types.Surface?
	for _, s in list do
		if s.id == id then
			return s
		end
	end
	return nil
end

local function seeded(seed: number): ZoneSurprises.Rng
	local x = (seed * 7919 + 13) % 2147483647
	return {
		NextNumber = function(_self: any): number
			x = (x * 48271) % 2147483647
			return x / 2147483647
		end,
	}
end

local EDITS: { { string } } = {
	{},
	{ "w_dining_kitchen" },
	{ "w_dining_kitchen", "w_living_entry" },
	{ "w_laundry_kitchen", "w_bath_hall" },
}

return function(t: T.Api)
	t.test("ids mirror floor pieces, with the same room and area, after merges and splits", function()
		for _, removed in EDITS do
			local e = CellMap.noEdits()
			for _, id in removed do
				e.removed[id] = true
			end
			local geo = HouseGeo.build(House, e)
			local info = HouseGeo.surfaceInfo(House, geo)
			local floors, ceilings = 0, 0
			for room, list in geo.graph.floorPieces do
				for _, piece in list do
					if piece.outdoor == true then
						t.eq(info[CeilingId.fromFloor(piece.id) :: string], nil, "no ceiling over the deck")
						continue
					end
					floors += 1
					local cid = CeilingId.fromFloor(piece.id) :: string
					local c = info[cid]
					assert(c, "ceiling for " .. piece.id)
					t.eq(c.room, room)
					t.eq(c.area, (info[piece.id] :: Types.SurfaceInfo).area)
				end
			end
			for id in info do
				if CeilingId.is(id) then
					ceilings += 1
					t.ok(not string.find(id, "ceiling_door_", 1, true), id)
					t.ok(info[CeilingId.floorId(id) :: string] ~= nil, id)
				end
			end
			t.eq(ceilings, floors, table.concat(removed, ","))
		end
	end)

	t.test("removing a wall adds a smooth drywall strip ceiling, good, with a start look", function()
		local s = opened("kitchen")
		t.eq(s:editWall("remove", "w_dining_kitchen").ok, true)
		local snap = s:snapshot()
		local id = "ceiling_strip_w_dining_kitchen"
		local c = surfaceOf(snap.surfaces, id)
		assert(c, "strip ceiling")
		t.eq(c.kind, "ceiling")
		t.eq(c.cond, "good")
		t.eq(c.flaw, nil)
		local look: Types.StartSurface? = nil
		for _, x in snap.startExtra or {} do
			if x.id == id then
				look = x
			end
		end
		assert(look, "start look")
		t.eq(look.material, "SmoothPlastic")
		t.eq(look.cond, "good")
		-- the old piece keeps its look through the merge
		local dining = surfaceOf(snap.surfaces, "ceiling_dining")
		assert(dining, "dining ceiling")
		t.eq(dining.cond, "worn")
		-- undo takes the strip ceiling away again
		s:undo()
		t.eq(surfaceOf(s:snapshot().surfaces, id), nil)
	end)

	t.test("a split mirrors the floor pieces, keeps the earlier reno, and undo removes both", function()
		local s = opened("kitchen")
		t.eq(s:renovate("ceiling_kitchen", "repaint", "chalk").ok, true)
		t.eq(s:editWall("add", 66, 29, 66, 56).ok, true)
		local snap = s:snapshot()
		local found = 0
		for _, c in snap.surfaces do
			if c.kind == "ceiling" and string.find(c.id, "ceiling_kitchen@", 1, true) then
				found += 1
				local f = surfaceOf(snap.surfaces, "floor_" .. string.sub(c.id, #"ceiling_" + 1))
				assert(f, "floor for " .. c.id)
				t.eq(c.area, f.area, c.id)
				t.ok(c.reno ~= nil and c.reno.paint ~= nil, "reno kept on " .. c.id)
			end
		end
		t.ok(found >= 2, "split ceiling pieces")
		t.ok(surfaceOf(snap.surfaces, "ceiling_kitchen@kitchen") ~= nil)
		s:undo()
		for _, c in s:snapshot().surfaces do
			t.ok(not string.find(c.id, "ceiling_kitchen@", 1, true), c.id)
		end
	end)

	t.test("start data: texture per room, ivory, worn, one stain in the bath", function()
		local looks: { [string]: Types.StartSurface } = {}
		for _, s in House.startSurfaces do
			if s.kind == "ceiling" then
				looks[s.id] = s
			end
		end
		for _, id in { "living", "entry", "hall", "bed_2", "bed_3", "bed_main" } do
			t.eq(looks["ceiling_" .. id].material, "Pebble", id)
		end
		for _, id in { "kitchen", "bath", "laundry" } do
			t.eq(looks["ceiling_" .. id].material, "SmoothPlastic", id)
		end
		local flawed = 0
		for id, s in looks do
			t.eq(s.color, "#EDE6D3", id)
			t.eq(s.cond, "worn", id)
			if s.flaw ~= nil then
				flawed += 1
				t.eq(id, "ceiling_bath")
				t.eq(s.flaw, "stain")
			end
		end
		t.eq(flawed, 1)
		t.eq(#HouseCheck.problems(House), 0)
	end)

	t.test("costs per tier use per m2 rates", function()
		local s = opened("living")
		local zone = Zones.get("living")
		local area = (zone.surfaceInfo :: any)["ceiling_living"].area
		local function cost(tier: string, option: string?): number
			local fresh = opened("living")
			t.eq(fresh:renovate("ceiling_living", tier, option).ok, true, tier)
			return fresh:snapshot().spent
		end
		t.eq(cost("repaint", "chalk"), math.floor(area * Palette.ceilingRepaintRate + 0.5))
		t.eq(cost("refinish", "smooth"), math.floor(area * 18 + 0.5))
		t.eq(cost("refinish", "knockdown"), math.floor(area * 14 + 0.5))
		-- the living ceiling is already popcorn: a refinish to it is refused, never charged
		t.eq(opened("living"):renovate("ceiling_living", "refinish", "popcorn").reason, "locked")
		t.eq(opened("living"):snapshot().spent, 0)
		t.eq(cost("replace", "drywall"), math.floor(area * 30 + 0.5))
		t.eq(cost("clean", nil), math.floor(area * Budget.Tuning.wallRate * Budget.Tuning.cleanPct / 100 + 0.5))
		t.eq(s:snapshot().spent, 0)
		-- keep costs nothing
		t.eq(cost("keep", nil), 0)
	end)

	t.test("a mixed refinish batch skips the ceiling already at that finish, one undo step", function()
		-- kitchen ceiling starts smooth, dining starts popcorn: a batch to smooth charges dining only
		local single = opened("kitchen")
		t.eq(single:renovate("ceiling_dining", "refinish", "smooth").ok, true)
		local onlyDining = single:snapshot().spent
		t.ok(onlyDining > 0, "dining costs")
		local s = opened("kitchen")
		t.eq(s:renovateMany({ "ceiling_kitchen", "ceiling_dining" }, "refinish", "smooth").ok, true)
		t.eq(s:snapshot().spent, onlyDining)
		t.eq(surfaceOf(s:snapshot().surfaces, "ceiling_kitchen").reno.finish, nil)
		s:undo()
		t.eq(s:snapshot().spent, 0)
		t.eq(surfaceOf(s:snapshot().surfaces, "ceiling_dining").reno.finish, nil)
	end)

	t.test("a replaced ceiling is smooth drywall: refinish to popcorn is ok, to smooth is locked", function()
		local s = opened("living")
		t.eq(s:renovate("ceiling_living", "replace", "drywall").ok, true)
		local afterReplace = s:snapshot().spent
		t.eq(s:renovate("ceiling_living", "refinish", "smooth").reason, "locked")
		t.eq(s:snapshot().spent, afterReplace)
		t.eq(s:renovate("ceiling_living", "refinish", "popcorn").ok, true)
		t.ok(s:snapshot().spent > afterReplace, "popcorn over new drywall is charged")
	end)

	t.test("scope: pieces of scope rooms only, door thresholds never", function()
		local s = opened("kitchen")
		t.eq(s:renovate("ceiling_kitchen", "refinish", "knockdown").ok, true)
		t.eq(s:renovate("ceiling_dining", "repaint", "chalk").ok, true)
		local out = s:renovate("ceiling_living", "refinish", "knockdown")
		t.eq(out.ok, false)
		t.eq(out.reason, "out_of_scope")
		local many = s:renovateMany({ "ceiling_kitchen", "ceiling_bed_2" }, "repaint", "sage")
		t.eq(many.ok, false)
		t.eq(many.reason, "out_of_scope")
		local gone = s:renovate("ceiling_nowhere", "clean", nil)
		t.eq(gone.reason, "not_found")
		local door = s:renovate("ceiling_door_d_dining_kitchen", "clean", nil)
		t.eq(door.reason, "not_found")
		-- a multi select of in scope ceilings is one undo step
		local ok = s:renovateMany({ "ceiling_kitchen", "ceiling_dining" }, "repaint", "sage")
		t.eq(ok.ok, true)
	end)

	t.test("the water stain surprise is drawn per round, the same for every player", function()
		local seen: { [string]: boolean } = {}
		for _, scope in { "kitchen", "living" } do
			local zone = Zones.get(scope)
			local entry = ZoneSurprises.entry(scope, "ceiling_stain")
			assert(entry, scope)
			t.eq(entry.label, "Water stain on the ceiling")
			t.eq(entry.good, false)
			t.ok((zone.surfaceInfo :: any)[entry.target] ~= nil, entry.target)
			for seed = 1, 200 do
				local a = ZoneSurprises.draw(scope, seeded(seed))
				t.eq(a, ZoneSurprises.draw(scope, seeded(seed)))
				for _, d in a do
					if d.id == "ceiling_stain" then
						seen[scope] = true
					end
				end
			end
		end
		t.ok(seen.kitchen and seen.living, "drawn in the kitchen and living pools")
		t.eq(ZoneSurprises.entry("bath", "ceiling_stain"), nil)
	end)

	t.test("snapshot growth from ceilings stays small", function()
		local snap = opened("kitchen"):snapshot()
		local full = #serde.encode("json", snap)
		local bare = table.clone(snap)
		local keep: { Types.Surface } = {}
		for _, x in snap.surfaces do
			if x.kind ~= "ceiling" then
				table.insert(keep, x)
			end
		end
		bare.surfaces = keep
		local without = #serde.encode("json", bare)
		print(("kitchen scope snapshot: %d bytes without ceilings, %d with"):format(without, full))
		t.ok(full > without)
		t.ok(full - without < 3000, "ceilings add " .. (full - without))
	end)
end
