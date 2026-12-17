--!strict
-- Data for every renovation option. Plain hex values, no brand names. Pure and deep-frozen.
-- Each category is { list = ordered entries, byId = lookup }.

local deepFreeze = require("../furniture/Freeze")

export type Paint = { id: string, color: string, group: string }
-- materialId (optional) names a Materials entry; material stays the Enum.Material greybox fallback
export type SlotFinish = { color: string, material: string, materialId: string? }
export type ItemFinish = { id: string, wood: SlotFinish, paint: SlotFinish, stone: SlotFinish }
-- color is nil when the finish keeps the surface's own colour
export type SurfaceFinish = { id: string, color: string?, material: string, materialId: string? }
export type SurfaceOption = { id: string, color: string, material: string, rate: number, materialId: string? }
export type Front = { id: string, door45: string, door60: string, pair90: string, handle: string }

local function index<T>(list: { T }): { list: { T }, byId: { [string]: T } }
	local byId: { [string]: T } = {}
	for _, entry in list do
		byId[(entry :: any).id] = entry
	end
	return { list = list, byId = byId }
end

local function paint(id: string, color: string, group: string): Paint
	return { id = id, color = color, group = group }
end

local function slot(color: string, material: string, materialId: string?): SlotFinish
	return { color = color, material = material, materialId = materialId }
end

-- wood and paint slots share the main finish; stone is the counter top
local function itemFinish(id: string, mainColor: string, mainMaterial: string, stone: SlotFinish): ItemFinish
	return {
		id = id,
		wood = slot(mainColor, mainMaterial),
		paint = slot(mainColor, mainMaterial),
		stone = stone,
	}
end

local function surfaceOption(
	id: string,
	color: string,
	material: string,
	rate: number,
	materialId: string?
): SurfaceOption
	return { id = id, color = color, material = material, rate = rate, materialId = materialId }
end

local Palette = {
	paints = index({
		paint("chalk", "#F2F0EA", "neutral"),
		paint("greige", "#CFC6B8", "neutral"),
		paint("warm_white", "#F5EBDD", "neutral"),
		paint("ink", "#4A4A48", "neutral"),
		paint("sage", "#9CAF88", "warm_modern"),
		paint("clay", "#C27C5A", "warm_modern"),
		paint("navy", "#27384F", "warm_modern"),
		paint("mustard", "#D4A93C", "warm_modern"),
	}),
	itemFinishes = index({
		itemFinish("natural_oak", "#C9A06B", "Wood", slot("#E8DCC8", "SmoothPlastic")),
		itemFinish("walnut", "#5C4033", "Wood", slot("#3A3A3A", "Granite", "granite")),
		itemFinish("matte_white", "#F2F2EE", "SmoothPlastic", slot("#F4F4F2", "Marble", "quartz")),
		itemFinish("graphite", "#3B3D40", "SmoothPlastic", slot("#8A8A86", "Slate")),
	}),
	wallFinishes = index({
		{ id = "plaster_warm", color = "#E9DFCF", material = "Plaster" } :: SurfaceFinish,
		{ id = "plaster_cool", color = "#DDE2E3", material = "Plaster" } :: SurfaceFinish,
		{ id = "linen", color = "#E6DCCB", material = "Fabric", materialId = "fabric_weave" } :: SurfaceFinish,
		{ id = "stripe", color = "#E4DCC8", material = "Plaster", materialId = "wallpaper_stripe" } :: SurfaceFinish,
		{ id = "floral", color = "#E8D9D2", material = "Plaster", materialId = "wallpaper_floral" } :: SurfaceFinish,
	}),
	floorFinishes = index({
		{ id = "light_stain", color = "#C8A27A", material = "WoodPlanks", materialId = "plank_oak" } :: SurfaceFinish,
		{ id = "dark_stain", color = "#5A4030", material = "WoodPlanks", materialId = "plank_oak" } :: SurfaceFinish,
		{ id = "clear_coat", color = nil, material = "SmoothPlastic" } :: SurfaceFinish,
	}),
	surfaceReplace = {
		wall = index({
			surfaceOption("drywall", "#F2EFE8", "SmoothPlastic", 30),
		}),
		floor = index({
			surfaceOption("tile", "#DADAD6", "CeramicTiles", 60, "tile_ceramic"),
			surfaceOption("plank", "#B48A60", "WoodPlanks", 45, "plank_oak"),
			surfaceOption("carpet", "#8C8C88", "Carpet", 30, "carpet_oatmeal"),
		}),
	},
	fronts = index({
		{
			id = "raised_oak",
			door45 = "door_raised_45",
			door60 = "door_raised_60",
			pair90 = "door_raised_pair_90",
			handle = "knob_brass",
		} :: Front,
		{
			id = "shaker_bar",
			door45 = "door_shaker_45",
			door60 = "door_shaker_60",
			pair90 = "door_shaker_pair_90",
			handle = "pull_bar_black",
		} :: Front,
		{
			id = "shaker_knob",
			door45 = "door_shaker_45",
			door60 = "door_shaker_60",
			pair90 = "door_shaker_pair_90",
			handle = "knob_brass",
		} :: Front,
	}),
}

return deepFreeze(Palette)
