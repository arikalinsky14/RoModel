--!strict
-- Roblox edge: room-local meters to world CFrames. Uses Roblox datatypes, so pure modules must not require it.

local Types = require("../Types")
local Units = require("../Units")
local Grid = require("./Grid")

local World = {}

-- origin is the CFrame of room-local (0, 0) on the floor surface. Returns the item's base-centre CFrame.
function World.itemCFrame(origin: CFrame, cellX: number, cellZ: number, rot: number): CFrame
	local c = Grid.cellCenter(cellX, cellZ)
	return origin * CFrame.new(Units.toStuds(c.x), 0, Units.toStuds(c.z)) * CFrame.Angles(0, Grid.angle(rot), 0)
end

-- CFrame of a placement's base centre: wall-flush when p.wall is set, else its cell centre.
function World.placementCFrame(origin: CFrame, p: Types.Placement, footprint: Types.Vec2, zone: Types.ZoneDef): CFrame
	local c = Grid.center(p, footprint, zone) or Grid.cellCenter(p.cellX, p.cellZ)
	return origin * CFrame.new(Units.toStuds(c.x), 0, Units.toStuds(c.z)) * CFrame.Angles(0, Grid.angle(p.rot), 0)
end

-- Inverse of the position part of a placement CFrame, in meters on the floor plane.
function World.toRoomLocal(origin: CFrame, worldPos: Vector3): Types.Vec2
	local p = origin:PointToObjectSpace(worldPos)
	return { x = Units.toMeters(p.X), z = Units.toMeters(p.Z) }
end

return World
