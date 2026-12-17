--!strict
-- Builds the Room model (floor and walls) for one plot. See "Instance conventions" in the phase 1 plan.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Units = require(Shared.Units)
local Openings = require(Shared.zones.Openings)

local WALL_COLOR = Color3.fromRGB(226, 220, 208)
local FLOOR_COLOR = Color3.fromRGB(150, 118, 86)
local STUB_INFLATE = 0.02 -- studs; keeps the stub from z-fighting the full wall
local TRIM_COLOR = Color3.fromRGB(232, 222, 200) -- almond, the era trim
local GLASS_COLOR = Color3.fromRGB(190, 215, 225)
local FROSTED_COLOR = Color3.fromRGB(240, 245, 248) -- obscured glass is near white
local DOOR_COLOR = Color3.fromRGB(201, 142, 75) -- honey oak
local FRAME = 0.06 -- frame bar width, meters
local FRAME_PROUD = 0.03 -- how far the frame stands out of the wall faces, meters
local GLASS_THICK = 0.03
local DOOR_THICK = 0.05
local GLASS_TRANSPARENCY = 0.6
local FROSTED_TRANSPARENCY = 0.08 -- obscured glass lets less through; drawn as plastic so nothing refracts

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
		local thickStuds = Units.toStuds(thick)

		local wallModel = Instance.new("Model")
		wallModel.Name = "Wall_" .. wall.id
		local worldNormal = origin:VectorToWorldSpace(Vector3.new(wall.normal.x, 0, wall.normal.z))
		wallModel:SetAttribute("NormalX", worldNormal.X)
		wallModel:SetAttribute("NormalZ", worldNormal.Z)
		wallModel:SetAttribute("RoomId", wall.room)
		wallModel:SetAttribute("Interior", interior)

		-- Wall-local metres: u runs along the wall from its a end, and the part centre sits at
		-- centreU. Openings split the wall into plain Parts (no CSG): the solid rectangles around
		-- them, then trim for the glass, frames and the door slab. Trim carries no SurfaceId, so
		-- paint and picks only ever see the wall pieces.
		local centreU = length / 2 + shift
		local list = if interior then nil else wall.openings
		local fullPieces = Openings.pieces(length, extA, extB, zone.wallHeight, list)
		local stubPieces = Openings.pieces(length, extA, extB, zone.stubHeight, list)
		local biggest = 1
		for i, piece in fullPieces do
			if Openings.area(piece) > Openings.area(fullPieces[biggest]) then
				biggest = i
			end
		end
		-- the main piece is named Full and the rest Full_2, Full_3 ...; Cutaway, the painter's
		-- name sort and RevealEffect rely on Full sorting first
		local function place(name: string, u0: number, u1: number, y0: number, y1: number, zPush: number)
			local piece = makePart(
				name,
				Vector3.new(Units.toStuds(u1 - u0), Units.toStuds(y1 - y0), thickStuds),
				origin * basis * CFrame.new(Units.toStuds((u0 + u1) / 2 - centreU), Units.toStuds((y0 + y1) / 2), zPush),
				WALL_COLOR,
				Enum.Material.SmoothPlastic
			)
			return piece
		end
		local full: Part? = nil
		local n = 1
		for i, piece in fullPieces do
			local name = "Full"
			if i ~= biggest then
				n += 1
				name = "Full_" .. n
			end
			local part = place(name, piece.x0, piece.x1, piece.y0, piece.y1, 0)
			part:SetAttribute("SurfaceId", "wall_" .. wall.id)
			part.Parent = wallModel
			if i == biggest then
				full = part
			end
		end
		-- inflate outward and upward only, never into the room
		local outSign = if Vector3.new(wall.normal.x, 0, wall.normal.z):Dot(basis.ZVector) >= 0 then 1 else -1
		for i, piece in stubPieces do
			local stubPart = makePart(
				if i == 1 then "Stub" else "Stub_" .. i,
				Vector3.new(
					Units.toStuds(piece.x1 - piece.x0),
					Units.toStuds(piece.y1 - piece.y0) + STUB_INFLATE,
					thickStuds + STUB_INFLATE
				),
				origin
					* basis
					* CFrame.new(
						Units.toStuds((piece.x0 + piece.x1) / 2 - centreU),
						Units.toStuds((piece.y0 + piece.y1) / 2) + STUB_INFLATE / 2,
						outSign * STUB_INFLATE / 2
					),
				WALL_COLOR,
				Enum.Material.SmoothPlastic
			)
			stubPart:SetAttribute("SurfaceId", "wall_" .. wall.id)
			stubPart.Parent = wallModel
		end
		-- one sub-model per wall holds all its trim, so a pulse needs a single Highlight
		local trimModel = Instance.new("Model")
		trimModel.Name = "Trim"
		for i, o in Openings.sorted(list) do
			local lo, hi = o.along - o.width / 2, o.along + o.width / 2
			local head = math.min(Openings.head(o), zone.wallHeight)
			local depth = thick + 2 * FRAME_PROUD
			local function slab(tag: string, u0: number, u1: number, y0: number, y1: number, t2: number, color: Color3)
				local sp = makePart(
					("Trim_%d_%s"):format(i, tag),
					Vector3.new(Units.toStuds(u1 - u0), Units.toStuds(y1 - y0), Units.toStuds(t2)),
					origin * basis * CFrame.new(Units.toStuds((u0 + u1) / 2 - centreU), Units.toStuds((y0 + y1) / 2), 0),
					color,
					Enum.Material.SmoothPlastic
				)
				sp.Parent = trimModel
				sp:SetAttribute("Trim", true)
				sp.CanQuery = false
				sp.CanTouch = false
				return sp
			end
			local function bar(tag: string, u0: number, u1: number, y0: number, y1: number)
				slab(tag, u0, u1, y0, y1, depth, TRIM_COLOR)
			end
			-- head bar, and jambs between the sill and the head bar
			bar("Head", lo, hi, head - FRAME, head)
			bar("JambL", lo, lo + FRAME, o.sill, head - FRAME)
			bar("JambR", hi - FRAME, hi, o.sill, head - FRAME)
			if o.kind == "window" then
				bar("Sill", lo + FRAME, hi - FRAME, o.sill, o.sill + FRAME)
				local glass = slab(
					"Glass",
					lo + FRAME,
					hi - FRAME,
					o.sill + FRAME,
					head - FRAME,
					GLASS_THICK,
					if o.frosted == true then FROSTED_COLOR else GLASS_COLOR
				)
				-- Glass material shows the ground clearly at an angle; frosted reads as flat milky plastic.
				glass.Material = if o.frosted == true then Enum.Material.SmoothPlastic else Enum.Material.Glass
				glass.Transparency = if o.frosted == true then FROSTED_TRANSPARENCY else GLASS_TRANSPARENCY
				glass.CastShadow = false
			else
				slab("Door", lo + FRAME, hi - FRAME, o.sill, head - FRAME, DOOR_THICK, DOOR_COLOR)
			end
		end
		if #trimModel:GetChildren() > 0 then
			trimModel.Parent = wallModel
		else
			trimModel:Destroy()
		end
		wallModel:SetAttribute("MidX", (wall.a.x + wall.b.x) / 2 + tangent.X * shift)
		wallModel:SetAttribute("MidZ", (wall.a.z + wall.b.z) / 2 + tangent.Z * shift)
		assert(full ~= nil, "wall " .. wall.id .. " has no solid piece")
		wallModel.PrimaryPart = full
		wallModel.Parent = model
	end

	return model
end

return RoomBuilder
