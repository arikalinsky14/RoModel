--!strict
-- Furniture batch 2 items (docs/plans/furniture-b2.md). Sold items, modern themed swatches.
-- Offsets come from art/out/<family>/items.json, shifted so every footprint is centred on the
-- origin and covers the whole mesh. Price tiers (sum of piece prices): $ under 800, $$ 800 to
-- 2,000, $$$ over 2,000.

local Types = require("../Types")

type CatalogItem = Types.CatalogItem
type Swatch = Types.Swatch

local function fin(color: string, material: string): Types.Finish
	return { color = color, material = material }
end

local OAK = "#D8C3A0"
local WALNUT_B = "#6B4A33"
local BRASS = "#B08D3A"
local BLACK = "#1F1F20"
local LINEN = "#EFE8D8"
local GLASS = "#8FA3AD"

-- Oak and walnut read as wood; black, white and sage are painted, so they are SmoothPlastic.
local function wood(color: string): Types.Finish
	return fin(color, "Wood")
end

local function flat(color: string): Types.Finish
	return fin(color, "SmoothPlastic")
end

local function woodMetal(name: string, w: Types.Finish, metal: string): Swatch
	return { name = name, finishes = { wood = w, metal = fin(metal, "Metal") } }
end

local function loungeSwatch(name: string, fabric: string, legs: Types.Finish, withLinen: boolean): Swatch
	-- paint repeats the fabric colour only so the drawer dot shows the fabric (no part uses it).
	local finishes: { [string]: Types.Finish } = {
		fabric = fin(fabric, "Fabric"),
		wood = legs,
		paint = fin(fabric, "Fabric"),
	}
	if withLinen then
		finishes.linen = fin(LINEN, "Fabric")
	end
	return { name = name, finishes = finishes }
end

local function tripodSwatch(name: string, w: Types.Finish, linen: string): Swatch
	return {
		name = name,
		finishes = { wood = w, metal = fin(BRASS, "Metal"), linen = fin(linen, "Fabric") },
	}
end

local function mushroomSwatch(name: string, color: string): Swatch
	return { name = name, finishes = { paint = flat(color) } }
end

local function scrollSwatch(name: string, rod: Types.Finish, print: string): Swatch
	return {
		name = name,
		finishes = { wood = rod, metal = fin(BRASS, "Metal"), paint = flat(print) },
	}
end

local function bedBenchSwatch(name: string, w: Types.Finish, fabric: string): Swatch
	return {
		name = name,
		finishes = { wood = w, fabric = fin(fabric, "Fabric"), metal = fin(BRASS, "Metal") },
	}
end

local function cartSwatch(name: string, metal: Types.Finish, tray: Types.Finish): Swatch
	return {
		name = name,
		finishes = { metal = metal, wood = tray, glass = flat(GLASS), knob = flat(BLACK) },
	}
end

local function wardrobeSwatch(name: string, body: Types.Finish, metal: string): Swatch
	return { name = name, finishes = { wood = body, paint = body, metal = fin(metal, "Metal") } }
end

local function standSwatch(name: string, w: Types.Finish, pot: string): Swatch
	return {
		name = name,
		finishes = {
			wood = w,
			paint = flat(pot),
			knob = flat("#3A2A1E"),
			leaf = flat("#3F7A3A"),
		},
	}
end

local items: { CatalogItem } = {
	{
		id = "barrel_chair",
		category = "living",
		name = "Barrel chair",
		footprint = { x = 0.7484, z = 0.75 },
		parts = {
			{ piece = "lg_barrel_shell", at = { x = 0, y = 0.17, z = 0.0125 } },
			{ piece = "lg_barrel_cushion", at = { x = 0, y = 0.3, z = -0.105 } },
			{ piece = "lg_barrel_legs", at = { x = 0, y = 0, z = 0 } },
		},
		swatches = {
			loungeSwatch("Cream", "#E6DCC3", wood(WALNUT_B), false),
			loungeSwatch("Rust", "#B4552D", wood(OAK), false),
			loungeSwatch("Olive", "#6B6B35", wood(WALNUT_B), false),
			loungeSwatch("Charcoal", "#3C3E42", wood(OAK), false),
		},
	},
	{
		id = "daybed",
		-- decorTop: mattress between the bolsters, in front of the back pillow.
		decorTop = { cx = 0, cz = -0.16, sx = 1.5, sz = 0.69, y = 0.48 },
		category = "bedroom",
		name = "Daybed",
		parts = {
			{ piece = "lg_daybed_frame", at = { x = 0, y = 0, z = 0 } },
			{ piece = "lg_daybed_mattress", at = { x = 0, y = 0.3, z = -0.03 } },
			{ piece = "lg_daybed_pillows", at = { x = 0, y = 0.45, z = -0.03 } },
		},
		swatches = {
			loungeSwatch("Cream", "#E6DCC3", wood(WALNUT_B), true),
			loungeSwatch("Rust", "#B4552D", wood(OAK), true),
			loungeSwatch("Olive", "#6B6B35", wood(WALNUT_B), true),
			loungeSwatch("Charcoal", "#3C3E42", wood(OAK), true),
		},
	},
	{
		id = "lamp_tripod_floor",
		category = "light",
		name = "Tripod lamp",
		-- Parts are shifted -0.0325 in z from items.json so the box is centred on the origin.
		footprint = { x = 0.55, z = 0.57 },
		parts = {
			{ piece = "l2_tripod_legs", at = { x = 0, y = 0, z = 0.0425 } },
			{ piece = "l2_tripod_hub", at = { x = 0, y = 1.1, z = -0.0325 } },
			{ piece = "l2_tripod_shade", at = { x = 0, y = 1.18, z = -0.0325 } },
		},
		swatches = {
			tripodSwatch("White oak", wood(OAK), "#F2E8D0"),
			tripodSwatch("Walnut", wood(WALNUT_B), "#EFE4CC"),
			tripodSwatch("Matte black", flat(BLACK), "#F2E8D0"),
		},
		light = { kind = "point", range = 16, brightness = 0.8, color = "#FFE2A8" },
	},
	{
		id = "lamp_mushroom_table",
		category = "light",
		name = "Mushroom lamp",
		mount = "surface",
		parts = { { piece = "l2_mushroom_body", at = { x = 0, y = 0, z = 0 } } },
		swatches = {
			mushroomSwatch("Terracotta", "#C26A47"),
			mushroomSwatch("Sage", "#9CAF88"),
			mushroomSwatch("Cream", "#F2E8D0"),
		},
	},
	{
		id = "scroll_wall_tall",
		category = "decor",
		name = "Hanging scroll",
		mount = "wall",
		mountHeight = 1.09, -- 1.3 m scroll, top at 2.39 m (1.1 overshoots 2.4 by float error)
		footprint = { x = 0.514, z = 0.032 },
		parts = {
			{ piece = "l2_scroll_rods", at = { x = 0, y = 0.0008, z = 0 } },
			{ piece = "l2_scroll_finials", at = { x = 0, y = 0, z = 0 } },
			{ piece = "l2_scroll_print", at = { x = 0, y = 0.016, z = 0 } },
		},
		swatches = {
			scrollSwatch("Cream", wood(WALNUT_B), "#F2E8D0"),
			scrollSwatch("Indigo", wood(OAK), "#2F3E6B"),
			scrollSwatch("Sage", flat(BLACK), "#9CAF88"),
		},
	},
	{
		id = "bench_dining",
		category = "dining",
		name = "Dining bench",
		parts = {
			{ piece = "bch_dining_wood", at = { x = 0, y = 0, z = 0 } },
			{ piece = "bch_dining_metal", at = { x = 0, y = 0, z = 0 } },
		},
		swatches = {
			woodMetal("Oak black", wood(OAK), BLACK),
			woodMetal("Walnut brass", wood(WALNUT_B), BRASS),
			woodMetal("Black brass", flat(BLACK), BRASS),
		},
	},
	{
		id = "bench_bed_end",
		category = "bedroom",
		name = "Bed bench",
		footprint = { x = 1.3, z = 0.4 },
		parts = {
			{ piece = "bch_bed_frame", at = { x = 0, y = 0, z = 0 } },
			{ piece = "bch_bed_pad", at = { x = 0, y = 0.36, z = 0 } },
			{ piece = "bch_bed_caps", at = { x = 0, y = 0, z = 0 } },
		},
		swatches = {
			bedBenchSwatch("Oatmeal oak", wood(OAK), "#D9CDB4"),
			bedBenchSwatch("Charcoal walnut", wood(WALNUT_B), "#3E4247"),
			bedBenchSwatch("Navy black", flat(BLACK), "#243252"),
		},
	},
	{
		id = "console_entry",
		category = "living",
		name = "Entry console",
		hostsDecor = true,
		parts = {
			{ piece = "bch_console_wood", at = { x = 0, y = 0, z = 0 } },
			{ piece = "bch_console_metal", at = { x = 0, y = 0, z = 0 } },
		},
		swatches = {
			woodMetal("Walnut brass", wood(WALNUT_B), BRASS),
			woodMetal("Oak black", wood(OAK), BLACK),
			woodMetal("Black brass", flat(BLACK), BRASS),
		},
	},
	{
		id = "bar_cart",
		category = "kitchen",
		name = "Bar cart",
		hostsDecor = true, -- the glass top tier hosts decor
		-- Parts are shifted -0.024 in z from items.json so the box is centred on the origin.
		footprint = { x = 0.745, z = 0.448 },
		parts = {
			{ piece = "bch_cart_frame", at = { x = 0, y = 0, z = -0.024 } },
			{ piece = "bch_cart_tray", at = { x = 0, y = 0.1775, z = -0.024 } },
			{ piece = "bch_cart_glass", at = { x = 0, y = 0.708, z = -0.024 } },
			{ piece = "bch_cart_wheels", at = { x = 0, y = 0.0015, z = 0.164 } },
		},
		swatches = {
			cartSwatch("Brass walnut", fin(BRASS, "Metal"), wood(WALNUT_B)),
			cartSwatch("Black oak", fin(BLACK, "Metal"), wood(OAK)),
			cartSwatch("Brass black", fin(BRASS, "Metal"), flat(BLACK)),
		},
	},
	{
		id = "wardrobe_two_door",
		category = "bedroom",
		name = "Wardrobe",
		footprint = { x = 1.0, z = 0.6 },
		parts = {
			{ piece = "sto_wardrobe_case", at = { x = 0, y = 0, z = 0.01 } },
			{ piece = "sto_wardrobe_doors", at = { x = 0, y = 0.09, z = -0.2687 } },
			{ piece = "sto_wardrobe_pulls", at = { x = 0, y = 0.9, z = -0.29 } },
		},
		swatches = {
			wardrobeSwatch("White", flat("#EFEBE3"), BRASS),
			wardrobeSwatch("White oak", wood(OAK), BLACK),
			wardrobeSwatch("Matte black", flat(BLACK), BRASS),
			wardrobeSwatch("Sage", flat("#9CAE95"), BRASS),
		},
	},
	{
		id = "shelf_wall_open",
		category = "decor",
		name = "Wall shelf",
		mount = "wall",
		mountHeight = 1.4, -- 0.58 m shelf, top at 1.98 m
		parts = {
			{ piece = "sto_shelf_boards", at = { x = 0, y = 0.18, z = 0 } },
			{ piece = "sto_shelf_brackets", at = { x = 0, y = 0, z = 0.02 } },
		},
		swatches = {
			woodMetal("White oak", wood(OAK), BLACK),
			woodMetal("Walnut", wood(WALNUT_B), BRASS),
			woodMetal("Matte black", flat(BLACK), BRASS),
			woodMetal("Sage", flat("#9CAE95"), BRASS),
		},
	},
	{
		id = "plant_stand_tiered",
		category = "decor",
		outdoor = "also",
		name = "Plant stand",
		footprint = { x = 0.6, z = 0.62 },
		parts = {
			{ piece = "sto_stand_wood", at = { x = 0, y = 0, z = -0.026 } },
			{ piece = "sto_stand_pots", at = { x = 0, y = 0.22, z = -0.026 } },
			{ piece = "sto_stand_soil", at = { x = 0, y = 0.304, z = -0.026 } },
			{ piece = "sto_stand_leaves", at = { x = 0, y = 0.32, z = 0.0001 } },
		},
		swatches = {
			standSwatch("White oak", wood(OAK), "#B9714A"),
			standSwatch("Walnut", wood(WALNUT_B), "#EFEBE3"),
			standSwatch("Matte black", flat(BLACK), OAK),
			standSwatch("Sage", flat("#9CAE95"), "#9CAE95"),
		},
	},
}

return items
