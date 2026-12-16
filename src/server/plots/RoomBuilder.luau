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

-- origin is the CFrame of room-local (0, 0) on the floor surface.
function RoomBuilder.build(room: Types.ZoneDef, origin: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Room"

	local t = room.wallThickness
	local floorSize =
		Vector3.new(Units.toStuds(room.size.x + 2 * t), Units.toStuds(t), Units.toStuds(room.size.z + 2 * t))
	local floorCenter = origin
		* CFrame.new(Units.toStuds(room.size.x / 2), -floorSize.Y / 2, Units.toStuds(room.size.z / 2))
	makePart("Floor", floorSize, floorCenter, FLOOR_COLOR, Enum.Material.WoodPlanks).Parent = model

	for _, wall in room.walls do
		local dx, dz = wall.b.x - wall.a.x, wall.b.z - wall.a.z
		local length = math.sqrt(dx * dx + dz * dz)
		local tangent = Vector3.new(dx / length, 0, dz / length)
		-- centre of the inner face, pushed outward by half the thickness
		local mx = (wall.a.x + wall.b.x) / 2 + wall.normal.x * t / 2
		local mz = (wall.a.z + wall.b.z) / 2 + wall.normal.z * t / 2
		local basis = CFrame.fromMatrix(Vector3.new(Units.toStuds(mx), 0, Units.toStuds(mz)), tangent, Vector3.yAxis)
		-- only N and S run past the ends, so the corners close without overlapping
		local extend = if wall.normal.x == 0 then 2 * t else 0
		local lengthStuds = Units.toStuds(length + extend)
		local thickStuds = Units.toStuds(t)

		local wallModel = Instance.new("Model")
		wallModel.Name = "Wall_" .. wall.id
		local worldNormal = origin:VectorToWorldSpace(Vector3.new(wall.normal.x, 0, wall.normal.z))
		wallModel:SetAttribute("NormalX", worldNormal.X)
		wallModel:SetAttribute("NormalZ", worldNormal.Z)

		local fullH = Units.toStuds(room.wallHeight)
		local stubH = Units.toStuds(room.stubHeight)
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
		full.Parent = wallModel
		stub.Parent = wallModel
		wallModel.PrimaryPart = full
		wallModel.Parent = model
	end

	return model
end

return RoomBuilder
