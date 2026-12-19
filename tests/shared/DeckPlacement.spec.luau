--!strict
-- Phase 7 task 2: server rules for the deck (outdoor placement), the patio items and the deck floor ladder.
local T = require("../T")
local Catalog = require("../../src/shared/furniture/Catalog")
local Recipe = require("../../src/shared/furniture/Recipe")
local Palette = require("../../src/shared/reno/Palette")
local Ladder = require("../../src/shared/reno/Ladder")
local Look = require("../../src/shared/reno/Look")
local Budget = require("../../src/shared/reno/Budget")
local Units = require("../../src/shared/Units")
local Zones = require("../../src/shared/zones/Zones")
local HouseState = require("../../src/shared/house/HouseState")
local PlaceMath = require("../../src/shared/placement/PlaceMath")
local Grid = require("../../src/shared/placement/Grid")
local House = require("../../src/shared/house/House1994")
local RoomFit = require("../../src/shared/round/RoomFit")
local BotVoter = require("../../src/shared/round/BotVoter")

local function fresh()
	local zone = Zones.get("kitchen")
	local s = HouseState.new(zone, zone, nil, Zones.house)
	s:unlock()
	return s
end

-- A spot well inside the deck (cell x 70, z 68), away from the sliding door.
local X, Z = 70, 68

return function(t: T.Api)
	t.test("patio items sit on the deck, any rotation", function()
		local s = fresh()
		for i, id in { "patio_armchair", "fire_pit_table", "patio_side_table", "plant_fiddle" } do
			local r = s:place(id, 1, 56 + (i - 1) * 8, Z, 3)
			t.eq(r.reason, "ok", id)
		end
	end)

	t.test("indoor items and ceiling or wall mounts are refused on the deck", function()
		local s = fresh()
		t.eq(s:place("sofa_curved", 1, X, Z, 0).reason, "out_of_bounds")
		t.eq(s:place("pendant_glass", 1, X, Z, 0).reason, "out_of_bounds")
		t.eq(s:place("curtains_160", 1, X, Z, 0).ok, false)
		t.eq(s:place("rug_plain", 1, X, Z, 0).ok, false)
	end)

	t.test("an indoor surface item cannot ride a deck host", function()
		local s = fresh()
		-- no deck item carries a top, so a surface item has no deck host: it is refused with bad_args
		local host = s:place("patio_side_table", 1, X, Z, 0).id :: string
		t.eq(s:place("throw_blanket", 1, X, Z, 0, nil, nil, host).ok, false)
		t.eq(s:place("throw_blanket", 1, X, Z, 0).ok, false)
	end)

	t.test("outdoor-only items are refused indoors, plants are fine", function()
		-- cell 66, 40 is empty indoor floor: a plant stands there, the patio items do not
		t.eq(fresh():place("plant_fiddle", 1, 66, 40, 0).reason, "ok")
		for _, id in { "patio_side_table", "patio_armchair", "fire_pit_table" } do
			t.eq(fresh():place(id, 1, 66, 40, 0).reason, "out_of_bounds", id)
		end
		for cx = 62, 90 do
			t.ok(fresh():place("patio_side_table", 1, cx, 45, 0).reason ~= "ok", "side table indoors " .. cx)
		end
	end)

	t.test("the deck house-side edge is inset by the wall thickness", function()
		local s = fresh()
		-- cell z 57 is the wall line: a table there pokes into the wall
		t.eq(s:place("patio_side_table", 1, X, 57, 0).reason, "out_of_bounds")
		-- 0.225 half depth: centre at the inset edge (8.67) + 0.225 fits, one cell lower does not
		t.eq(s:place("patio_side_table", 1, X, 59, 0).reason, "out_of_bounds")
		t.eq(s:place("patio_side_table", 1, X, 60, 0).reason, "ok")
	end)

	t.test("the deck rail sides are inset by the rail thickness: nothing clips the rail", function()
		-- east: the deck ends at grid x 86 (12.9 m); the rail takes 0.08 m of it
		t.eq(fresh():place("patio_side_table", 1, 85, 70, 0).reason, "out_of_bounds")
		t.eq(
			fresh():place("patio_side_table", 1, 84, 70, 0).reason,
			"out_of_bounds",
			"0.225 half width pokes into the rail"
		)
		t.eq(fresh():place("patio_side_table", 1, 83, 70, 0).reason, "ok")
		-- the fire pit (0.45 half width): x 83 is refused, 82 fits
		t.eq(fresh():place("fire_pit_table", 1, 83, 70, 0).reason, "out_of_bounds")
		t.eq(fresh():place("fire_pit_table", 1, 82, 66, 0).reason, "ok")
		-- north (z grid 77 is the edge) and west (x 30)
		t.eq(fresh():place("patio_side_table", 1, 60, 76, 0).reason, "out_of_bounds")
		t.eq(fresh():place("patio_side_table", 1, 40, 75, 0).reason, "out_of_bounds")
		t.eq(fresh():place("patio_side_table", 1, 40, 74, 0).reason, "ok")
		t.eq(fresh():place("patio_side_table", 1, 31, 70, 0).reason, "out_of_bounds")
		t.eq(fresh():place("patio_side_table", 1, 32, 70, 0).reason, "out_of_bounds")
		t.eq(fresh():place("patio_side_table", 1, 33, 70, 0).reason, "ok")
	end)

	t.test("the deck side of the sliding door stays clear", function()
		local s = fresh()
		t.eq(s:place("patio_side_table", 1, 49, 60, 0).reason, "overlap")
		t.eq(s:place("patio_side_table", 1, 49, 66, 0).reason, "ok")
	end)

	t.test("deck items overlap each other like indoor items", function()
		local s = fresh()
		t.eq(s:place("fire_pit_table", 1, X, Z, 0).reason, "ok")
		t.eq(s:place("patio_armchair", 1, X + 2, Z, 0).reason, "overlap")
		t.eq(s:place("patio_armchair", 1, X + 8, Z, 0).reason, "ok")
	end)

	t.test("a deck chair replaced by a sofa is refused, a plant is fine", function()
		local s = fresh()
		local id = s:place("patio_armchair", 1, X, Z, 0).id :: string
		t.eq(s:replace(id, "sofa_curved", 1, X, Z, 0).reason, "out_of_bounds")
		t.eq(s:replace(id, "plant_fiddle", 1, X, Z, 0).reason, "ok")
	end)

	t.test("the deck is out of scope for a living round", function()
		local zone = Zones.get("living")
		local s = HouseState.new(zone, zone, nil, Zones.house)
		s:unlock()
		t.eq(s:place("patio_armchair", 1, X, Z, 0).reason, "out_of_scope")
	end)

	t.test("a batch mixing the deck floor and an indoor floor is refused", function()
		local s = fresh()
		t.eq(s:renovateMany({ "floor_deck", "floor_dining" }, "refinish", "deck_walnut").ok, false)
		t.eq(s:renovateMany({ "floor_deck", "floor_dining" }, "refinish", "dark_stain").ok, false)
		t.eq(s:renovateMany({ "floor_deck", "floor_dining" }, "replace", "deck_cedar").ok, false)
	end)

	t.test("bad arguments stay refused on the deck", function()
		local s = fresh()
		for _, bad in { 0 / 0, math.huge, -math.huge, 1.5 } do
			t.eq(s:place("fire_pit_table", 1, bad, Z, 0).ok, false)
			t.eq(s:place("fire_pit_table", 1, X, bad, 0).ok, false)
			t.eq(s:place("fire_pit_table", 1, X, Z, bad).ok, false)
		end
	end)

	t.test("moving an item on the deck, and off it", function()
		local s = fresh()
		local id = s:place("patio_armchair", 1, X, Z, 0).id :: string
		t.eq(s:move(id, X + 4, Z, 0).reason, "ok")
		t.ok(s:move(id, X, 45, 0).reason ~= "ok", "indoors")
	end)

	t.test("patio catalog items: category, prices, light", function()
		local want: { [string]: number } = { patio_armchair = 650, fire_pit_table = 1000, patio_side_table = 300 }
		for id, price in want do
			local item = Catalog.byId[id]
			t.eq(item.category, "deck", id)
			t.eq(item.outdoor, "only", id)
			t.eq(Recipe.resolved(id).price, price, id)
			t.ok(item.dated ~= true and #item.swatches >= 2, id)
			t.eq(Recipe.mountInfo(id).outdoor, "only", id)
		end
		local light = Catalog.byId.fire_pit_table.light
		t.ok(light ~= nil and light.kind == "point" and light.range <= 8, "short range flame light")
		t.eq(Catalog.byId.patio_armchair.light, nil)
	end)

	t.test("deck floor ladder: deck options only, never indoor floors or hardwood", function()
		t.eq(Ladder.options("floor", "refinish", nil, nil, true), { "deck_natural", "deck_walnut", "deck_grey" })
		t.eq(Ladder.options("floor", "replace", nil, nil, true), { "deck_cedar", "deck_redwood", "deck_composite" })
		for _, o in Ladder.options("floor", "refinish") do
			t.ok(Palette.deckFinishes.byId[o] == nil, o)
		end
		for _, o in Ladder.options("floor", "replace") do
			t.ok(Palette.surfaceReplace.deck.byId[o] == nil, o)
		end
		local deck = { kind = "floor", cond = "worn", deck = true } :: Ladder.Target
		t.eq((Ladder.check(deck, "replace", "plank")), "bad_args")
		t.eq((Ladder.check(deck, "replace", "found_oak")), "bad_args")
		t.eq((Ladder.check(deck, "refinish", "clear_coat")), "bad_args")
		t.eq((Ladder.check(deck, "replace", "deck_cedar")), "ok")
		t.eq((Ladder.check(deck, "refinish", "deck_walnut")), "ok")
		t.eq((Ladder.check(deck, "clean", nil)), "ok")
		local indoor = { kind = "floor", cond = "worn" } :: Ladder.Target
		t.eq((Ladder.check(indoor, "replace", "deck_cedar")), "bad_args")
		t.eq((Ladder.check(indoor, "refinish", "deck_walnut")), "bad_args")
	end)

	t.test("deck ladder on the server: keep, clean, restain, replace; hardwood path unused", function()
		local s = fresh()
		t.eq(s:renovate("floor_deck", "keep", nil).reason, "ok")
		t.eq(s:renovate("floor_deck", "replace", "plank").ok, false)
		t.eq(s:renovate("floor_deck", "refinish", "dark_stain").ok, false)
		t.eq(s:renovate("floor_deck", "clean", nil).reason, "ok")
		t.eq(s:renovate("floor_deck", "refinish", "deck_walnut").reason, "ok")
		t.eq(s:renovate("floor_deck", "replace", "deck_redwood").reason, "ok")
		local snap = s:snapshot()
		local surface
		for _, x in snap.surfaces do
			if x.id == "floor_deck" then
				surface = x
			end
		end
		t.eq(surface.reno.replaced, "deck_redwood")
		local look = Look.surface(surface)
		t.eq(look.materialId, "deck_boards")
		t.eq(look.color:sub(1, 1), "#")
		t.ok(Budget.surfaceCost(Zones.get("kitchen"), surface) > 0)
		t.eq(Ladder.isDeck("floor_deck"), true)
		t.eq(Ladder.isDeck("floor_dining"), false)
	end)

	t.test("room fit: patio items fit the deck, indoor items do not, patio items fit nowhere indoors", function()
		local deck = {
			id = "deck",
			name = "d",
			min = { x = 0, z = 0 },
			size = { x = 1, z = 1 },
			category = "deck",
			outdoor = true,
		}
		local kitchen = { id = "k", name = "k", min = { x = 0, z = 0 }, size = { x = 1, z = 1 }, category = "kitchen" }
		t.ok(RoomFit.fits("deck", deck, "only"))
		t.ok(RoomFit.fits("decor", deck, "also"))
		t.ok(not RoomFit.fits("decor", deck, nil))
		t.ok(not RoomFit.fits("light", deck, nil))
		t.ok(not RoomFit.fits("kitchen", deck, nil))
		t.ok(not RoomFit.fits("deck", kitchen, "only"))
		t.ok(RoomFit.fits("decor", kitchen, "also"))
		-- a patio chair on the deck fits its room; the bot voter reads the same rule
		local s = fresh()
		t.eq(s:place("patio_armchair", 1, X, Z, 0).reason, "ok")
		t.eq(BotVoter.roomFit(s:snapshot(), Zones.get("kitchen")), 1)
	end)

	t.test("Ladder.isDeck follows the outdoor seed, not a literal id", function()
		for _, seed in House.seeds do
			t.eq(Ladder.isDeck("floor_" .. seed.id), seed.outdoor == true, seed.id)
		end
		t.eq(Ladder.isDeck("floor_deck@split"), true)
		t.eq(Ladder.isDeck("ceiling_deck"), false)
	end)

	t.test("deck stains and boards read apart from the start colour and from each other", function()
		local function rgb(hex: string): { number }
			return {
				tonumber(hex:sub(2, 3), 16) :: number,
				tonumber(hex:sub(4, 5), 16) :: number,
				tonumber(hex:sub(6, 7), 16) :: number,
			}
		end
		local function apart(a: string, b: string): number
			local x, y = rgb(a), rgb(b)
			return math.abs(x[1] - y[1]) + math.abs(x[2] - y[2]) + math.abs(x[3] - y[3])
		end
		local start = "#8E8A82"
		local grey = Palette.deckFinishes.byId.deck_grey.color :: string
		local composite = Palette.surfaceReplace.deck.byId.deck_composite.color :: string
		t.ok(apart(grey, start) >= 60, "deck_grey vs the start colour")
		t.ok(apart(composite, start) >= 60, "deck_composite vs the start colour")
		t.ok(apart(grey, composite) >= 60, "deck_grey vs deck_composite")
	end)

	t.test("PlaceMath: patio items pick only the deck, indoor items never the deck", function()
		local zone = Zones.get("kitchen")
		local nearDeck = { x = 8, z = 8.5 } -- on the house wall line
		local indoor = PlaceMath.pickRoom(zone, nearDeck, nil)
		t.ok(indoor ~= nil and indoor.outdoor ~= true, "indoor item picks an indoor room")
		local deck = PlaceMath.pickRoom(zone, { x = 8, z = 9 }, "only")
		t.ok(deck ~= nil and deck.id == "deck", "patio item picks the deck")
		local also = PlaceMath.pickRoom(zone, { x = 8, z = 10.5 }, "also")
		t.ok(also ~= nil and also.id == "deck", "a plant over the deck picks the deck")
		local alsoIndoor = PlaceMath.pickRoom(zone, { x = 8, z = 7 }, "also")
		t.ok(alsoIndoor ~= nil and alsoIndoor.outdoor ~= true, "a plant over the house picks the house")
		local onlyIndoor = PlaceMath.pickRoom(zone, { x = 8, z = 7 }, "only")
		t.ok(onlyIndoor ~= nil and onlyIndoor.id == "deck", "a patio item over the house goes to the deck")
	end)

	t.test("PlaceMath: a deck drag clamps inside the inset deck and checks green", function()
		local zone = Zones.get("kitchen")
		local fp = Recipe.footprintOf("fire_pit_table") :: { x: number, z: number }
		for _, p in
			{ { x = 20, z = 20 }, { x = 8, z = 10 }, { x = 12.9, z = 11.5 }, { x = 4.5, z = 8.6 }, { x = 0, z = 0 } }
		do
			local cx, cz, rot = PlaceMath.dragTarget(zone, p, fp, 0, false, nil, "only", Recipe.mountInfo)
			local cand: any = { id = "g", itemId = "fire_pit_table", swatch = 1, cellX = cx, cellZ = cz, rot = rot }
			t.eq(
				(Grid.check(zone, Recipe.footprintOf, {}, cand, nil, Recipe.mountInfo)),
				"ok",
				"drag to " .. p.x .. "," .. p.z
			)
		end
		-- a free drag of an indoor item never lands on the deck
		local cx, cz = PlaceMath.dragTarget(zone, { x = 8, z = 10 }, { x = 0.5, z = 0.5 }, 0, false, nil, nil)
		t.ok(cz * Units.GRID < House.cells.z * Units.GRID, "indoor drag stays in the house: z " .. cz)
		t.ok(cx > 0)
	end)

	t.test("PlaceMath: rotating a deck item keeps it on valid cells", function()
		local zone = Zones.get("kitchen")
		local fp = Recipe.footprintOf("patio_armchair") :: { x: number, z: number }
		local cand: any = { id = "g", itemId = "patio_armchair", swatch = 1, cellX = 70, cellZ = 68, rot = 0 }
		local turned = PlaceMath.rotateFree(zone, cand, fp, 6, Recipe.mountInfo)
		t.eq(turned.rot, 6)
		t.eq((Grid.check(zone, Recipe.footprintOf, {}, turned, nil, Recipe.mountInfo)), "ok")
	end)

	t.test("Grid.placeRect insets only the house side edge of a rect on the grid line", function()
		local zone = Zones.get("kitchen")
		local deck
		for _, r in zone.rooms do
			if r.outdoor == true then
				deck = r
			end
		end
		local inset = Grid.placeRect(deck, zone)
		t.near(inset.min.z, deck.min.z + zone.wallThickness, 1e-9)
		t.near(inset.min.x, deck.min.x + Units.DECK_RAIL, 1e-9)
		t.near(inset.min.x + inset.size.x, deck.min.x + deck.size.x - Units.DECK_RAIL, 1e-9)
		t.near(inset.min.z + inset.size.z, deck.min.z + deck.size.z - Units.DECK_RAIL, 1e-9)
		-- an outdoor rect lying deeper than the grid line has no house side wall to clear
		local far = table.clone(deck)
		far.min = { x = deck.min.x, z = deck.min.z + 1 }
		far.size = { x = deck.size.x, z = deck.size.z - 1 }
		t.near(Grid.placeRect(far, zone).min.z, far.min.z, 1e-9)
	end)
end
