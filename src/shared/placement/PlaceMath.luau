--!strict
-- Pure helpers for the placement controller. Meters, room-local.

local Types = require("../Types")
local Units = require("../Units")

type Vec2 = Types.Vec2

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

return PlaceMath
