--!strict
local T = require("../T")
local Look = require("../../src/shared/reno/Look")
local Catalog = require("../../src/shared/furniture/Catalog")
local Palette = require("../../src/shared/reno/Palette")

-- cab_base90_oak parts: 1 frame (paint), 2 door, 3 door (wood), 4 knob, 5 knob (metal), 6 top (stone)
local ITEM = "cab_base90_oak"
local SWATCH = Catalog.byId[ITEM].swatches[1]
local METAL = SWATCH.finishes.metal.color
local STONE = SWATCH.finishes.stone.color

local function look(damage: any, reno: any): any
	local l = Look.item(ITEM, SWATCH, damage, reno)
	assert(l, "look")
	return l
end

local function flawsOf(l: any): { [number]: any }
	local out = {}
	for i, p in l.parts do
		if p.flaw ~= nil then
			out[i] = p.flaw
		end
	end
	return out
end

local DAMAGE = {
	{ part = 2, cond = "damaged", flaw = "sag" },
	{ part = 4, cond = "worn", flaw = "loose" },
	{ part = 6, cond = "damaged", flaw = "crack" },
	{ part = 1, cond = "worn", flaw = "grime" },
}

return function(t: T.Api)
	t.test("each flaw shows only on its own part", function()
		local f = flawsOf(look(DAMAGE, nil))
		t.eq(f, { [1] = "grime", [2] = "sag", [4] = "loose", [6] = "crack" })
		t.eq(look(nil, nil).parts[1].flaw, nil)
		t.eq(#look(nil, nil).parts, 6)
	end)

	t.test("flaw hides once that piece is fixed", function()
		local f = flawsOf(look(DAMAGE, { cleaned = true }))
		t.eq(f, { [2] = "sag", [6] = "crack" }, "clean fixes worn frame and handle")
		t.eq(flawsOf(look(DAMAGE, { finish = "walnut" })), { [4] = "loose" }, "refinish covers top, skips handle")
	end)

	t.test("grime darkens the colour, good parts keep it", function()
		local plain = look(nil, nil).parts[1].color
		local dirty = look(DAMAGE, nil).parts[1]
		t.ok(dirty.color ~= plain, "darkened")
		t.eq(look(DAMAGE, { cleaned = true }).parts[1].color, plain, "clean restores")
		t.eq(look(DAMAGE, nil).parts[5].color, METAL, "undamaged metal")
		t.eq(Look.flawVisual("water").band, true)
		t.eq(Look.flawVisual("sag").tiltDeg, 4)
		t.eq(Look.flawVisual("loose").tiltDeg, 20)
	end)

	t.test("repaint colour lands on paint and wood, not metal or stone", function()
		local sage = Palette.paints.byId.sage.color
		local l = look(nil, { paint = "sage" })
		t.eq(l.parts[1].color, sage, "frame paint slot")
		t.eq(l.parts[2].color, sage, "door wood slot")
		t.eq(l.parts[4].color, METAL, "knob")
		t.eq(l.parts[6].color, STONE, "top")
	end)

	t.test("refinish sets all three of its slots", function()
		local f = Palette.itemFinishes.byId.walnut
		local l = look(nil, { finish = "walnut" })
		t.eq(l.parts[1].color, f.paint.color)
		t.eq(l.parts[2].color, f.wood.color)
		t.eq(l.parts[2].material, f.wood.material)
		t.eq(l.parts[6].color, f.stone.color)
		t.eq(l.parts[6].material, f.stone.material)
		t.eq(l.parts[4].color, METAL)
	end)

	t.test("reface swaps doors and handles, clears sag and loose, keeps crack", function()
		local l = look(DAMAGE, { front = "shaker_bar" })
		t.eq(l.parts[2].piece, "door_shaker_45")
		t.eq(l.parts[4].piece, "pull_bar_black")
		t.eq(flawsOf(l), { [1] = "grime", [6] = "crack" })
	end)

	t.test("painted over only on a damaged covered piece", function()
		local l = look(DAMAGE, { paint = "sage" })
		t.eq(l.parts[2].paintedOver, true, "damaged door")
		t.eq(l.parts[2].flaw, "sag", "structural flaw stays")
		t.eq(l.parts[1].paintedOver, nil, "worn frame is fixed instead")
		t.eq(l.parts[6].paintedOver, nil, "top is not covered by repaint")
		t.eq(l.parts[4].paintedOver, nil, "handle")
		t.ok(Look.patchColor("#808080") ~= "#808080", "patch is off-shade")
	end)

	t.test("surface stain: replace and refinish clear, repaint paints over, clean unchanged", function()
		local wall = { kind = "wall", cond = "damaged", flaw = "stain", color = "#D9C9A3", material = "SmoothPlastic" }
		local function with(reno: any): any
			return Look.surface({
				kind = "wall",
				cond = wall.cond,
				flaw = wall.flaw,
				color = wall.color,
				material = wall.material,
				reno = reno,
			} :: any)
		end
		t.eq(with({}).flaw, "stain")
		t.eq(with({ cleaned = true }).flaw, "stain", "clean unchanged")
		t.eq(with({ cleaned = true }).paintedOver, nil)
		t.eq(with({ finish = "linen" }).flaw, nil, "refinish")
		t.eq(with({ replaced = "drywall" }).flaw, nil, "replace")
		local over = with({ paint = "navy" })
		t.eq(over.paintedOver, true)
		t.eq(over.flaw, "stain")
		t.eq(over.color, Palette.paints.byId.navy.color)
	end)

	t.test("surface colours: finish, replace, keep-own colour", function()
		local function floor(reno: any): any
			return Look.surface({
				kind = "floor",
				cond = "good",
				color = "#123456",
				material = "Carpet",
				reno = reno,
			} :: any)
		end
		t.eq(floor({ finish = "clear_coat" }).color, "#123456", "nil colour keeps own")
		t.eq(floor({ finish = "clear_coat" }).material, "SmoothPlastic")
		t.eq(floor({ finish = "dark_stain" }).color, "#5A4030")
		t.eq(floor({ replaced = "tile" }).material, "CeramicTiles")
		local worn =
			Look.surface({ kind = "floor", cond = "worn", flaw = "scuff", color = "#C8B79A", material = "Wood" })
		t.ok(worn.color ~= "#C8B79A", "scuff darkens")
		t.eq(worn.flaw, "scuff")
	end)

	t.test("unknown item or swatch gives nil", function()
		t.eq(Look.item("nope", SWATCH, nil, nil), nil)
	end)

	t.test("frontColors gives the new door and handle colours", function()
		local id = "cab_base60_oak"
		local sw = Catalog.byId[id].swatches[1]
		local metal = sw.finishes.metal.color
		local wood = sw.finishes.wood.color
		t.eq(Look.frontColors(id, sw, nil, "raised_oak"), { door = wood, handle = metal })
		local shaker = Look.frontColors(id, sw, nil, "shaker_bar")
		assert(shaker, "shaker")
		t.eq(shaker.handle, metal, "metal comes from the swatch")
		local painted = Look.frontColors(id, sw, { paint = "chalk" }, "raised_oak")
		assert(painted, "painted")
		t.eq(painted.door, Palette.paints.byId.chalk.color, "paint recolours the door")
		t.eq(painted.handle, metal, "metal never changes")
		t.eq(Look.frontColors(id, sw, nil, "nope"), nil)
		t.eq(Look.frontColors("nope", sw, nil, "raised_oak"), nil)
	end)

	t.test("glass transparency reaches the part look and survives a refinish", function()
		local shower = Catalog.byId["spa_shower"]
		local lk = Look.item("spa_shower", shower.swatches[1], nil, { finish = "walnut" }, nil) :: Look.ItemLook
		local seen = false
		for _, p in lk.parts do
			if p.transparency ~= nil then
				seen = true
				t.eq(p.transparency, 0.6)
			end
		end
		t.ok(seen, "glass part carries transparency")
	end)

	t.test("material ids follow the finish; porcelain keeps its own and is never repainted", function()
		local lk = Look.item(ITEM, SWATCH, nil, { finish = "walnut" }, nil) :: Look.ItemLook
		t.eq(lk.parts[6].materialId, "granite")
		t.eq(lk.parts[1].materialId, nil)
		local wall = Look.surface({
			kind = "wall",
			cond = "good",
			reno = { finish = "linen" },
			color = "#FFFFFF",
			material = "Plaster",
		})
		t.eq(wall.materialId, "fabric_weave")
		local floor = Look.surface({
			kind = "floor",
			cond = "good",
			reno = { replaced = "plank" },
			color = "#FFFFFF",
			material = "Wood",
		})
		t.eq(floor.materialId, "plank_oak")
		local toilet = Catalog.byId["toilet_almond"]
		local tl =
			Look.item("toilet_almond", toilet.swatches[1], nil, { paint = "navy", finish = "walnut" }, nil) :: Look.ItemLook
		t.eq(tl.parts[1].materialId, "porcelain")
		t.eq(tl.parts[1].color, toilet.swatches[1].finishes.porcelain.color)
	end)

	t.test("reupholster swaps the fabric parts to another swatch", function()
		local sofa = Catalog.byId["sofa_floral"]
		local lk = Look.item("sofa_floral", sofa.swatches[1], nil, { front = "2" }, nil) :: Look.ItemLook
		t.eq(lk.parts[2].color, sofa.swatches[2].finishes.fabric.color)
	end)
end
