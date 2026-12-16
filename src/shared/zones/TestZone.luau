--!strict
-- The phase 2 test zone: a kitchen and a dining room joined by a 0.9 m doorway.
-- Zone-local meters, (0, 0) at the kitchen's inner minimum corner. Geometry only; content
-- (starting items, damage) is added by a later task.
-- Each wall is an inner-face segment with a normal pointing away from its owning room.

local Types = require("../Types")
local Freeze = require("../furniture/Freeze")

local KITCHEN_W = 5.4
local DEPTH = 4.2
local DINING_X = 5.55
local DINING_W = 4.2
local DOOR_LO = 1.65
local DOOR_HI = 2.55

local zone: Types.ZoneDef = {
	id = "test2",
	size = { x = DINING_X + DINING_W, z = DEPTH },
	rooms = {
		{ id = "kitchen", name = "Kitchen", min = { x = 0, z = 0 }, size = { x = KITCHEN_W, z = DEPTH } },
		{ id = "dining", name = "Dining", min = { x = DINING_X, z = 0 }, size = { x = DINING_W, z = DEPTH } },
	},
	wallHeight = 2.4,
	wallThickness = 0.12,
	interiorThickness = 0.15,
	stubHeight = 0.45,
	walls = {
		{
			id = "K_S",
			a = { x = 0, z = 0 },
			b = { x = KITCHEN_W, z = 0 },
			normal = { x = 0, z = -1 },
			room = "kitchen",
		},
		{
			id = "K_N",
			a = { x = 0, z = DEPTH },
			b = { x = KITCHEN_W, z = DEPTH },
			normal = { x = 0, z = 1 },
			room = "kitchen",
		},
		{ id = "K_W", a = { x = 0, z = 0 }, b = { x = 0, z = DEPTH }, normal = { x = -1, z = 0 }, room = "kitchen" },
		{
			id = "D_S",
			a = { x = DINING_X, z = 0 },
			b = { x = DINING_X + DINING_W, z = 0 },
			normal = { x = 0, z = -1 },
			room = "dining",
		},
		{
			id = "D_N",
			a = { x = DINING_X, z = DEPTH },
			b = { x = DINING_X + DINING_W, z = DEPTH },
			normal = { x = 0, z = 1 },
			room = "dining",
		},
		{
			id = "D_E",
			a = { x = DINING_X + DINING_W, z = 0 },
			b = { x = DINING_X + DINING_W, z = DEPTH },
			normal = { x = 1, z = 0 },
			room = "dining",
		},
		{
			id = "KD_1",
			a = { x = KITCHEN_W, z = 0 },
			b = { x = KITCHEN_W, z = DOOR_LO },
			normal = { x = 1, z = 0 },
			room = "kitchen",
			interior = true,
		},
		{
			id = "KD_2",
			a = { x = KITCHEN_W, z = DOOR_HI },
			b = { x = KITCHEN_W, z = DEPTH },
			normal = { x = 1, z = 0 },
			room = "kitchen",
			interior = true,
		},
	},
}

return Freeze(zone)
