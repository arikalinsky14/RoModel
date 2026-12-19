--!strict
-- Pure argument checks for the house remotes. Every argument comes from a client, so each
-- check rejects wrong types, NaN and infinity. HouseState does the deeper validation (item
-- exists, swatch in range, overlap); this only gates shape and size before any state work.

local Grid = require("../placement/Grid")

local MAX_STRING = 64
local MAX_WALL = 32
local MAX_CELL = 1023 -- the house grid is far smaller; this only bounds what a client may send

local TIERS: { [string]: boolean } = {
	keep = true,
	clean = true,
	repaint = true,
	refinish = true,
	reface = true,
	replace = true,
	remove = true,
}

local ArgCheck = {}

ArgCheck.MAX_STRING = MAX_STRING

-- A non-empty string of at most 64 characters (ids, item ids, options).
function ArgCheck.id(v: any): boolean
	return type(v) == "string" and #v >= 1 and #v <= MAX_STRING
end

-- nil, or a non-empty string of at most 64 characters.
function ArgCheck.option(v: any): boolean
	return v == nil or ArgCheck.id(v)
end

-- nil, or a wall id string of at most 32 characters: a run id, an exterior wall id or a doorway id
-- (a door item names its doorway here, "d_..."), never a virtual `run/face/room/cell` id; the
-- state rejects those, not this length limit.
function ArgCheck.wall(v: any): boolean
	return v == nil or (type(v) == "string" and #v >= 1 and #v <= MAX_WALL)
end

-- nil, "a" or "b": the face of a run a wall mount hangs on (nil for exterior walls).
function ArgCheck.face(v: any): boolean
	return v == nil or v == "a" or v == "b"
end

-- nil, or the id of the item decor sits on (same shape as any id).
function ArgCheck.surface(v: any): boolean
	return v == nil or ArgCheck.id(v)
end

function ArgCheck.tier(v: any): boolean
	return type(v) == "string" and TIERS[v] == true
end

function ArgCheck.swatch(v: any): boolean
	return Grid.isInt(v) and v >= 1 and v <= 1000
end

-- nil, or an integer index into the item's topSwatches (HouseState checks the item's own range).
function ArgCheck.topSwatch(v: any): boolean
	return v == nil or (Grid.isInt(v) and v >= 1 and v <= 1000)
end

function ArgCheck.place(
	itemId: any,
	swatch: any,
	cellX: any,
	cellZ: any,
	rot: any,
	wall: any,
	face: any,
	surface: any,
	topSwatch: any
): boolean
	return ArgCheck.id(itemId)
		and ArgCheck.swatch(swatch)
		and Grid.validArgs(cellX, cellZ, rot)
		and ArgCheck.wall(wall)
		and ArgCheck.face(face)
		and (face == nil or wall ~= nil)
		and ArgCheck.surface(surface)
		and ArgCheck.topSwatch(topSwatch)
end

function ArgCheck.move(id: any, cellX: any, cellZ: any, rot: any, wall: any, face: any, surface: any): boolean
	return ArgCheck.id(id)
		and Grid.validArgs(cellX, cellZ, rot)
		and ArgCheck.wall(wall)
		and ArgCheck.face(face)
		and (face == nil or wall ~= nil)
		and ArgCheck.surface(surface)
end

function ArgCheck.remove(id: any): boolean
	return ArgCheck.id(id)
end

function ArgCheck.renovate(targetId: any, tier: any, option: any): boolean
	return ArgCheck.id(targetId) and ArgCheck.tier(tier) and ArgCheck.option(option)
end

ArgCheck.MAX_MANY = 32

-- RenovateMany(targets, tier, option): a plain array of 1 to 32 distinct valid ids. A dictionary,
-- a hole, a non-string, a duplicate or more than 32 entries is refused before any state work.
function ArgCheck.renovateMany(targets: any, tier: any, option: any): boolean
	if type(targets) ~= "table" or not ArgCheck.tier(tier) or not ArgCheck.option(option) then
		return false
	end
	local count = 0
	for k in targets do
		if type(k) ~= "number" then
			return false
		end
		count += 1
		if count > ArgCheck.MAX_MANY then
			return false
		end
	end
	if count == 0 then
		return false
	end
	local seen: { [string]: boolean } = {}
	for i = 1, count do
		local id = targets[i]
		if not ArgCheck.id(id) or seen[id] then
			return false
		end
		seen[id] = true
	end
	return true
end

function ArgCheck.replace(
	oldId: any,
	itemId: any,
	swatch: any,
	cellX: any,
	cellZ: any,
	rot: any,
	wall: any,
	face: any,
	surface: any,
	topSwatch: any
): boolean
	return ArgCheck.id(oldId) and ArgCheck.place(itemId, swatch, cellX, cellZ, rot, wall, face, surface, topSwatch)
end

-- A grid cell index or offset: an integer from 0 to MAX_CELL.
local function cellIndex(v: any): boolean
	return Grid.isInt(v) and v >= 0 and v <= MAX_CELL
end

-- A wall id (run or doorway): a non-empty string of at most 32 characters.
local function wallId(v: any): boolean
	return type(v) == "string" and ArgCheck.wall(v)
end

-- EditWall(action, ...): the action name, then exactly its arguments (extra arguments are refused).
--   remove(runId) | add(ax, az, bx, bz) | door(runId, at) | close(doorId) | move(runId, ax, az, bx, bz)
-- `extra` is the count of arguments past the fifth the remote received (select("#", ...)).
function ArgCheck.editWall(action: any, p1: any, p2: any, p3: any, p4: any, p5: any, extra: number?): boolean
	if extra ~= nil and extra > 0 then
		return false
	end
	if action == "remove" or action == "close" then
		return wallId(p1) and p2 == nil and p3 == nil and p4 == nil and p5 == nil
	elseif action == "add" then
		return cellIndex(p1) and cellIndex(p2) and cellIndex(p3) and cellIndex(p4) and p5 == nil
	elseif action == "door" then
		return wallId(p1) and cellIndex(p2) and p3 == nil and p4 == nil and p5 == nil
	elseif action == "move" then
		return wallId(p1) and cellIndex(p2) and cellIndex(p3) and cellIndex(p4) and cellIndex(p5)
	end
	return false
end

return ArgCheck
