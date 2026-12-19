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
		hostsDecor = true,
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
		hostsDecor = true,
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
		hostsDecor = true,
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
		hostsDecor = true,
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
		hostsDecor = true,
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
		hostsDecor = true,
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
		hostsDecor = true,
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

-- Phase 4 task 11: bathroom. Porcelain bodies use the porcelain slot and the seat uses wood, in
-- one colour; metal is the tap, lever and bar finish. Mirror glass has its own slot.
local function porcelain(name: string, color: string, fittings: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = color, material = "SmoothPlastic" },
			wood = { color = color, material = "SmoothPlastic" },
			metal = { color = fittings, material = "Metal" },
			stone = { color = color, material = "SmoothPlastic" },
			porcelain = { color = color, material = "SmoothPlastic", materialId = "porcelain" },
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
		hostsDecor = true,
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
		hostsDecor = true,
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
		hostsDecor = true,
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
		-- decorTop: seat cushion in front of the back cushion.
		decorTop = { cx = 0, cz = -0.23, sx = 1.63, sz = 0.5, y = 0.54 },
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
		hostsDecor = true,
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
		-- decorTop: seat cushions, in front of the backs.
		decorTop = { cx = 0, cz = -0.235, sx = 1.67, sz = 0.45, y = 0.48 },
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
		-- decorTop: seat cushions, in front of the backs.
		decorTop = { cx = 0, cz = -0.235, sx = 1.07, sz = 0.45, y = 0.48 },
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
		hostsDecor = true,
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
		hostsDecor = true,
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
		hostsDecor = true,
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
		hostsDecor = true,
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
		hostsDecor = true,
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
		hostsDecor = true,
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
		hostsDecor = true,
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
		hostsDecor = true,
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
		hostsDecor = true,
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

-- Phase 4 task 12: lights and decor. Lamp shades are light warm fabric (no light objects in the mesh).
-- paint is the swatch disc colour (and the ceramic of a table lamp), metal the stem, stone a marble base.
local SHADE: Types.Finish = { color = "#F2E4BE", material = "Fabric" }

local function lamp(name: string, metal: string, stone: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = metal, material = "Metal" },
			metal = { color = metal, material = "Metal" },
			stone = { color = stone, material = "Marble" },
			shade = SHADE,
			bulb = { color = "#FFF3D6", material = "SmoothPlastic" },
		},
	}
end

-- Ceiling fixtures: the glass slot is frosted (light, lit), never dark window glass.
local function ceilingLamp(name: string, colors: { [string]: string }): Swatch
	local materials: { [string]: string } = {
		metal = "Metal",
		wood = "Wood",
		linen = "Fabric",
		paint = "SmoothPlastic",
		glass = "SmoothPlastic",
	}
	local finishes: { [string]: Types.Finish } = {}
	for slot, color in colors do
		finishes[slot] = { color = color, material = materials[slot] }
	end
	return { name = name, finishes = finishes }
end

local function ceramic(name: string, color: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = color, material = "SmoothPlastic" },
			shade = SHADE,
		},
	}
end

-- Pots are paint, trunks wood, foliage the leaf slot (one green per plant).
local function potted(name: string, pot: string, leaf: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = pot, material = "SmoothPlastic" },
			wood = { color = "#5A4632", material = "Wood" },
			leaf = { color = leaf, material = "SmoothPlastic" },
		},
	}
end

-- Rugs: field colour (fabric, also the swatch disc) and a contrasting border (trim).
local function rugSwatch(name: string, field: string, border: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = field, material = "Carpet" },
			fabric = { color = field, material = "Carpet" },
			trim = { color = border, material = "Carpet" },
		},
	}
end

-- Prints: frame metal, a cream mat, and three flat colour blocks (ink1 circle, ink2 arch, ink3 bars).
-- A block set to the mat colour disappears, so the three prints also differ in composition.
local function printSwatch(name: string, frame: string, mat: string, ink1: string, ink2: string, ink3: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = mat, material = "SmoothPlastic" },
			metal = { color = frame, material = "Metal" },
			ink1 = { color = ink1, material = "SmoothPlastic" },
			ink2 = { color = ink2, material = "SmoothPlastic" },
			ink3 = { color = ink3, material = "SmoothPlastic" },
		},
	}
end

local function shelfSet(name: string, cover: string, accent: string, vase: string): Swatch
	return {
		name = name,
		finishes = {
			paint = { color = cover, material = "Fabric" },
			accent = { color = accent, material = "Fabric" },
			pages = { color = "#E6DDC8", material = "SmoothPlastic" },
			vase = { color = vase, material = "SmoothPlastic" },
		},
	}
end

local potSwatches = {
	potted("White", "#EDEAE2", "#3F6B34"),
	potted("Terracotta", "#B5654A", "#3F6B34"),
	potted("Charcoal", "#3A3B3E", "#3F6B34"),
}
local smallPots = {
	potted("White", "#EDEAE2", "#4F7A3B"),
	potted("Terracotta", "#B5654A", "#4F7A3B"),
}

local decorItems: { CatalogItem } = {
	{
		id = "floor_lamp_brass",
		category = "light",
		name = "Brass lamp",
		dated = true,
		parts = {
			{ piece = "stem_floor_brass" },
			{ piece = "shade_floor_drum", to = 1, socket = "ShadeSocket" },
		},
		swatches = { lamp("Brass", "#B5A642", "#B5A642") },
		light = { kind = "point", range = 12, brightness = 0.5, color = "#FFE2A8" },
	},
	{
		id = "floor_lamp_arc",
		category = "light",
		name = "Arc lamp",
		-- the arm and dome reach about 1 m to one side of the base, so the whole lamp spans x from
		-- -0.17 to 1.005 m around the base. The base sits at -0.4175 so the item origin is the centre
		-- of that span, and the footprint (centred on the origin) covers pole, arm and dome.
		footprint = { x = 1.18, z = 0.36 },
		parts = {
			{ piece = "base_arc", at = { x = -0.4175, y = 0, z = 0 } },
			{ piece = "stem_arc", to = 1, socket = "ArcSocket" },
			{ piece = "shade_arc_dome", to = 2, socket = "ShadeSocket" },
		},
		swatches = { lamp("Black", "#1C1C1E", "#2A2B2E"), lamp("Brass", "#C2A25B", "#E8E4DA") },
		light = { kind = "point", range = 12, brightness = 0.6, color = "#FFE2A8" },
	},
	{
		id = "table_lamp",
		category = "light",
		name = "Table lamp",
		mount = "surface",
		parts = {
			{ piece = "base_lamp_ceramic" },
			{ piece = "shade_table", to = 1, socket = "ShadeSocket" },
		},
		swatches = {
			ceramic("White", "#F2F0EA"),
			ceramic("Sage", "#8E9F7E"),
			ceramic("Terracotta", "#C0734F"),
		},
		light = { kind = "point", range = 9, brightness = 0.4, color = "#FFE2A8" },
	},
	{
		id = "wall_sconce",
		category = "light",
		name = "Wall sconce",
		mount = "wall",
		mountHeight = 1.7,
		parts = {
			{ piece = "sconce_bracket" },
			{ piece = "sconce_shade", to = 1, socket = "ShadeSocket" },
		},
		swatches = { lamp("Black", "#1C1C1E", "#2A2B2E"), lamp("Brass", "#C2A25B", "#E8E4DA") },
	},
	{
		id = "light_bar",
		category = "light",
		name = "Light bar",
		dated = true,
		mount = "wall",
		mountHeight = 1.84,
		parts = {
			{ piece = "bar_hollywood" },
			{ piece = "bar_bulbs", to = 1, socket = "BulbSocket" },
		},
		swatches = { lamp("Brass", "#B5A642", "#B5A642") },
	},
	-- Phase 6 task 3 and 11b: ceiling fixtures with the real ceiling-family pieces. Part offsets come
	-- from art/out/ceiling/items.json (item origin at the base, so the top meets the ceiling). Footprints are the fixture's own plan size; Grid keeps 0.3 m (fans 0.45 m) from walls.
	-- light.range is in studs (PointLight.Range), brightness is PointLight.Brightness.
	{
		id = "flush_brass",
		category = "light",
		name = "Flush mount",
		dated = true,
		mount = "ceiling",
		footprint = { x = 0.33, z = 0.33 },
		parts = {
			{ piece = "flush_canopy_brass", at = { x = 0.0, y = 0.0, z = 0.0 } },
			{ piece = "flush_bowl_frost", at = { x = 0.0, y = 0.016, z = 0.0 } },
		},
		swatches = { ceilingLamp("Brass", { metal = "#B5A642", glass = "#F2EAD3" }) },
		light = { kind = "point", range = 12, brightness = 0.5, color = "#FFE2A8" },
	},
	{
		id = "fan_oak_brass",
		category = "light",
		name = "Ceiling fan",
		dated = true,
		mount = "ceiling",
		footprint = { x = 1.32, z = 1.32 },
		fan = true,
		parts = {
			{ piece = "fan_motor_brass", at = { x = 0.0, y = 0.112, z = 0.0145 } },
			{ piece = "fan_blades_oak", at = { x = 0.0, y = 0.1075, z = 0.0345 } },
			{ piece = "fan_light_frost", at = { x = 0.0, y = 0.0, z = 0.0 } },
		},
		swatches = { ceilingLamp("Oak and brass", { metal = "#B5A642", wood = "#C98E4B", glass = "#F2EAD3" }) },
		light = { kind = "point", range = 12, brightness = 0.4, color = "#FFE2A8" },
	},
	{
		id = "flush_drum",
		category = "light",
		name = "Drum light",
		mount = "ceiling",
		footprint = { x = 0.4, z = 0.4 },
		parts = {
			{ piece = "drum_shade_fabric", at = { x = 0.0, y = 0.0, z = 0.0 } },
			{ piece = "drum_trim", at = { x = 0.0, y = 0.0, z = 0.0 } },
		},
		swatches = {
			ceilingLamp("White", { linen = "#EDE8DC", metal = "#E8E4DA" }),
			ceilingLamp("Black", { linen = "#2A2B2E", metal = "#1C1C1E" }),
		},
		light = { kind = "point", range = 14, brightness = 0.6, color = "#FFF3D6" },
	},
	{
		id = "pendant_glass",
		category = "light",
		name = "Pendant",
		mount = "ceiling",
		footprint = { x = 0.26, z = 0.26 },
		parts = {
			{ piece = "pendant_rod", at = { x = 0.0, y = 0.245, z = 0.0 } },
			{ piece = "pendant_globe_glass", at = { x = 0.0, y = 0.0, z = 0.0 } },
		},
		swatches = {
			ceilingLamp("Black", { metal = "#1C1C1E", glass = "#E9EEF0" }),
			ceilingLamp("Brass", { metal = "#C2A25B", glass = "#E9EEF0" }),
		},
		light = { kind = "point", range = 14, brightness = 0.6, color = "#FFF3D6" },
	},
	{
		id = "can_trim",
		category = "light",
		name = "Can light",
		mount = "ceiling",
		footprint = { x = 0.18, z = 0.18 },
		parts = {
			{ piece = "can_trim_ring", at = { x = 0.0, y = 0.0, z = 0.0 } },
			{ piece = "can_trim_lens", at = { x = 0.0, y = 0.01, z = 0.0 } },
		},
		swatches = { ceilingLamp("White", { paint = "#E8E4DA", glass = "#FFF3D6" }) },
		light = { kind = "spot", range = 12, brightness = 0.8, color = "#FFF3D6" },
	},
	{
		id = "chandelier_brass",
		category = "light",
		name = "Chandelier",
		dated = true,
		mount = "ceiling",
		footprint = { x = 0.7, z = 0.7 },
		parts = {
			{ piece = "chandelier_frame_brass", at = { x = 0.0, y = 0.0, z = 0.0284 } },
			{ piece = "chandelier_candles", at = { x = 0.0, y = 0.212, z = 0.0284 } },
			{ piece = "chandelier_tulips", at = { x = 0.0, y = 0.236, z = 0.0284 } },
		},
		swatches = { ceilingLamp("Brass", { metal = "#C2A25B", paint = "#EFE8D8", glass = "#F6EEDC" }) },
		light = { kind = "point", range = 12, brightness = 0.5, color = "#FFE2A8" },
	},
	{
		id = "plant_silk",
		category = "decor",
		name = "Silk plant",
		dated = true,
		parts = {
			{ piece = "pot_basket" },
			{ piece = "trunk_silk", to = 1, socket = "TrunkSocket" },
			{ piece = "leaves_silk", to = 1, socket = "LeafSocket" },
		},
		swatches = { potted("Wicker", "#A07A4E", "#4C7A3A") },
	},
	{
		id = "plant_fiddle",
		category = "decor",
		outdoor = "also",
		name = "Fiddle leaf",
		parts = {
			{ piece = "pot_floor_round" },
			{ piece = "trunk_fiddle", to = 1, socket = "TrunkSocket" },
			{ piece = "leaves_fiddle", to = 1, socket = "LeafSocket" },
		},
		swatches = potSwatches,
	},
	{
		id = "plant_snake",
		category = "decor",
		outdoor = "also",
		name = "Snake plant",
		parts = {
			{ piece = "pot_floor_round" },
			{ piece = "blades_snake", to = 1, socket = "BladeSocket" },
		},
		swatches = potSwatches,
	},
	{
		id = "plant_pothos",
		category = "decor",
		name = "Pothos",
		mount = "surface",
		parts = {
			{ piece = "pot_small" },
			{ piece = "leaves_pothos", to = 1, socket = "LeafSocket" },
		},
		swatches = smallPots,
	},
	{
		id = "plant_succulent",
		category = "decor",
		name = "Succulent",
		mount = "surface",
		parts = {
			{ piece = "pot_small" },
			{ piece = "leaves_succulent", to = 1, socket = "SucculentSocket" },
		},
		swatches = {
			potted("White", "#EDEAE2", "#7FA38A"),
			potted("Terracotta", "#B5654A", "#7FA38A"),
		},
	},
	{
		id = "rug_rect",
		category = "decor",
		name = "Area rug",
		mount = "rug",
		parts = {
			{ piece = "rug_border_rect" },
			{ piece = "rug_field_rect", to = 1, socket = "FieldSocket" },
		},
		swatches = {
			rugSwatch("Oatmeal", "#D8CBB0", "#9C8B6E"),
			rugSwatch("Rust", "#A8502F", "#E3D5B8"),
			rugSwatch("Sage", "#9AAA8C", "#5F7157"),
			rugSwatch("Navy", "#2F3E5C", "#E3D5B8"),
		},
	},
	{
		id = "rug_round",
		category = "decor",
		name = "Round rug",
		mount = "rug",
		parts = {
			{ piece = "rug_border_round" },
			{ piece = "rug_field_round", to = 1, socket = "FieldSocket" },
		},
		swatches = {
			rugSwatch("Oatmeal", "#D8CBB0", "#9C8B6E"),
			rugSwatch("Charcoal", "#45474B", "#B9B2A3"),
		},
	},
	{
		id = "print_brass",
		category = "decor",
		name = "Framed print",
		dated = true,
		mount = "wall",
		mountHeight = 1.25,
		parts = {
			{ piece = "frame_print_brass" },
			{ piece = "mat_print", to = 1, socket = "MatSocket" },
			{ piece = "ink_print_1", to = 2, socket = "Ink1Socket" },
			{ piece = "ink_print_2", to = 2, socket = "Ink2Socket" },
			{ piece = "ink_print_3", to = 2, socket = "Ink3Socket" },
		},
		swatches = { printSwatch("Brass", "#B5A642", "#EDE6D2", "#8E6B8A", "#3E7C7B", "#E8C98C") },
	},
	{
		id = "print_black",
		category = "decor",
		name = "Art print",
		mount = "wall",
		mountHeight = 1.25,
		parts = {
			{ piece = "frame_print_thin" },
			{ piece = "mat_print", to = 1, socket = "MatSocket" },
			{ piece = "ink_print_1", to = 2, socket = "Ink1Socket" },
			{ piece = "ink_print_2", to = 2, socket = "Ink2Socket" },
			{ piece = "ink_print_3", to = 2, socket = "Ink3Socket" },
		},
		swatches = {
			printSwatch("Sunset", "#1C1C1E", "#EDE6D2", "#C4683F", "#E3C79A", "#5E7A66"),
			printSwatch("Mustard", "#1C1C1E", "#EDE6D2", "#E9B44C", "#2E4057", "#8FA8A0"),
			printSwatch("Mono", "#1C1C1E", "#EDE6D2", "#1C1C1E", "#EDE6D2", "#B5543C"),
		},
	},
	{
		id = "books_vase",
		category = "decor",
		name = "Book decor",
		mount = "surface",
		parts = {
			{ piece = "books_main" },
			{ piece = "book_accent", to = 1, socket = "AccentSocket" },
			{ piece = "books_pages", to = 1, socket = "PagesSocket" },
			{ piece = "vase_neutral", to = 1, socket = "VaseSocket" },
		},
		swatches = {
			shelfSet("Stone", "#C9BFAA", "#3A3B3E", "#E8E2D4"),
			shelfSet("Clay", "#6B4A32", "#B9B2A3", "#B5654A"),
		},
	},
}
for _, item in decorItems do
	table.insert(items, item)
end

-- Phase 5 task 11b: bedroom, laundry, closet and door items. Start items are dated (the 1994 house
-- ships them; the player cannot buy them). The six panel doors are the sold ones. Pieces sit by `at`
-- (art/<family>/items.json), so there are no sockets.
local function fin(color: string, material: string): Types.Finish
	return { color = color, material = material }
end

local function bedSwatch(name: string, spread: string): Swatch
	return {
		name = name,
		finishes = { fabric = fin(spread, "Fabric"), wood = fin("#C98E4B", "Wood"), linen = fin("#EFE8D8", "Fabric") },
	}
end

local bedSwatches = {
	bedSwatch("Floral rose", "#C99A9A"),
	bedSwatch("Hunter green", "#2F5A40"),
	bedSwatch("Mauve", "#B79AA0"),
}

local function chestSwatch(name: string, wood: string, material: string): Swatch
	return { name = name, finishes = { wood = fin(wood, material), metal = fin("#C9A13A", "Metal") } }
end

local chestSwatches = {
	chestSwatch("Honey oak", "#C98E4B", "Wood"),
	chestSwatch("Whitewash", "#EDE6D6", "SmoothPlastic"),
	chestSwatch("Walnut", "#6B4528", "Wood"),
}

local function laundrySwatch(name: string, body: string, trim: string): Swatch
	return {
		name = name,
		finishes = {
			paint = fin(body, "SmoothPlastic"),
			metal = fin(trim, "Metal"),
			glass = fin("#2A2F33", "SmoothPlastic"),
		},
	}
end

local laundrySwatches = {
	laundrySwatch("Almond", "#E8DEC8", "#D9CFB8"),
	laundrySwatch("White", "#EFEEEA", "#D8D8D4"),
	laundrySwatch("Bisque", "#D8C7A5", "#C4B491"),
}

local wireSwatches = {
	{ name = "White wire", finishes = { paint = fin("#F2F0EA", "SmoothPlastic"), steel = fin("#C9CCCE", "Metal") } },
}

-- The door slab takes the wood slot, so white is a swatch with the wood set to white.
local doorSwatches = {
	chestSwatch("Honey oak", "#C98E4B", "Wood"),
	chestSwatch("White", "#EDEAE0", "SmoothPlastic"),
}

local phase5Items: { CatalogItem } = {
	{
		id = "bed_queen_oak",
		-- decorTop: mattress between the bed end and the pillows.
		decorTop = { cx = 0, cz = -0.215, sx = 1.56, sz = 1.57, y = 0.668 },
		category = "bedroom",
		name = "Queen bed",
		dated = true,
		footprint = { x = 1.754, z = 2.204 },
		parts = {
			{ piece = "bed_head_queen", at = { x = 0, y = 0, z = 1.06 } },
			{ piece = "bed_foot_queen", at = { x = 0, y = 0, z = -1.06 } },
			{ piece = "bed_rails_queen", at = { x = 0, y = 0.2, z = 0 } },
			{ piece = "bed_bedding_queen", at = { x = 0, y = 0.28, z = -0.0025 } },
			{ piece = "bed_pillow", at = { x = -0.37, y = 0.605, z = 0.83 } },
			{ piece = "bed_pillow", at = { x = 0.37, y = 0.605, z = 0.83 } },
		},
		swatches = bedSwatches,
	},
	{
		id = "bed_twin_oak",
		-- decorTop: mattress between the bed end and the pillows.
		decorTop = { cx = 0, cz = -0.215, sx = 1.03, sz = 1.57, y = 0.668 },
		category = "bedroom",
		name = "Twin bed",
		dated = true,
		footprint = { x = 1.224, z = 2.204 },
		parts = {
			{ piece = "bed_head_twin", at = { x = 0, y = 0, z = 1.06 } },
			{ piece = "bed_foot_twin", at = { x = 0, y = 0, z = -1.06 } },
			{ piece = "bed_rails_twin", at = { x = 0, y = 0.2, z = 0 } },
			{ piece = "bed_bedding_twin", at = { x = 0, y = 0.28, z = -0.0025 } },
			{ piece = "bed_pillow", at = { x = 0, y = 0.605, z = 0.83 } },
		},
		swatches = bedSwatches,
	},
	{
		id = "dresser_6_oak",
		category = "bedroom",
		name = "Dresser",
		dated = true,
		parts = {
			{ piece = "dresser_case", at = { x = 0, y = 0, z = 0.005 } },
			{ piece = "dresser_drawers", at = { x = 0, y = 0.085, z = -0.2445 } },
			{ piece = "dresser_pulls", at = { x = 0, y = 0.194, z = -0.2745 } },
		},
		swatches = chestSwatches,
	},
	{
		id = "nightstand_oak",
		category = "bedroom",
		name = "Nightstand",
		dated = true,
		hostsDecor = true,
		parts = {
			{ piece = "night_case", at = { x = 0, y = 0, z = 0 } },
			{ piece = "night_drawer", at = { x = 0, y = 0.4125, z = -0.1775 } },
			{ piece = "night_pull", at = { x = 0, y = 0.469, z = -0.207 } },
		},
		swatches = chestSwatches,
	},
	{
		id = "washer_almond",
		category = "laundry",
		name = "Washer",
		dated = true,
		parts = {
			{ piece = "laundry_cabinet", at = { x = 0, y = 0, z = 0 } },
			{ piece = "washer_console", at = { x = 0, y = 0.92, z = 0.3 } },
			{ piece = "washer_lid", at = { x = 0, y = 0.92, z = -0.07 } },
			{ piece = "washer_dials", at = { x = 0, y = 0.965, z = 0.255 } },
		},
		swatches = laundrySwatches,
	},
	{
		id = "dryer_almond",
		category = "laundry",
		name = "Dryer",
		dated = true,
		parts = {
			{ piece = "laundry_cabinet", at = { x = 0, y = 0, z = 0 } },
			{ piece = "dryer_console", at = { x = 0, y = 0.92, z = 0.3 } },
			{ piece = "dryer_door", at = { x = 0, y = 0.2, z = -0.3665 } },
			{ piece = "dryer_window", at = { x = 0, y = 0.285, z = -0.398 } },
			{ piece = "dryer_dials", at = { x = 0, y = 0.953, z = 0.248 } },
		},
		swatches = laundrySwatches,
	},
	{
		id = "closet_shelf_rod",
		category = "closet",
		name = "Closet shelf",
		dated = true,
		mount = "wall",
		mountHeight = 1.52,
		parts = {
			{ piece = "closet_wire_shelf", at = { x = 0, y = 0, z = 0 } },
			{ piece = "closet_rod", at = { x = 0, y = 0, z = 0 } },
		},
		swatches = wireSwatches,
	},
	{
		id = "door_hollow_075",
		category = "door",
		name = "Hollow door",
		dated = true,
		mount = "doorway",
		doorKind = "hinged",
		footprint = { x = 0.65, z = 0.1847 },
		parts = {
			{ piece = "door_hollow_w075", at = { x = 0, y = 0.01, z = 0 } },
			{ piece = "door_hinges_brass", at = { x = -0.305, y = 0.215, z = -0.027 } },
			{ piece = "door_knob_brass", at = { x = 0.26, y = 0.878, z = 0 } },
		},
		swatches = doorSwatches,
	},
	{
		id = "door_sixpanel_075",
		category = "door",
		name = "Six panel",
		mount = "doorway",
		doorKind = "hinged",
		footprint = { x = 0.65, z = 0.1847 },
		parts = {
			{ piece = "door_sixpanel_w075", at = { x = 0, y = 0.01, z = 0 } },
			{ piece = "door_hinges_brass", at = { x = -0.305, y = 0.215, z = -0.027 } },
			{ piece = "door_knob_brass", at = { x = 0.26, y = 0.878, z = 0 } },
		},
		swatches = doorSwatches,
	},
	{
		id = "door_hollow_09",
		category = "door",
		name = "Hollow door",
		dated = true,
		mount = "doorway",
		doorKind = "hinged",
		footprint = { x = 0.8, z = 0.1847 },
		parts = {
			{ piece = "door_hollow_w09", at = { x = 0, y = 0.01, z = 0 } },
			{ piece = "door_hinges_brass", at = { x = -0.38, y = 0.215, z = -0.027 } },
			{ piece = "door_knob_brass", at = { x = 0.335, y = 0.878, z = 0 } },
		},
		swatches = doorSwatches,
	},
	{
		id = "door_sixpanel_09",
		category = "door",
		name = "Six panel",
		mount = "doorway",
		doorKind = "hinged",
		footprint = { x = 0.8, z = 0.1847 },
		parts = {
			{ piece = "door_sixpanel_w09", at = { x = 0, y = 0.01, z = 0 } },
			{ piece = "door_hinges_brass", at = { x = -0.38, y = 0.215, z = -0.027 } },
			{ piece = "door_knob_brass", at = { x = 0.335, y = 0.878, z = 0 } },
		},
		swatches = doorSwatches,
	},
}
for _, item in phase5Items do
	table.insert(items, item)
end

-- Phase 4 task 17: counter top finishes. Only the stone slot is read from a top swatch. Colours
-- and materials match the shared palette's stone finishes.
local function topFinish(name: string, color: string, material: string): Swatch
	return { name = name, finishes = { stone = { color = color, material = material } } }
end

local topSwatches: { Swatch } = {
	topFinish("White quartz", "#F4F4F2", "Marble"),
	topFinish("Grey quartz", "#8A8A86", "Slate"),
	topFinish("Black granite", "#3A3A3A", "Granite"),
	topFinish("Butcher block", "#C9A06B", "Wood"),
}
local TOPPED = {
	cab_base60_shaker = true,
	cab_base90_shaker = true,
	cab_base60_slab = true,
	cab_sink90_shaker = true,
	dishwasher_steel = true,
	vanity90_shaker = true,
	vanity60_float = true,
}
for _, item in items do
	if TOPPED[item.id] then
		item.topSwatches = topSwatches
	end
end

table.move(require("./CatalogB1"), 1, #require("./CatalogB1"), #items + 1, items) -- furniture batch 1
local b2 = require("./CatalogB2")
table.move(b2, 1, #b2, #items + 1, items) -- furniture batch 2
local b3 = require("./CatalogB3")
table.move(b3, 1, #b3, #items + 1, items) -- furniture batch 3
local b4 = require("./CatalogB4")
table.move(b4, 1, #b4, #items + 1, items) -- furniture batch 4

local byId: { [string]: CatalogItem } = {}
for _, item in items do
	byId[item.id] = item
end

return deepFreeze({
	items = items,
	byId = byId,
})
