--!strict
-- Scope questions on a zone view (phase 5 tasks 4a and 4b). Pure. A view's `scopeRooms` lists the
-- rooms its scope may touch. Every helper fails closed: a zone without `scopeRooms`, an unknown
-- room, an unknown surface or an item that stands nowhere is out of scope. HouseState refuses
-- out of scope work with these; bots use them to stay inside the scope.

local Types = require("../Types")
local Grid = require("../placement/Grid")
local Recipe = require("../furniture/Recipe")

local Scope = {}

local sets: { [any]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

local function setOf(zone: Types.ZoneDef): { [string]: boolean }?
	local list = zone.scopeRooms
	if list == nil then
		return nil
	end
	local cached = sets[list]
	if cached == nil then
		cached = {}
		for _, id in list do
			cached[id] = true
		end
		sets[list] = cached
	end
	return cached
end

function Scope.hasRoom(zone: Types.ZoneDef, roomId: string): boolean
	local set = setOf(zone)
	return set ~= nil and set[roomId] == true
end

-- The room rects of the scope's rooms.
function Scope.rooms(zone: Types.ZoneDef): { Types.RoomRect }
	local out: { Types.RoomRect } = {}
	for _, r in zone.rooms do
		if Scope.hasRoom(zone, r.id) then
			table.insert(out, r)
		end
	end
	return out
end

-- True for a surface that belongs to a scope room (a surface the view knows nothing about is out).
function Scope.hasSurface(zone: Types.ZoneDef, surfaceId: string): boolean
	local info = if zone.surfaceInfo then zone.surfaceInfo[surfaceId] else nil
	return info ~= nil and Scope.hasRoom(zone, info.room)
end

-- The room an item stands in: a wall mount's wall face room (the room the face looks into), free
-- items and decor by their cell (decor stays on its host's top, so that is the host's room).
function Scope.itemRoom(zone: Types.ZoneDef, p: Types.Placement): string?
	local fp = Recipe.footprintOf(p.itemId)
	if fp == nil then
		return nil
	end
	if p.wall ~= nil then
		local doorway = Grid.doorwayOf(zone, p)
		if doorway ~= nil then
			-- a door item stands between two rooms: the one in scope when there is one
			for _, id in doorway.rooms do
				if Scope.hasRoom(zone, id) then
					return id
				end
			end
			return doorway.rooms[1]
		end
		local w = Grid.wallFor(zone, p)
		return if w then w.room else nil
	end
	local room = Grid.roomAt(zone, Grid.cellCenter(p.cellX, p.cellZ))
	return if room then room.id else nil
end

function Scope.hasItem(zone: Types.ZoneDef, p: Types.Placement): boolean
	local room = Scope.itemRoom(zone, p)
	return room ~= nil and Scope.hasRoom(zone, room)
end

return Scope
