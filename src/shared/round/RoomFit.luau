--!strict
-- Which catalog categories belong in a room (phase 4 task 19). Shared by the bot planner (what to
-- buy for a room) and the bot voter (how well a house is furnished). No Roblox globals.

local Types = require("../Types")

local RoomFit = {}

-- Rooms with no furnishing category (nil or decor) only take decor and lights. Decided by category
-- alone: a hall that carries a category (the bath hall, "bath") takes that category's items.
function RoomFit.lightRoom(room: Types.RoomRect): boolean
	return room.category == nil or room.category == "decor"
end

-- True when an item of this category fits the room: its own category, or light, decor and doors
-- anywhere (a door stands in a doorway between rooms, so it fits whichever room is looked at).
function RoomFit.fits(category: Types.Category, room: Types.RoomRect): boolean
	if category == "light" or category == "decor" or category == "door" then
		return true
	end
	return not RoomFit.lightRoom(room) and room.category == category
end

return RoomFit
