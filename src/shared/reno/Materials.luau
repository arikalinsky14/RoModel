--!strict
-- Our own surface materials (phase 4 decision 8). Pure data. Each one names the Roblox base
-- material it falls back to, the MaterialVariant name, the tile size, and the colour map asset id
-- (nil until the texture is baked and listed in MaterialAssets). A variant exists in the game only
-- when the colour map exists: art/tools/gen_material_variants.luau writes one Rojo model per such
-- material into src/materials, which default.project.json syncs into MaterialService.

local MaterialAssets = require("./MaterialAssets")
local MaterialNormalAssets = require("./MaterialNormalAssets")
local deepFreeze = require("../furniture/Freeze")

export type Material = {
	id: string,
	base: string, -- Enum.Material name
	variant: string, -- MaterialVariant name
	studsPerTile: number,
	colorMap: number?,
	normalMap: number?, -- optional, only some materials have one
}

local VARIANT_PREFIX = "RM_"

local function mat(id: string, base: string, studsPerTile: number): Material
	return {
		id = id,
		base = base,
		variant = VARIANT_PREFIX .. id,
		studsPerTile = studsPerTile,
		colorMap = MaterialAssets[id],
		normalMap = MaterialNormalAssets[id],
	}
end

local list: { Material } = {
	mat("tile_ceramic", "CeramicTiles", 8),
	mat("tile_mosaic", "CeramicTiles", 6),
	mat("plank_oak", "WoodPlanks", 10),
	mat("plank_grey", "WoodPlanks", 10),
	mat("laminate_wood", "Wood", 8),
	mat("carpet_oatmeal", "Carpet", 8),
	mat("carpet_berber", "Carpet", 6),
	mat("vinyl_sheet", "SmoothPlastic", 10),
	mat("wallpaper_stripe", "Plaster", 8),
	mat("wallpaper_floral", "Plaster", 10),
	mat("quartz", "Marble", 6),
	mat("granite", "Granite", 6),
	mat("butcher_block", "Wood", 6),
	mat("wood_grain", "Wood", 8),
	mat("fabric_weave", "Fabric", 4),
	mat("porcelain", "SmoothPlastic", 6),
	-- Phase 5 task 12: exterior maps, tile sizes in studs from docs/plans/reports/phase5-12.md.
	mat("siding_vinyl", "SmoothPlastic", 6), -- 16 laps, 1.68 m
	mat("shingle_asphalt", "SmoothPlastic", 6), -- 8 courses, 1.68 m
	mat("lawn_grass", "Grass", 8), -- 2.24 m
	mat("concrete_drive", "Concrete", 10), -- one slab, 2.8 m
	mat("asphalt_street", "Asphalt", 12), -- 3.36 m
	mat("fence_cedar", "WoodPlanks", 8), -- 16 vertical boards, 2.24 m
	mat("deck_boards", "WoodPlanks", 8), -- 16 boards along x, 2.24 m
	-- Phase 6 task 11b: ceiling textures (bake_ceiling.py).
	mat("popcorn_ceiling", "SmoothPlastic", 4),
	mat("knockdown_ceiling", "SmoothPlastic", 6),
}

local byId: { [string]: Material } = {}
for _, m in list do
	byId[m.id] = m
end

local Materials = {
	list = list,
	byId = byId,
	VARIANT_PREFIX = VARIANT_PREFIX,
}

-- Base Enum.Material name for a material id, nil for an unknown id.
function Materials.base(id: string?): string?
	local m = if id ~= nil then byId[id] else nil
	return if m ~= nil then m.base else nil
end

-- MaterialVariant name to set on a part, only when that variant exists in the game (it has a
-- colour map). Nil means use the base material and colour.
function Materials.variantName(id: string?): string?
	local m = if id ~= nil then byId[id] else nil
	if m ~= nil and m.colorMap ~= nil then
		return m.variant
	end
	return nil
end

-- The Enum.Material name a part must wear for its variant to show: a MaterialVariant only applies
-- when the part's Material equals the variant's BaseMaterial (popcorn and knockdown ceilings fall
-- back to Pebble and Concrete in the greybox, but their variants are SmoothPlastic). Without a
-- variant the greybox material stays.
function Materials.partMaterial(material: string, id: string?): string
	if Materials.variantName(id) ~= nil then
		return Materials.base(id) :: string
	end
	return material
end

-- One Rojo model per material that has a colour map: file name (without .model.json) to the
-- model table. art/tools/gen_material_variants.luau writes these and the spec checks them.
function Materials.variantModels(): { [string]: { [string]: any } }
	local out: { [string]: { [string]: any } } = {}
	for _, m in list do
		if m.colorMap ~= nil then
			local properties: { [string]: any } = {
				BaseMaterial = m.base,
				ColorMap = "rbxassetid://" .. tostring(m.colorMap),
				StudsPerTile = m.studsPerTile,
			}
			if m.normalMap ~= nil then
				properties.NormalMap = "rbxassetid://" .. tostring(m.normalMap)
			end
			out[m.variant] = { className = "MaterialVariant", properties = properties }
		end
	end
	return out
end

return deepFreeze(Materials)
