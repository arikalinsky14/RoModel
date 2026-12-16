--!strict
-- Shared math is in meters, Y up. Conversion to studs happens only at the Roblox edge.

local Units = {}

Units.METERS_PER_STUD = 0.28
Units.GRID = 0.15
Units.ROT_STEP_DEG = 15
Units.ROT_STEPS = 24

function Units.toStuds(m: number): number
	return m / Units.METERS_PER_STUD
end

function Units.toMeters(studs: number): number
	return studs * Units.METERS_PER_STUD
end

return Units
