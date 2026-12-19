--!strict
-- Which door leaves the showcase walk opens (phase 6 task 15), pure. A door whose centre the walk
-- passes within REACH metres swings open about its hinge, away from the side the walk comes from,
-- so the camera never fills with a closed leaf or cuts through one. The caller turns the leaf
-- locally (client only) and puts it back when the tour ends.

local TourDoors = {}

TourDoors.REACH = 1.0 -- metres: a walk this close to a door's centre opens it
TourDoors.ANGLE = math.rad(90)

-- x, z: the door's centre (metres, room-local); nx, nz: unit normal of the leaf (its local +Z)
export type Door = { id: string, x: number, z: number, nx: number, nz: number }
export type Spot = { x: number, z: number }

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
