--!strict
-- One copy of the test room per slot (human or bot), in slot i at x = i * 400 studs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local RoundTuning = require(Shared.round.RoundTuning)
local Types = require(Shared.Types)
local Zones = require(Shared.zones.Zones)
local Units = require(Shared.Units)
local RoomBuilder = require("./RoomBuilder")

local MAX_SLOTS = RoundTuning.MAX_SLOTS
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
	zoneId: Types.ZoneId, -- the zone this plot's room shell was built for
	ground: Part,
}
type AttachFn = (slot: number, plot: Model, origin: CFrame, player: Player?) -> ()
type DetachFn = (slot: number) -> ()

local PlotService = {}

export type HouseRef = { slot: number, name: string }

local records: { [Player]: Record } = {}
local slots: { [number]: Record } = {}
local started = false
local remotesRef: Remotes.Remotes? = nil
local attachFn: AttachFn? = nil
local detachFn: DetachFn? = nil
local LOBBY_ZONE: Types.ZoneId = "kitchen"
local currentZone: Types.ZoneId = LOBBY_ZONE -- plots built from now on use this zone

local function freeSlot(): number?
	for i = 0, MAX_SLOTS - 1 do
		if slots[i] == nil then
			return i
		end
	end
	return nil
end

local function groundSizeOf(zone: Types.ZoneDef): Vector3
	return Vector3.new(
		Units.toStuds(zone.size.x + 2 * GROUND_MARGIN + 2 * SPAWN_OFFSET),
		1,
		Units.toStuds(zone.size.z + 2 * GROUND_MARGIN)
	)
end

local function groundPoseOf(zone: Types.ZoneDef, origin: CFrame, groundSize: Vector3): CFrame
	return origin
		* CFrame.new(
			Units.toStuds(zone.size.x / 2),
			-Units.toStuds(GROUND_DROP) - groundSize.Y / 2,
			Units.toStuds(zone.size.z / 2)
		)
end

local function floorOf(room: Model, zone: Types.ZoneDef): Part
	local floorInst = room:FindFirstChild("Floor_" .. zone.rooms[1].id)
	assert(floorInst and floorInst:IsA("Part"), "PlotService: RoomBuilder produced no floor part")
	return floorInst
end

-- No owner or bot attributes: plots replicate to every client and voting is blind.
local function buildPlot(slot: number, origin: CFrame, zoneId: Types.ZoneId): (Model, Part, Part)
	local plot = Instance.new("Model")
	plot.Name = "Plot_" .. slot
	plot:SetAttribute("Slot", slot)

	local zone = Zones.get(zoneId)
	local room = RoomBuilder.build(zone, origin)
	room:SetAttribute("ZoneId", zoneId) -- clients wait for this tag before restarting on a new zone
	local floor = floorOf(room, zone)
	plot.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local groundSize = groundSizeOf(zone)
	local ground = Instance.new("Part")
	ground.Name = "Ground"
	ground.Anchored = true
	ground.Size = groundSize
	ground.CFrame = groundPoseOf(zone, origin, groundSize)
	ground.Color = Color3.fromRGB(120, 130, 110)
	ground.Material = Enum.Material.Grass
	ground.Parent = plot

	room.Parent = plot
	local furniture = Instance.new("Folder")
	furniture.Name = "Furniture"
	furniture.Parent = plot
	plot.Parent = workspace:FindFirstChild("Plots") or error("PlotService: workspace.Plots missing")
	return plot, floor, ground
end

local function create(player: Player?, name: string): Record?
	local slot = freeSlot()
	if slot == nil then
		warn(string.format("PlotService: no free plot for %s (all %d slots in use)", name, MAX_SLOTS))
		return nil
	end
	local origin = CFrame.new(RoundTuning.slotX(slot), 0, 0)
	local plot, floor, ground = buildPlot(slot, origin, currentZone)
	local record: Record = {
		slot = slot,
		plot = plot,
		origin = origin,
		floor = floor,
		ground = ground,
		zoneId = currentZone,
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
	player:SetAttribute("RoomId", record.zoneId)
	player:SetAttribute("PlotSlot", record.slot)
	player:SetAttribute("PlotOrigin", record.origin)
	if remotesRef then
		remotesRef.PlotAssigned:FireClient(player, record.zoneId, record.origin)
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

-- Set the zone for the round. Plots built for another zone get their room shell rebuilt in
-- place (the Room model keeps its identity, so clients keep their reference). All shells are
-- built before any is swapped, and the current zone changes last. Call before
-- HouseService.beginRound so the house reads the new surfaces.
function PlotService.setZone(zoneId: Types.ZoneId)
	assert(Zones.isZoneId(zoneId) and table.find(Zones.available(), zoneId) ~= nil, "PlotService.setZone: bad zone")
	local zone = Zones.get(zoneId)
	-- Build every fresh shell first: a failure here leaves all plots and currentZone untouched.
	local fresh: { [Record]: { model: Model, floor: Part } } = {}
	local ok, err = pcall(function()
		for _, record in slots do
			if record.zoneId ~= zoneId then
				local model = RoomBuilder.build(zone, record.origin)
				fresh[record] = { model = model, floor = floorOf(model, zone) }
			end
		end
	end)
	if not ok then
		for _, built in fresh do
			built.model:Destroy()
		end
		error(err, 0)
	end
	for record, built in fresh do
		local model = built.model
		local oldRoom = record.plot:FindFirstChild("Room")
		if oldRoom ~= nil then
			oldRoom:ClearAllChildren()
			for _, child in model:GetChildren() do
				child.Parent = oldRoom
			end
			oldRoom:SetAttribute("ZoneId", zoneId) -- last, after the new parts
			model:Destroy()
			record.floor = built.floor -- the floor part keeps its identity when reparented
		else
			model:SetAttribute("ZoneId", zoneId)
			model.Parent = record.plot
			record.floor = built.floor
		end
		local size = groundSizeOf(zone)
		record.ground.Size = size
		record.ground.CFrame = groundPoseOf(zone, record.origin, size)
		record.zoneId = zoneId
		if record.player ~= nil then
			record.player:SetAttribute("RoomId", zoneId)
			record.player.ReplicationFocus = record.floor
		end
	end
	currentZone = zoneId -- last: new plots built from now on use the zone
end

function PlotService.zoneId(): Types.ZoneId
	return currentZone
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

-- Slots of bot plots, ascending. Server only: no bot flag leaves through HouseRef or the round state.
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
function PlotService.houses(): { HouseRef }
	local out: { HouseRef } = {}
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
		local target = record.origin
			* CFrame.new(Units.toStuds(-SPAWN_OFFSET), 4, Units.toStuds(Zones.get(record.zoneId).size.z / 2))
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
