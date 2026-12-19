--!strict
-- Builds a furniture Model from a catalog item and swatch. Uses Roblox globals.
-- Model pivot is the item's base centre; each piece origin is its own base centre.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require("../Types")
local Units = require("../Units")
local Recipe = require("./Recipe")
local Look = require("../reno/Look")
local CounterJoin = require("./CounterJoin")
local Materials = require("../reno/Materials")

local GHOST_TRANSPARENCY = 0.5
-- Decision 19: at most two extra plain Parts per item for flaws, on top of the 6 MeshPart cap.
local MAX_FLAW_PARTS = 2
local CRACK_COLOR = "#1E1A17"

local Assembler = {}

-- damage is the placement's starting damage, reno its renovation; both optional (a clean item).
export type Options = {
	ghost: boolean?,
	damage: { Types.PieceDamage }?,
	reno: Types.Reno?,
	topSwatch: number?,
	topExtend: CounterJoin.Extension?,
}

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
	local variant = Materials.variantName(finish.materialId) or ""
	local color = Color3.fromHex(finish.color)
	local material = materialOf(finish.material)
	local function apply(p: BasePart)
		p.Color = color
		p.Material = material
		p.MaterialVariant = variant
		-- Load-speed rule 3: furniture never runs physics. Placement, not collision, blocks overlap.
		p.Anchored = true
		p.CanTouch = false
		p.CanCollide = false
		if ghost then
			p.CanQuery = false
			p.CastShadow = false
			p.Transparency = GHOST_TRANSPARENCY
		else
			p.Transparency = finish.transparency or 0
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

local function flawPart(model: Model, name: string, size: Vector3, cf: CFrame, color: string, ghost: boolean)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(color)
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanTouch = false
	p.CanCollide = false
	-- Flaw parts never steal selection rays.
	p.CanQuery = false
	p.CastShadow = false
	if ghost then
		p.Transparency = GHOST_TRANSPARENCY
	end
	p.Parent = model
end

function Assembler.build(itemId: string, swatchIndex: number, opts: Options?): Model
	local ghost = opts ~= nil and opts.ghost == true
	local reno = if opts ~= nil then opts.reno else nil
	local damage = if opts ~= nil then opts.damage else nil
	local item = Recipe.get(itemId)
	if item == nil then
		error("Assembler.build: unknown item " .. tostring(itemId))
	end
	-- A fronted item keeps its base id, so resolve the recipe itself and never the id cache.
	local recipe = Look.recipe(itemId, reno) or item
	local resolved = if recipe == item then Recipe.resolved(itemId) else Recipe.resolve(recipe)
	if resolved == nil then
		error("Assembler.build: unknown item " .. tostring(itemId))
	end
	local swatch = if type(swatchIndex) == "number" then item.swatches[swatchIndex] else nil
	if swatch == nil then
		error("Assembler.build: swatch " .. tostring(swatchIndex) .. " out of range for " .. itemId)
	end
	local topSwatch = Look.topSwatch(itemId, if opts ~= nil then opts.topSwatch else nil)
	local look = Look.item(itemId, swatch, damage, reno, topSwatch)
	if look == nil then
		error("Assembler.build: no look for " .. itemId)
	end

	local model = Instance.new("Model")
	model.Name = itemId
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local folder = piecesFolder()
	local extras = 0
	-- Counters that join (phase 4 decision 10): the top piece stretches over the gap to a neighbour.
	local ext = if opts ~= nil then opts.topExtend else nil
	local topIndex = if ext ~= nil then CounterJoin.topPartIndex(resolved.parts) else nil
	for i, part in resolved.parts do
		local pl = look.parts[i]
		local finish: Types.Finish =
			{ color = pl.color, material = pl.material, materialId = pl.materialId, transparency = pl.transparency }
		local ox, oy, oz = Units.toStuds(part.offset.x), Units.toStuds(part.offset.y), Units.toStuds(part.offset.z)
		local w, h, d = Units.toStuds(part.size.x), Units.toStuds(part.size.y), Units.toStuds(part.size.z)
		local template = if folder then folder:FindFirstChild(part.piece) else nil
		-- Only a single mesh or the greybox box can stretch; a Model template is never shifted
		-- without widening, so it keeps its own width and stays put.
		if ext ~= nil and i == topIndex and (template == nil or template:IsA("BasePart")) then
			-- Size is set below from w, and the mesh scales to it; only width and centre change.
			ox += Units.toStuds(ext.right - ext.left) / 2
			w += Units.toStuds(ext.left + ext.right)
		end
		local visual = if pl.flaw ~= nil then Look.flawVisual(pl.flaw) else nil

		-- Base pose: mesh templates pivot at the base centre, plain boxes at their centre.
		local isMesh = template ~= nil and (template:IsA("BasePart") or template:IsA("Model"))
		local pose = if isMesh then CFrame.new(ox, oy, oz) else CFrame.new(ox, oy + h / 2, oz)
		if visual ~= nil and visual.tiltDeg ~= nil then
			local deg = visual.tiltDeg
			local pivot = Vector3.new(ox, oy + h / 2, oz)
			if pl.flaw == "sag" then
				-- Door drops on its free side and 1 cm overall; hinge is the outer edge.
				local hingeLeft = ox <= 0
				pivot = Vector3.new(if hingeLeft then ox - w / 2 else ox + w / 2, oy + h / 2, oz)
				deg = if hingeLeft then -deg else deg
			end
			pose = CFrame.new(pivot) * CFrame.Angles(0, 0, math.rad(deg)) * CFrame.new(-pivot) * pose
			if visual.dropM ~= nil then
				pose += Vector3.new(0, -Units.toStuds(visual.dropM), 0)
			end
		end

		local inst: Instance
		if isMesh and template ~= nil then
			local clone = template:Clone() :: PVInstance
			clone.Name = part.piece .. "_" .. i
			clone.Parent = model
			if clone:IsA("BasePart") then
				-- Fit the mesh to the piece size so the import scale does not matter.
				clone.Size = Vector3.new(w, h, d)
				-- Imported meshes pivot at the bounding-box centre; move the pivot to the base centre.
				clone.PivotOffset = CFrame.new(0, -clone.Size.Y / 2, 0)
			end
			clone:PivotTo(pose)
			inst = clone
		else
			local box = Instance.new("Part")
			box.Name = part.piece .. "_" .. i
			box.Size = Vector3.new(w, h, d)
			box.CFrame = pose
			box.TopSurface = Enum.SurfaceType.Smooth
			box.BottomSurface = Enum.SurfaceType.Smooth
			box.Parent = model
			inst = box
		end
		styleParts(inst, finish, ghost)

		-- Flaw shapes, in priority order, within the extra Part cap. They sit on the untilted piece.
		if pl.paintedOver == true and extras < MAX_FLAW_PARTS then
			extras += 1
			flawPart(
				model,
				"Patch_" .. i,
				Vector3.new(w * 0.4, math.max(h * 0.4, 0.02), d + 0.004),
				CFrame.new(ox + w * 0.15, oy + h * 0.5, oz),
				Look.patchColor(pl.color),
				ghost
			)
		end
		if visual ~= nil and visual.band == true and pl.paintedOver ~= true and extras < MAX_FLAW_PARTS then
			extras += 1
			local bh = math.min(0.08, h * 0.2)
			flawPart(
				model,
				"Band_" .. i,
				Vector3.new(w + 0.004, bh, d + 0.004),
				CFrame.new(ox, oy + bh / 2, oz),
				Look.shade(pl.color, 0.3),
				ghost
			)
		end
		if visual ~= nil and visual.strip == true and extras < MAX_FLAW_PARTS then
			extras += 1
			flawPart(
				model,
				"Crack_" .. i,
				Vector3.new(w * 0.9, 0.004, 0.012),
				CFrame.new(ox, oy + h + 0.002, oz),
				CRACK_COLOR,
				ghost
			)
		end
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
