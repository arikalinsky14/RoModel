--!strict
-- Pure maths for a room name drawn on a floor part with a SurfaceGui on its Top face.
-- All inputs are in the same space (zone-local meters, x and z only); the floor part is
-- axis-aligned with the zone origin, so any origin rotation cancels out.
--
-- Top face axes: gui x (right) is part +X and gui y (down) is part +Z, so the gui's "up" is
-- part -Z. The scale position is therefore the plain offset from the floor's min corner.
local FloorLabel = {}

export type V2 = { x: number, z: number }

-- Position of the room centre on the floor's Top face, in 0..1 scale coordinates.
function FloorLabel.scalePos(floorCenter: V2, floorSize: V2, roomCenter: V2): (number, number)
	local sx = (roomCenter.x - (floorCenter.x - floorSize.x / 2)) / floorSize.x
	local sy = (roomCenter.z - (floorCenter.z - floorSize.z / 2)) / floorSize.z
	return sx, sy
end

-- Label rotation (degrees, clockwise in gui space) so text reads upright for a camera at
-- `yaw` (CameraMath convention). Observed in Studio: the previous (180 - yaw) read bottom to top,
-- so the label is turned a further 90 degrees.
function FloorLabel.rotationForYaw(yaw: number): number
	return (270 - yaw) % 360
end

-- Text box width in meters: half the room width, but never so small that the text height drops
-- under MIN_PX on a 667x375 screen at camera `distance`. Estimate: vertical FOV 70 degrees gives
-- 375 / (2 * tan 35) = 268 px per meter at 1 m; the glyph fills about 0.7 of the box height and the
-- floor is foreshortened by sin(pitch 50) = 0.77, so text height px = box height m * 144 / distance.
-- Capped at 90 percent of the room width so it still fits.
FloorLabel.MIN_PX = 18
FloorLabel.ASPECT = 4
FloorLabel.WIDTH_FRACTION = 0.5
FloorLabel.PX_PER_M_AT_1M = 144

function FloorLabel.textWidth(roomWidth: number, distance: number): number
	local minHeight = FloorLabel.MIN_PX * distance / FloorLabel.PX_PER_M_AT_1M
	local w = math.max(roomWidth * FloorLabel.WIDTH_FRACTION, minHeight * FloorLabel.ASPECT)
	return math.min(w, roomWidth * 0.9)
end

-- Room-space position (x, z) of the label: the room centre moved toward the camera by 25 percent
-- of the room's extent along the camera's floor direction, clamped so the rotated text box
-- (textW by textW / ASPECT, turned by `rotation` degrees) stays inside the room.
-- Camera forward on the floor is (sin yaw, cos yaw); the camera is behind it.
function FloorLabel.nearPos(
	roomCenter: V2,
	roomSize: V2,
	yaw: number,
	textW: number,
	rotation: number
): (number, number)
	local fx, fz = math.sin(math.rad(yaw)), math.cos(math.rad(yaw))
	local extent = roomSize.x * math.abs(fx) + roomSize.z * math.abs(fz)
	local shift = 0.25 * extent
	local textH = textW / FloorLabel.ASPECT
	local c, s = math.abs(math.cos(math.rad(rotation))), math.abs(math.sin(math.rad(rotation)))
	local hx = (textW * c + textH * s) / 2
	local hz = (textW * s + textH * c) / 2
	local limX = math.max(0, roomSize.x / 2 - hx)
	local limZ = math.max(0, roomSize.z / 2 - hz)
	local dx = math.max(-limX, math.min(limX, -fx * shift))
	local dz = math.max(-limZ, math.min(limZ, -fz * shift))
	return roomCenter.x + dx, roomCenter.z + dz
end

return FloorLabel
