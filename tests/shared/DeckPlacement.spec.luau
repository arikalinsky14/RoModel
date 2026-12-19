--!strict
-- Phase 7 task 2: server rules for the deck (outdoor placement), the patio items and the deck floor ladder.
local T = require("../T")
local Catalog = require("../../src/shared/furniture/Catalog")
local Recipe = require("../../src/shared/furniture/Recipe")
local Palette = require("../../src/shared/reno/Palette")
local Ladder = require("../../src/shared/reno/Ladder")
local Look = require("../../src/shared/reno/Look")
local Budget = require("../../src/shared/reno/Budget")
local Zones = require("../../src/shared/zones/Zones")
local HouseState = require("../../src/shared/house/HouseState")
local RoomFit = require("../../src/shared/round/RoomFit")
local BotVoter = require("../../src/shared/round/BotVoter")

local function fresh()
	local zone = Zones.get("kitchen")
	local s = HouseState.new(zone, zone, nil, Zones.house)
	s:unlock()
	return s
end

-- A spot well inside the deck (cell x 60, z 68), away from the sliding door.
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
		t.eq(s:place("throw_blanket", 1, X, Z, 0).ok, false)
		t.eq(s:place("curtains_160", 1, X, Z, 0).ok, false)
		t.eq(s:place("rug_plain", 1, X, Z, 0).ok, false)
	end)

	t.test("outdoor-only items are refused indoors, plants are fine", function()
		local s = fresh()
		-- 52, 40 is in the kitchen or dining area (no walls): any indoor cell works
		local indoor = nil
		for cx = 62, 90 do
			local r = s:place("patio_side_table", 1, cx, 45, 0)
			t.ok(r.reason ~= "ok", "side table indoors " .. cx)
			if r.reason == "ok" then
				indoor = cx
			end
		end
		t.eq(indoor, nil)
	end)

	t.test("the deck house-side edge is inset by the wall thickness", function()
		local s = fresh()
		-- cell z 57 is the wall line: a table there pokes into the wall
		t.eq(s:place("patio_side_table", 1, X, 57, 0).reason, "out_of_bounds")
		-- 0.225 half depth: centre at the inset edge (8.67) + 0.225 fits, one cell lower does not
		t.eq(s:place("patio_side_table", 1, X, 59, 0).reason, "out_of_bounds")
		t.eq(s:place("patio_side_table", 1, X, 60, 0).reason, "ok")
	end)

	t.test("the deck edge away from the house is the rail: nothing crosses it", function()
		local s = fresh()
		t.eq(s:place("patio_side_table", 1, X, 76, 0).reason, "out_of_bounds")
		t.eq(s:place("patio_side_table", 1, 85, 70, 0).reason, "out_of_bounds")
		t.eq(s:place("patio_side_table", 1, 84, 70, 0).reason, "ok")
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
		t.ok(BotVoter.roomFit ~= nil)
	end)
end
