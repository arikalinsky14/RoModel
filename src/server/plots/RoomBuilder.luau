--!strict
-- Builds the Room model (floor and walls) for one plot. See "Instance conventions" in the phase 1 plan.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Units = require(Shared.Units)

local WALL_COLOR = Color3.fromRGB(226, 220, 208)
local FLOOR_COLOR = Color3.fromRGB(150, 118, 86)
local STUB_INFLATE = 0.02 -- studs; keeps the stub from z-fighting the full wall

local RoomBuilder = {}

local function makePart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

-- How far a wall's end runs past its inner-face segment, along the wall, in meters. Only walls
-- whose normal is on the Z axis (the long south and north walls) extend; the others stop at their
-- segment. A free end at the zone edge grows by the exterior thickness so the outer corner closes.
-- An end inside the zone meets the strip behind the interior wall (its thickness lies beyond the
-- owning room's face), which the neighbouring room's wall must close too: each side extends by
-- half the interior thickness, so the two walls meet at the interior wall's centre line with no
-- overlap and no gap. This assumes every inside end of a Z-normal wall touches an interior wall.
local function endExtension(zone: Types.ZoneDef, x: number): number
	if x <= 0 or x >= zone.size.x then
		return zone.wallThickness
	end
	return zone.interiorThickness / 2
end

-- origin is the CFrame of room-local (0, 0) on the floor surface.
function RoomBuilder.build(zone: Types.ZoneDef, origin: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Room"

	local t = zone.wallThickness
	-- Floors run under the exterior walls and meet at the interior wall's centre line, so the
	-- doorway has floor and the two floors never overlap.
	assert(#zone.rooms == 2, "RoomBuilder: floors support two rooms")
	local first = zone.rooms[1]
	local midLine: number = first.min.x + first.size.x + zone.interiorThickness / 2
	for i, rect in zone.rooms do
		local x0: number = if i == 1 then -t else midLine
		local x1: number = if i == #zone.rooms then zone.size.x + t else midLine
		local floorSize = Vector3.new(Units.toStuds(x1 - x0), Units.toStuds(t), Units.toStuds(zone.size.z + 2 * t))
		local floorCenter = origin
			* CFrame.new(Units.toStuds((x0 + x1) / 2), -floorSize.Y / 2, Units.toStuds(zone.size.z / 2))
		local floor = makePart("Floor_" .. rect.id, floorSize, floorCenter, FLOOR_COLOR, Enum.Material.WoodPlanks)
		floor:SetAttribute("SurfaceId", "floor_" .. rect.id)
		floor.Parent = model
	end

	for _, wall in zone.walls do
		local interior = wall.interior == true
		local thick = if interior then zone.interiorThickness else t
		local dx, dz = wall.b.x - wall.a.x, wall.b.z - wall.a.z
		local length = math.sqrt(dx * dx + dz * dz)
		local tangent = Vector3.new(dx / length, 0, dz / length)
		local zAxis = wall.normal.x == 0
		local extA: number = if zAxis then endExtension(zone, wall.a.x) else 0
		local extB: number = if zAxis then endExtension(zone, wall.b.x) else 0
		-- centre of the inner face, pushed outward by half the thickness, shifted along the wall
		-- when the two ends extend by different amounts
		local shift = (extB - extA) / 2
		local mx = (wall.a.x + wall.b.x) / 2 + wall.normal.x * thick / 2 + tangent.X * shift
		local mz = (wall.a.z + wall.b.z) / 2 + wall.normal.z * thick / 2 + tangent.Z * shift
		local basis = CFrame.fromMatrix(Vector3.new(Units.toStuds(mx), 0, Units.toStuds(mz)), tangent, Vector3.yAxis)
		local lengthStuds = Units.toStuds(length + extA + extB)
		local thickStuds = Units.toStuds(thick)

		local wallModel = Instance.new("Model")
		wallModel.Name = "Wall_" .. wall.id
		local worldNormal = origin:VectorToWorldSpace(Vector3.new(wall.normal.x, 0, wall.normal.z))
		wallModel:SetAttribute("NormalX", worldNormal.X)
		wallModel:SetAttribute("NormalZ", worldNormal.Z)
		wallModel:SetAttribute("RoomId", wall.room)
		wallModel:SetAttribute("Interior", interior)

		local fullH = Units.toStuds(zone.wallHeight)
		local stubH = Units.toStuds(zone.stubHeight)
		local full = makePart(
			"Full",
			Vector3.new(lengthStuds, fullH, thickStuds),
			origin * basis * CFrame.new(0, fullH / 2, 0),
			WALL_COLOR,
			Enum.Material.SmoothPlastic
		)
		-- inflate outward and upward only, never into the room
		local outSign = if Vector3.new(wall.normal.x, 0, wall.normal.z):Dot(basis.ZVector) >= 0 then 1 else -1
		local stub = makePart(
			"Stub",
			Vector3.new(lengthStuds, stubH + STUB_INFLATE, thickStuds + STUB_INFLATE),
			origin * basis * CFrame.new(0, (stubH + STUB_INFLATE) / 2, outSign * STUB_INFLATE / 2),
			WALL_COLOR,
			Enum.Material.SmoothPlastic
		)
		full:SetAttribute("SurfaceId", "wall_" .. wall.id)
		stub:SetAttribute("SurfaceId", "wall_" .. wall.id)
		full.Parent = wallModel
		stub.Parent = wallModel
		wallModel.PrimaryPart = full
		wallModel.Parent = model
	end

	return model
end

return RoomBuilder
