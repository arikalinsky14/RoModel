--!strict
-- Furniture batch 4 items (docs/plans/furniture-b4.md): throws and pillows (surface decor), curtains
-- (wall, window = true), the built-in bookcase and the fireplace. Patio items are not here: the deck
-- is not a room yet. Offsets come from art/out/<family>/items.json; footprints are the mesh bounds,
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
		footprint = { x = 0.5, z = 0.35 },
		parts = { { piece = "throw_fold", at = { x = -0.0007, y = 0, z = 0 } } },
		swatches = throwSwatches(),
	},
	{
		id = "throw_pillow_pair",
		category = "decor",
		name = "Throw pillows",
		mount = "surface",
		footprint = { x = 0.552, z = 0.686 },
		parts = {
			{ piece = "throw_pillow_flat", at = { x = -0.0383, y = 0, z = -0.105 } },
			{ piece = "throw_pillow_lean", at = { x = 0.0417, y = 0, z = 0.175 } },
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
}

return items
