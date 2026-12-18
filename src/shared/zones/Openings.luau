--!strict
-- Pure geometry for window and door openings in exterior walls. Meters. Wall-local "along"
-- runs from the wall's a end toward b, so an opening's span is along +- width / 2.

local Types = require("../Types")

type Vec2 = Types.Vec2
type Opening = Types.Opening

local EPS = 1e-6
local MIN_PIER = 0.05 -- wall left between two openings, meters

-- How far in front of a door the floor stays clear (the swing), and how deep a window's
-- keep-clear strip is (items that touch the wall; free items farther out are fine).
local DOOR_DEPTH = 0.8
local WINDOW_DEPTH = 0.1

export type Piece = { x0: number, x1: number, y0: number, y1: number }

local Openings = {}

Openings.DOOR_DEPTH = DOOR_DEPTH
Openings.WINDOW_DEPTH = WINDOW_DEPTH

function Openings.head(o: Opening): number
	return o.sill + o.height
end

function Openings.sorted(list: { Opening }?): { Opening }
	local out: { Opening } = {}
	for _, o in list or {} do
		table.insert(out, o)
	end
	table.sort(out, function(a: Opening, b: Opening): boolean
		return a.along < b.along
	end)
	return out
end

-- The wall as solid rectangles around its openings, in wall-local metres: x along the wall from
-- the a end (the part runs from -extA to length + extB), y up from the floor, clipped to
-- [0, height]. Openings are assumed valid (see HouseCheck). An opening whose sill is at or above
-- `height` leaves the wall whole there.
function Openings.pieces(length: number, extA: number, extB: number, height: number, list: { Opening }?): { Piece }
	local out: { Piece } = {}
	local cursor = -extA
	for _, o in Openings.sorted(list) do
		local lo, hi = o.along - o.width / 2, o.along + o.width / 2
		local head = math.min(Openings.head(o), height)
		if o.sill < height - EPS then
			if lo > cursor + EPS then
				table.insert(out, { x0 = cursor, x1 = lo, y0 = 0, y1 = height })
			end
			if o.sill > EPS then
				table.insert(out, { x0 = lo, x1 = hi, y0 = 0, y1 = o.sill })
			end
			if head < height - EPS then
				table.insert(out, { x0 = lo, x1 = hi, y0 = head, y1 = height })
			end
			cursor = hi
		end
	end
	if length + extB > cursor + EPS then
		table.insert(out, { x0 = cursor, x1 = length + extB, y0 = 0, y1 = height })
	end
	return out
end

-- Splits pieces at the given wall-local x positions (room boundaries along an exterior wall), so
-- the cutaway can drop one stretch of the wall. Cuts at or beside a piece edge change nothing.
function Openings.split(pieces: { Piece }, cuts: { number }): { Piece }
	local sorted = table.clone(cuts)
	table.sort(sorted)
	local out: { Piece } = {}
	for _, p in pieces do
		local x0 = p.x0
		for _, c in sorted do
			if c > x0 + EPS and c < p.x1 - EPS then
				table.insert(out, { x0 = x0, x1 = c, y0 = p.y0, y1 = p.y1 })
				x0 = c
			end
		end
		table.insert(out, { x0 = x0, x1 = p.x1, y0 = p.y0, y1 = p.y1 })
	end
	return out
end

function Openings.area(p: Piece): number
	return (p.x1 - p.x0) * (p.y1 - p.y0)
end

-- The keep-clear region in front of an opening as a rectangle polygon in room metres: from the
-- wall's inner face (segment a to b, normal n pointing away from the room) `depth` into the room.
function Openings.region(a: Vec2, b: Vec2, n: Vec2, o: Opening, depth: number): { Vec2 }
	local dx, dz = b.x - a.x, b.z - a.z
	local len = math.sqrt(dx * dx + dz * dz)
	local tx, tz = dx / len, dz / len
	local lo, hi = o.along - o.width / 2, o.along + o.width / 2
	local function pt(u: number, d: number): Vec2
		return { x = a.x + tx * u - n.x * d, z = a.z + tz * u - n.z * d }
	end
	return { pt(lo, 0), pt(hi, 0), pt(hi, depth), pt(lo, depth) }
end

function Openings.depthOf(o: Opening): number
	return if o.kind == "door" then DOOR_DEPTH else WINDOW_DEPTH
end

-- Opening rules (formerly ZoneCheck): kind, size, inside the wall, clear of each other and
-- the wall ends, not taller than the wall.
function Openings.problems(w: Types.Wall, wallHeight: number, add: (string) -> ())
	if w.openings == nil then
		return
	end
	local dx, dz = w.b.x - w.a.x, w.b.z - w.a.z
	local len = math.sqrt(dx * dx + dz * dz)
	local prevHi = 0
	for i, o in Openings.sorted(w.openings) do
		local tag = ("wall %s opening %d"):format(w.id, i)
		local lo, hi = o.along - o.width / 2, o.along + o.width / 2
		if o.kind ~= "window" and o.kind ~= "door" then
			add(tag .. " has an unknown kind")
		end
		if not (o.width > 0 and o.height > 0 and o.sill >= 0) then
			add(tag .. " has a bad size")
		end
		if o.kind == "door" and o.sill ~= 0 then
			add(tag .. " is a door with a sill")
		end
		if lo < -EPS or hi > len + EPS then
			add(tag .. " runs past the wall ends")
		elseif i > 1 and lo < prevHi - EPS then
			add(tag .. " overlaps the opening before it")
		elseif lo < prevHi + MIN_PIER - EPS or hi > len - MIN_PIER + EPS then
			add(tag .. " leaves too little wall beside it")
		end
		if o.sill + o.height > wallHeight + EPS then
			add(tag .. " is taller than the wall")
		end
		prevHi = hi
	end
end

return Openings
