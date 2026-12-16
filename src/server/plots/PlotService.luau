--!strict
-- One private copy of the test room per player, in slot i at x = i * 400 studs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local TestRoom = require(Shared.rooms.TestRoom)
local Units = require(Shared.Units)
local RoomBuilder = require("./RoomBuilder")

local MAX_SLOTS = 8
local SLOT_SPACING = 400 -- studs
local GROUND_MARGIN = 3 -- meters of walkable ground around the room
local GROUND_DROP = 0.1 -- meters below the floor surface
local SPAWN_OFFSET = 1.5 -- meters outside the west wall

type Record = { slot: number, plot: Model, origin: CFrame, floor: Part }

local PlotService = {}

local records: { [Player]: Record } = {}
local slots: { [number]: Player } = {}
local started = false

local function freeSlot(): number?
	for i = 0, MAX_SLOTS - 1 do
		if slots[i] == nil then
			return i
		end
	end
	return nil
end

local function buildPlot(slot: number, player: Player, origin: CFrame): (Model, Part)
	local plot = Instance.new("Model")
	plot.Name = "Plot_" .. slot
	plot:SetAttribute("OwnerUserId", player.UserId)
	plot:SetAttribute("Slot", slot)

	local room = RoomBuilder.build(TestRoom, origin)
	local floor = room:FindFirstChild("Floor") :: Part

	local groundSize = Vector3.new(
		Units.toStuds(TestRoom.size.x + 2 * GROUND_MARGIN + 2 * SPAWN_OFFSET),
		1,
		Units.toStuds(TestRoom.size.z + 2 * GROUND_MARGIN)
	)
	local ground = Instance.new("Part")
	ground.Name = "Ground"
	ground.Anchored = true
	ground.Size = groundSize
	ground.CFrame = origin
		* CFrame.new(
			Units.toStuds(TestRoom.size.x / 2),
			-Units.toStuds(GROUND_DROP) - groundSize.Y / 2,
			Units.toStuds(TestRoom.size.z / 2)
		)
	ground.Color = Color3.fromRGB(120, 130, 110)
	ground.Material = Enum.Material.Grass
	ground.Parent = plot

	room.Parent = plot
	local furniture = Instance.new("Folder")
	furniture.Name = "Furniture"
	furniture.Parent = plot
	plot.Parent = workspace:FindFirstChild("Plots") or error("PlotService: workspace.Plots missing")
	return plot, floor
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
	slots[slot] = player
	local plot, floor = buildPlot(slot, player, origin)
	local record: Record = { slot = slot, plot = plot, origin = origin, floor = floor }
	records[player] = record
	player.ReplicationFocus = floor
	return record
end

function PlotService.getPlot(player: Player): (Model?, CFrame?)
	local record = records[player]
	if record then
		return record.plot, record.origin
	end
	return nil, nil
end

function PlotService.start(onAssigned: (player: Player, plot: Model, origin: CFrame) -> ())
	assert(not started, "PlotService.start called twice")
	started = true
	local remotes = Remotes.setupServer()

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
		if not root or records[player] ~= record then
			return
		end
		local pos = CFrame.new(Units.toStuds(-SPAWN_OFFSET), 4, Units.toStuds(TestRoom.size.z / 2))
		character:PivotTo(record.origin * pos)
		remotes.PlotAssigned:FireClient(player, TestRoom.id, record.origin)
	end

	local function onPlayer(player: Player)
		if records[player] then
			return
		end
		local record = assign(player)
		if not record then
			return
		end
		onAssigned(player, record.plot, record.origin)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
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
			record.plot:Destroy()
		end
	end)
end

return PlotService
