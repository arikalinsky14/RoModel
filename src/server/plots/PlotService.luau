--!strict
-- One private copy of the test room per player, in slot i at x = i * 400 studs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local TestZone = require(Shared.zones.TestZone)
local Units = require(Shared.Units)
local RoomBuilder = require("./RoomBuilder")

local MAX_SLOTS = 8
local SLOT_SPACING = 400 -- studs
local GROUND_MARGIN = 3 -- meters of walkable ground around the room
local GROUND_DROP = 0.1 -- meters below the floor surface
local SPAWN_OFFSET = 1.5 -- meters outside the west wall

type Record = { slot: number, plot: Model, origin: CFrame, floor: Part, conn: RBXScriptConnection? }

local PlotService = {}

local records: { [Player]: Record } = {}
local slots: { [number]: Player } = {}
local started = false
local remotesRef: Remotes.Remotes? = nil

local function freeSlot(): number?
	for i = 0, MAX_SLOTS - 1 do
		if slots[i] == nil then
			return i
		end
	end
	return nil
end

local function buildPlot(slot: number, player: Player, origin: CFrame): (Model, Part, Model)
	local plot = Instance.new("Model")
	plot.Name = "Plot_" .. slot
	plot:SetAttribute("OwnerUserId", player.UserId)
	plot:SetAttribute("Slot", slot)

	local room = RoomBuilder.build(TestZone, origin)
	local floorInst = room:FindFirstChild("Floor_" .. TestZone.rooms[1].id)
	assert(floorInst and floorInst:IsA("Part"), "PlotService: RoomBuilder produced no floor part")
	local floor = floorInst
	room.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer

	local groundSize = Vector3.new(
		Units.toStuds(TestZone.size.x + 2 * GROUND_MARGIN + 2 * SPAWN_OFFSET),
		1,
		Units.toStuds(TestZone.size.z + 2 * GROUND_MARGIN)
	)
	local ground = Instance.new("Part")
	ground.Name = "Ground"
	ground.Anchored = true
	ground.Size = groundSize
	ground.CFrame = origin
		* CFrame.new(
			Units.toStuds(TestZone.size.x / 2),
			-Units.toStuds(GROUND_DROP) - groundSize.Y / 2,
			Units.toStuds(TestZone.size.z / 2)
		)
	ground.Color = Color3.fromRGB(120, 130, 110)
	ground.Material = Enum.Material.Grass
	ground.Parent = plot

	room.Parent = plot
	local furniture = Instance.new("Folder")
	furniture.Name = "Furniture"
	furniture.Parent = plot
	plot.Parent = workspace:FindFirstChild("Plots") or error("PlotService: workspace.Plots missing")
	return plot, floor, room
end

local function assign(player: Player): Record?
	if records[player] then
		return records[player]
	end
	local slot = freeSlot()
	if slot == nil then
		warn(string.format("PlotService: no free plot for %s (all %d slots in use)", player.Name, MAX_SLOTS))
		return nil
	end
	local origin = CFrame.new(slot * SLOT_SPACING, 0, 0)
	local plot, floor, room = buildPlot(slot, player, origin)
	slots[slot] = player
	local record: Record = { slot = slot, plot = plot, origin = origin, floor = floor }
	records[player] = record
	room:AddPersistentPlayer(player)
	player.ReplicationFocus = floor
	-- the client reads its plot from these attributes; PlotOrigin goes last
	player:SetAttribute("RoomId", TestZone.id)
	player:SetAttribute("PlotSlot", slot)
	player:SetAttribute("PlotOrigin", origin)
	if remotesRef then
		remotesRef.PlotAssigned:FireClient(player, TestZone.id, origin)
	end
	return record
end

function PlotService.getPlot(player: Player): (Model?, CFrame?)
	local record = records[player]
	if record then
		return record.plot, record.origin
	end
	return nil, nil
end

-- Remotes come from Main, which is the only caller of Remotes.setupServer (it must run first).
function PlotService.start(remotes: Remotes.Remotes, onAssigned: (player: Player, plot: Model, origin: CFrame) -> ())
	assert(not started, "PlotService.start called twice")
	started = true
	remotesRef = remotes

	if not workspace:FindFirstChild("Plots") then
		local folder = Instance.new("Folder")
		folder.Name = "Plots"
		folder.Parent = workspace
	end

	local function onCharacter(player: Player, character: Model)
		local record = records[player]
		if not record then
			return
		end
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if not root then
			warn(string.format("PlotService: %s has no HumanoidRootPart after 10 s", player.Name))
			return
		end
		if records[player] ~= record then
			return
		end
		local target = record.origin * CFrame.new(Units.toStuds(-SPAWN_OFFSET), 4, Units.toStuds(TestZone.size.z / 2))
		local ok, err = pcall(function()
			player:RequestStreamAroundAsync(target.Position)
		end)
		if not ok then
			warn("PlotService: RequestStreamAroundAsync failed: " .. tostring(err))
		end
		if records[player] ~= record or character.Parent == nil then
			return
		end
		character:PivotTo(target)
	end

	local function onPlayer(player: Player)
		if records[player] then
			return
		end
		local record = assign(player)
		if not record then
			return
		end
		record.conn = player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		task.spawn(onAssigned, player, record.plot, record.origin)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		local record = records[player]
		if record then
			records[player] = nil
			slots[record.slot] = nil
			if record.conn then
				record.conn:Disconnect()
			end
			record.plot:Destroy()
		end
	end)
end

return PlotService
