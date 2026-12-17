--!strict
-- Client-only surprise reveal. Walls: dark green-grey blotch Parts sit on the target wall for
-- HOLD seconds, then fade out to show the new drywall underneath. Floors (Floor_<roomId>): a
-- good find is a short warm shimmer, a bad one a dark stain pulse. Nothing here is replicated, and the
-- caller decides when it plays (once per revealed id, see src/shared/ui/Report.luau). Uses Roblox
-- globals.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local RevealEffect = {}

RevealEffect.HOLD = 1.5
RevealEffect.FADE = 0.6

local MOLD_COLOR = Color3.fromHex("#3F4A41")
local MOLD_DARK = Color3.fromHex("#2B342D")
local FACE_OFFSET = 0.012

-- Blotch layout as fractions of the wall run and height: centre x, centre y, width, height, dark.
local BLOTCHES: { { number } } = {
	{ 0.22, 0.2, 0.2, 0.28, 0 },
	{ 0.5, 0.32, 0.3, 0.4, 1 },
	{ 0.78, 0.18, 0.18, 0.24, 0 },
	{ 0.36, 0.62, 0.22, 0.3, 1 },
	{ 0.68, 0.6, 0.26, 0.34, 0 },
	{ 0.5, 0.86, 0.34, 0.2, 1 },
	{ 0.12, 0.7, 0.14, 0.22, 1 },
	{ 0.88, 0.8, 0.14, 0.2, 0 },
}

-- Only the part named Full: Stub shares the SurfaceId and would z-fight with it.
local function fullPart(roomModel: Instance, surfaceId: string): BasePart?
	for _, d in roomModel:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Full" and d:GetAttribute("SurfaceId") == surfaceId then
			return d
		end
	end
	return nil
end

-- Adds the blotches to the interior face. The wall model's normal points away from its room,
-- so the interior face is at -normal.
local function blotch(part: BasePart, made: { BasePart })
	local size = part.Size
	local alongX = size.X >= size.Z
	local run = if alongX then size.X else size.Z
	local thick = if alongX then size.Z else size.X
	local sign = 1
	local model = part.Parent
	if model then
		local nx, nz = model:GetAttribute("NormalX"), model:GetAttribute("NormalZ")
		if type(nx) == "number" and type(nz) == "number" then
			local axis = if alongX then Vector3.zAxis else Vector3.xAxis
			local worldAxis = part.CFrame:VectorToWorldSpace(axis)
			sign = if worldAxis:Dot(Vector3.new(nx, 0, nz)) > 0 then -1 else 1
		end
	end
	do
		for _, b in BLOTCHES do
			local w = math.min(run * b[3], run * 0.4)
			local h = size.Y * b[4]
			local x = (b[1] - 0.5) * run
			local y = (0.5 - b[2]) * size.Y
			local p = Instance.new("Part")
			p.Name = "MoldBlotch"
			p.Size = if alongX then Vector3.new(w, h, 0.01) else Vector3.new(0.01, h, w)
			p.Color = if b[5] == 1 then MOLD_DARK else MOLD_COLOR
			p.Material = Enum.Material.SmoothPlastic
			p.Transparency = 0.05
			p.Anchored = true
			p.CanTouch = false
			p.CanCollide = false
			p.CanQuery = false
			p.CastShadow = false
			local face = sign * (thick / 2 + FACE_OFFSET)
			local offset = if alongX then Vector3.new(x, y, face) else Vector3.new(face, y, x)
			p.CFrame = part.CFrame * CFrame.new(offset)
			p.Parent = part
			table.insert(made, p)
		end
	end
end

local WARM_COLOR = Color3.fromHex("#F2C879")
local STAIN_COLOR = Color3.fromHex("#2B2420")
local FLOOR_FACE = 0.02
local SHIMMER_TIME = 0.5 -- each half of the shimmer or pulse, seconds
local PULSES = 2

-- The floor part carrying this SurfaceId (named Floor_<roomId>), nil when the room has none.
local function floorPart(roomModel: Instance, surfaceId: string): BasePart?
	for _, d in roomModel:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Floor_" and d:GetAttribute("SurfaceId") == surfaceId then
			return d
		end
	end
	return nil
end

-- One overlay slab on the floor top that fades in and out PULSES times, then goes. Good is a
-- warm glow, bad a dark stain that stays heavier.
local function floorEffect(floor: BasePart, good: boolean)
	local p = Instance.new("Part")
	p.Name = if good then "FloorShimmer" else "FloorStain"
	p.Size = Vector3.new(floor.Size.X * 0.96, 0.02, floor.Size.Z * 0.96)
	p.Color = if good then WARM_COLOR else STAIN_COLOR
	p.Material = if good then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Transparency = 1
	p.Anchored = true
	p.CanTouch = false
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.CFrame = floor.CFrame * CFrame.new(0, floor.Size.Y / 2 + FLOOR_FACE, 0)
	p.Parent = floor
	local peak = if good then 0.55 else 0.25
	local info = TweenInfo.new(SHIMMER_TIME, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	task.spawn(function()
		for _ = 1, PULSES do
			TweenService:Create(p, info, { Transparency = peak }):Play()
			task.wait(SHIMMER_TIME)
			TweenService:Create(p, info, { Transparency = 1 }):Play()
			task.wait(SHIMMER_TIME)
		end
		p:Destroy()
	end)
end

-- Plays the reveal on the wall carrying `surfaceId` (for example "wall_K_W"). Returns false when
-- the room has no such wall or floor. `good` only matters for floors.
function RevealEffect.play(roomModel: Instance, surfaceId: string, good: boolean?): boolean
	local floor = floorPart(roomModel, surfaceId)
	if floor ~= nil then
		floorEffect(floor, good == true)
		return true
	end
	local full = fullPart(roomModel, surfaceId)
	if full == nil then
		return false
	end
	local made: { BasePart } = {}
	blotch(full, made)
	-- follow the cutaway: it fades Full through LocalTransparencyModifier, which children ignore
	local follow = RunService.Heartbeat:Connect(function()
		for _, p in made do
			p.LocalTransparencyModifier = full.LocalTransparencyModifier
		end
	end)
	task.delay(RevealEffect.HOLD, function()
		local info = TweenInfo.new(RevealEffect.FADE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		for _, p in made do
			if p.Parent ~= nil then
				TweenService:Create(p, info, { Transparency = 1 }):Play()
			end
		end
		task.delay(RevealEffect.FADE + 0.1, function()
			follow:Disconnect()
			for _, p in made do
				p:Destroy()
			end
		end)
	end)
	return true
end

return RevealEffect
