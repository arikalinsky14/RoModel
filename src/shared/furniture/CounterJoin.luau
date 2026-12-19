--!strict
-- Phase 4 decision 10: counters that join. Pure: no Roblox globals.
-- Base units placed side by side on one wall (gap 0 to 0.15 m between bodies) get one continuous
-- top: each top stretches half the gap towards its neighbour, so the tops meet at the gap midpoint.
-- Purely visual. It is computed from placements on the server and the client and never stored.
--
-- A counter is a floor item in the kitchen or bath category whose top piece (kind "top", from the
-- cabinet, kitchen or bath families, so a cooktop never counts) spans the item's width, on a base
-- unit (a frame or a body piece, or any item with topSwatches). Sink bases, dishwashers and
-- vanities count; tables (other categories, legs) do not.
--
-- Two neighbours join when they share a wall and rotation, their top heights agree within 1 cm,
-- their front faces agree within 1 cm, and the gap between bodies is 0 <= gap <= 0.15 m. A gap of
-- exactly 0 counts as joined with no extension (reported for future seam hiding). Different top
-- colours still extend: the seam sits at the midpoint.
--
-- A floor item whose footprint intersects the gap blocks the join (the safer option: the top
-- never hangs over something standing in the gap). Wall cabinets and decor do not block.
--
-- Out of scope: corner (L) joins between two walls. Only items on one wall line join.

local Types = require("../Types")
local Grid = require("../placement/Grid")
local Pieces = require("./Pieces")
local Catalog = require("./Catalog")
local Recipe = require("./Recipe")

type Vec2 = Types.Vec2
type Placement = Types.Placement

-- What the join reads about an item. top is nil for anything that is not a counter.
export type ItemInfo = {
	footprint: Vec2,
	mount: Types.Mount,
	top: { width: number, y: number }?,
}
export type InfoOf = (itemId: string) -> ItemInfo?
-- Metres the top stretches on each side (item-local left is -x, right is +x). joined flags are
-- true even when the extension is 0 (touching).
export type Extension = { left: number, right: number, joinedLeft: boolean, joinedRight: boolean }

local MAX_GAP = 0.15
local TOL = 1e-6
local HEIGHT_TOL = 0.01
local WIDTH_TOL = 0.01
local FRONT_TOL = 0.01
local TOP_FAMILIES = { cabinet = true, kitchen = true, bath = true }
local BASE_KINDS = { frame = true, body = true }

local CounterJoin = {}

-- Index of the counter top piece among resolved parts: the highest top piece of a top family.
function CounterJoin.topPartIndex(parts: { Types.ResolvedPart }): number?
	local best: number? = nil
	local bestY = -math.huge
	for i, part in parts do
		local def = Pieces.byId[part.piece]
		if def ~= nil and def.kind == "top" and TOP_FAMILIES[def.family] == true then
			local y = part.offset.y + part.size.y
			if y > bestY then
				best, bestY = i, y
			end
		end
	end
	return best
end

-- Default item data from the catalog and recipes.
function CounterJoin.itemInfo(itemId: string): ItemInfo?
	local item = Catalog.byId[itemId]
	local r = Recipe.resolved(itemId)
	if item == nil or r == nil then
		return nil
	end
	local mount: Types.Mount = item.mount or "floor"
	local info: ItemInfo = { footprint = r.footprint, mount = mount, top = nil }
	if mount ~= "floor" or (item.category ~= "kitchen" and item.category ~= "bath") then
		return info
	end
	local idx = CounterJoin.topPartIndex(r.parts)
	if idx == nil then
		return info
	end
	local base = item.topSwatches ~= nil
	for _, rp in item.parts do
		local def = Pieces.byId[rp.piece]
		if def ~= nil and BASE_KINDS[def.kind] then
			base = true
		end
	end
	local top = r.parts[idx]
	if base and top.size.x >= r.footprint.x - WIDTH_TOL then
		info.top = { width = top.size.x, y = top.offset.y + top.size.y }
	end
	return info
end

type Entry = {
	p: Placement,
	info: ItemInfo,
	centre: Vec2,
	lo: number,
	hi: number,
	front: number,
	topY: number,
}

local function dot(v: Vec2, a: Vec2): number
	return v.x * a.x + v.z * a.z
end

function CounterJoin.compute(zone: Grid.WallGeo, placements: { Placement }, infoOf: InfoOf?): { [string]: Extension }
	local lookup: InfoOf = infoOf or CounterJoin.itemInfo
	local infos: { [string]: ItemInfo? } = {}
	local function info(itemId: string): ItemInfo?
		if infos[itemId] == nil then
			infos[itemId] = lookup(itemId) or false :: any
		end
		return infos[itemId] or nil
	end

	local groups: { [string]: { Entry } } = {}
	for _, p in placements do
		local it = info(p.itemId)
		if p.wall ~= nil and it ~= nil and it.top ~= nil and it.mount == "floor" and p.surface == nil then
			local c = Grid.center(p, it.footprint, zone)
			-- the virtual wall id, so a ghost (virtual id) and a stored item (run + face) share a
			-- key and stretches of one run in different rooms stay apart
			local vw = Grid.wallFor(zone, p)
			if c ~= nil and vw ~= nil then
				local axis = Grid.rotate({ x = 1, z = 0 }, p.rot)
				local fwd = Grid.rotate({ x = 0, z = 1 }, p.rot)
				local along = dot(c, axis)
				local key = vw.id .. "|" .. tostring(p.rot)
				local list = groups[key] or {}
				groups[key] = list
				table.insert(list, {
					p = p,
					info = it,
					centre = c,
					lo = along - it.footprint.x / 2,
					hi = along + it.footprint.x / 2,
					front = dot(c, fwd) - it.footprint.z / 2,
					topY = it.top.y,
				})
			end
		end
	end

	local out: { [string]: Extension } = {}
	local function entryFor(id: string): Extension
		local e = out[id]
		if e == nil then
			e = { left = 0, right = 0, joinedLeft = false, joinedRight = false }
			out[id] = e
		end
		return e
	end

	-- True when a floor item other than a or b stands in the gap strip between them.
	local function blocked(a: Entry, b: Entry, gap: number): boolean
		local axis = Grid.rotate({ x = 1, z = 0 }, a.p.rot)
		local off = a.info.footprint.x / 2 + gap / 2
		local mid = { x = a.centre.x + axis.x * off, z = a.centre.z + axis.z * off }
		local strip = Grid.corners(mid, { x = gap, z = a.info.footprint.z }, a.p.rot)
		for _, o in placements do
			if o.id ~= a.p.id and o.id ~= b.p.id then
				local oi = info(o.itemId)
				if oi ~= nil and oi.mount == "floor" and o.surface == nil then
					local oc = Grid.center(o, oi.footprint, zone) or Grid.cellCenter(o.cellX, o.cellZ)
					if Grid.overlaps(strip, Grid.corners(oc, oi.footprint, o.rot)) then
						return true
					end
				end
			end
		end
		return false
	end

	for _, list in groups do
		table.sort(list, function(x: Entry, y: Entry): boolean
			if x.lo ~= y.lo then
				return x.lo < y.lo
			end
			return x.p.id < y.p.id
		end)
		for i = 1, #list - 1 do
			local a, b = list[i], list[i + 1]
			local gap = b.lo - a.hi
			if
				gap >= -TOL
				and gap <= MAX_GAP + TOL
				and math.abs(a.topY - b.topY) <= HEIGHT_TOL
				and math.abs(a.front - b.front) <= FRONT_TOL
			then
				local g = math.max(gap, 0)
				if g <= TOL or not blocked(a, b, g) then
					local half = if g <= TOL then 0 else g / 2
					local ea, eb = entryFor(a.p.id), entryFor(b.p.id)
					ea.right, ea.joinedRight = half, true
					eb.left, eb.joinedLeft = half, true
				end
			end
		end
	end
	return out
end

-- Stable string for comparing extensions (nil or a zero extension gives "").
function CounterJoin.key(ext: Extension?): string
	if ext == nil or (ext.left <= TOL and ext.right <= TOL) then
		return ""
	end
	return string.format("%.4f|%.4f", ext.left, ext.right)
end

return CounterJoin
