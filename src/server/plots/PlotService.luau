--!strict
-- One house and lot per slot (human or bot), in slot i at x = i * SLOT_SPACING studs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local RoundTuning = require(Shared.round.RoundTuning)
local Types = require(Shared.Types)
local Zones = require(Shared.zones.Zones)
local Units = require(Shared.Units)
local CellMap = require(Shared.house.CellMap)
local HouseBuilder = require("./HouseBuilder")

local MAX_SLOTS = RoundTuning.MAX_SLOTS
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
	zoneId: Types.ZoneId, -- the scope this plot is playing (the house itself is the same for every scope)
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
local plotsShared = false -- every player holds every plot (see setShared); false means own plot only
local roofShown = true -- the lobby shows the whole house with its roof; renovate hides it

local function freeSlot(): number?
	for i = 0, MAX_SLOTS - 1 do
		if slots[i] == nil then
			return i
		end
	end
	return nil
end

-- Start looks of every house surface by id, for HouseBuilder.
local startSurfaces: { [string]: Types.StartSurface } = {}
for _, ss in Zones.house.startSurfaces do
	startSurfaces[ss.id] = ss
end

-- Roof parts follow the plot's RoofShown attribute: hidden roofs are invisible and ignore raycasts,
-- so the dollhouse camera and placement rays pass through them.
local function applyRoof(plot: Model, shown: boolean)
	plot:SetAttribute("RoofShown", shown)
	local room = plot:FindFirstChild("Room")
	local roof = if room ~= nil then room:FindFirstChild("Roof") else nil
	if roof == nil then
		return
	end
	for _, inst in roof:GetDescendants() do
		if inst:IsA("BasePart") then
			inst.Transparency = if shown then 0 else 1
			inst.CanQuery = shown
		end
	end
end

-- The unedited start house, built once into ReplicatedStorage for the client's before view (task
-- 16a): painted with the start looks, at the world origin, no roof, and no plot or owner in it.
local START_HOUSE = "StartHouse"
local function buildStartHouse()
	if ReplicatedStorage:FindFirstChild(START_HOUSE) ~= nil then
		return
	end
	local model = Instance.new("Model")
	model.Name = START_HOUSE
	HouseBuilder.build(model, Zones.house, CellMap.noEdits(), startSurfaces, CFrame.new())
	local roof = model:FindFirstChild("Roof")
	if roof ~= nil then
		roof:Destroy()
	end
	model.Parent = ReplicatedStorage
end

-- No owner or bot attributes: plots replicate to every client and voting is blind.
local function buildPlot(slot: number, origin: CFrame, zoneId: Types.ZoneId): (Model, Part)
	local plot = Instance.new("Model")
	plot.Name = "Plot_" .. slot
	plot:SetAttribute("Slot", slot)

	local room = Instance.new("Model")
	room.Name = "Room"
	HouseBuilder.build(room, Zones.house, CellMap.noEdits(), startSurfaces, origin)
	room:SetAttribute("ZoneId", zoneId) -- clients wait for this tag before restarting on a new zone
	local foundation = room:FindFirstChild("Foundation")
	assert(foundation and foundation:IsA("Part"), "PlotService: HouseBuilder produced no foundation")
	-- Perf audit: only the owner (and everyone, while shared) keeps this plot loaded; the other
	-- plots stream out of range during renovate. Owners are added in refreshPersistent.
	plot.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer

	room.Parent = plot
	local furniture = Instance.new("Folder")
	furniture.Name = "Furniture"
	furniture.Parent = plot
	applyRoof(plot, roofShown)
	plot.Parent = workspace:FindFirstChild("Plots") or error("PlotService: workspace.Plots missing")
	return plot, foundation
end

-- Who keeps which plot loaded: its owner always, every player while plotsShared. Idempotent.
local function refreshPersistent(record: Record)
	for _, p in Players:GetPlayers() do
		local want = plotsShared or record.player == p
		local ok, err = pcall(function()
			if want then
				record.plot:AddPersistentPlayer(p)
			else
				record.plot:RemovePersistentPlayer(p)
			end
		end)
		if not ok then
			warn("PlotService: persistent player update failed: " .. tostring(err))
		end
	end
end

local function create(player: Player?, name: string): Record?
	local slot = freeSlot()
	if slot == nil then
		warn(string.format("PlotService: no free plot for %s (all %d slots in use)", name, MAX_SLOTS))
		return nil
	end
	local origin = CFrame.new(RoundTuning.slotX(slot), 0, 0)
	local plot, floor = buildPlot(slot, origin, currentZone)
	local record: Record = {
		slot = slot,
		plot = plot,
		origin = origin,
		floor = floor,
		zoneId = currentZone,
		player = player,
		name = name,
		bot = player == nil,
	}
	slots[slot] = record
	refreshPersistent(record)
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

-- Set the scope for the round. Every plot already holds the whole house, so nothing is rebuilt:
-- the Room tag and the owner's attribute change, and HouseService.beginRound resets the wall edits
-- (HouseBuilder.update restores the start house). Call before HouseService.beginRound.
function PlotService.setZone(zoneId: Types.ZoneId)
	assert(Zones.isZoneId(zoneId) and table.find(Zones.available(), zoneId) ~= nil, "PlotService.setZone: bad zone")
	for _, record in slots do
		local room = record.plot:FindFirstChild("Room")
		if room ~= nil then
			room:SetAttribute("ZoneId", zoneId)
		end
		record.zoneId = zoneId
		if record.player ~= nil then
			record.player:SetAttribute("RoomId", zoneId)
		end
	end
	currentZone = zoneId -- last: new plots built from now on use the zone
end

-- Show or hide every plot's roof (RoundService: hidden in renovate only). New plots follow it.
function PlotService.setRoofShown(shown: boolean)
	roofShown = shown
	for _, record in slots do
		applyRoof(record.plot, shown)
	end
end

-- Waits for every plot to reach this player (one request per plot, in slot order), so the client's
-- tour never meets a plot that has not streamed in. Stops when plots stop being shared.
local function streamAll(player: Player)
	for slot = 0, MAX_SLOTS - 1 do
		local record = slots[slot]
		if record ~= nil and record.player ~= player and plotsShared and player.Parent ~= nil then
			local ok, err = pcall(function()
				player:RequestStreamAroundAsync(record.floor.Position)
			end)
			if not ok then
				warn("PlotService: streaming plot " .. slot .. " failed: " .. tostring(err))
			end
		end
	end
end

-- Share every plot with every player (showcase, results, lobby, brief and the end of renovate) or
-- only with its owner (renovate). RoundService calls it from RoundTuning.plotsShared.
function PlotService.setShared(shared: boolean)
	if plotsShared == shared then
		return
	end
	plotsShared = shared
	for _, record in slots do
		refreshPersistent(record)
	end
	if shared then
		for _, player in Players:GetPlayers() do
			task.spawn(streamAll, player)
		end
	end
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

	buildStartHouse()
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
		for _, other in slots do
			refreshPersistent(other) -- the new player holds their own plot, and all of them while shared
		end
		if plotsShared then
			task.spawn(streamAll, player)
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
