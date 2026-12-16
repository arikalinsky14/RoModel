--!strict
-- Pure grid, rotation and footprint math. Meters, room-local, Y up.
-- Rotation is rot * 15 degrees about +Y, matching CFrame.Angles(0, rad, 0).

local Types = require("../Types")
local Units = require("../Units")

type Vec2 = Types.Vec2
type Placement = Types.Placement
type RoomDef = Types.RoomDef
type Reason = Types.Reason

local EPS = 1e-4

local Grid = {}

function Grid.cellCenter(cellX: number, cellZ: number): Vec2
	return { x = cellX * Units.GRID, z = cellZ * Units.GRID }
end

function Grid.snap(p: Vec2): (number, number)
	return math.floor(p.x / Units.GRID + 0.5), math.floor(p.z / Units.GRID + 0.5)
end

function Grid.angle(rot: number): number
	return math.rad(rot * Units.ROT_STEP_DEG)
end

function Grid.rotate(v: Vec2, rot: number): Vec2
	local a = Grid.angle(rot)
	local c, s = math.cos(a), math.sin(a)
	return { x = v.x * c + v.z * s, z = -v.x * s + v.z * c }
end

function Grid.corners(center: Vec2, footprint: Vec2, rot: number): { Vec2 }
	local hx, hz = footprint.x / 2, footprint.z / 2
	local out: { Vec2 } = {}
	for _, o in { { -hx, -hz }, { hx, -hz }, { hx, hz }, { -hx, hz } } do
		local r = Grid.rotate({ x = o[1], z = o[2] }, rot)
		table.insert(out, { x = center.x + r.x, z = center.z + r.z })
	end
	return out
end

local function project(poly: { Vec2 }, ax: number, az: number): (number, number)
	local lo, hi = math.huge, -math.huge
	for _, p in poly do
		local d = p.x * ax + p.z * az
		lo = math.min(lo, d)
		hi = math.max(hi, d)
	end
	return lo, hi
end

-- True when some edge normal of `poly` separates the two convex polygons.
local function separatedBy(poly: { Vec2 }, a: { Vec2 }, b: { Vec2 }): boolean
	for i = 1, #poly do
		local p, q = poly[i], poly[i % #poly + 1]
		local ax, az = q.z - p.z, p.x - q.x
		local len = math.sqrt(ax * ax + az * az)
		if len > 0 then
			ax, az = ax / len, az / len
			local aLo, aHi = project(a, ax, az)
			local bLo, bHi = project(b, ax, az)
			if aHi <= bLo + EPS or bHi <= aLo + EPS then
				return true
			end
		end
	end
	return false
end

function Grid.overlaps(a: { Vec2 }, b: { Vec2 }): boolean
	return not (separatedBy(a, a, b) or separatedBy(b, a, b))
end

function Grid.inBounds(corners: { Vec2 }, room: RoomDef): boolean
	for _, p in corners do
		if not (p.x >= -EPS and p.x <= room.size.x + EPS and p.z >= -EPS and p.z <= room.size.z + EPS) then
			return false
		end
	end
	return true
end

local function cornersOf(p: Placement, fp: Vec2): { Vec2 }
	return Grid.corners(Grid.cellCenter(p.cellX, p.cellZ), fp, p.rot)
end

-- A move must pass its own placement id as ignoreId, or it overlaps itself.
function Grid.check(
	room: RoomDef,
	footprintOf: (itemId: string) -> Vec2?,
	placements: { Placement },
	candidate: Placement,
	ignoreId: string?
): (Reason, string?)
	if type(candidate.itemId) ~= "string" or not Grid.validArgs(candidate.cellX, candidate.cellZ, candidate.rot) then
		return "bad_args", nil
	end
	local fp = footprintOf(candidate.itemId)
	if not fp then
		return "unknown_item", nil
	end
	local mine = cornersOf(candidate, fp)
	if not Grid.inBounds(mine, room) then
		return "out_of_bounds", nil
	end
	for _, other in placements do
		if other.id ~= ignoreId then
			-- Server state only holds validated items, so an unresolvable one is skipped.
			local ofp = footprintOf(other.itemId)
			if ofp and Grid.overlaps(mine, cornersOf(other, ofp)) then
				return "overlap", other.id
			end
		end
	end
	return "ok", nil
end

function Grid.isInt(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge and n == math.floor(n)
end

function Grid.validArgs(cellX: any, cellZ: any, rot: any): boolean
	return Grid.isInt(cellX)
		and Grid.isInt(cellZ)
		and Grid.isInt(rot)
		and math.abs(cellX) <= 1000
		and math.abs(cellZ) <= 1000
		and rot >= 0
		and rot <= Units.ROT_STEPS - 1
end

return Grid
