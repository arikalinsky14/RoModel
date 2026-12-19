--!strict
-- Data for every renovation option. Plain hex values, no brand names. Pure and deep-frozen.
-- Each category is { list = ordered entries, byId = lookup }.

local deepFreeze = require("../furniture/Freeze")

export type Paint = { id: string, color: string, group: string }
-- materialId (optional) names a Materials entry; material stays the Enum.Material greybox fallback
export type SlotFinish = { color: string, material: string, materialId: string? }
export type ItemFinish = { id: string, wood: SlotFinish, paint: SlotFinish, stone: SlotFinish }
-- color is nil when the finish keeps the surface's own colour
-- rate (ceiling finishes only): dollars per square metre of the refinish
export type SurfaceFinish = { id: string, color: string?, material: string, materialId: string?, rate: number? }
-- wood: a wood floor (can reveal hidden hardwood). match: keeps the patch's own start finish.
-- hidden: set by the server only (never offered, never accepted from a client).
type SurfaceFlags = { wood: boolean?, match: boolean?, hidden: boolean? }
export type SurfaceOption = {
	id: string,
	color: string,
	material: string,
	rate: number,
	materialId: string?,
	wood: boolean?,
	match: boolean?,
	hidden: boolean?,
}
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
	materialId: string?,
	flags: SurfaceFlags?
): SurfaceOption
	local f: SurfaceFlags = flags or {}
	return {
		id = id,
		color = color,
		material = material,
		rate = rate,
		materialId = materialId,
		wood = f.wood,
		match = f.match,
		hidden = f.hidden,
	}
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
	-- Deck restains (phase 7): the deck's own refinish options, all on the deck_boards texture. Never
	-- offered on indoor floors (Ladder.options with deck = true); a stain keeps the boards' wear flaw.
	deckFinishes = index({
		{ id = "deck_natural", color = "#B48A5C", material = "WoodPlanks", materialId = "deck_boards" } :: SurfaceFinish,
		{ id = "deck_walnut", color = "#6B4A33", material = "WoodPlanks", materialId = "deck_boards" } :: SurfaceFinish,
		{ id = "deck_grey", color = "#8A8680", material = "WoodPlanks", materialId = "deck_boards" } :: SurfaceFinish,
	}),
	-- Ceiling textures (phase 6 decision 2). Greybox materials until the texture art (task 12) lands.
	-- Smooth keeps the surface colour (a scraped ceiling is painted drywall); rate is per m2.
	ceilingFinishes = index({
		{ id = "smooth", color = nil, material = "SmoothPlastic", rate = 18 } :: SurfaceFinish,
		{ id = "knockdown", color = nil, material = "Concrete", materialId = "knockdown_ceiling", rate = 14 } :: SurfaceFinish,
		{ id = "popcorn", color = nil, material = "Pebble", materialId = "popcorn_ceiling", rate = 10 } :: SurfaceFinish,
	}),
	-- Dollars per m2 of a ceiling repaint (paints come from Palette.paints).
	ceilingRepaintRate = 8,
	surfaceReplace = {
		wall = index({
			surfaceOption("drywall", "#F2EFE8", "SmoothPlastic", 30),
		}),
		-- new smooth drywall, painted white
		ceiling = index({
			surfaceOption("drywall", "#F5F3EE", "SmoothPlastic", 30),
		}),
		-- new deck boards in three tones (phase 7): the only replace options of the deck. Indoor floor
		-- options, hidden hardwood included, never apply to it.
		deck = index({
			surfaceOption("deck_cedar", "#B5835A", "WoodPlanks", 55, "deck_boards"),
			surfaceOption("deck_redwood", "#8A4B33", "WoodPlanks", 65, "deck_boards"),
			surfaceOption("deck_composite", "#7C7F82", "WoodPlanks", 70, "deck_boards"),
		}),
		floor = index({
			surfaceOption("carpet", "#8C8C88", "Carpet", 30, "carpet_oatmeal"),
			surfaceOption("carpet_plush", "#A09282", "Carpet", 40, "carpet_berber"),
			surfaceOption("vinyl_sheet", "#C9C3B6", "SmoothPlastic", 35, "vinyl_sheet"),
			surfaceOption("vinyl_plank", "#9C9A94", "WoodPlanks", 45, "plank_grey"),
			surfaceOption("laminate", "#B89368", "Wood", 50, "laminate_wood", { wood = true }),
			surfaceOption("plank", "#B48A60", "WoodPlanks", 75, "plank_oak", { wood = true }),
			surfaceOption("tile", "#DADAD6", "CeramicTiles", 60, "tile_ceramic"),
			surfaceOption("stone", "#A8A49C", "CeramicTiles", 90, "tile_mosaic"),
			-- keeps the patch's own start finish, priced as the cheapest option (spec'd)
			surfaceOption("match", "#B9B5AA", "SmoothPlastic", 30, nil, { match = true }),
			-- hardwood found under the floor: the oak look and price, refunded in part by Budget.revealed
			-- when the surprise shows. Set by HouseState only.
			surfaceOption("found_oak", "#B48A60", "WoodPlanks", 75, "plank_oak", { wood = true, hidden = true }),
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
