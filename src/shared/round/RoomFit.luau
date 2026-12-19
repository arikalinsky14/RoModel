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
-- Phase 7: an outdoor room (the deck) takes the patio category and items flagged outdoor (`outdoor`,
-- CatalogItem.outdoor); patio items ("only") fit nowhere indoors, and other items never fit the deck.
function RoomFit.fits(category: Types.Category, room: Types.RoomRect, outdoor: ("only" | "also")?): boolean
	if room.outdoor == true then
		return category == "deck" or outdoor ~= nil
	end
	if outdoor == "only" then
		return false
	end
	if category == "light" or category == "decor" or category == "door" then
		return true
	end
	return not RoomFit.lightRoom(room) and room.category == category
end

return RoomFit
