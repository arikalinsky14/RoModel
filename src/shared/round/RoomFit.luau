--!strict
-- Which catalog categories belong in a room (phase 4 task 19). Shared by the bot planner (what to
-- buy for a room) and the bot voter (how well a house is furnished). No Roblox globals.

local Types = require("../Types")

local RoomFit = {}

-- Entry and hall rooms, and rooms with no furnishing category, only take decor and lights.
function RoomFit.lightRoom(room: Types.RoomRect): boolean
	return room.id == "entry" or room.id == "hall" or room.category == nil or room.category == "decor"
end

-- True when an item of this category fits the room: its own category, or light and decor anywhere.
function RoomFit.fits(category: Types.Category, room: Types.RoomRect): boolean
	if category == "light" or category == "decor" then
		return true
	end
	return not RoomFit.lightRoom(room) and room.category == category
end

return RoomFit
