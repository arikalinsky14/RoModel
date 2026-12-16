--!strict
-- Builds a furniture Model from a catalog item and swatch. Uses Roblox globals.
-- Model pivot is the item's base centre; each piece origin is its own base centre.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require("../Types")
local Units = require("../Units")
local Recipe = require("./Recipe")

local GHOST_TRANSPARENCY = 0.5

local Assembler = {}

export type Options = { ghost: boolean? }

local function piecesFolder(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	return if assets then assets:FindFirstChild("Pieces") else nil
end

local function materialOf(name: string): Enum.Material
	local ok, mat = pcall(function()
		return (Enum.Material :: any)[name]
	end)
	if ok and typeof(mat) == "EnumItem" then
		return mat :: Enum.Material
	end
	return Enum.Material.SmoothPlastic
end

local function styleParts(root: Instance, finish: Types.Finish, ghost: boolean)
	local color = Color3.fromHex(finish.color)
	local material = materialOf(finish.material)
	local function apply(p: BasePart)
		p.Color = color
		p.Material = material
		-- Load-speed rule 3: furniture never runs physics. Placement, not collision, blocks overlap.
		p.Anchored = true
		p.CanTouch = false
		p.CanCollide = false
		if ghost then
			p.CanQuery = false
			p.CastShadow = false
			p.Transparency = GHOST_TRANSPARENCY
		end
	end
	if root:IsA("BasePart") then
		apply(root)
	end
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			apply(d)
		end
	end
end

function Assembler.build(itemId: string, swatchIndex: number, opts: Options?): Model
	local ghost = opts ~= nil and opts.ghost == true
	local item = Recipe.get(itemId)
	local resolved = Recipe.resolved(itemId)
	if item == nil or resolved == nil then
		error("Assembler.build: unknown item " .. tostring(itemId))
	end
	local swatch = if type(swatchIndex) == "number" then item.swatches[swatchIndex] else nil
	if swatch == nil then
		error("Assembler.build: swatch " .. tostring(swatchIndex) .. " out of range for " .. itemId)
	end

	local model = Instance.new("Model")
	model.Name = itemId
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local folder = piecesFolder()
	for i, part in resolved.parts do
		local finish = swatch.finishes[part.slot]
		if finish == nil then
			error("Assembler.build: swatch " .. swatchIndex .. " of " .. itemId .. " has no slot " .. part.slot)
		end
		local ox, oy, oz = Units.toStuds(part.offset.x), Units.toStuds(part.offset.y), Units.toStuds(part.offset.z)
		local template = if folder then folder:FindFirstChild(part.piece) else nil
		local inst: Instance
		if template ~= nil and (template:IsA("BasePart") or template:IsA("Model")) then
			local clone = template:Clone() :: PVInstance
			clone.Name = part.piece .. "_" .. i
			clone.Parent = model
			if clone:IsA("BasePart") then
				-- Fit the mesh to the piece size so the import scale does not matter.
				clone.Size =
					Vector3.new(Units.toStuds(part.size.x), Units.toStuds(part.size.y), Units.toStuds(part.size.z))
				-- Imported meshes pivot at the bounding-box centre; move the pivot to the base centre.
				clone.PivotOffset = CFrame.new(0, -clone.Size.Y / 2, 0)
			end
			clone:PivotTo(CFrame.new(ox, oy, oz))
			inst = clone
		else
			local box = Instance.new("Part")
			box.Name = part.piece .. "_" .. i
			box.Size = Vector3.new(Units.toStuds(part.size.x), Units.toStuds(part.size.y), Units.toStuds(part.size.z))
			box.CFrame = CFrame.new(ox, oy + box.Size.Y / 2, oz)
			box.TopSurface = Enum.SurfaceType.Smooth
			box.BottomSurface = Enum.SurfaceType.Smooth
			box.Parent = model
			inst = box
		end
		styleParts(inst, finish, ghost)
	end

	local fx, fz, h =
		Units.toStuds(resolved.footprint.x), Units.toStuds(resolved.footprint.z), Units.toStuds(resolved.height)
	local hitbox = Instance.new("Part")
	hitbox.Name = "Hitbox"
	hitbox.Size = Vector3.new(fx, h, fz)
	hitbox.CFrame = CFrame.new(0, h / 2, 0)
	hitbox.Transparency = 1
	hitbox.Anchored = true
	hitbox.CanCollide = false
	hitbox.CanTouch = false
	hitbox.CanQuery = not ghost
	hitbox.CastShadow = false
	hitbox.PivotOffset = CFrame.new(0, -h / 2, 0)
	hitbox.Parent = model
	model.PrimaryPart = hitbox
	return model
end

return Assembler
