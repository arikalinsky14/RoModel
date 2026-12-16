--!strict
-- Drops the walls that face the camera to stubs and fades them back when the camera moves on.
-- Fades run on a per-frame lerp owned here: TweenService works on serialized properties and
-- LocalTransparencyModifier is not one, so a NumberValue tween or a lerp is the safe route.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CutawayMath = require(ReplicatedStorage.Shared.camera.CutawayMath)
local DollhouseCamera = require("./DollhouseCamera")

local FADE_SECONDS = 0.15
local EYE_EPSILON = 0.25 -- studs the eye must move on the floor plane before re-evaluating
local WAIT_TIMEOUT = 10

type WallState = {
	id: string,
	full: BasePart,
	stub: BasePart,
	midX: number,
	midZ: number,
	normalX: number,
	normalZ: number,
	castShadow: boolean,
	alpha: number, -- 0 = full wall shown, 1 = cut down to the stub
	goal: number,
	mounted: { BasePart },
}

local Cutaway = {}

local walls: { WallState } = {}
local furnitureFolder: Instance? = nil
local disconnectPose: (() -> ())? = nil
local connections: { RBXScriptConnection } = {}
local fadeConn: RBXScriptConnection? = nil
local lastEyeX, lastEyeZ = math.huge, math.huge
local generation = 0

local function apply(w: WallState)
	w.full.LocalTransparencyModifier = w.alpha
	w.stub.LocalTransparencyModifier = 1 - w.alpha
	for _, p in w.mounted do
		p.LocalTransparencyModifier = w.alpha
	end
end

local function collectMounted(w: WallState)
	local list: { BasePart } = {}
	local folder = furnitureFolder
	if folder then
		for _, item in folder:GetChildren() do
			if item:GetAttribute("MountedOn") == w.id then
				if item:IsA("BasePart") then
					table.insert(list, item)
				end
				for _, d in item:GetDescendants() do
					if d:IsA("BasePart") then
						table.insert(list, d)
					end
				end
			end
		end
	end
	for _, p in w.mounted do
		if not table.find(list, p) and p.Parent ~= nil then
			p.LocalTransparencyModifier = 0
		end
	end
	w.mounted = list
end

local function stopFade()
	if fadeConn then
		fadeConn:Disconnect()
		fadeConn = nil
	end
end

local function fadeStep(dt: number)
	local moving = false
	local delta = dt / FADE_SECONDS
	for _, w in walls do
		if w.alpha ~= w.goal then
			if w.goal > w.alpha then
				w.alpha = math.min(w.goal, w.alpha + delta)
			else
				w.alpha = math.max(w.goal, w.alpha - delta)
			end
			apply(w)
			moving = moving or w.alpha ~= w.goal
		end
	end
	if not moving then
		stopFade()
	end
end

local function startFade()
	if fadeConn == nil then
		fadeConn = RunService.RenderStepped:Connect(fadeStep)
	end
end

local function evaluate(snap: boolean)
	local eye = DollhouseCamera.getPose()
	local infos: { CutawayMath.WallInfo } = {}
	for _, w in walls do
		table.insert(infos, { id = w.id, midX = w.midX, midZ = w.midZ, normalX = w.normalX, normalZ = w.normalZ })
	end
	local set = CutawayMath.cutSet(infos, eye.X, eye.Z)
	local animate = false
	for _, w in walls do
		local goal = if set[w.id] then 1 else 0
		if goal ~= w.goal or snap then
			w.goal = goal
			w.full.CastShadow = goal == 0 and w.castShadow
			collectMounted(w)
			if snap then
				w.alpha = goal
				apply(w)
			end
		end
		if w.alpha ~= w.goal then
			animate = true
		end
	end
	if animate then
		startFade()
	end
end

local function onPoseChanged()
	local eye = DollhouseCamera.getPose()
	local dx, dz = eye.X - lastEyeX, eye.Z - lastEyeZ
	if dx == dx and dz == dz and dx * dx + dz * dz <= EYE_EPSILON * EYE_EPSILON then
		return
	end
	lastEyeX, lastEyeZ = eye.X, eye.Z
	evaluate(false)
end

function Cutaway.stop()
	generation += 1
	if disconnectPose then
		disconnectPose()
		disconnectPose = nil
	end
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	stopFade()
	for _, w in walls do
		w.alpha, w.goal = 0, 0
		w.full.CastShadow = w.castShadow
		w.full.LocalTransparencyModifier = 0
		w.stub.LocalTransparencyModifier = 0
		for _, p in w.mounted do
			p.LocalTransparencyModifier = 0
		end
	end
	table.clear(walls)
	furnitureFolder = nil
	lastEyeX, lastEyeZ = math.huge, math.huge
end

-- Waits for each Wall_<id> to have its Full and Stub, hides every stub at once, then follows the
-- camera. Call after DollhouseCamera.start.
function Cutaway.start(roomModel: Model)
	Cutaway.stop()
	local gen = generation
	local plot = roomModel.Parent
	furnitureFolder = if plot then plot:FindFirstChild("Furniture") else nil

	local found: { WallState } = {}
	for _, child in roomModel:GetChildren() do
		if child:IsA("Model") and string.sub(child.Name, 1, 5) == "Wall_" then
			local full = child:WaitForChild("Full", WAIT_TIMEOUT)
			local stub = child:WaitForChild("Stub", WAIT_TIMEOUT)
			if gen ~= generation then
				return -- stopped or restarted while waiting
			end
			if full and stub and full:IsA("BasePart") and stub:IsA("BasePart") then
				local nx = child:GetAttribute("NormalX")
				local nz = child:GetAttribute("NormalZ")
				if type(nx) == "number" and type(nz) == "number" then
					table.insert(found, {
						id = string.sub(child.Name, 6),
						full = full,
						stub = stub,
						midX = full.Position.X,
						midZ = full.Position.Z,
						normalX = nx,
						normalZ = nz,
						castShadow = full.CastShadow,
						alpha = 0,
						goal = 0,
						mounted = {} :: { BasePart },
					})
				else
					warn("Cutaway: " .. child.Name .. " has no NormalX or NormalZ")
				end
			else
				warn("Cutaway: " .. child.Name .. " is missing Full or Stub")
			end
		end
	end
	walls = found
	for _, w in walls do
		w.stub.LocalTransparencyModifier = 1
	end
	local folder = furnitureFolder
	if folder then
		table.insert(
			connections,
			folder.DescendantAdded:Connect(function(d)
				if d:IsA("BasePart") or d:IsA("Model") then
					task.defer(function()
						for _, w in walls do
							collectMounted(w)
							apply(w)
						end
					end)
				end
			end)
		)
	end
	evaluate(true)
	local eye = DollhouseCamera.getPose()
	lastEyeX, lastEyeZ = eye.X, eye.Z
	disconnectPose = DollhouseCamera.onChanged(onPoseChanged)
end

return Cutaway
