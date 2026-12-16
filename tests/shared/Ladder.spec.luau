--!strict
local T = require("../T")
local Ladder = require("../../src/shared/reno/Ladder")
local Palette = require("../../src/shared/reno/Palette")
local Recipe = require("../../src/shared/furniture/Recipe")
local Catalog = require("../../src/shared/furniture/Catalog")

-- cab_base90_oak parts: 1 frame, 2 door, 3 door, 4 knob, 5 knob, 6 top
local ITEM = "cab_base90_oak"

local function start(cond: any, flaw: any): any
	return { { part = 1, cond = cond, flaw = flaw } }
end

local function frameCond(cond: any, reno: any): any
	local c, over = Ladder.pieceEffective("frame", cond, reno)
	return { c, over }
end

return function(t: T.Api)
	t.test("decision 9 table for a covered piece", function()
		local conds = { "good", "worn", "damaged", "broken" }
		local clean = { "good", "good", "damaged", "broken" }
		local repaint = { "good", "good", "damaged", "broken" }
		local refinish = { "good", "good", "good", "broken" }
		for i, c in conds do
			t.eq(frameCond(c, { cleaned = true })[1], clean[i], "clean " .. c)
			t.eq(frameCond(c, { paint = "sage" })[1], repaint[i], "repaint " .. c)
			t.eq(frameCond(c, { finish = "walnut" })[1], refinish[i], "refinish " .. c)
			t.eq(Ladder.pieceEffective("door", c, { front = "shaker_bar" }), "good", "reface " .. c)
			t.eq(Ladder.pieceEffective("handle", c, { front = "shaker_bar" }), "good", "reface handle " .. c)
		end
		t.eq(frameCond("damaged", { paint = "sage" })[2], true, "painted over")
		t.eq(frameCond("worn", { paint = "sage" })[2], false)
		t.eq(frameCond("broken", { paint = "sage" })[2], false)
	end)

	t.test("uncovered pieces are unchanged", function()
		-- top is not covered by repaint; handle by neither repaint nor refinish
		t.eq(Ladder.pieceEffective("top", "damaged", { paint = "sage" }), "damaged")
		t.eq(select(2, Ladder.pieceEffective("top", "damaged", { paint = "sage" })), false)
		t.eq(Ladder.pieceEffective("handle", "broken", { paint = "sage", finish = "walnut" }), "broken")
		t.eq(Ladder.pieceEffective("frame", "broken", { front = "shaker_bar" }), "broken")
		local dmg = { { part = 6, cond = "damaged", flaw = "crack" }, { part = 4, cond = "broken", flaw = "loose" } }
		local eff = Ladder.effective(ITEM, dmg, { paint = "sage" })
		t.eq(eff[6].cond, "damaged")
		t.eq(eff[4].cond, "broken")
		t.eq(eff[6].flaw, "crack")
		t.eq(eff[4].flaw, "loose")
	end)

	t.test("best result wins per piece", function()
		local c, over = Ladder.pieceEffective("frame", "worn", { cleaned = true, paint = "sage" })
		t.eq(c, "good")
		t.eq(over, false)
		c, over = Ladder.pieceEffective("frame", "damaged", { paint = "sage" })
		t.eq(c, "damaged")
		t.eq(over, true)
		c, over = Ladder.pieceEffective("frame", "damaged", { paint = "sage", finish = "walnut" })
		t.eq(c, "good")
		t.eq(over, false)
		c, over = Ladder.pieceEffective("frame", "damaged", { paint = "sage", cleaned = true })
		t.eq(c, "damaged")
		t.eq(over, true)
	end)

	t.test("locks and their locking condition", function()
		local sag = { { part = 2, cond = "broken", flaw = "sag" } }
		local item = { itemId = ITEM, damage = sag, reno = {} }
		local r, c = Ladder.check(item, "repaint", "sage")
		t.eq(r, "locked")
		t.eq(c, "broken")
		r, c = Ladder.check(item, "refinish", "walnut")
		t.eq(r, "locked")
		t.eq(c, "broken")
		-- clean is locked: nothing is worn; the glyph is the worst covered condition
		r, c = Ladder.check(item, "clean", nil)
		t.eq(r, "locked")
		t.eq(c, "broken")
		-- loose knob locks neither
		local loose = { itemId = ITEM, damage = { { part = 4, cond = "broken", flaw = "loose" } }, reno = {} }
		t.eq((Ladder.check(loose, "repaint", "sage")), "ok")
		t.eq((Ladder.check(loose, "refinish", "walnut")), "ok")
		-- no worn piece locks clean
		local clean = { itemId = ITEM, reno = {} }
		r, c = Ladder.check(clean, "clean", nil)
		t.eq(r, "locked")
		t.eq(c, "good")
		-- a worn piece unlocks it, until cleaned
		local worn = { itemId = ITEM, damage = start("worn", "grime"), reno = {} }
		t.eq((Ladder.check(worn, "clean", nil)), "ok")
		worn.reno = { cleaned = true }
		t.eq((Ladder.check(worn, "clean", nil)), "locked")
		-- locks use the current effective condition: broken frame stays broken after repaint
		local frame = { itemId = ITEM, damage = start("broken", "sag"), reno = { paint = "sage" } }
		t.eq((Ladder.check(frame, "refinish", "walnut")), "locked")
		-- surfaces
		local wall = { kind = "wall", cond = "broken", reno = {} }
		t.eq((Ladder.check(wall, "repaint", "sage")), "locked")
		t.eq((Ladder.check(wall, "replace", "drywall")), "ok")
	end)

	t.test("reface fixes the sagging door and unlocks repaint", function()
		local sag = { { part = 2, cond = "broken", flaw = "sag" } }
		local reno = Ladder.apply({}, "reface", "shaker_bar")
		local eff = Ladder.effective(ITEM, sag, reno)
		t.eq(eff[2].cond, "good")
		t.eq(eff[2].flaw, nil)
		t.eq(eff[4].cond, "good")
		t.eq((Ladder.check({ itemId = ITEM, damage = sag, reno = reno }, "repaint", "sage")), "ok")
		t.eq((Ladder.check({ itemId = ITEM, damage = sag, reno = reno }, "refinish", "walnut")), "ok")
		-- the frame, not refaced, keeps its damage
		local fr = Ladder.effective(ITEM, start("damaged", "water"), reno)
		t.eq(fr[1].cond, "damaged")
	end)

	t.test("apply follows decision 10", function()
		local r = Ladder.apply({}, "repaint", "sage")
		t.eq(r.paint, "sage")
		r = Ladder.apply(Ladder.apply(r, "refinish", "walnut"), "repaint", "navy")
		t.eq(r.finish, "walnut")
		t.eq(r.paint, "navy")
		r = Ladder.apply(r, "refinish", "graphite")
		t.eq(r.finish, "graphite")
		t.eq(r.paint, nil)
		r = Ladder.apply(Ladder.apply(r, "clean", nil), "reface", "raised_oak")
		t.eq(r.cleaned, true)
		t.eq(r.front, "raised_oak")
		local orig = { cleaned = true }
		local out = Ladder.apply(orig, "repaint", "sage")
		t.ok(out ~= orig)
		t.eq(orig.cleaned, true)
		t.eq((orig :: any).paint, nil)
		t.eq(next(Ladder.apply(r, "keep", nil)), nil)
		local s = Ladder.apply({ paint = "sage", finish = "linen", cleaned = true }, "replace", "drywall")
		t.eq(s.replaced, "drywall")
		t.eq(s.paint, nil)
		t.eq(s.finish, nil)
		t.eq(s.cleaned, nil)
		local c, over = Ladder.surfaceEffective("damaged", s)
		t.eq(c, "good")
		t.eq(over, false)
	end)

	t.test("tiers per kind", function()
		t.eq(Ladder.tiers("item", true), { "keep", "clean", "repaint", "refinish", "reface", "replace", "remove" })
		t.eq(Ladder.tiers("item", false), { "keep", "clean", "repaint", "refinish", "replace", "remove" })
		t.eq(Ladder.tiers("wall", false), { "keep", "clean", "repaint", "refinish", "replace" })
		t.eq(Ladder.tiers("floor", false), { "keep", "clean", "refinish", "replace" })
		t.eq((Ladder.check({ kind = "floor", cond = "worn", reno = {} }, "repaint", "sage")), "locked")
		t.eq((Ladder.check({ kind = "wall", cond = "worn", reno = {} }, "reface", "raised_oak")), "locked")
		t.eq((Ladder.check({ kind = "wall", cond = "worn", reno = {} }, "remove", nil)), "locked")
		t.eq((Ladder.check({ itemId = ITEM, reno = {} }, "remove", nil)), "ok")
		t.eq((Ladder.check({ itemId = ITEM, reno = {} }, "reface", "raised_oak")), "ok")
	end)

	t.test("covers", function()
		t.ok(Ladder.covers("clean", "handle"))
		t.ok(not Ladder.covers("repaint", "top"))
		t.ok(not Ladder.covers("refinish", "handle"))
		t.ok(Ladder.covers("reface", "door"))
		t.ok(not Ladder.covers("reface", "frame"))
		t.ok(Ladder.covers("repaint", "surface"))
		t.ok(not Ladder.covers("keep", "frame"))
	end)

	t.test("options are validated", function()
		local item = { itemId = ITEM, reno = {} }
		local wall = { kind = "wall", cond = "worn", reno = {} }
		local floor = { kind = "floor", cond = "worn", reno = {} }
		t.eq((Ladder.check(item, "repaint", "sage")), "ok")
		t.eq((Ladder.check(item, "repaint", "walnut")), "bad_args", "wrong list")
		t.eq((Ladder.check(item, "repaint", nil)), "bad_args", "nil")
		t.eq((Ladder.check(item, "repaint", 5)), "bad_args", "non-string")
		t.eq((Ladder.check(item, "repaint", 0 / 0)), "bad_args", "nan")
		t.eq((Ladder.check(item, "repaint", math.huge)), "bad_args", "inf")
		t.eq((Ladder.check(item, "repaint", {})), "bad_args", "table")
		t.eq((Ladder.check(item, "repaint", "")), "bad_args", "empty")
		t.eq((Ladder.check(item, "keep", "sage")), "bad_args", "option on keep")
		t.eq((Ladder.check(item, "clean", "sage")), "bad_args", "option on clean")
		t.eq((Ladder.check(item, "remove", "x")), "bad_args", "option on remove")
		t.eq((Ladder.check(item, "refinish", "plaster_warm")), "bad_args")
		t.eq((Ladder.check(wall, "refinish", "plaster_warm")), "ok")
		t.eq((Ladder.check(wall, "refinish", "light_stain")), "bad_args")
		t.eq((Ladder.check(floor, "refinish", "clear_coat")), "ok")
		t.eq((Ladder.check(wall, "replace", "tile")), "bad_args", "tile on wall")
		t.eq((Ladder.check(floor, "replace", "tile")), "ok")
		t.eq((Ladder.check(floor, "replace", "drywall")), "bad_args")
		t.eq((Ladder.check(item, "reface", "sage")), "bad_args")
	end)

	t.test("tier and target arrive from a remote", function()
		local item = { itemId = ITEM, reno = {} }
		t.eq((Ladder.check(item, nil, nil)), "bad_args")
		t.eq((Ladder.check(item, 3, nil)), "bad_args")
		t.eq((Ladder.check(item, 0 / 0, nil)), "bad_args")
		t.eq((Ladder.check(item, math.huge, nil)), "bad_args")
		t.eq((Ladder.check(item, -math.huge, nil)), "bad_args")
		t.eq((Ladder.check(item, {}, nil)), "bad_args")
		t.eq((Ladder.check(item, "paint", "sage")), "bad_args", "unknown tier")
		t.eq((Ladder.check(nil, "clean", nil)), "bad_args")
		t.eq((Ladder.check({ itemId = "nope", reno = {} }, "clean", nil)), "bad_args")
		t.eq((Ladder.check({ kind = "ceiling", cond = "good", reno = {} }, "clean", nil)), "bad_args")
		t.eq((Ladder.check({ kind = "wall", cond = "bogus", reno = {} }, "clean", nil)), "bad_args")
	end)

	t.test("options lists", function()
		t.eq(#Ladder.options("item", "repaint"), 8)
		t.eq(Ladder.options("floor", "replace"), { "tile", "plank", "carpet" })
		t.eq(Ladder.options("wall", "replace"), { "drywall" })
		t.eq(Ladder.options("item", "reface"), { "raised_oak", "shaker_bar", "shaker_knob" })
		t.eq(#Ladder.options("wall", "refinish"), 3)
		t.eq(#Ladder.options("item", "clean"), 0)
	end)

	t.test("applyFront on cab_base90_oak", function()
		local item = Catalog.byId[ITEM]
		local out = Recipe.applyFront(item, "shaker_bar")
		t.ok(out ~= nil)
		local o = out :: any
		local doors, bars, other = 0, 0, 0
		for _, p in o.parts do
			if p.piece == "door_shaker_45" then
				doors += 1
			elseif p.piece == "pull_bar_black" then
				bars += 1
			elseif p.piece == "knob_brass" or string.find(p.piece, "door_raised", 1, true) then
				other += 1
			end
		end
		t.eq(doors, 2)
		t.eq(bars, 2)
		t.eq(other, 0)
		t.eq(#Recipe.validate(out), 0)
		local sixty = Recipe.applyFront(Catalog.byId["cab_base60_oak"], "shaker_knob") :: any
		t.eq(sixty.parts[2].piece, "door_shaker_60")
		t.eq(sixty.parts[3].piece, "knob_brass")
		t.eq(Recipe.applyFront(item, "nope"), nil)
		t.eq(Recipe.applyFront(item, 5 :: any), nil)
		t.ok(Recipe.hasFronts(item))
		t.eq(item.parts[2].piece, "door_raised_45", "original untouched")
	end)

	t.test("every palette material is allowed by Recipe", function()
		local function allowed(material: string): boolean
			local base = Catalog.byId[ITEM]
			local probe: any = {
				id = "probe",
				parts = base.parts,
				swatches = {
					{
						name = "p",
						finishes = {
							paint = { color = "#FFFFFF", material = material },
							wood = { color = "#FFFFFF", material = material },
							metal = { color = "#FFFFFF", material = material },
							stone = { color = "#FFFFFF", material = material },
						},
					},
				},
			}
			return #Recipe.validate(probe) == 0
		end
		local seen: { [string]: boolean } = {}
		local function note(m: string?)
			if m ~= nil then
				seen[m] = true
			end
		end
		for _, f in Palette.itemFinishes.list do
			note(f.wood.material)
			note(f.paint.material)
			note(f.stone.material)
		end
		for _, f in Palette.wallFinishes.list do
			note(f.material)
		end
		for _, f in Palette.floorFinishes.list do
			note(f.material)
		end
		for _, o in Palette.surfaceReplace.wall.list do
			note(o.material)
		end
		for _, o in Palette.surfaceReplace.floor.list do
			note(o.material)
		end
		for m in seen do
			t.ok(allowed(m), m)
		end
		t.ok(seen.Plaster and seen.CeramicTiles and seen.Carpet)
		t.fails(function()
			(Palette.paints.byId.sage :: any).color = "#000000"
		end)
	end)
end
