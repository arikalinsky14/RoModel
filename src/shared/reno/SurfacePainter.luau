--!strict
-- Roblox edge: applies a Look.surface result to the parts of one wall or floor. Colour and
-- material go on the parts themselves; a stain or a painted-over patch is one thin plain Part
-- named "Flaw", kept out of selection rays. Uses Roblox globals.

local CollectionService = game:GetService("CollectionService")

local Look = require("./Look")
local Units = require("../Units")
local MaterialAssets = require("./MaterialAssets")
local Materials = require("./Materials")

local STAIN_COLOR = "#2E2620"
local FLAW_NAME = "Flaw"
local CEILING_STAIN = "ceiling_stain"
-- Decal.Texture wants the Decal asset the upload created (art/out/uploads.json decalId of
-- ceiling_stain), not the Image id MaterialAssets holds for MaterialVariant maps; the Image id fails
-- to load as a Decal texture.
local CEILING_STAIN_DECAL = 133442516258973
local CEILING_STAIN_SIZE = 1.2 -- metres, one patch per ceiling piece

local SurfacePainter = {}

export type Options = {
	-- World direction from the surface toward the room it faces; picks the side a blotch sits on.
	normal: Vector3?,
}

local function materialOf(name: string): Enum.Material
	local ok, mat = pcall(function()
		return (Enum.Material :: any)[name]
	end)
	if ok and typeof(mat) == "EnumItem" then
		return mat :: Enum.Material
	end
	return Enum.Material.SmoothPlastic
end

local function clearFlaw(part: BasePart)
	local old = part:FindFirstChild(FLAW_NAME)
	if old ~= nil then
		old:Destroy()
	end
end

-- Adds a flat Part on the wall's face: bottom blotch for a stain, mid-height patch when painted over.
local function addMark(part: BasePart, look: Look.SurfaceLook, opts: Options?)
	local wantsStain = look.flaw == "stain" and look.paintedOver ~= true
	if not wantsStain and look.paintedOver ~= true then
		return
	end
	-- Thickness is the smallest axis of the wall part.
	local size = part.Size
	local axis = "Z"
	local thick = size.Z
	if size.X < thick and size.X <= size.Y then
		axis, thick = "X", size.X
	elseif size.Y < thick and size.Y < size.X then
		axis, thick = "Y", size.Y
	end
	if axis == "Y" then
		-- a ceiling slab: the water stain is a decal on its underside (named Flaw, so a repaint clears it)
		local asset = (MaterialAssets :: { [string]: number })[CEILING_STAIN]
		if wantsStain and asset ~= nil and CollectionService:HasTag(part, "Ceiling") then
			-- a small Flaw part under the slab carries the decal, so it keeps its size on any slab
			local flaw = Instance.new("Part")
			flaw.Name = FLAW_NAME
			local edge = math.min(Units.toStuds(CEILING_STAIN_SIZE), size.X, size.Z)
			flaw.Size = Vector3.new(edge, 0.01, edge)
			-- the patch wears the slab's own colour, material and texture, so only the stain's alpha
			-- shows and the patch has no edge of its own
			flaw.Color = part.Color
			flaw.Material = part.Material
			flaw.MaterialVariant = part.MaterialVariant
			flaw.Anchored = true
			flaw.CanTouch = false
			flaw.CanCollide = false
			flaw.CanQuery = false
			flaw.CastShadow = false
			flaw.CFrame = part.CFrame * CFrame.new(0, -(size.Y / 2 + 0.006), 0)
			local decal = Instance.new("Decal")
			decal.Name = "Stain"
			decal.Face = Enum.NormalId.Bottom
			decal.Texture = "rbxassetid://" .. tostring(CEILING_STAIN_DECAL)
			decal.Transparency = 0
			decal.Parent = flaw
			CollectionService:AddTag(flaw, "Ceiling")
			flaw.Parent = part
		end
		return
	end
	local normalLocal = if axis == "Z" then Vector3.zAxis else Vector3.xAxis
	if opts ~= nil and opts.normal ~= nil then
		local worldN = part.CFrame:VectorToWorldSpace(normalLocal)
		if worldN:Dot(opts.normal) < 0 then
			normalLocal = -normalLocal
		end
	end
	local run = if axis == "Z" then size.X else size.Z
	local markW = math.min(0.6, run * 0.5)
	local markH = if wantsStain then 0.4 else math.min(0.9, size.Y * 0.3)
	local y = if wantsStain then -size.Y / 2 + markH / 2 else 0
	local mark = Instance.new("Part")
	mark.Name = FLAW_NAME
	mark.Size = if axis == "Z" then Vector3.new(markW, markH, 0.01) else Vector3.new(0.01, markH, markW)
	mark.Color = Color3.fromHex(if wantsStain then STAIN_COLOR else Look.patchColor(look.color))
	mark.Material = Enum.Material.SmoothPlastic
	mark.Anchored = true
	mark.CanTouch = false
	mark.CanCollide = false
	mark.CanQuery = false
	mark.CastShadow = false
	mark.CFrame = part.CFrame * CFrame.new(normalLocal * (thick / 2 + 0.006) + Vector3.new(0, y, 0))
	mark.Parent = part
end

function SurfacePainter.apply(parts: { BasePart }, look: Look.SurfaceLook, opts: Options?)
	local color = Color3.fromHex(look.color)
	local material = materialOf(Materials.partMaterial(look.material, look.materialId))
	for i, part in parts do
		part.Color = color
		part.Material = material
		-- A variant only when its texture exists; otherwise the base material and colour (greybox).
		part.MaterialVariant = Materials.variantName(look.materialId) or ""
		clearFlaw(part)
		-- One mark per surface, on the first part.
		if i == 1 then
			addMark(part, look, opts)
		end
	end
end

return SurfacePainter
