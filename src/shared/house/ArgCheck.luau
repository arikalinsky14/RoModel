--!strict
-- Pure argument checks for the house remotes. Every argument comes from a client, so each
-- check rejects wrong types, NaN and infinity. HouseState does the deeper validation (item
-- exists, swatch in range, overlap); this only gates shape and size before any state work.

local Grid = require("../placement/Grid")

local MAX_STRING = 64
local MAX_WALL = 32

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

-- nil, or a wall id string of at most 32 characters: a run id or an exterior wall id (never a
-- virtual `run/face/room/cell` id, which is longer than any real id and rejected by the state).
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

return ArgCheck
