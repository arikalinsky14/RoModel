--!strict
-- Which door leaves the showcase walk opens (phase 6 task 15), pure. A door whose centre the walk
-- passes within REACH metres swings open about its hinge, away from the side the walk comes from,
-- so the camera never fills with a closed leaf or cuts through one. The caller turns the leaf
-- locally (client only) and puts it back when the tour ends.

local TourDoors = {}

TourDoors.REACH = 1.0 -- metres: a walk this close to a door's centre opens it
TourDoors.ANGLE = math.rad(90)
TourDoors.SIDE_RANGE = 3 -- metres: path samples this close to a door say which side the walk lives on
TourDoors.HIDE_NEAR = 1.5 -- metres: a swung leaf this close to the camera is hidden (this client)

-- True when a swung leaf at `distance` metres from the camera must not be drawn (it would fill the
-- view or block it).
function TourDoors.hides(distance: number): boolean
	return distance <= TourDoors.HIDE_NEAR
end

-- x, z: the door's centre (metres, room-local); nx, nz: unit normal of the leaf (its local +Z)
export type Door = { id: string, x: number, z: number, nx: number, nz: number }
export type Spot = { x: number, z: number }

-- Leaf rotation about the hinge in radians (CFrame.Angles(0, a, 0) in the door's own frame) for
-- every door the walk reaches. A positive angle swings the free edge toward the door's -Z side.
-- The leaf swings to the side the walk spends less of its time on (path samples within SIDE_RANGE
-- of the door), so the open leaf stays out of the rooms the camera lingers in (task 16a). A tie
-- keeps the old rule: away from the side the walk reaches the door from.
function TourDoors.plan(points: { Spot }, doors: { Door }): { [string]: number }
	local out: { [string]: number } = {}
	for _, d in doors do
		for _, p in points do
			local dx, dz = p.x - d.x, p.z - d.z
			if dx * dx + dz * dz <= TourDoors.REACH * TourDoors.REACH then
				-- the side the walk is on when it reaches the door
				local side = dx * d.nx + dz * d.nz
				local pos, neg = 0, 0
				for _, q in points do
					local qx, qz = q.x - d.x, q.z - d.z
					if qx * qx + qz * qz <= TourDoors.SIDE_RANGE * TourDoors.SIDE_RANGE then
						local qs = qx * d.nx + qz * d.nz
						if qs > 0.05 then
							pos += 1
						elseif qs < -0.05 then
							neg += 1
						end
					end
				end
				-- positive angle swings toward -Z: do that when the +Z side has less of the walk
				if pos ~= neg then
					out[d.id] = if pos < neg then -TourDoors.ANGLE else TourDoors.ANGLE
				else
					out[d.id] = if side > 0 then TourDoors.ANGLE else -TourDoors.ANGLE
				end
				break
			end
		end
	end
	return out
end

return TourDoors
