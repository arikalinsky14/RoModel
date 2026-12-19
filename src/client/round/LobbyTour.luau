--!strict
-- Eye level walks through the player's own house while the lobby and the brief wait (the screens a
-- player sits in front of before renovating). Client only and on its own clock, so it never delays a
-- round. Walk after walk along a TourPath with ceilings shown and lights on; the brief walks its own
-- zone, the lobby takes the scopes in turn. setPhase() of any other phase ends it at once and puts
-- the dollhouse camera, cutaway, ceilings, lights, doors and floor marks back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local Units = require(ReplicatedStorage.Shared.Units)
local Recipe = require(ReplicatedStorage.Shared.furniture.Recipe)
local EditsCodec = require(ReplicatedStorage.Shared.house.EditsCodec)
local HouseGeo = require(ReplicatedStorage.Shared.house.HouseGeo)
local TourPath = require(ReplicatedStorage.Shared.round.TourPath)
local TourPlan = require(ReplicatedStorage.Shared.round.TourPlan)
local TourShot = require(ReplicatedStorage.Shared.round.TourShot)
local Zones = require(ReplicatedStorage.Shared.zones.Zones)
local CeilingGuard = require("../camera/CeilingGuard")
local Cutaway = require("../camera/Cutaway")
local DollhouseCamera = require("../camera/DollhouseCamera")
local RoomMarks = require("../camera/RoomMarks")
local LightController = require("../lighting/LightController")
local DoorSwing = require("./DoorSwing")
local TourCamera = require("./TourCamera")
local ZoneClient = require("./ZoneClient")

local LobbyTour = {}

local WALK = 13 -- seconds of one walk, as in the showcase
local SLICE = 0.004 -- seconds of path building per frame
local RETRY = 1 -- seconds before another try when no walk could be built
local SCOPES: { Types.ScopeId } = { "kitchen", "living", "bath" }

local plot: Model? = nil
local origin = CFrame.identity
local phase: Types.RoundPhase? = nil
local generation = 0 -- bumped to end the running loop
local running = false
local showing = false -- the camera is walking: something to put back
local conn: RBXScriptConnection? = nil
local count = 0

local function obstaclesOf(furniture: Instance?): { TourPath.Rect }
	local out: { TourPath.Rect } = {}
	if furniture == nil then
		return out
	end
	for _, m in furniture:GetChildren() do
		local itemId = m:GetAttribute("ItemId")
		if m:IsA("Model") and type(itemId) == "string" and m:GetAttribute("MountedOn") == nil then
			local info = Recipe.mountInfo(itemId)
			local fp = Recipe.footprintOf(itemId)
			if info and fp and info.mount == "floor" then
				local rel = origin:ToObjectSpace(m:GetPivot())
				local _, yaw = rel:ToEulerAnglesYXZ()
				table.insert(
					out,
					TourShot.obstacle(Units.toMeters(rel.Position.X), Units.toMeters(rel.Position.Z), fp.x, fp.z, yaw)
				)
			end
		end
	end
	return out
end

-- The next walk, built a slice of a frame at a time. nil when it cannot be built.
local function build(mine: number, house: Model): TourPath.Path?
	count += 1
	local scope: Types.ScopeId = if phase == "brief" then ZoneClient.id() else SCOPES[(count - 1) % #SCOPES + 1]
	local def = Zones.house.scopes[scope]
	if def == nil then
		return nil
	end
	local limit = os.clock() + SLICE
	local function tick()
		if os.clock() >= limit and coroutine.isyieldable() then
			task.wait()
			limit = os.clock() + SLICE
			if mine ~= generation then
				error("stopped")
			end
		end
	end
	local ok, path = pcall(function(): TourPath.Path?
		local room = house:FindFirstChild("Room")
		local text: any = if room then room:GetAttribute("WallEdits") else nil
		local geo = HouseGeo.shared(Zones.house, EditsCodec.decode(text))
		local plan = TourPlan.inputs(
			geo,
			def.seeds,
			obstaclesOf(house:FindFirstChild("Furniture")),
			WALK,
			count,
			if room then room:GetAttribute("DeckRenovated") == true else false,
			tick
		)
		return TourPath.build(geo, plan.rooms, count, plan.opts)
	end)
	if not ok then
		if mine == generation then
			warn("LobbyTour: tour path failed: " .. tostring(path))
		end
		return nil
	end
	return path :: TourPath.Path?
end

local function walk(house: Model, path: TourPath.Path)
	showing = true
	Cutaway.stop() -- the walls stay whole at eye level
	RoomMarks.stop()
	CeilingGuard.setShown(house, true)
	LightController.setViewed(house)
	LightController.setEye(true)
	local began = os.clock()
	TourCamera.beginWalk(path, origin, function(): (number, number)
		return math.min(os.clock() - began, WALK), WALK
	end)
	DoorSwing.apply(house:FindFirstChild("Furniture"), origin, path)
end

local function loop(mine: number)
	while mine == generation do
		local house = plot
		if house == nil then
			break
		end
		local path = build(mine, house)
		if mine ~= generation then
			return
		end
		if path == nil then
			task.wait(RETRY)
		else
			walk(house, path)
			task.wait(WALK)
		end
	end
end

local function stop()
	generation += 1
	running = false
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if not showing then
		return
	end
	showing = false
	DoorSwing.restore()
	TourCamera.stop() -- also stops the dollhouse camera, which starts again below
	LightController.setEye(false)
	local house = plot
	if house == nil then
		return
	end
	CeilingGuard.setShown(house, false)
	local zone = ZoneClient.get()
	DollhouseCamera.start(zone, origin)
	DollhouseCamera.setControlEnabled(false)
	DollhouseCamera.orbit(true)
	local room = house:FindFirstChild("Room")
	if room then
		task.spawn(Cutaway.start, room :: Model, origin, zone)
	end
	RoomMarks.start(zone, origin)
end

local function start()
	running = true
	generation += 1
	local mine = generation
	conn = RunService.Heartbeat:Connect(function()
		local cam = workspace.CurrentCamera
		if showing and cam then
			local at = origin:PointToObjectSpace(cam.CFrame.Position)
			DoorSwing.update(Units.toMeters(at.X), Units.toMeters(at.Z))
		end
	end)
	-- deferred: the caller finishes setting up the phase's camera first
	task.defer(loop, mine)
end

-- The player's own plot and the world CFrame of its room-local (0, 0).
function LobbyTour.setHouse(house: Instance, at: CFrame)
	plot = house :: Model
	origin = at
end

-- Call first thing on every phase change.
function LobbyTour.setPhase(to: Types.RoundPhase?)
	phase = to
	if to == "lobby" or to == "brief" then
		if not running then
			start()
		elseif to == "brief" then
			-- the brief's zone is what matters now: a fresh walk of it
			stop()
			start()
		end
	elseif running then
		stop()
	end
end

-- The zone changed and the caller restarted the dollhouse camera and cutaway: take them over again
-- with a walk of the new zone.
function LobbyTour.zoneChanged()
	if running then
		stop()
		start()
	end
end

return LobbyTour
