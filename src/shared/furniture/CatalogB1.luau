--!strict
-- Furniture batch 1 items (docs/plans/furniture-b1.md). Sold items, modern themed swatches.
-- Offsets come from art/out/<family>/items.json. Price tiers (sum of piece prices): $ under 800,
-- $$ 800 to 2,000, $$$ over 2,000.

local Types = require("../Types")

type CatalogItem = Types.CatalogItem
type Swatch = Types.Swatch

local function fin(color: string, material: string): Types.Finish
	return { color = color, material = material }
end

-- Wood theme colours shared by several items.
local OAK = "#D8C3A0"
local WALNUT = "#5E3F2C"
local BLACK = "#2B2B2B"
local PULL_DARK = "#202020"
local BRASS = "#C9A13A"

local MATTE_BLACKS: { [string]: boolean } = { [BLACK] = true, ["#26262A"] = true, ["#1F1F20"] = true }

local function woodFin(color: string): Types.Finish
	return fin(color, if MATTE_BLACKS[color] then "SmoothPlastic" else "Wood")
end

local function woodMetal(name: string, wood: string, metal: string): Swatch
	return { name = name, finishes = { wood = woodFin(wood), metal = fin(metal, "Metal") } }
end

local woodMetalSwatches: { Swatch } = {
	woodMetal("White oak", OAK, PULL_DARK),
	woodMetal("Walnut", WALNUT, PULL_DARK),
	woodMetal("Matte black", BLACK, "#B9A27A"),
}

local function bedSwatch(name: string, wood: string, fabric: string): Swatch
	return {
		name = name,
		finishes = { wood = woodFin(wood), fabric = fin(fabric, "Fabric"), linen = fin("#EFE8D8", "Fabric") },
	}
end

local function seatSwatch(name: string, fabric: string, wood: string): Swatch
	return { name = name, finishes = { fabric = fin(fabric, "Fabric"), wood = fin(wood, "Wood") } }
end

local function islandSwatch(name: string, paint: string, paintMat: string, stone: string, metal: string): Swatch
	local black = stone == "#2B2B2E"
	return {
		name = name,
		finishes = {
			paint = fin(paint, paintMat),
			stone = fin(stone, if black then "Granite" else "Marble"),
			metal = fin(metal, "Metal"),
		},
	}
end

local function stoolSwatch(name: string, wood: string, fabric: string): Swatch
	return { name = name, finishes = { wood = woodFin(wood), fabric = fin(fabric, "Fabric") } }
end

local function steelSwatch(name: string, color: string, material: string): Swatch
	return { name = name, finishes = { steel = fin(color, material) } }
end

local function tubSwatch(name: string, porcelain: string, metal: string): Swatch
	return {
		name = name,
		finishes = {
			porcelain = { color = porcelain, material = "SmoothPlastic", materialId = "porcelain" },
			metal = fin(metal, "Metal"),
		},
	}
end

-- Shower glass is see-through (Finish.transparency); mirror glass stays opaque.
local function showerSwatch(name: string, stone: string, metal: string): Swatch
	return {
		name = name,
		finishes = {
			stone = fin(stone, "Marble"),
			glass = { color = "#BFD6DD", material = "SmoothPlastic", transparency = 0.6 },
			metal = fin(metal, "Metal"),
		},
	}
end

local function lanternSwatch(name: string, metal: string, linen: string): Swatch
	return { name = name, finishes = { metal = fin(metal, "Metal"), linen = fin(linen, "Fabric") } }
end

local MIRROR_GLASS = fin("#D3DDE0", "Metal")

local function mirrorSwatch(name: string, frame: string, material: string): Swatch
	return { name = name, finishes = { wood = fin(frame, material), glass = MIRROR_GLASS } }
end

local function gallerySwatch(name: string, wood: string): Swatch
	return { name = name, finishes = { wood = woodFin(wood), paint = fin("#EFE8D8", "SmoothPlastic") } }
end

local items: { CatalogItem } = {
	{
		id = "bed_platform_queen",
		-- decorTop: mattress between the bed end and the pillows.
		decorTop = { cx = 0, cz = -0.26, sx = 1.56, sz = 1.56, y = 0.668 },
		category = "bedroom",
		name = "Platform bed",
		footprint = { x = 1.78, z = 2.17 },
		parts = {
			{ piece = "bs_bed_frame", at = { x = 0, y = 0, z = -0.035 } },
			{ piece = "bs_bed_headboard", at = { x = 0, y = 0, z = 1.0395 } },
			{ piece = "bed_bedding_queen", at = { x = 0, y = 0.28, z = -0.0475 } },
			{ piece = "bed_pillow", at = { x = -0.37, y = 0.605, z = 0.785 } },
			{ piece = "bed_pillow", at = { x = 0.37, y = 0.605, z = 0.785 } },
		},
		swatches = {
			bedSwatch("White oak", OAK, "#D9CDB4"),
			bedSwatch("Walnut", WALNUT, "#9DAE97"),
			bedSwatch("Matte black", BLACK, "#3C3E42"),
		},
	},
	{
		id = "nightstand_modern",
		category = "bedroom",
		name = "Modern nightstand",
		hostsDecor = true,
		parts = {
			{ piece = "bs_night_case", at = { x = 0, y = 0, z = 0 } },
			{ piece = "bs_pull_bar", at = { x = 0, y = 0.423, z = -0.206 } },
		},
		swatches = woodMetalSwatches,
	},
	{
		id = "desk_writing",
		category = "bedroom",
		name = "Writing desk",
		hostsDecor = true,
		parts = {
			{ piece = "bs_desk_case", at = { x = 0, y = 0, z = 0 } },
			{ piece = "bs_pull_bar", at = { x = 0, y = 0.6655, z = -0.267 } },
		},
		swatches = woodMetalSwatches,
	},
	{
		id = "sofa_curved",
		-- decorTop: central seat, clear of the curved back.
		decorTop = { cx = 0, cz = -0.035, sx = 0.9, sz = 0.47, y = 0.47 },
		category = "living",
		name = "Curved sofa",
		parts = {
			{ piece = "curved_sofa_body", at = { x = 0, y = 0.15, z = 0.0009 } },
			{ piece = "curved_sofa_seat", at = { x = 0, y = 0.295, z = -0.1051 } },
			{ piece = "curved_sofa_legs", at = { x = 0, y = 0, z = -0.0355 } },
		},
		swatches = {
			seatSwatch("Cream", "#E6DCC3", "#6B4528"),
			seatSwatch("Rust", "#B4552D", "#6B4528"),
			seatSwatch("Olive", "#6B6B35", "#C98E4B"),
			seatSwatch("Charcoal", "#3C3E42", "#C98E4B"),
		},
	},
	{
		id = "pouf_round",
		category = "living",
		name = "Pouf",
		parts = { { piece = "pouf_round", at = { x = 0, y = 0, z = 0 } } },
		swatches = {
			{ name = "Cream", finishes = { fabric = fin("#E6DCC3", "Fabric") } },
			{ name = "Rust", finishes = { fabric = fin("#B4552D", "Fabric") } },
			{ name = "Olive", finishes = { fabric = fin("#6B6B35", "Fabric") } },
			{ name = "Charcoal", finishes = { fabric = fin("#3C3E42", "Fabric") } },
		},
	},
	{
		id = "kitchen_island",
		category = "kitchen",
		name = "Island",
		hostsDecor = true,
		footprint = { x = 1.3, z = 1.072 },
		parts = {
			{ piece = "island_base", at = { x = 0, y = 0, z = -0.124 } },
			{ piece = "island_top", at = { x = 0, y = 0.86, z = 0 } },
			{ piece = "island_pulls", at = { x = 0, y = 0.57, z = -0.53 } },
		},
		swatches = {
			islandSwatch("White", "#F1EFE9", "SmoothPlastic", "#ECEAE4", BRASS),
			islandSwatch("Sage", "#9DAE97", "SmoothPlastic", "#2B2B2E", "#1E1E20"),
			islandSwatch("Navy", "#2D3F5E", "SmoothPlastic", "#ECEAE4", BRASS),
			islandSwatch("Walnut", "#5B3D2A", "Wood", "#2B2B2E", BRASS),
		},
	},
	{
		id = "counter_stool",
		category = "kitchen",
		name = "Counter stool",
		parts = {
			{ piece = "stool_frame", at = { x = 0, y = 0, z = 0 } },
			{ piece = "stool_seat", at = { x = 0, y = 0.58, z = 0 } },
		},
		swatches = {
			stoolSwatch("Walnut", "#5B3D2A", "#D9CDB4"),
			stoolSwatch("White oak", "#CDB48E", "#9DAE97"),
			stoolSwatch("Matte black", "#26262A", "#2D3F5E"),
		},
	},
	{
		id = "range_hood",
		category = "kitchen",
		name = "Range hood",
		mount = "wall",
		mountHeight = 1.65, -- 0.75 m hood, top meets the 2.4 m ceiling
		parts = { { piece = "hood_body", at = { x = 0, y = 0, z = 0.0025 } } },
		swatches = {
			steelSwatch("Stainless", "#B8BBBE", "Metal"),
			steelSwatch("Matte black", "#2A2A2D", "SmoothPlastic"),
			steelSwatch("White", "#EEEDE8", "SmoothPlastic"),
		},
	},
	{
		id = "spa_tub",
		category = "bath",
		name = "Soaking tub",
		footprint = { x = 1.874, z = 0.8 },
		parts = {
			{ piece = "spa_tub_body", at = { x = -0.0868, y = 0, z = 0 } },
			{ piece = "spa_tub_filler", at = { x = 0.7824, y = 0, z = 0 } },
		},
		swatches = {
			tubSwatch("Brass trim", "#F4F2EC", BRASS),
			tubSwatch("Black trim", "#F4F2EC", "#1F1F21"),
			tubSwatch("Black brass", "#2B2B2E", BRASS),
		},
	},
	{
		id = "spa_shower",
		category = "bath",
		name = "Walk-in shower",
		parts = {
			{ piece = "spa_shower_tray", at = { x = 0, y = 0, z = 0 } },
			{ piece = "spa_shower_glass", at = { x = -0.2, y = 0.06, z = -0.42 } },
			{ piece = "spa_shower_frame", at = { x = -0.192, y = 0.06, z = 0.0105 } },
		},
		swatches = {
			showerSwatch("Warm stone", "#B9B2A6", "#1F1F21"),
			showerSwatch("White", "#EDEAE2", BRASS),
			showerSwatch("Charcoal", "#3D3D40", "#C4C8CC"),
		},
	},
	{
		id = "lamp_lantern_floor",
		category = "light",
		name = "Lantern lamp",
		footprint = { x = 0.467, z = 0.46 },
		parts = {
			{ piece = "acc_lantern_stand", at = { x = 0, y = 0, z = 0 } },
			{ piece = "acc_lantern_shade", at = { x = 0, y = 0.93, z = 0 } },
		},
		swatches = {
			lanternSwatch("Brass", "#B08D3A", "#F2E8D0"),
			lanternSwatch("Matte black", "#1F1F20", "#F2E8D0"),
			lanternSwatch("Walnut", "#6B4A33", "#EFE4CC"),
		},
		light = { kind = "point", range = 16, brightness = 0.8, color = "#FFE2A8" },
	},
	{
		id = "mirror_arch_floor",
		category = "decor",
		name = "Arch mirror",
		-- Parts are shifted -0.2613 in z from items.json so the box is centred on the origin.
		parts = {
			{ piece = "acc_mirror_frame", at = { x = 0, y = 0, z = 0 } },
			{ piece = "acc_mirror_glass", at = { x = 0, y = 0.05, z = -0.2633 } },
		},
		swatches = {
			mirrorSwatch("Walnut", "#6B4A33", "Wood"),
			mirrorSwatch("White oak", OAK, "Wood"),
			mirrorSwatch("Matte black", "#1F1F20", "SmoothPlastic"),
			mirrorSwatch("Brass", "#B08D3A", "Metal"),
		},
	},
	{
		id = "gallery_set_five",
		category = "decor",
		name = "Gallery set",
		mount = "wall",
		mountHeight = 1.25,
		parts = {
			{ piece = "acc_gallery_frames", at = { x = 0, y = 0, z = 0 } },
			{ piece = "acc_gallery_prints", at = { x = 0, y = 0.019, z = 0.004 } },
		},
		swatches = {
			gallerySwatch("Walnut", "#6B4A33"),
			gallerySwatch("White oak", OAK),
			gallerySwatch("Matte black", "#1F1F20"),
		},
	},
	{
		id = "credenza_slatted",
		category = "living",
		name = "Credenza",
		hostsDecor = true,
		parts = {
			{ piece = "acc_credenza_case", at = { x = 0, y = 0.2, z = 0 } },
			{ piece = "acc_credenza_legs", at = { x = 0, y = 0, z = 0 } },
		},
		swatches = {
			woodMetal("Walnut brass", "#6B4A33", "#B08D3A"),
			woodMetal("Oak black", OAK, "#1F1F20"),
			woodMetal("Walnut black", "#6B4A33", "#1F1F20"),
		},
	},
}

return items
