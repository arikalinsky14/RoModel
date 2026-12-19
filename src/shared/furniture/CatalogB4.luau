--!strict
-- Furniture batch 4 items (docs/plans/furniture-b4.md): throws and pillows (surface decor), curtains
-- (wall, window = true), the built-in bookcase and the fireplace, and (phase 7) the three patio items,
-- category "deck", outdoor "only". Offsets come from art/out/<family>/items.json; footprints are the mesh bounds,
-- centred on the origin. Price tiers (sum of piece prices): $ under 800, $$ 800 to 2,000, $$$ over 2,000.
-- Every swatch carries a `paint` finish equal to its main colour so the drawer dot shows it.

local Types = require("../Types")

type CatalogItem = Types.CatalogItem
type Swatch = Types.Swatch
type Finish = Types.Finish

local function fin(color: string, material: string): Finish
	return { color = color, material = material }
end

local BRASS = "#B08D3A"
local BLACK = "#1F1F20"

local function wood(color: string): Finish
	return fin(color, "Wood")
end

local function flat(color: string): Finish
	return fin(color, "SmoothPlastic")
end

local function metal(color: string): Finish
	return fin(color, "Metal")
end

local function fabric(color: string): Finish
	return fin(color, "Fabric")
end

local function sw(name: string, finishes: { [string]: Finish }): Swatch
	return { name = name, finishes = finishes }
end

local function clothSwatch(name: string, cloth: string): Swatch
	return sw(name, { fabric = fabric(cloth), paint = fabric(cloth) })
end

-- Curtains: fabric panels on a rod; a matte black rod is painted, brass is metal.
local function curtainSwatch(name: string, cloth: string, rod: Finish): Swatch
	return sw(name, { fabric = fabric(cloth), metal = rod, paint = fabric(cloth) })
end

local function bookcaseSwatch(name: string, body: Finish, pulls: Finish, books: string): Swatch
	return sw(name, { paint = body, metal = pulls, fabric = fabric(books) })
end

local function fireSwatch(name: string, stone: Finish, logs: string, glow: string): Swatch
	return sw(name, {
		stone = stone,
		paint = stone,
		wood = wood(logs),
		knob = flat("#1C1C1E"),
		glow = flat(glow),
	})
end

-- Patio: frame or body colour is the paint dot. Swatch names and colours follow items.json looks
-- (Natural, White, Black, Grey); slots follow the pieces (the flame piece is slot "glow").
local function chairSwatch(name: string, frame: string, cushion: string): Swatch
	return sw(name, { wood = wood(frame), paint = wood(frame), fabric = fabric(cushion) })
end

local function pitSwatch(name: string, body: string, ring: string): Swatch
	return sw(name, { paint = flat(body), metal = metal(ring), glow = flat("#FF8A2A") })
end

local function patioTableSwatch(name: string, color: string): Swatch
	return sw(name, { metal = metal(color), paint = metal(color) })
end

local function throwSwatches(): { Swatch }
	return {
		clothSwatch("Oatmeal", "#D9CBB0"),
		clothSwatch("Rust", "#A9502C"),
		clothSwatch("Sage", "#9CAF88"),
		clothSwatch("Navy", "#2B3A5C"),
	}
end

local function curtainSwatches(): { Swatch }
	return {
		curtainSwatch("Oatmeal", "#D9CBB0", metal(BRASS)),
		curtainSwatch("Rust", "#A9502C", flat(BLACK)),
		curtainSwatch("Sage", "#9CAF88", metal(BRASS)),
		curtainSwatch("Navy", "#2B3A5C", metal(BRASS)),
	}
end

local items: { CatalogItem } = {
	{
		id = "throw_blanket",
		category = "decor",
		name = "Throw blanket",
		mount = "surface",
		footprint = { x = 0.448, z = 0.25 },
		parts = { { piece = "throw_fold", at = { x = -0.0007, y = 0, z = 0 } } },
		swatches = throwSwatches(),
	},
	{
		id = "throw_pillow_pair",
		category = "decor",
		name = "Throw pillows",
		mount = "surface",
		footprint = { x = 0.883, z = 0.23 },
		parts = {
			{ piece = "throw_pillow_flat", at = { x = -0.225, y = 0, z = 0 } },
			{ piece = "throw_pillow_lean", at = { x = 0.225, y = 0, z = 0 } },
		},
		swatches = throwSwatches(),
	},
	{
		id = "curtains_160",
		category = "decor",
		name = "Short curtains",
		mount = "wall",
		window = true,
		mountHeight = 0.02,
		footprint = { x = 1.6, z = 0.08 },
		parts = {
			{ piece = "curtain_rod_160", at = { x = 0, y = 2.242, z = 0 } },
			{ piece = "curtain_panels_160", at = { x = 0.0027, y = 0, z = 0 } },
		},
		swatches = curtainSwatches(),
	},
	{
		id = "curtains_240",
		category = "decor",
		name = "Wide curtains",
		mount = "wall",
		window = true,
		mountHeight = 0.02,
		footprint = { x = 2.4, z = 0.08 },
		parts = {
			{ piece = "curtain_rod_240", at = { x = 0, y = 2.242, z = 0 } },
			{ piece = "curtain_panels_240", at = { x = 0.0038, y = 0, z = 0 } },
		},
		swatches = curtainSwatches(),
	},
	{
		id = "bookcase_wall",
		category = "living",
		name = "Built-in bookcase",
		footprint = { x = 1.8, z = 0.4 },
		parts = {
			{ piece = "bi_bookcase_body", at = { x = 0, y = 0, z = 0 } },
			{ piece = "bi_bookcase_pulls", at = { x = 0, y = 0.7, z = -0.1945 } },
			{ piece = "bi_bookcase_books", at = { x = 0, y = 0.955, z = 0.088 } },
		},
		swatches = {
			bookcaseSwatch("White", flat("#EEEBE4"), metal(BRASS), "#B8574A"),
			bookcaseSwatch("Navy", flat("#2F3F5C"), metal(BRASS), "#C9A45A"),
			bookcaseSwatch("Walnut", wood("#6B4A33"), metal(BRASS), "#8FA38A"),
			bookcaseSwatch("Brick red", flat("#9A4A3C"), flat(BLACK), "#E3DCCB"),
		},
	},
	{
		id = "fireplace_mantel",
		category = "living",
		name = "Fireplace",
		footprint = { x = 1.5, z = 0.4 },
		parts = {
			{ piece = "bi_fire_surround", at = { x = 0, y = 0, z = 0 } },
			{ piece = "bi_fire_firebox", at = { x = 0, y = 0.045, z = 0.0525 } },
			{ piece = "bi_fire_logs", at = { x = 0.02, y = 0.0711, z = 0.085 } },
			{ piece = "bi_fire_flame", at = { x = 0.005, y = 0.185, z = 0.085 } },
		},
		swatches = {
			fireSwatch("White", flat("#EEEBE4"), "#5A3F2B", "#FFB347"),
			fireSwatch("Navy", flat("#2F3F5C"), "#5A3F2B", "#FFB347"),
			fireSwatch("Walnut", wood("#6B4A33"), "#4A3524", "#FFB347"),
			fireSwatch("Stone grey", fin("#8F9296", "Slate"), "#5A3F2B", "#FF9A2E"),
		},
		light = { kind = "point", range = 12, brightness = 0.6, color = "#FFB066" },
	},
	-- patio (phase 7): offsets and footprints from art/out/patio/items.json. Prices (piece sums):
	-- chair 650 ($), fire pit 1,000 ($$), side table 300 ($).
	{
		id = "patio_armchair",
		category = "deck",
		name = "Patio chair",
		outdoor = "only",
		footprint = { x = 0.7, z = 0.75 },
		parts = {
			{ piece = "pt_chair_frame", at = { x = 0, y = 0, z = 0 } },
			{ piece = "pt_chair_cushions", at = { x = 0, y = 0.27, z = 0.0097 } },
		},
		swatches = {
			chairSwatch("Natural", "#B58B57", "#D9CDB4"),
			chairSwatch("White", "#EDEAE2", "#1F2E4F"),
			chairSwatch("Black", "#2A2A2C", "#D9CDB4"),
			chairSwatch("Grey", "#8A8D90", "#1F2E4F"),
		},
	},
	{
		id = "fire_pit_table",
		category = "deck",
		name = "Fire pit",
		outdoor = "only",
		footprint = { x = 0.9, z = 0.9 },
		parts = {
			{ piece = "pt_pit_body", at = { x = 0, y = 0, z = 0 } },
			{ piece = "pt_pit_ring", at = { x = 0, y = 0.38, z = 0 } },
			{ piece = "pt_pit_flame", at = { x = 0, y = 0.38, z = 0 } },
		},
		swatches = {
			pitSwatch("Natural", "#B9AE9A", "#7A6A4E"),
			pitSwatch("White", "#E4E0D8", "#D8D6D0"),
			pitSwatch("Black", "#3A3A3C", "#222224"),
			pitSwatch("Grey", "#8C8F92", "#55585B"),
		},
		light = { kind = "point", range = 6, brightness = 0.5, color = "#FF9A3C" },
	},
	{
		id = "patio_side_table",
		category = "deck",
		name = "Side table",
		outdoor = "only",
		footprint = { x = 0.45, z = 0.45 },
		parts = { { piece = "pt_side_table", at = { x = 0, y = 0, z = 0 } } },
		swatches = {
			patioTableSwatch("Natural", "#A68B5B"),
			patioTableSwatch("White", "#E6E3DC"),
			patioTableSwatch("Black", "#2A2A2C"),
			patioTableSwatch("Grey", "#8A8D90"),
		},
	},
}

return items
