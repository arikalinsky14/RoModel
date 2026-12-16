--!strict
-- Pure helpers for the placement controller. Meters, room-local.

local Types = require("../Types")
local Units = require("../Units")
local Grid = require("./Grid")

type Vec2 = Types.Vec2
type ZoneDef = Types.ZoneDef

local SNAP_DIST = 0.25
local SNAP_STEPS = 3 -- 45 degrees
local EPS = 1e-4

local PlaceMath = {}

local function segmentDistance(p: Vec2, a: Vec2, b: Vec2): number
	local abx, abz = b.x - a.x, b.z - a.z
	local len2 = abx * abx + abz * abz
	local t = 0
	if len2 > 0 then
		t = math.clamp(((p.x - a.x) * abx + (p.z - a.z) * abz) / len2, 0, 1)
	end
	local dx, dz = p.x - (a.x + abx * t), p.z - (a.z + abz * t)
	return math.sqrt(dx * dx + dz * dz)
end

-- True when p is inside the convex polygon or within `margin` meters of its outline.
function PlaceMath.insideGrown(p: Vec2, poly: { Vec2 }, margin: number): boolean
	local n = #poly
	if n < 3 then
		return false
	end
	local pos, neg = false, false
	for i = 1, n do
		local a, b = poly[i], poly[i % n + 1]
		local cross = (b.x - a.x) * (p.z - a.z) - (b.z - a.z) * (p.x - a.x)
		if cross > 0 then
			pos = true
		elseif cross < 0 then
			neg = true
		end
	end
	if not (pos and neg) then
		return true
	end
	for i = 1, n do
		if segmentDistance(p, poly[i], poly[i % n + 1]) <= margin then
			return true
		end
	end
	return false
end

-- Maps a screen direction (dx right, dz down the screen, each -1, 0 or 1) to a room axis.
-- (fx, fz) is the camera's horizontal forward direction in room axes (yaw 0 looks along +Z).
-- The yaw snaps to the nearest 90 degrees with a fixed 1 degree bias, so diagonal views always
-- give the same, perpendicular answers for Up and Right. Returns a unit step on one axis.
function PlaceMath.nudgeAxis(dx: number, dz: number, fx: number, fz: number): (number, number)
	if math.sqrt(fx * fx + fz * fz) < 1e-6 then
		return dx, dz
	end
	local yaw = math.deg(math.atan2(fx, fz)) + 1
	local q = math.floor(yaw / 90 + 0.5) % 4
	-- Snapped forward (sin, cos) of q * 90 degrees, exact integers.
	local sx = if q == 1 then 1 elseif q == 3 then -1 else 0
	local sz = if q == 0 then 1 elseif q == 2 then -1 else 0
	-- Camera right is (-sz, sx); screen down is minus forward.
	local vx = dx * -sz + dz * -sx
	local vz = dx * sx + dz * -sz
	return vx, vz
end

function PlaceMath.stepRot(rot: number, delta: number): number
	return (rot + delta) % Units.ROT_STEPS
end

-- The nearest wall face of the ghost's room that its back edge is within 0.25 m of, with the
-- rotation within 45 degrees of the facing rot and its span inside the face. Returns the wall id
-- and its facing rot, or nil and the given rot.
function PlaceMath.wallSnap(center: Vec2, rot: number, footprint: Vec2, zone: ZoneDef): (string?, number)
	local room = Grid.roomAt(zone, center)
	if not room then
		return nil, rot
	end
	local bestId: string? = nil
	local bestRot = rot
	local bestGap = math.huge
	for _, w in zone.walls do
		local a, b, n = Grid.wallFace(zone, w.id, room.id)
		if a and b and n then
			local fr = Grid.facingRot(n)
			local diff = math.abs(rot - fr) % Units.ROT_STEPS
			diff = math.min(diff, Units.ROT_STEPS - diff)
			if diff <= SNAP_STEPS then
				local extent = -math.huge
				for _, c in Grid.corners(center, footprint, rot) do
					extent = math.max(extent, c.x * n.x + c.z * n.z)
				end
				local gap = math.abs(a.x * n.x + a.z * n.z - extent)
				local along: number = center.x
				local lo: number = math.min(a.x, b.x)
				local hi: number = math.max(a.x, b.x)
				if n.x ~= 0 then
					along = center.z
					lo = math.min(a.z, b.z)
					hi = math.max(a.z, b.z)
				end
				local inSpan = along - footprint.x / 2 >= lo - EPS and along + footprint.x / 2 <= hi + EPS
				if gap <= SNAP_DIST and inSpan and gap < bestGap then
					bestId, bestRot, bestGap = w.id, fr, gap
				end
			end
		end
	end
	return bestId, bestRot
end

return PlaceMath
