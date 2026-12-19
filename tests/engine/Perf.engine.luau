--!strict
-- Phone performance audit (phase 7 perf). Not a pass/fail gate on looks: it builds a full lobby
-- (12 plots, each the 1994 house), fills each plot with catalog furniture, and prints PERF lines
-- (instance, part and memory counts) that docs/plans/reports/perf-audit.md quotes. The asserts
-- are the load-speed rules and a few generous ceilings so a regression shows up as a FAIL.
local T = require(script.Parent.Parent.T)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Stats = game:GetService("Stats")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local HouseBuilder = require(ServerScriptService.Server.plots.HouseBuilder) :: any
local Zones = require(Shared.zones.Zones) :: any
local CellMap = require(Shared.house.CellMap) :: any
local Assembler = require(Shared.furniture.Assembler) :: any
local Catalog = require(Shared.furniture.Catalog) :: any
local RoundTuning = require(Shared.round.RoundTuning) :: any

local function mem(): number
	local ok, v = pcall(function()
		return Stats:GetTotalMemoryUsageMb()
	end)
	return if ok then v else -1
end

type Counts = {
	parts: number,
	mesh: number,
	wedge: number,
	other: number,
	inst: number,
	textures: number,
	lights: number,
}

local function count(root: Instance): Counts
	local c: Counts = { parts = 0, mesh = 0, wedge = 0, other = 0, inst = 0, textures = 0, lights = 0 }
	for _, d in root:GetDescendants() do
		c.inst += 1
		if d:IsA("MeshPart") then
			c.mesh += 1
			c.parts += 1
		elseif d:IsA("WedgePart") then
			c.wedge += 1
			c.parts += 1
		elseif d:IsA("BasePart") then
			c.other += 1
			c.parts += 1
		elseif d:IsA("Texture") or d:IsA("Decal") or d:IsA("SurfaceAppearance") then
			c.textures += 1
		elseif d:IsA("Light") then
			c.lights += 1
		end
	end
	return c
end

local function fmt(label: string, c: Counts)
	print(
		string.format(
			"PERF %s inst=%d parts=%d meshparts=%d wedges=%d plainparts=%d textures=%d lights=%d",
			label,
			c.inst,
			c.parts,
			c.mesh,
			c.wedge,
			c.other,
			c.textures,
			c.lights
		)
	)
end

return function(t: T.Api)
	local plots = Instance.new("Folder")
	plots.Name = "PerfPlots"
	plots.Parent = workspace
	local surfaces: { [string]: any } = {}
	for _, ss in Zones.house.startSurfaces do
		surfaces[ss.id] = ss
	end

	t.test("12 empty plots", function()
		local m0 = mem()
		local t0 = os.clock()
		for slot = 0, RoundTuning.MAX_SLOTS - 1 do
			local plot = Instance.new("Model")
			plot.Name = "Plot_" .. slot
			local room = Instance.new("Model")
			room.Name = "Room"
			HouseBuilder.build(
				room,
				Zones.house,
				CellMap.noEdits(),
				surfaces,
				CFrame.new(RoundTuning.slotX(slot), 0, 0)
			)
			room.Parent = plot
			local f = Instance.new("Folder")
			f.Name = "Furniture"
			f.Parent = plot
			plot.Parent = plots
		end
		local dt = os.clock() - t0
		local one = count(plots:GetChildren()[1])
		fmt("house_one_plot", one)
		fmt("house_12_plots", count(plots))
		print(string.format("PERF build12_seconds=%.2f mem_before=%.1f mem_after=%.1f", dt, m0, mem()))
		-- where one house's parts live: Room's direct children (folders and models), and Wall runs by name
		local room = plots:GetChildren()[1]:FindFirstChild("Room") :: Instance
		local names: { string } = {}
		local per: { [string]: number } = {}
		for _, ch in room:GetChildren() do
			local n = 0
			for _, d in ch:GetDescendants() do
				if d:IsA("BasePart") then
					n += 1
				end
			end
			if ch:IsA("BasePart") then
				n += 1
			end
			per[ch.Name .. ":" .. ch.ClassName] = n
		end
		for k in per do
			table.insert(names, k)
		end
		table.sort(names, function(a, b)
			return per[a] > per[b]
		end)
		for i = 1, math.min(25, #names) do
			print(string.format("PERF house_breakdown %s parts=%d", names[i], per[names[i]]))
		end
		local lot = plots:GetChildren()[1]:FindFirstChild("Room") :: Instance
		print("PERF room_children=" .. #lot:GetChildren())
		for _, wname in { "Wall_w_hall_south", "Wall_ex_n_dining", "Wall_ex_s_living", "Lot" } do
			local w = lot:FindFirstChild(wname)
			if w ~= nil then
				local byName: { [string]: number } = {}
				for _, d in w:GetDescendants() do
					if d:IsA("BasePart") then
						local key = d.Name .. "/" .. (if d.Parent ~= nil then d.Parent.Name else "")
						byName[key] = (byName[key] or 0) + 1
					end
				end
				local parts: { string } = {}
				for k, v in byName do
					table.insert(parts, k .. "=" .. v)
				end
				table.sort(parts)
				print("PERF wall_detail " .. wname .. " " .. table.concat(parts, " "))
			end
		end
		t.ok(one.parts < 3000, "one plot's house parts " .. one.parts)
	end)

	local itemCounts: { { id: string, parts: number, inst: number } } = {}
	t.test("every catalog item", function()
		local sumParts = 0
		for _, item in Catalog.items do
			local model = Assembler.build(item.id, 1)
			local c = count(model)
			table.insert(itemCounts, { id = item.id, parts = c.parts, inst = c.inst })
			sumParts += c.parts
			model:Destroy()
		end
		table.sort(itemCounts, function(a: any, b: any)
			return a.parts > b.parts
		end)
		print(
			string.format(
				"PERF catalog_items=%d total_parts=%d avg_parts=%.2f",
				#Catalog.items,
				sumParts,
				sumParts / #Catalog.items
			)
		)
		for i = 1, math.min(15, #itemCounts) do
			print(
				string.format(
					"PERF top_parts %s parts=%d inst=%d",
					itemCounts[i].id,
					itemCounts[i].parts,
					itemCounts[i].inst
				)
			)
		end
	end)

	-- A busy round: every plot gets PER_PLOT items cycling through the whole catalog, then the
	-- same again at the heavy end (the items with most parts).
	for _, per in { 40, 80 } do
		t.test(string.format("12 plots with %d items each", per), function()
			local m0 = mem()
			local made: { Model } = {}
			local items = Catalog.items
			local n = 0
			for _, plot in plots:GetChildren() do
				local furniture = plot:FindFirstChild("Furniture")
				if furniture ~= nil then
					for _ = 1, per do
						n += 1
						local item = items[(n * 7) % #items + 1]
						local model = Assembler.build(item.id, 1)
						model.Parent = furniture
						table.insert(made, model)
					end
				end
			end
			local c = count(plots)
			fmt(string.format("scene_12_plots_%d_items", per), c)
			print(string.format("PERF scene_%d mem_before=%.1f mem_after=%.1f", per, m0, mem()))
			t.ok(c.parts < 40000, "total parts " .. c.parts)
			for _, m in made do
				m:Destroy()
			end
		end)
	end

	t.test("cleanup", function()
		plots:Destroy()
	end)
end
