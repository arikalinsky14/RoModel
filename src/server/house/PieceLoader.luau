--!strict
-- Loads uploaded piece meshes into ReplicatedStorage.Assets.Pieces at server start.
-- Runs in background tasks and never blocks the round; the Assembler draws greybox boxes for
-- any piece that is not loaded yet. Template shape the Assembler expects: a MeshPart named by
-- piece id (it overrides Size, so import scale does not matter; axis comes from the FBX export).

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PieceAssets = require(ReplicatedStorage:WaitForChild("Shared").furniture.PieceAssets)

local PieceLoader = {}

local MAX_PARALLEL = 8

local function folderIn(parent: Instance, name: string): Folder
	local found = parent:FindFirstChild(name)
	if found ~= nil and found:IsA("Folder") then
		return found
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

-- An FBX Model import may wrap its MeshPart in a Model; find the first MeshPart anywhere inside.
local function firstMeshPart(root: Instance): MeshPart?
	if root:IsA("MeshPart") then
		return root
	end
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") then
			return d
		end
	end
	return nil
end

local function loadOne(pieces: Folder, id: string, assetId: number)
	local ok, result = pcall(function()
		return InsertService:LoadAsset(assetId)
	end)
	if not ok then
		warn("PieceLoader: LoadAsset failed for " .. id .. ": " .. tostring(result))
		return
	end
	local container = result :: Model
	local mesh = firstMeshPart(container)
	if mesh ~= nil and pieces:FindFirstChild(id) == nil then
		mesh.Name = id
		mesh.Anchored = true
		mesh.CanCollide = false
		mesh.CanTouch = false
		mesh.TextureID = ""
		for _, d in mesh:GetDescendants() do
			if d:IsA("SurfaceAppearance") then
				d:Destroy()
			end
		end
		mesh.Parent = pieces
	elseif mesh == nil then
		warn("PieceLoader: no MeshPart in asset " .. tostring(assetId) .. " for " .. id)
	end
	container:Destroy()
end

-- onDone runs once, after every queued asset has finished (loaded or failed), so callers can
-- rebuild models that were drawn as greybox boxes in the meantime. It is not called when
-- everything was already present.
function PieceLoader.start(onDone: (() -> ())?)
	local assets = folderIn(ReplicatedStorage, "Assets")
	local pieces = folderIn(assets, "Pieces")

	type Job = { id: string, assetId: number }
	local queue: { Job } = {}
	for id, assetId in PieceAssets :: { [string]: number } do
		if pieces:FindFirstChild(id) == nil then
			table.insert(queue, { id = id, assetId = assetId })
		end
	end
	table.sort(queue, function(a: Job, b: Job)
		return a.id < b.id
	end)
	if #queue == 0 then
		return
	end

	local nextIndex = 1
	local workers = math.min(MAX_PARALLEL, #queue)
	for _ = 1, workers do
		task.spawn(function()
			while nextIndex <= #queue do
				local job = queue[nextIndex]
				nextIndex += 1
				local okJob, err = pcall(loadOne, pieces, job.id, job.assetId)
				if not okJob then
					warn("PieceLoader: " .. job.id .. " failed: " .. tostring(err))
				end
			end
			workers -= 1
			if workers == 0 and onDone ~= nil then
				onDone()
			end
		end)
	end
end

return PieceLoader
