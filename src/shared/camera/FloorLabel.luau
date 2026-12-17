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
-- `yaw` (CameraMath convention: forward = (sin yaw, cos yaw), right = (-cos yaw, sin yaw)).
-- Text direction in gui space is (right.x, right.z), whose clockwise angle is atan2(sin, -cos)
-- = 180 - yaw.
function FloorLabel.rotationForYaw(yaw: number): number
	return (180 - yaw) % 360
end

return FloorLabel
