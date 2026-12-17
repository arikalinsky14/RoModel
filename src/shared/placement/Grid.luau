--!strict
-- Pure grid, rotation and footprint math. Meters, room-local, Y up.
-- Rotation is rot * 15 degrees about +Y, matching CFrame.Angles(0, rad, 0).

local Types = require("../Types")
local Units = require("../Units")

type Vec2 = Types.Vec2
type Placement = Types.Placement
type ZoneDef = Types.ZoneDef
type RoomRect = Types.RoomRect
type Reason = Types.Reason

-- The part of a zone wall-flush maths reads, so zone data can use it while still being built.
export type WallGeo = { rooms: { RoomRect }, walls: { Types.Wall }, interiorThickness: number }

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

local function inRect(p: Vec2, r: RoomRect): boolean
	return p.x >= r.min.x - EPS
		and p.x <= r.min.x + r.size.x + EPS
		and p.z >= r.min.z - EPS
		and p.z <= r.min.z + r.size.z + EPS
end

-- The room containing p (1e-4 tolerance), or nil for the gap, a wall or outside the zone.
function Grid.roomAt(zone: WallGeo, p: Vec2): RoomRect?
	for _, r in zone.rooms do
		if inRect(p, r) then
			return r
		end
	end
	return nil
end

-- True only when every corner lies inside one and the same room.
function Grid.inBounds(corners: { Vec2 }, zone: ZoneDef): boolean
	for _, r in zone.rooms do
		local all = #corners > 0
		for _, p in corners do
			if not inRect(p, r) then
				all = false
				break
			end
		end
		if all then
			return true
		end
	end
	return false
end

-- The rot whose front (local -Z rotated per Grid.rotate) equals -normal.
function Grid.facingRot(normal: Vec2): number
	if normal.z == 1 and normal.x == 0 then
		return 0
	elseif normal.x == 1 and normal.z == 0 then
		return 6
	elseif normal.z == -1 and normal.x == 0 then
		return 12
	elseif normal.x == -1 and normal.z == 0 then
		return 18
	end
	error("wall normal is not axis aligned")
end

local function findWall(zone: WallGeo, wallId: string): Types.Wall?
	for _, w in zone.walls do
		if w.id == wallId then
			return w
		end
	end
	return nil
end

-- The face segment (a, b) and normal (pointing away from the room, into the wall) of a wall as
-- seen from a room. An interior wall's other face is offset by interiorThickness, normal reversed.
function Grid.wallFace(zone: WallGeo, wallId: string, roomId: string): (Vec2?, Vec2?, Vec2?)
	local w = findWall(zone, wallId)
	if not w then
		return nil, nil, nil
	end
	if w.room == roomId then
		return w.a, w.b, w.normal
	end
	if not w.interior then
		return nil, nil, nil
	end
	local t = zone.interiorThickness
	local a = { x = w.a.x + w.normal.x * t, z = w.a.z + w.normal.z * t }
	local b = { x = w.b.x + w.normal.x * t, z = w.b.z + w.normal.z * t }
	local mid = { x = (a.x + b.x) / 2, z = (a.z + b.z) / 2 }
	for _, r in zone.rooms do
		if r.id == roomId and inRect(mid, r) then
			return a, b, { x = -w.normal.x, z = -w.normal.z }
		end
	end
	return nil, nil, nil
end

-- True when the item's width (footprint.x, along the wall) lies inside the face segment (a, b)
-- of a wall with normal n. center is the item's centre in room meters.
function Grid.spanInFace(center: Vec2, footprint: Vec2, a: Vec2, b: Vec2, n: Vec2): boolean
	local along: number = center.x
	local lo: number = math.min(a.x, b.x)
	local hi: number = math.max(a.x, b.x)
	if n.x ~= 0 then
		along = center.z
		lo = math.min(a.z, b.z)
		hi = math.max(a.z, b.z)
	end
	return along - footprint.x / 2 >= lo - EPS and along + footprint.x / 2 <= hi + EPS
end

-- Resolves a wall-flush placement: centre, face segment and normal; or the failing reason.
local function resolveWall(p: Placement, fp: Vec2, zone: WallGeo): (Reason, Vec2?, Vec2?, Vec2?, Vec2?)
	local wallId: any = p.wall
	if type(wallId) ~= "string" or not findWall(zone, wallId) then
		return "bad_args", nil, nil, nil, nil
	end
	local cell = Grid.cellCenter(p.cellX, p.cellZ)
	local room = Grid.roomAt(zone, cell)
	if not room then
		return "out_of_bounds", nil, nil, nil, nil
	end
	local a, b, n = Grid.wallFace(zone, wallId, room.id)
	if not a or not b or not n then
		return "out_of_bounds", nil, nil, nil, nil
	end
	local c: Vec2
	if n.x ~= 0 then
		c = { x = a.x - n.x * fp.z / 2, z = cell.z }
	else
		c = { x = cell.x, z = a.z - n.z * fp.z / 2 }
	end
	return "ok", c, a, b, n
end

-- Centre of a placement: the cell centre, or the wall-flush centre when p.wall is set.
function Grid.center(p: Placement, footprint: Vec2, zone: WallGeo): Vec2?
	if p.wall == nil then
		return Grid.cellCenter(p.cellX, p.cellZ)
	end
	local reason, c = resolveWall(p, footprint, zone)
	if reason ~= "ok" then
		return nil
	end
	return c
end

local function cornersOf(p: Placement, fp: Vec2, zone: ZoneDef): { Vec2 }
	local c = Grid.center(p, fp, zone) or Grid.cellCenter(p.cellX, p.cellZ)
	return Grid.corners(c, fp, p.rot)
end

-- A move must pass its own placement id as ignoreId, or it overlaps itself.
function Grid.check(
	zone: ZoneDef,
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
	local center = Grid.cellCenter(candidate.cellX, candidate.cellZ)
	if candidate.wall ~= nil then
		local reason, c, a, b, n = resolveWall(candidate, fp, zone)
		if reason ~= "ok" then
			return reason, nil
		end
		-- Never true after "ok"; this only narrows the optional types for the checker.
		if not (c and a and b and n) then
			return "bad_args", nil
		end
		if candidate.rot ~= Grid.facingRot(n) then
			return "bad_args", nil
		end
		if not Grid.spanInFace(c, fp, a, b, n) then
			return "bad_args", nil
		end
		center = c
	end
	local mine = Grid.corners(center, fp, candidate.rot)
	if not Grid.inBounds(mine, zone) then
		return "out_of_bounds", nil
	end
	for _, other in placements do
		if other.id ~= ignoreId then
			-- Server state only holds validated items, so an unresolvable one is skipped.
			local ofp = footprintOf(other.itemId)
			if ofp and Grid.overlaps(mine, cornersOf(other, ofp, zone)) then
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
