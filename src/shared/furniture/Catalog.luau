--!strict
-- Catalog: kitchen cabinets and appliances (phase 1 base cabinets, phase 4 task 8 additions).
-- Prices come from the pieces.
-- Materials are Enum.Material names kept as strings so this module stays pure.

local Types = require("../Types")
local deepFreeze = require("./Freeze")

type CatalogItem = Types.CatalogItem
type Swatch = Types.Swatch

local function oak(name: string, color: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = color, material = "Wood" },
			wood = { color = color, material = "Wood" },
			metal = { color = "#B5A642", material = "Metal" },
			stone = { color = "#E8DCC8", material = "SmoothPlastic" },
			steel = { color = "#B9BDC1", material = "Metal" },
		},
	}
end

local function shaker(name: string, color: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = color, material = "SmoothPlastic" },
			wood = { color = color, material = "SmoothPlastic" },
			metal = { color = "#1C1C1E", material = "Metal" },
			stone = { color = "#F4F4F2", material = "Marble" },
			steel = { color = "#B9BDC1", material = "Metal" },
		},
	}
end

-- Slab doors: the door colour is the paint slot, so walnut is a Wood and the others are plain.
local function slab(name: string, color: string, material: string, pull: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = color, material = material },
			wood = { color = color, material = material },
			metal = { color = pull, material = "Metal" },
			stone = { color = "#F4F4F2", material = "Marble" },
		},
	}
end

-- Appliances: paint is body and doors, metal the handles, stone the range cooktop or the counter
-- top on a dishwasher.
local function appliance(name: string, body: string, bodyMaterial: string, handle: string, stone: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = body, material = bodyMaterial },
			wood = { color = body, material = bodyMaterial },
			metal = { color = handle, material = "Metal" },
			stone = { color = stone, material = if stone == "#1B1C1F" then "SmoothPlastic" else "Marble" },
		},
	}
end

local slabSwatches = {
	slab("Walnut", "#6B4A32", "Wood", "#C2A25B"),
	slab("Matte black", "#242426", "SmoothPlastic", "#C2A25B"),
	slab("Warm white", "#EFE8DA", "SmoothPlastic", "#2A2A2C"),
}

local function applianceSwatches(stone: string): { Swatch }
	return {
		appliance("Stainless", "#B6BABE", "Metal", "#8E9297", stone),
		appliance("Matte black", "#2A2B2E", "SmoothPlastic", "#9A9EA3", stone),
		appliance("White", "#F1F1EE", "SmoothPlastic", "#8E9297", stone),
	}
end

local almondFridge = { appliance("Almond", "#E8DEC8", "SmoothPlastic", "#D9CFB8", "#E8DCC8") }
local almondRange = { appliance("Almond", "#E8DEC8", "SmoothPlastic", "#D9CFB8", "#1B1C1F") }

local oakSwatches = { oak("Honey oak", "#C98E4B"), oak("Dark oak", "#5A3A22") }
local shakerSwatches = { shaker("White", "#F2F2EE"), shaker("Sage", "#9CAF88"), shaker("Navy", "#27384F") }

local items: { CatalogItem } = {
	{
		id = "cab_base60_oak",
		category = "kitchen",
		name = "Oak base",
		dated = true,
		parts = {
			{ piece = "frame_base60" },
			{ piece = "door_raised_60", to = 1, socket = "DoorSocket" },
			{ piece = "knob_brass", to = 2, socket = "HandleSocketR" },
			{ piece = "top_laminate_60", to = 1, socket = "TopSocket" },
		},
		swatches = oakSwatches,
	},
	{
		id = "cab_base90_oak",
		category = "kitchen",
		name = "Oak wide",
		dated = true,
		parts = {
			{ piece = "frame_base90" },
			{ piece = "door_raised_45", to = 1, socket = "DoorSocketL" },
			{ piece = "door_raised_45", to = 1, socket = "DoorSocketR" },
			{ piece = "knob_brass", to = 2, socket = "HandleSocketR" },
			{ piece = "knob_brass", to = 3, socket = "HandleSocketL" },
			{ piece = "top_laminate_90", to = 1, socket = "TopSocket" },
		},
		swatches = oakSwatches,
	},
	{
		id = "cab_base60_shaker",
		category = "kitchen",
		name = "Shaker base",
		parts = {
			{ piece = "frame_base60" },
			{ piece = "door_shaker_60", to = 1, socket = "DoorSocket" },
			{ piece = "pull_bar_black", to = 2, socket = "HandleSocketR" },
			{ piece = "top_quartz_60", to = 1, socket = "TopSocket" },
		},
		swatches = shakerSwatches,
	},
	{
		id = "cab_base90_shaker",
		category = "kitchen",
		name = "Shaker wide",
		parts = {
			{ piece = "frame_base90" },
			{ piece = "door_shaker_45", to = 1, socket = "DoorSocketL" },
			{ piece = "door_shaker_45", to = 1, socket = "DoorSocketR" },
			{ piece = "pull_bar_black", to = 2, socket = "HandleSocketR" },
			{ piece = "pull_bar_black", to = 3, socket = "HandleSocketL" },
			{ piece = "top_quartz_90", to = 1, socket = "TopSocket" },
		},
		swatches = shakerSwatches,
	},
}

local more: { CatalogItem } = {
	{
		id = "cab_sink90_oak",
		category = "kitchen",
		name = "Oak sink",
		dated = true,
		parts = {
			{ piece = "frame_sink90" },
			{ piece = "door_raised_pair_90", to = 1, socket = "DoorSocket" },
			{ piece = "knob_brass", to = 2, socket = "HandleSocketL" },
			{ piece = "knob_brass", to = 2, socket = "HandleSocketR" },
			{ piece = "top_sink_laminate_90", to = 1, socket = "TopSocket" },
			{ piece = "sink_undermount_tap", to = 1, socket = "SinkSocket" },
		},
		swatches = oakSwatches,
	},
	{
		id = "cab_sink90_shaker",
		category = "kitchen",
		name = "Shaker sink",
		parts = {
			{ piece = "frame_sink90" },
			{ piece = "door_shaker_pair_90", to = 1, socket = "DoorSocket" },
			{ piece = "pull_bar_black", to = 2, socket = "HandleSocketL" },
			{ piece = "pull_bar_black", to = 2, socket = "HandleSocketR" },
			{ piece = "top_sink_quartz_90", to = 1, socket = "TopSocket" },
			{ piece = "sink_undermount_tap", to = 1, socket = "SinkSocket" },
		},
		swatches = shakerSwatches,
	},
	{
		id = "cab_wall60_oak",
		category = "kitchen",
		name = "Oak wall",
		dated = true,
		mount = "wall",
		mountHeight = 1.45,
		parts = {
			{ piece = "frame_wall60" },
			{ piece = "door_raised_60", to = 1, socket = "DoorSocket" },
			{ piece = "knob_brass", to = 1, socket = "HandleSocketR" },
		},
		swatches = oakSwatches,
	},
	{
		id = "cab_wall60_shaker",
		category = "kitchen",
		name = "Shaker wall",
		mount = "wall",
		mountHeight = 1.45,
		parts = {
			{ piece = "frame_wall60" },
			{ piece = "door_shaker_60", to = 1, socket = "DoorSocket" },
			{ piece = "pull_bar_black", to = 1, socket = "HandleSocketR" },
		},
		swatches = shakerSwatches,
	},
	{
		id = "cab_base60_slab",
		category = "kitchen",
		name = "Slab base",
		parts = {
			{ piece = "frame_base60" },
			{ piece = "door_slab_60", to = 1, socket = "DoorSocket" },
			{ piece = "pull_slim_30", to = 2, socket = "HandleSocketR" },
			{ piece = "top_quartz_60", to = 1, socket = "TopSocket" },
		},
		swatches = slabSwatches,
	},
	{
		id = "cab_pantry60_shaker",
		category = "kitchen",
		name = "Pantry",
		parts = {
			{ piece = "frame_tall60" },
			{ piece = "door_shaker_tall", to = 1, socket = "DoorSocketLow" },
			{ piece = "door_shaker_tall", to = 1, socket = "DoorSocketUp" },
			{ piece = "pull_bar_black", to = 2, socket = "HandleSocketHi" },
			{ piece = "pull_bar_black", to = 3, socket = "HandleSocketLo" },
		},
		swatches = shakerSwatches,
	},
	{
		id = "fridge_almond",
		category = "kitchen",
		name = "Almond fridge",
		dated = true,
		parts = {
			{ piece = "body_fridge" },
			{ piece = "door_fridge_short", to = 1, socket = "DoorHigh" },
			{ piece = "door_fridge_long", to = 1, socket = "DoorLow" },
			{ piece = "handle_chunky_v32", to = 2, socket = "HandleSocketLo" },
			{ piece = "handle_chunky_v32", to = 3, socket = "HandleSocketHi" },
		},
		swatches = almondFridge,
	},
	{
		id = "fridge_steel",
		category = "kitchen",
		name = "Fridge",
		parts = {
			{ piece = "body_fridge" },
			{ piece = "door_fridge_long", to = 1, socket = "DoorMid" },
			{ piece = "door_fridge_short", to = 1, socket = "DoorLow" },
			{ piece = "handle_bar_v32", to = 2, socket = "HandleSocketLo" },
			{ piece = "handle_bar_v32", to = 3, socket = "HandleSocketHi" },
		},
		swatches = applianceSwatches("#F4F4F2"),
	},
	{
		id = "range_almond",
		category = "kitchen",
		name = "Almond range",
		dated = true,
		parts = {
			{ piece = "body_range" },
			{ piece = "cooktop_coil", to = 1, socket = "TopSocket" },
			{ piece = "door_range", to = 1, socket = "DoorSocket" },
			{ piece = "handle_chunky_h45", to = 3, socket = "HandleSocket" },
		},
		swatches = almondRange,
	},
	{
		id = "range_glass",
		category = "kitchen",
		name = "Range",
		parts = {
			{ piece = "body_range" },
			{ piece = "cooktop_glass", to = 1, socket = "TopSocket" },
			{ piece = "door_range", to = 1, socket = "DoorSocket" },
			{ piece = "handle_bar_h50", to = 3, socket = "HandleSocket" },
		},
		swatches = applianceSwatches("#1B1C1F"),
	},
	{
		id = "dishwasher_almond",
		category = "kitchen",
		name = "Almond dishwasher",
		dated = true,
		parts = {
			{ piece = "body_dishwasher" },
			{ piece = "door_dishwasher", to = 1, socket = "DoorSocket" },
			{ piece = "handle_chunky_h45", to = 2, socket = "HandleSocket" },
			{ piece = "top_laminate_60", to = 1, socket = "TopSocket" },
		},
		swatches = almondFridge,
	},
	{
		id = "dishwasher_steel",
		category = "kitchen",
		name = "Dishwasher",
		parts = {
			{ piece = "body_dishwasher" },
			{ piece = "door_dishwasher", to = 1, socket = "DoorSocket" },
			{ piece = "handle_bar_h50", to = 2, socket = "HandleSocket" },
			{ piece = "top_quartz_60", to = 1, socket = "TopSocket" },
		},
		swatches = applianceSwatches("#F4F4F2"),
	},
}
for _, item in more do
	table.insert(items, item)
end

-- Phase 4 task 11: bathroom. Porcelain uses paint (body) and wood (seat) in one colour, metal is
-- the tap, lever and bar finish. Mirror glass has its own slot.
local function porcelain(name: string, color: string, fittings: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = color, material = "SmoothPlastic" },
			wood = { color = color, material = "SmoothPlastic" },
			metal = { color = fittings, material = "Metal" },
			stone = { color = color, material = "SmoothPlastic" },
		},
	}
end

local function mirror(name: string, frame: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = frame, material = "SmoothPlastic" },
			wood = { color = frame, material = "SmoothPlastic" },
			metal = { color = frame, material = "Metal" },
			stone = { color = frame, material = "SmoothPlastic" },
			glass = { color = "#D3DDE0", material = "Metal" },
		},
	}
end

local almondPorcelain = { porcelain("Almond", "#E6DCC6", "#B5A642") }
local whitePorcelain = {
	porcelain("White", "#F4F4F1", "#C9CDD1"),
	porcelain("Bone", "#E9E4D6", "#C9CDD1"),
	porcelain("Pale grey", "#D5D8DA", "#2A2B2E"),
}
local bathSlab = { slabSwatches[1], slabSwatches[3] }

local bathItems: { CatalogItem } = {
	{
		id = "vanity90_oak",
		category = "bath",
		name = "Oak vanity",
		dated = true,
		parts = {
			{ piece = "frame_vanity90" },
			{ piece = "door_raised_pair_90", to = 1, socket = "DoorSocket" },
			{ piece = "knob_brass", to = 2, socket = "HandleSocketL" },
			{ piece = "knob_brass", to = 2, socket = "HandleSocketR" },
			{ piece = "top_vanity_marble_90", to = 1, socket = "TopSocket" },
			{ piece = "tap_vanity_twin", to = 5, socket = "TapSocket" },
		},
		swatches = oakSwatches,
	},
	{
		id = "vanity90_shaker",
		category = "bath",
		name = "Shaker vanity",
		parts = {
			{ piece = "frame_vanity90" },
			{ piece = "door_shaker_pair_90", to = 1, socket = "DoorSocket" },
			{ piece = "pull_bar_black", to = 2, socket = "HandleSocketL" },
			{ piece = "pull_bar_black", to = 2, socket = "HandleSocketR" },
			{ piece = "top_vanity_quartz_90", to = 1, socket = "TopSocket" },
			{ piece = "tap_vanity_lever", to = 5, socket = "TapSocket" },
		},
		swatches = shakerSwatches,
	},
	{
		id = "vanity60_float",
		category = "bath",
		name = "Floating vanity",
		mount = "wall",
		mountHeight = 0.45,
		parts = {
			{ piece = "frame_float60" },
			{ piece = "drawers_float", to = 1, socket = "DoorSocket" },
			{ piece = "pull_slim_30", to = 2, socket = "HandleSocketTop" },
			{ piece = "pull_slim_30", to = 2, socket = "HandleSocketLow" },
			{ piece = "top_vanity_slab_60", to = 1, socket = "TopSocket" },
			{ piece = "tap_vanity_lever", to = 5, socket = "TapSocket" },
		},
		swatches = bathSlab,
	},
	{
		id = "toilet_almond",
		category = "bath",
		name = "Almond toilet",
		dated = true,
		parts = {
			{ piece = "toilet_body_round" },
			{ piece = "toilet_seat_round", to = 1, socket = "SeatSocket" },
			{ piece = "toilet_lever", to = 1, socket = "LeverSocket" },
		},
		swatches = almondPorcelain,
	},
	{
		id = "toilet_white",
		category = "bath",
		name = "Toilet",
		parts = {
			{ piece = "toilet_body_elong" },
			{ piece = "toilet_seat_elong", to = 1, socket = "SeatSocket" },
			{ piece = "toilet_lever", to = 1, socket = "LeverSocket" },
		},
		swatches = whitePorcelain,
	},
	{
		id = "tub_almond",
		category = "bath",
		name = "Almond tub",
		dated = true,
		parts = {
			{ piece = "tub_alcove" },
			{ piece = "tub_tap", to = 1, socket = "TapSocket" },
		},
		swatches = almondPorcelain,
	},
	{
		id = "tub_white",
		category = "bath",
		name = "Alcove tub",
		parts = {
			{ piece = "tub_alcove" },
			{ piece = "tub_tap", to = 1, socket = "TapSocket" },
		},
		swatches = whitePorcelain,
	},
	{
		id = "linen60_oak",
		category = "bath",
		name = "Oak linen",
		dated = true,
		parts = {
			{ piece = "frame_linen60" },
			{ piece = "door_raised_60", to = 1, socket = "DoorSocketLow" },
			{ piece = "door_raised_60", to = 1, socket = "DoorSocketUp" },
			{ piece = "knob_brass", to = 2, socket = "HandleSocketR" },
			{ piece = "knob_brass", to = 3, socket = "HandleSocketR" },
		},
		swatches = oakSwatches,
	},
	{
		id = "linen60_shaker",
		category = "bath",
		name = "Shaker linen",
		parts = {
			{ piece = "frame_linen60" },
			{ piece = "door_shaker_60", to = 1, socket = "DoorSocketLow" },
			{ piece = "door_shaker_60", to = 1, socket = "DoorSocketUp" },
			{ piece = "pull_bar_black", to = 2, socket = "HandleSocketR" },
			{ piece = "pull_bar_black", to = 3, socket = "HandleSocketR" },
		},
		swatches = { shakerSwatches[1], shakerSwatches[2] },
	},
	{
		id = "mirror_plate",
		category = "decor",
		name = "Plate mirror",
		dated = true,
		mount = "wall",
		mountHeight = 1.05,
		parts = { { piece = "mirror_plate" } },
		swatches = { mirror("Plate", "#B5A642") },
	},
	{
		id = "mirror_round",
		category = "decor",
		name = "Round mirror",
		mount = "wall",
		mountHeight = 1.15,
		parts = {
			{ piece = "mirror_ring_round" },
			{ piece = "mirror_glass_round", to = 1, socket = "GlassSocket" },
		},
		swatches = { mirror("Black", "#1C1C1E"), mirror("Brass", "#C2A25B"), mirror("Nickel", "#B9BDC1") },
	},
	{
		id = "towel_bar_brass",
		category = "decor",
		name = "Brass bar",
		dated = true,
		mount = "wall",
		mountHeight = 1.1,
		parts = { { piece = "towel_bar_round" } },
		swatches = { mirror("Brass", "#B5A642") },
	},
	{
		id = "towel_bar_slim",
		category = "decor",
		name = "Towel bar",
		mount = "wall",
		mountHeight = 1.1,
		parts = { { piece = "towel_bar_slim" } },
		swatches = { mirror("Black", "#1C1C1E"), mirror("Nickel", "#B9BDC1"), mirror("Bronze", "#5A4632") },
	},
}
for _, item in bathItems do
	table.insert(items, item)
end

-- Phase 4 task 10: living room. Upholstery is the fabric slot (paint is only the swatch disc colour,
-- so repaint never recolours it), legs and arms of wood use the wood slot.
local function upholstered(name: string, fabric: string, wood: string, woodMaterial: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = fabric, material = "Fabric" },
			fabric = { color = fabric, material = "Fabric" },
			wood = { color = wood, material = woodMaterial },
		},
	}
end

-- Case goods: paint is the carcass and doors, wood the legs, metal frames and stone the travertine.
local function casework(name: string, body: string, bodyMaterial: string, wood: string, accent: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = body, material = bodyMaterial },
			wood = { color = wood, material = bodyMaterial },
			metal = { color = accent, material = "Metal" },
			stone = { color = "#D9CBB0", material = "Marble" },
		},
	}
end

local trackSwatches = {
	upholstered("Oatmeal", "#CFC3AE", "#5A3A22", "Wood"),
	upholstered("Charcoal", "#45474B", "#5A3A22", "Wood"),
	upholstered("Olive", "#6B6B3E", "#5A3A22", "Wood"),
	upholstered("Terracotta", "#B8654A", "#5A3A22", "Wood"),
}
local loungeSwatches = {
	upholstered("Oatmeal", "#CFC3AE", "#6B4A32", "Wood"),
	upholstered("Rust", "#A8532E", "#6B4A32", "Wood"),
	upholstered("Slate", "#5F6B76", "#6B4A32", "Wood"),
}
local datedSofaSwatches = {
	upholstered("Dusty rose", "#C99A9A", "#C98E4B", "Wood"),
	upholstered("Hunter green", "#2F5A40", "#C98E4B", "Wood"),
}
local datedChairSwatches = { upholstered("Dusty rose", "#C99A9A", "#C98E4B", "Wood") }

local livingItems: { CatalogItem } = {
	{
		id = "sofa_floral",
		category = "living",
		name = "Floral sofa",
		dated = true,
		parts = {
			{ piece = "frame_overstuffed" },
			{ piece = "cushion_overstuffed", to = 1, socket = "CushionSocket" },
			{ piece = "arm_rolled", to = 1, socket = "ArmSocketL" },
			{ piece = "arm_rolled", to = 1, socket = "ArmSocketR" },
		},
		swatches = datedSofaSwatches,
	},
	{
		id = "recliner_oak",
		category = "living",
		name = "Oak recliner",
		dated = true,
		parts = {
			{ piece = "frame_recliner" },
			{ piece = "cushion_recliner", to = 1, socket = "CushionSocket" },
			{ piece = "arm_recliner", to = 1, socket = "ArmSocketL" },
			{ piece = "arm_recliner", to = 1, socket = "ArmSocketR" },
		},
		swatches = datedChairSwatches,
	},
	{
		id = "armoire_oak",
		category = "living",
		name = "TV armoire",
		dated = true,
		parts = {
			{ piece = "frame_armoire" },
			{ piece = "doors_armoire", to = 1, socket = "DoorSocket" },
			{ piece = "drawers_armoire", to = 1, socket = "DrawerSocket" },
			{ piece = "crown_armoire", to = 1, socket = "CrownSocket" },
			{ piece = "knob_brass", to = 2, socket = "HandleSocketL" },
			{ piece = "knob_brass", to = 2, socket = "HandleSocketR" },
		},
		swatches = { oakSwatches[1] },
	},
	{
		id = "sofa_track",
		category = "living",
		name = "Sofa",
		parts = {
			{ piece = "frame_sofa3" },
			{ piece = "cushion_sofa3", to = 1, socket = "CushionSocket" },
			{ piece = "arm_track", to = 1, socket = "ArmSocketL" },
			{ piece = "arm_track", to = 1, socket = "ArmSocketR" },
			{ piece = "leg_pair_track", to = 1, socket = "LegSocketL" },
			{ piece = "leg_pair_track", to = 1, socket = "LegSocketR" },
		},
		swatches = trackSwatches,
	},
	{
		id = "loveseat_track",
		category = "living",
		name = "Loveseat",
		parts = {
			{ piece = "frame_sofa2" },
			{ piece = "cushion_sofa2", to = 1, socket = "CushionSocket" },
			{ piece = "arm_track", to = 1, socket = "ArmSocketL" },
			{ piece = "arm_track", to = 1, socket = "ArmSocketR" },
			{ piece = "leg_pair_track", to = 1, socket = "LegSocketL" },
			{ piece = "leg_pair_track", to = 1, socket = "LegSocketR" },
		},
		swatches = trackSwatches,
	},
	{
		id = "armchair_lounge",
		category = "living",
		name = "Lounge chair",
		parts = {
			{ piece = "leg_lounge" },
			{ piece = "frame_lounge", to = 1, socket = "FrameSocket" },
			{ piece = "cushion_lounge", to = 1, socket = "CushionSocket" },
			{ piece = "arm_slim", to = 1, socket = "ArmSocketL" },
			{ piece = "arm_slim", to = 1, socket = "ArmSocketR" },
		},
		swatches = loungeSwatches,
	},
	{
		id = "coffee_oak",
		category = "living",
		name = "Oak table",
		dated = true,
		parts = {
			{ piece = "base_coffee_oak" },
			{ piece = "top_coffee_oak", to = 1, socket = "TopSocket" },
		},
		swatches = { oakSwatches[1] },
	},
	{
		id = "coffee_rect",
		category = "living",
		name = "Coffee table",
		parts = {
			{ piece = "base_coffee_frame" },
			{ piece = "top_coffee_rect", to = 1, socket = "TopSocket" },
		},
		swatches = {
			casework("Walnut", "#6B4A32", "Wood", "#6B4A32", "#1C1C1E"),
			casework("White oak", "#CDB48E", "Wood", "#CDB48E", "#C2A25B"),
		},
	},
	{
		id = "coffee_round",
		category = "living",
		name = "Round table",
		parts = {
			{ piece = "base_coffee_drum" },
			{ piece = "top_coffee_round", to = 1, socket = "TopSocket" },
		},
		swatches = { casework("Travertine", "#D9CBB0", "Marble", "#D9CBB0", "#D9CBB0") },
	},
	{
		id = "side_table",
		category = "living",
		name = "Side table",
		parts = {
			{ piece = "base_side" },
			{ piece = "top_side", to = 1, socket = "TopSocket" },
		},
		swatches = {
			casework("Walnut", "#6B4A32", "Wood", "#6B4A32", "#1C1C1E"),
			casework("Black", "#242426", "SmoothPlastic", "#242426", "#1C1C1E"),
			casework("White oak", "#CDB48E", "Wood", "#CDB48E", "#C2A25B"),
		},
	},
	{
		id = "console_media",
		category = "living",
		name = "Media console",
		parts = {
			{ piece = "leg_console" },
			{ piece = "frame_console", to = 1, socket = "FrameSocket" },
			{ piece = "doors_console", to = 2, socket = "DoorSocket" },
		},
		swatches = {
			casework("Walnut", "#6B4A32", "Wood", "#4A3222", "#1C1C1E"),
			casework("White", "#EFE8DA", "SmoothPlastic", "#B08B5E", "#1C1C1E"),
			casework("Black", "#242426", "SmoothPlastic", "#242426", "#1C1C1E"),
		},
	},
	{
		id = "bookshelf_open",
		category = "living",
		name = "Bookshelf",
		parts = {
			{ piece = "frame_bookshelf" },
			{ piece = "shelves_bookshelf", to = 1, socket = "ShelfSocket" },
		},
		swatches = {
			casework("White oak", "#CDB48E", "Wood", "#CDB48E", "#C2A25B"),
			casework("Black", "#242426", "SmoothPlastic", "#242426", "#1C1C1E"),
		},
	},
}
for _, item in livingItems do
	table.insert(items, item)
end

-- Phase 4 task 9: dining. Tables are wood (the pedestal base is paint), chairs 120 to 300.
local diningWood = {
	casework("Light oak", "#D9B98A", "Wood", "#D9B98A", "#C2A25B"),
	casework("Walnut", "#6B4A32", "Wood", "#6B4A32", "#1C1C1E"),
}
local diningChairSwatches = {
	upholstered("Oatmeal", "#CFC3AE", "#6B4A32", "Wood"),
	upholstered("Sage", "#8E9F7E", "#6B4A32", "Wood"),
	upholstered("Charcoal", "#45474B", "#6B4A32", "Wood"),
}
local diningItems: { CatalogItem } = {
	{
		id = "table_trestle",
		category = "dining",
		name = "Oak table",
		dated = true,
		parts = {
			{ piece = "base_trestle" },
			{ piece = "top_trestle", to = 1, socket = "TopSocket" },
		},
		swatches = { oakSwatches[1] },
	},
	{
		id = "chair_spindle",
		category = "dining",
		name = "Oak chair",
		dated = true,
		parts = {
			{ piece = "leg_spindle" },
			{ piece = "top_side", to = 1, socket = "SeatSocket" },
			{ piece = "back_spindle", to = 1, socket = "BackSocket" },
		},
		swatches = { oakSwatches[1] },
	},
	{
		id = "table_dining6",
		category = "dining",
		name = "Dining table",
		parts = {
			{ piece = "base_dtable" },
			{ piece = "top_dtable", to = 1, socket = "TopSocket" },
		},
		swatches = diningWood,
	},
	{
		id = "table_pedestal",
		category = "dining",
		name = "Round table",
		parts = {
			{ piece = "base_pedestal" },
			{ piece = "top_pedestal", to = 1, socket = "TopSocket" },
		},
		swatches = {
			casework("White", "#EFE8DA", "SmoothPlastic", "#EFE8DA", "#C2A25B"),
			casework("Walnut", "#6B4A32", "Wood", "#6B4A32", "#1C1C1E"),
		},
	},
	{
		id = "chair_dining",
		category = "dining",
		name = "Dining chair",
		parts = {
			{ piece = "base_side" },
			{ piece = "pad_dchair", to = 1, socket = "PadSocket" },
			{ piece = "posts_dchair", to = 1, socket = "PostSocket" },
			{ piece = "back_dchair", to = 1, socket = "BackPadSocket" },
		},
		swatches = diningChairSwatches,
	},
}
for _, item in diningItems do
	table.insert(items, item)
end

local byId: { [string]: CatalogItem } = {}
for _, item in items do
	byId[item.id] = item
end

return deepFreeze({
	items = items,
	byId = byId,
})
