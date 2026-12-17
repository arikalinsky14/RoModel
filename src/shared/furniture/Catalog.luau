--!strict
-- Phase 1 catalog: four kitchen base cabinets. Prices come from the pieces.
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
		},
	}
end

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

local byId: { [string]: CatalogItem } = {}
for _, item in items do
	byId[item.id] = item
end

return deepFreeze({
	items = items,
	byId = byId,
})
