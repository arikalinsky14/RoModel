--!strict
-- Phone performance audit, part 2: loads the real uploaded piece meshes the way PieceLoader does
-- and prints how long that takes and what the engine reports for them. Never fails on a
-- network or permission problem (those print as PERF lines); it only asserts what it can measure.
local T = require(script.Parent.Parent.T)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService = game:GetService("InsertService")
local PieceAssets = require(ReplicatedStorage.Shared.furniture.PieceAssets) :: any

local SAMPLE = 12

return function(t: T.Api)
	t.test("real piece meshes load and report their size", function()
		local ids: { string } = {}
		for id in PieceAssets do
			table.insert(ids, id)
		end
		table.sort(ids)
		local step = math.max(1, #ids // SAMPLE)
		local loaded, failed = 0, 0
		local t0 = os.clock()
		for i = 1, #ids, step do
			local id = ids[i]
			local ok, res = pcall(function()
				return InsertService:LoadAsset(PieceAssets[id])
			end)
			if not ok then
				failed += 1
				print(string.format("PERF load_failed %s %s", id, tostring(res)))
			else
				loaded += 1
				local mesh: MeshPart? = nil
				for _, d in (res :: Model):GetDescendants() do
					if d:IsA("MeshPart") then
						mesh = d
						break
					end
				end
				if mesh ~= nil then
					print(string.format("PERF mesh %s size=%s meshId=%s", id, tostring(mesh.Size), mesh.MeshId))
				end
				local resModel: Model = res :: Model
				resModel:Destroy()
			end
		end
		print(string.format("PERF load_sample loaded=%d failed=%d seconds=%.2f", loaded, failed, os.clock() - t0))
		t.ok(true, "measured")
	end)

	-- The whole piece set the way the game loads it, then a busy lobby built from real meshes.
	t.test("full piece load and a 12 plot lobby with real meshes", function()
		local ServerScriptService = game:GetService("ServerScriptService")
		local Stats = game:GetService("Stats")
		local PieceLoader = require(ServerScriptService.Server.house.PieceLoader) :: any
		local Assembler = require(ReplicatedStorage.Shared.furniture.Assembler) :: any
		local Catalog = require(ReplicatedStorage.Shared.furniture.Catalog) :: any
		local HouseBuilder = require(ServerScriptService.Server.plots.HouseBuilder) :: any
		local Zones = require(ReplicatedStorage.Shared.zones.Zones) :: any
		local CellMap = require(ReplicatedStorage.Shared.house.CellMap) :: any
		local RoundTuning = require(ReplicatedStorage.Shared.round.RoundTuning) :: any

		local function tags(label: string)
			local out: { string } = {}
			for _, tag in
				{
					Enum.DeveloperMemoryTag.Instances,
					(Enum.DeveloperMemoryTag :: any).PhysicsParts,
					Enum.DeveloperMemoryTag.GraphicsMeshParts,
					Enum.DeveloperMemoryTag.Script,
				}
			do
				local ok, v = pcall(function()
					return Stats:GetMemoryUsageMbForTag(tag)
				end)
				table.insert(out, string.format("%s=%.1f", tag.Name, if ok then v else -1))
			end
			print(
				string.format("PERF mem %s total=%.1f %s", label, Stats:GetTotalMemoryUsageMb(), table.concat(out, " "))
			)
		end

		tags("before_pieces")
		local done = false
		local t0 = os.clock()
		-- start calls back only when it had something to load; another spec may have loaded them already
		PieceLoader.start(function()
			done = true
		end)
		local function allThere(): boolean
			local assets = ReplicatedStorage:FindFirstChild("Assets")
			local folder = if assets then assets:FindFirstChild("Pieces") else nil
			if folder == nil then
				return false
			end
			for id in PieceAssets do
				if folder:FindFirstChild(id) == nil then
					return false
				end
			end
			return true
		end
		while not done and not allThere() and os.clock() - t0 < 150 do
			task.wait(0.5)
		end
		done = done or allThere()
		local pieces = (ReplicatedStorage:FindFirstChild("Assets") :: Instance):FindFirstChild("Pieces") :: Instance
		print(
			string.format(
				"PERF piece_load done=%s pieces=%d seconds=%.1f",
				tostring(done),
				#pieces:GetChildren(),
				os.clock() - t0
			)
		)
		tags("after_pieces")

		local surfaces: { [string]: any } = {}
		for _, ss in Zones.house.startSurfaces do
			surfaces[ss.id] = ss
		end
		local plots = Instance.new("Folder")
		plots.Name = "PerfPlotsReal"
		plots.Parent = workspace
		local n = 0
		for slot = 0, RoundTuning.MAX_SLOTS - 1 do
			local plot = Instance.new("Model")
			local room = Instance.new("Model")
			HouseBuilder.build(
				room,
				Zones.house,
				CellMap.noEdits(),
				surfaces,
				CFrame.new(RoundTuning.slotX(slot), 0, 0)
			)
			room.Parent = plot
			local f = Instance.new("Folder")
			f.Parent = plot
			for _ = 1, 80 do
				n += 1
				local item = Catalog.items[(n * 7) % #Catalog.items + 1]
				Assembler.build(item.id, 1).Parent = f
			end
			plot.Parent = plots
		end
		local meshParts, parts, inst = 0, 0, 0
		for _, d in plots:GetDescendants() do
			inst += 1
			if d:IsA("MeshPart") then
				meshParts += 1
			end
			if d:IsA("BasePart") then
				parts += 1
			end
		end
		print(string.format("PERF real_lobby_80 inst=%d parts=%d meshparts=%d", inst, parts, meshParts))
		tags("after_lobby")
		plots:Destroy()
		t.ok(done, "every piece finished loading within 150 s")
	end)
end
