--!strict
-- One copy of the test room per slot (human or bot), in slot i at x = i * 400 studs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local RoundTuning = require(Shared.round.RoundTuning)
local Types = require(Shared.Types)
local TestZone = require(Shared.zones.TestZone)
local Units = require(Shared.Units)
local RoomBuilder = require("./RoomBuilder")

local MAX_SLOTS = RoundTuning.MAX_SLOTS
local SLOT_SPACING = RoundTuning.SLOT_SPACING
local GROUND_MARGIN = 3 -- meters of walkable ground around the room
local GROUND_DROP = 0.1 -- meters below the floor surface
local SPAWN_OFFSET = 1.5 -- meters outside the west wall

type Record = {
	slot: number,
	plot: Model,
	origin: CFrame,
	floor: Part,
	player: Player?,
	name: string,
	bot: boolean,
	conn: RBXScriptConnection?,
}
type AttachFn = (slot: number, plot: Model, origin: CFrame, player: Player?) -> ()
type DetachFn = (slot: number) -> ()

local PlotService = {}

local records: { [Player]: Record } = {}
local slots: { [number]: Record } = {}
local started = false
local remotesRef: Remotes.Remotes? = nil
local attachFn: AttachFn? = nil
local detachFn: DetachFn? = nil

local function freeSlot(): number?
	for i = 0, MAX_SLOTS - 1 do
		if slots[i] == nil then
			return i
		end
	end
	return nil
end

-- No owner or bot attributes: plots replicate to every client and voting is blind.
local function buildPlot(slot: number, origin: CFrame): (Model, Part)
	local plot = Instance.new("Model")
	plot.Name = "Plot_" .. slot
	plot:SetAttribute("Slot", slot)

	local room = RoomBuilder.build(TestZone, origin)
	local floorInst = room:FindFirstChild("Floor_" .. TestZone.rooms[1].id)
	assert(floorInst and floorInst:IsA("Part"), "PlotService: RoomBuilder produced no floor part")
	local floor = floorInst
	plot.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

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
	return plot, floor
end

local function create(player: Player?, name: string): Record?
	local slot = freeSlot()
	if slot == nil then
		warn(string.format("PlotService: no free plot for %s (all %d slots in use)", name, MAX_SLOTS))
		return nil
	end
	local origin = CFrame.new(slot * SLOT_SPACING, 0, 0)
	local plot, floor = buildPlot(slot, origin)
	local record: Record = {
		slot = slot,
		plot = plot,
		origin = origin,
		floor = floor,
		player = player,
		name = name,
		bot = player == nil,
	}
	slots[slot] = record
	return record
end

local function assign(player: Player): Record?
	if records[player] then
		return records[player]
	end
	local record = create(player, player.DisplayName)
	if not record then
		return nil
	end
	records[player] = record
	player.ReplicationFocus = record.floor
	-- the client reads its plot from these attributes; PlotOrigin goes last
	player:SetAttribute("RoomId", TestZone.id)
	player:SetAttribute("PlotSlot", record.slot)
	player:SetAttribute("PlotOrigin", record.origin)
	if remotesRef then
		remotesRef.PlotAssigned:FireClient(player, TestZone.id, record.origin)
	end
	return record
end

local function release(record: Record)
	if slots[record.slot] ~= record then
		return
	end
	slots[record.slot] = nil
	if record.player then
		records[record.player] = nil
	end
	if record.conn then
		record.conn:Disconnect()
	end
	if detachFn then
		local ok, err = pcall(detachFn, record.slot)
		if not ok then
			warn("PlotService: onDetach failed: " .. tostring(err))
		end
	end
	record.plot:Destroy()
end

-- Add a bot plot. Returns its slot, or nil when every slot is taken.
function PlotService.addBot(name: string): number?
	assert(started, "PlotService.start not called")
	local record = create(nil, name)
	if not record then
		return nil
	end
	if attachFn then
		local ok, err = pcall(attachFn, record.slot, record.plot, record.origin, nil)
		if not ok then
			warn("PlotService: bot attach failed: " .. tostring(err))
			release(record) -- frees the slot, calls detach and destroys the plot
			return nil
		end
	end
	return record.slot
end

function PlotService.removeBot(slot: number)
	local record = slots[slot]
	if record and record.bot then
		release(record)
	end
end

function PlotService.slotOf(player: Player): number?
	local record = records[player]
	return if record then record.slot else nil
end

-- Slots of bot plots, ascending. Server only: no bot flag leaves through HouseRef.
function PlotService.botSlots(): { number }
	local out: { number } = {}
	for slot = 0, MAX_SLOTS - 1 do
		local record = slots[slot]
		if record and record.bot then
			table.insert(out, slot)
		end
	end
	return out
end

-- Every attached plot, slot ascending.
function PlotService.houses(): { Types.HouseRef }
	local out: { Types.HouseRef } = {}
	for slot = 0, MAX_SLOTS - 1 do
		local record = slots[slot]
		if record then
			table.insert(out, { slot = slot, name = record.name })
		end
	end
	return out
end

function PlotService.getPlot(player: Player): (Model?, CFrame?)
	local record = records[player]
	if record then
		return record.plot, record.origin
	end
	return nil, nil
end

-- Remotes come from Main, which is the only caller of Remotes.setupServer (it must run first).
function PlotService.start(remotes: Remotes.Remotes, onAttach: AttachFn, onDetach: DetachFn)
	assert(not started, "PlotService.start called twice")
	started = true
	remotesRef = remotes
	attachFn = onAttach
	detachFn = onDetach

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
		task.spawn(onAttach, record.slot, record.plot, record.origin, player)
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
			release(record)
		end
	end)
end

return PlotService
