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

local byId: { [string]: CatalogItem } = {}
for _, item in items do
	byId[item.id] = item
end

return deepFreeze({
	items = items,
	byId = byId,
})
