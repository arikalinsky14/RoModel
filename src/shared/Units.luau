--!strict
-- Shared math is in meters, Y up. Conversion to studs happens only at the Roblox edge.

local Units = {}

Units.METERS_PER_STUD = 0.28
Units.GRID = 0.15
Units.ROT_STEP_DEG = 15
Units.ROT_STEPS = 24
-- Ceiling plane height of every house (House1994Shell.wallHeight; a spec keeps them equal). Ceiling
-- items hang from it: their bottom is WALL_HEIGHT minus their height.
Units.WALL_HEIGHT = 2.4
-- Thickness of the deck railing and its posts; deck placement keeps this clear of the three rail sides.
Units.DECK_RAIL = 0.08

-- Cell helpers (phase 5). Cells are integer indices from the house origin; a cell's local
-- position is its centre in metres. A cell key is one number, z * KEY_STRIDE + x.
Units.KEY_STRIDE = 4096

function Units.cellCentre(x: number, z: number): (number, number)
	return (x + 0.5) * Units.GRID, (z + 0.5) * Units.GRID
end

function Units.cellCorner(x: number, z: number): (number, number)
	return x * Units.GRID, z * Units.GRID
end

function Units.cellAt(px: number, pz: number): (number, number)
	return math.floor(px / Units.GRID), math.floor(pz / Units.GRID)
end

-- x and z must be integers in 0 .. KEY_STRIDE - 1
function Units.cellKey(x: number, z: number): number
	assert(x % 1 == 0 and z % 1 == 0, "cellKey: cell indices must be integers")
	assert(x >= 0 and x < Units.KEY_STRIDE and z >= 0, "cellKey: cell out of range")
	return z * Units.KEY_STRIDE + x
end

function Units.keyCell(key: number): (number, number)
	local x = key % Units.KEY_STRIDE
	return x, (key - x) // Units.KEY_STRIDE
end

-- 4-connected neighbours in the order -x, +x, -z, +z. Not bounds checked.
function Units.neighbours(x: number, z: number): { { x: number, z: number } }
	return { { x = x - 1, z = z }, { x = x + 1, z = z }, { x = x, z = z - 1 }, { x = x, z = z + 1 } }
end

function Units.toStuds(m: number): number
	return m / Units.METERS_PER_STUD
end

function Units.toMeters(studs: number): number
	return studs * Units.METERS_PER_STUD
end

return Units
