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

-- Maps a screen direction (dx right, dz down the screen, each -1, 0 or 1) to the room axis
-- closest to it. (fx, fz) is the camera's horizontal forward direction in room axes. Camera
-- right is (-fz, fx) and screen down is -forward. Returns a unit step on one axis.
function PlaceMath.nudgeAxis(dx: number, dz: number, fx: number, fz: number): (number, number)
	local len = math.sqrt(fx * fx + fz * fz)
	if len < 1e-6 then
		return dx, dz
	end
	fx, fz = fx / len, fz / len
	local vx = dx * -fz + dz * -fx
	local vz = dx * fx + dz * -fz
	if vx == 0 and vz == 0 then
		return 0, 0
	end
	if math.abs(vx) >= math.abs(vz) then
		return if vx > 0 then 1 else -1, 0
	end
	return 0, if vz > 0 then 1 else -1
end

function PlaceMath.stepRot(rot: number, delta: number): number
	return (rot + delta) % Units.ROT_STEPS
end

return PlaceMath
