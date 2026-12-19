--!strict
-- Furniture batch 3 items (docs/plans/furniture-b3.md). Sold items, modern themed swatches.
-- Offsets come from art/out/<family>/items.json and the beds2 report; footprints are the mesh bounds,
-- centred on the origin. Art slots are kept where the swatch dot or reface would misread them:
-- velvet, water and rock stay their own slots. Price tiers (sum of piece prices): $ under 800,
-- $$ 800 to 2,000, $$$ over 2,000. Fabric-led items add a `paint` finish equal to the fabric colour
-- (or the porcelain colour on the sink) so the drawer dot shows it.

local Types = require("../Types")

type CatalogItem = Types.CatalogItem
type Swatch = Types.Swatch
type Finish = Types.Finish

local function fin(color: string, material: string): Finish
	return { color = color, material = material }
end

local OAK = "#D8C3A0"
local WALNUT = "#5E3F2C"
local BRASS = "#B08D3A"
local CHROME = "#C4C8CC"
local GLASS = "#BFD6DD"
local GLASS_ALPHA = 0.5
local TANK_GLASS_ALPHA = 0.55
local WATER_ALPHA = 0.45
local LINEN = "#F2E8D0"

-- Oak and walnut read as wood; black, white and sage are painted, so they are SmoothPlastic.
local function wood(color: string): Finish
	return fin(color, "Wood")
end

local function flat(color: string): Finish
	return fin(color, "SmoothPlastic")
end

local function metal(color: string): Finish
	return fin(color, "Metal")
end

local function clear(color: string, alpha: number): Finish
	return { color = color, material = "SmoothPlastic", transparency = alpha }
end

local function fabric(color: string): Finish
	return fin(color, "Fabric")
end

local function sw(name: string, finishes: { [string]: Finish }): Swatch
	return { name = name, finishes = finishes }
end

local function sofaSwatch(name: string, cloth: string, legs: Finish): Swatch
	return sw(name, { fabric = fabric(cloth), wood = legs, paint = fabric(cloth) })
end

local function bedSwatch(name: string, cloth: string, pillow: string, extra: { [string]: Finish }): Swatch
	local finishes: { [string]: Finish } = { fabric = fabric(cloth), linen = fabric(pillow) }
	for slot, f in extra do
		finishes[slot] = f
	end
	return sw(name, finishes)
end

-- Frame velvet has its own slot so reupholstering the bedding never recolours the headboard.
local function upholsteredSwatch(name: string, cloth: string, legs: Finish): Swatch
	return bedSwatch(name, "#E9E4D8", "#F2EFE8", { velvet = fabric(cloth), wood = legs, paint = fabric(cloth) })
end

local function hutchSwatch(name: string, body: string, w: Finish, m: Finish): Swatch
	return sw(name, { paint = flat(body), wood = w, glass = clear(GLASS, GLASS_ALPHA), metal = m })
end

local function mediaSwatch(name: string, w: Finish, console: string, m: Finish): Swatch
	return sw(name, {
		wood = w,
		paint = flat(console),
		metal = m,
		knob = flat("#1C1C1E"),
		glass = flat("#15181B"),
	})
end

local function officeSwatch(name: string, cloth: string, m: Finish): Swatch
	return sw(name, { fabric = fabric(cloth), paint = fabric(cloth), metal = m, knob = flat("#1C1C1E") })
end

local function sinkSwatch(name: string, body: string, m: string): Swatch
	local porcelain: Finish = { color = body, material = "SmoothPlastic", materialId = "porcelain" }
	return sw(name, { porcelain = porcelain, paint = flat(body), metal = metal(m) })
end

local function woodMetal(name: string, w: Finish, m: Finish): Swatch
	return sw(name, { wood = w, metal = m })
end

local function vaseSwatch(name: string, clay: string, stone: string, porcelain: string): Swatch
	return sw(name, {
		paint = flat(clay),
		stone = flat(stone),
		porcelain = { color = porcelain, material = "SmoothPlastic", materialId = "porcelain" },
	})
end

local function plateSwatch(name: string, plate: string, inlay: string): Swatch
	return sw(name, { paint = flat(plate), linen = flat(inlay) })
end

local function tankSwatch(
	name: string,
	frame: string,
	water: string,
	gravel: string,
	leaf: string,
	fish: string
): Swatch
	return sw(name, {
		metal = flat(frame),
		glass = clear("#DDEBEE", TANK_GLASS_ALPHA),
		water = clear(water, WATER_ALPHA),
		rock = flat(gravel),
		leaf = flat(leaf),
		accent = flat(fish),
	})
end

local items: { CatalogItem } = {
	{
		id = "sectional_corner",
		-- decorTop: the chaise cushion (clear of the back row).
		decorTop = { cx = -0.9, cz = -0.39, sx = 0.74, sz = 1.08, y = 0.54 },
		category = "living",
		name = "Sectional sofa",
		footprint = { x = 2.6, z = 1.9 },
		parts = {
			{ piece = "sf_sec_body", at = { x = 0, y = 0.14, z = 0 } },
			{ piece = "sf_sec_seat", at = { x = -0.09, y = 0.4, z = -0.1975 } },
			{ piece = "sf_sec_back", at = { x = -0.09, y = 0.5, z = 0.69 } },
			{ piece = "sf_sec_legs", at = { x = 0, y = 0, z = 0 } },
		},
		swatches = {
			sofaSwatch("Oatmeal", "#CFC3AA", wood(WALNUT)),
			sofaSwatch("Slate", "#5D6670", wood(OAK)),
			sofaSwatch("Moss", "#6F7A52", wood(WALNUT)),
			sofaSwatch("Rust", "#A9553A", flat("#2E2E30")),
		},
	},
	{
		id = "chair_yback",
		category = "dining",
		name = "Y-back chair",
		footprint = { x = 0.455, z = 0.534 },
		parts = {
			{ piece = "sf_ychair_frame", at = { x = 0, y = 0, z = 0 } },
			{ piece = "sf_ychair_seat", at = { x = 0, y = 0.4, z = -0.0445 } },
		},
		swatches = {
			sofaSwatch("Cane", "#CDB27A", wood(WALNUT)),
			sofaSwatch("Sage", "#8E9B7C", wood(OAK)),
			sofaSwatch("Ink", "#3A3F4A", flat("#2E2E30")),
		},
	},
	{
		id = "bed_upholstered_queen",
		-- decorTop: mattress between the bed end and the pillows.
		decorTop = { cx = 0, cz = -0.27, sx = 1.56, sz = 1.56, y = 0.668 },
		category = "bedroom",
		name = "Upholstered bed",
		footprint = { x = 1.88, z = 2.285 },
		parts = {
			{ piece = "ub_frame", at = { x = 0, y = 0.14, z = 0 } },
			{ piece = "ub_legs", at = { x = 0, y = 0, z = -0.06 } },
			{ piece = "bed_bedding_queen", at = { x = 0, y = 0.28, z = -0.055 } },
			{ piece = "bed_pillow", at = { x = -0.37, y = 0.605, z = 0.7775 } },
			{ piece = "bed_pillow", at = { x = 0.37, y = 0.605, z = 0.7775 } },
		},
		swatches = {
			upholsteredSwatch("Slate velvet", "#6F7F8E", wood(WALNUT)),
			upholsteredSwatch("Blush velvet", "#C9A3A0", wood(OAK)),
			upholsteredSwatch("Forest velvet", "#3F5E4A", flat("#2B2B2B")),
		},
	},
	{
		id = "bed_canopy_queen",
		-- decorTop: mattress between the bed end and the pillows.
		decorTop = { cx = 0, cz = -0.23, sx = 1.56, sz = 1.56, y = 0.668 },
		category = "bedroom",
		name = "Canopy bed",
		footprint = { x = 1.77, z = 2.205 },
		parts = {
			{ piece = "cn_frame", at = { x = 0, y = 0, z = 0 } },
			{ piece = "cn_finials", at = { x = 0, y = 2.0, z = 0 } },
			{ piece = "bed_bedding_queen", at = { x = 0, y = 0.28, z = -0.015 } },
			{ piece = "bed_pillow", at = { x = -0.37, y = 0.605, z = 0.8175 } },
			{ piece = "bed_pillow", at = { x = 0.37, y = 0.605, z = 0.8175 } },
		},
		swatches = {
			bedSwatch("White oak", "#E6DCC3", "#F2EFE8", { wood = wood(OAK), metal = metal("#202020") }),
			bedSwatch("Walnut", "#D9D2C2", "#F2EFE8", { wood = wood(WALNUT), metal = metal("#C9A13A") }),
			bedSwatch("Matte black", "#CFC8B8", "#F2EFE8", { wood = flat("#2B2B2B"), metal = metal("#C9A13A") }),
		},
	},
	{
		id = "bed_kids_twin",
		-- decorTop: mattress between the bed end and the pillows.
		decorTop = { cx = 0, cz = -0.24, sx = 1.03, sz = 1.56, y = 0.668 },
		category = "bedroom",
		name = "Kids bed",
		footprint = { x = 1.21, z = 2.235 },
		parts = {
			{ piece = "kd_frame", at = { x = 0, y = 0.15, z = 0 } },
			{ piece = "kd_legs", at = { x = 0, y = 0, z = -0.035 } },
			{ piece = "kd_knobs", at = { x = 0, y = 1.025, z = 1.0825 } },
			{ piece = "bed_bedding_twin", at = { x = 0, y = 0.28, z = -0.03 } },
			{ piece = "bed_pillow", at = { x = 0, y = 0.605, z = 0.8025 } },
		},
		swatches = {
			bedSwatch(
				"Sky blue",
				"#E3EBF0",
				"#F2EFE8",
				{ paint = flat("#9CC3DA"), wood = wood(OAK), knob = flat("#F3EFE6") }
			),
			bedSwatch(
				"Sunny",
				"#F1E6C4",
				"#F2EFE8",
				{ paint = flat("#EBCB6B"), wood = wood(OAK), knob = flat("#F3EFE6") }
			),
			bedSwatch(
				"Mint",
				"#E0EBDF",
				"#F2EFE8",
				{ paint = flat("#A9D4B8"), wood = wood(OAK), knob = flat("#F3EFE6") }
			),
		},
	},
	{
		id = "hutch_china",
		category = "dining",
		name = "China hutch",
		footprint = { x = 1.0, z = 0.45 },
		parts = {
			{ piece = "cab2_hutch_body", at = { x = 0, y = 0, z = 0.014 } },
			{ piece = "cab2_hutch_top", at = { x = 0, y = 0.9, z = 0 } },
			{ piece = "cab2_hutch_glass", at = { x = 0, y = 0.98, z = -0.135 } },
			{ piece = "cab2_hutch_pulls", at = { x = 0, y = 0.58, z = -0.1812 } },
		},
		swatches = {
			hutchSwatch("Cream", "#EFEBE3", wood(WALNUT), metal(BRASS)),
			hutchSwatch("Sage", "#9CAE95", wood(OAK), metal(BRASS)),
			hutchSwatch("Navy", "#33425B", wood(WALNUT), metal(BRASS)),
			hutchSwatch("Matte black", "#1F1F20", wood(OAK), metal(CHROME)),
		},
	},
	{
		id = "sink_pedestal",
		category = "bath",
		name = "Pedestal sink",
		footprint = { x = 0.56, z = 0.45 },
		parts = {
			{ piece = "cab2_sink_basin", at = { x = 0, y = 0, z = 0 } },
			{ piece = "cab2_sink_tap", at = { x = 0, y = 0.85, z = 0.1547 } },
		},
		swatches = {
			sinkSwatch("White brass", "#F4F2EC", BRASS),
			sinkSwatch("Sage chrome", "#A9B8A0", CHROME),
			sinkSwatch("Black chrome", "#2B2B2E", CHROME),
		},
	},
	{
		id = "tv_media_wall",
		category = "living",
		name = "Media wall",
		footprint = { x = 1.8, z = 0.45 },
		parts = {
			{ piece = "cab2_media_panel", at = { x = 0, y = 0, z = 0.2085 } },
			{ piece = "cab2_media_console", at = { x = 0, y = 0, z = -0.015 } },
			{ piece = "cab2_media_pulls", at = { x = 0, y = 0.19, z = -0.2135 } },
			{ piece = "cab2_tv_bezel", at = { x = 0, y = 0.49, z = 0 } },
			{ piece = "cab2_tv_screen", at = { x = 0, y = 0.59, z = -0.006 } },
		},
		swatches = {
			mediaSwatch("Walnut", wood(WALNUT), "#7B5638", metal(BRASS)),
			mediaSwatch("White oak", wood(OAK), "#EFEBE3", metal("#1F1F20")),
			mediaSwatch("Charcoal", flat("#3A3A3D"), "#555559", metal(CHROME)),
		},
	},
	{
		id = "chair_office",
		category = "bedroom",
		name = "Office chair",
		footprint = { x = 0.6441, z = 0.6158 },
		parts = {
			{ piece = "cab2_chair_seat", at = { x = 0, y = 0.425, z = 0.0055 } },
			{ piece = "cab2_chair_frame", at = { x = 0, y = 0.063, z = -0.0035 } },
			{ piece = "cab2_chair_casters", at = { x = 0, y = 0, z = 0 } },
		},
		swatches = {
			officeSwatch("Charcoal", "#44474C", metal(CHROME)),
			officeSwatch("Navy", "#33425B", metal("#1F1F20")),
			officeSwatch("Sage", "#9CAE95", metal(CHROME)),
		},
	},
	{
		id = "bench_shoe",
		category = "decor",
		name = "Shoe bench",
		hostsDecor = true,
		footprint = { x = 0.9, z = 0.35 },
		parts = {
			{ piece = "sm_shoe_wood", at = { x = 0, y = 0, z = 0 } },
			{ piece = "sm_shoe_shelf", at = { x = 0, y = 0.148, z = 0 } },
		},
		swatches = {
			sw("Pine white", { wood = wood("#E0C9A0"), trim = flat("#F2EFE8") }),
			sw("Walnut sage", { wood = wood("#6B4A33"), trim = flat("#9CAF88") }),
			sw("Black oak", { wood = flat("#2A2A2C"), trim = flat(OAK) }),
		},
	},
	{
		id = "hooks_wall_coat",
		category = "decor",
		name = "Coat hooks",
		mount = "wall",
		mountHeight = 1.6, -- 0.158 m rail, top at 1.76 m
		footprint = { x = 0.82, z = 0.12 },
		parts = {
			{ piece = "sm_hooks_wood", at = { x = 0, y = 0, z = 0 } },
			{ piece = "sm_hooks_metal", at = { x = 0, y = 0.054, z = -0.0057 } },
		},
		swatches = {
			woodMetal("Oak brass", wood(OAK), metal(BRASS)),
			woodMetal("Walnut black", wood("#6B4A33"), metal("#2A2A2C")),
			woodMetal("White steel", flat("#F2EFE8"), metal("#B8BBBE")),
		},
	},
	{
		id = "vase_set",
		category = "decor",
		name = "Vase set",
		mount = "surface",
		footprint = { x = 0.3405, z = 0.2815 },
		parts = {
			{ piece = "sm_vase_a", at = { x = -0.0978, y = 0, z = 0.0683 } },
			{ piece = "sm_vase_b", at = { x = 0.0822, y = 0, z = 0.0383 } },
			{ piece = "sm_vase_c", at = { x = -0.0278, y = 0, z = -0.0867 } },
		},
		swatches = {
			vaseSwatch("Terracotta", "#C26A47", "#D9C9A6", "#F2EFE8"),
			vaseSwatch("Sage cream", "#9CAF88", LINEN, "#F2EFE8"),
			vaseSwatch("Navy stone", "#243252", "#8C9094", LINEN),
		},
	},
	{
		id = "plates_wall",
		category = "decor",
		name = "Plate wall",
		mount = "wall",
		mountHeight = 1.3, -- 0.435 m cluster, top at 1.735 m
		footprint = { x = 0.68, z = 0.025 },
		parts = {
			{ piece = "sm_plates", at = { x = 0, y = 0, z = 0 } },
			{ piece = "sm_plate_inlay", at = { x = -0.0029, y = 0.0493, z = 0.002 } },
		},
		swatches = {
			plateSwatch("Blue cream", "#8FB0C8", LINEN),
			plateSwatch("White sage", "#F2EFE8", "#9CAF88"),
			plateSwatch("Terra sand", "#C26A47", "#D9C9A6"),
		},
	},
	{
		id = "hamper_laundry",
		category = "bath",
		name = "Laundry hamper",
		footprint = { x = 0.52, z = 0.474 },
		parts = {
			{ piece = "sm_hamper_body", at = { x = 0, y = 0, z = 0 } },
			{ piece = "sm_hamper_lid", at = { x = 0, y = 0.58, z = 0 } },
			{ piece = "sm_hamper_trim", at = { x = 0, y = 0.435, z = 0 } },
		},
		swatches = {
			sw("Natural", { wood = wood("#D9C9A6"), knob = flat("#6B4A33") }),
			sw("Walnut", { wood = wood("#8A6A4A"), knob = flat("#2A2A2C") }),
			sw("White wash", { wood = flat("#E8E2D4"), knob = flat("#9A7B52") }),
		},
	},
	{
		id = "fish_tank",
		category = "decor",
		name = "Fish tank",
		mount = "surface",
		footprint = { x = 0.5, z = 0.26 },
		parts = {
			{ piece = "sm_tank_glass", at = { x = 0, y = 0.016, z = 0 } },
			{ piece = "sm_tank_frame", at = { x = 0, y = 0, z = 0 } },
			{ piece = "sm_tank_water", at = { x = 0, y = 0.044, z = 0 } },
			{ piece = "sm_tank_gravel", at = { x = 0, y = 0.016, z = 0 } },
			{ piece = "sm_tank_plants", at = { x = 0, y = 0.04, z = 0.015 } },
			{ piece = "sm_tank_fish", at = { x = 0.0465, y = 0.13, z = -0.0055 } },
		},
		swatches = {
			tankSwatch("Black frame", "#2A2A2C", "#6FB6C9", "#8A8378", "#3F7A3A", "#E8812E"),
			tankSwatch("White frame", "#F2EFE8", "#7FC8C0", "#C8BFA8", "#5C9A44", "#E8C23A"),
		},
	},
}

return items
