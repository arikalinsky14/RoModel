--!strict
-- Which door leaves the showcase walk opens (phase 6 task 15), pure. A door whose centre the walk
-- passes within REACH metres swings open about its hinge, away from the side the walk comes from,
-- so the camera never fills with a closed leaf or cuts through one. The caller turns the leaf
-- locally (client only) and puts it back when the tour ends. An open leaf stands in the room the
-- walk goes into, so it also fades out while the camera is near it: it never fills the view.

local Catalog = require("../furniture/Catalog")

local TourDoors = {}

local HINGE_INSET = 0.02 -- metres: the hinge pin sits this far inside the leaf's edge (fallback)
local HINGE_PIECE = "door_hinges_brass"
TourDoors.GONE = 0.8 -- metres: a leaf this close to the camera is not drawn
TourDoors.CLEAR = 1.3 -- metres: a leaf this far is drawn in full, between the two it fades

TourDoors.REACH = 1.0 -- metres: a walk this close to a door's centre opens it
TourDoors.ANGLE = math.rad(90)

-- x, z: the door's centre (metres, room-local); nx, nz: unit normal of the leaf (its local +Z)
export type Door = { id: string, x: number, z: number, nx: number, nz: number }
export type Spot = { x: number, z: number }
export type Leaf = { ax: number, az: number, bx: number, bz: number } -- hinge and free edge, metres

-- The hinge pin of a hinged door in metres, in the door's own frame: x at the hinge piece and z at
-- its depth offset, so the leaf turns about the pin and does not drift off the casing. Falls back to
-- the leaf's edge when the recipe has no hinge piece.
function TourDoors.hinge(itemId: string, halfW: number): (number, number)
	local item = Catalog.byId[itemId]
	if item ~= nil then
		for _, part in item.parts do
			if part.piece == HINGE_PIECE then
				local at = part.at
				if at ~= nil then
					return at.x, at.z
				end
			end
		end
	end
	return -halfW + HINGE_INSET, 0
end

-- Where the swung leaf stands in the room-local plane. yaw is the door item's own turn (its local
-- +Z is (sin yaw, cos yaw)), angle the swing about the hinge (hx, hz) from TourDoors.plan.
function TourDoors.leaf(x: number, z: number, yaw: number, hx: number, hz: number, halfW: number, angle: number): Leaf
	local c, s = math.cos(yaw), math.sin(yaw)
	local ax, az = x + c * hx + s * hz, z - s * hx + c * hz
	-- the free edge lies across the leaf from the hinge
	local reach = if hx <= 0 then halfW - hx else -halfW - hx
	local t = yaw + angle
	return { ax = ax, az = az, bx = ax + math.cos(t) * reach, bz = az - math.sin(t) * reach }
end

-- Distance from (x, z) to the leaf, metres.
function TourDoors.distance(x: number, z: number, leaf: Leaf): number
	local dx, dz = leaf.bx - leaf.ax, leaf.bz - leaf.az
	local len2 = dx * dx + dz * dz
	local k = if len2 > 0 then math.clamp(((x - leaf.ax) * dx + (z - leaf.az) * dz) / len2, 0, 1) else 0
	local px, pz = leaf.ax + dx * k - x, leaf.az + dz * k - z
	return math.sqrt(px * px + pz * pz)
end

-- 0 (drawn) to 1 (not drawn) for a leaf `distance` metres from the camera.
function TourDoors.fade(distance: number): number
	return math.clamp((TourDoors.CLEAR - distance) / (TourDoors.CLEAR - TourDoors.GONE), 0, 1)
end

-- Leaf rotation about the hinge in radians (CFrame.Angles(0, a, 0) in the door's own frame) for
-- every door the walk reaches. A positive angle swings the free edge toward the door's -Z side.
function TourDoors.plan(points: { Spot }, doors: { Door }): { [string]: number }
	local out: { [string]: number } = {}
	for _, d in doors do
		for _, p in points do
			local dx, dz = p.x - d.x, p.z - d.z
			if dx * dx + dz * dz <= TourDoors.REACH * TourDoors.REACH then
				-- the side the walk is on when it reaches the door
				local side = dx * d.nx + dz * d.nz
				out[d.id] = if side > 0 then TourDoors.ANGLE else -TourDoors.ANGLE
				break
			end
		end
	end
	return out
end

return TourDoors
