--!strict
-- The phase 1 test room. Room-local meters, (0, 0) at the inner floor's minimum corner.
-- Each wall is an inner-face segment with a normal pointing away from the room centre.

local Types = require("../Types")
local Freeze = require("../furniture/Freeze")

local WIDTH = 5.4
local DEPTH = 4.2

local room: Types.RoomDef = {
	id = "test",
	size = { x = WIDTH, z = DEPTH },
	wallHeight = 2.4,
	wallThickness = 0.12,
	stubHeight = 0.45,
	walls = {
		{ id = "S", a = { x = 0, z = 0 }, b = { x = WIDTH, z = 0 }, normal = { x = 0, z = -1 } },
		{ id = "N", a = { x = 0, z = DEPTH }, b = { x = WIDTH, z = DEPTH }, normal = { x = 0, z = 1 } },
		{ id = "W", a = { x = 0, z = 0 }, b = { x = 0, z = DEPTH }, normal = { x = -1, z = 0 } },
		{ id = "E", a = { x = WIDTH, z = 0 }, b = { x = WIDTH, z = DEPTH }, normal = { x = 1, z = 0 } },
	},
}

return Freeze(room)
