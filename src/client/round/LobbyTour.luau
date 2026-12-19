--!strict
-- Eye level walks through the player's own house while the lobby and the round brief wait (the
-- screens a player sits in front of before renovating; phase 6 task 17). Client only and on its own
-- clock, so it never delays a round. Walk after walk along a LobbyWalk route (the whole house, a
-- different part and seed each loop), with ceilings shown, lights on and doors swung open, using
-- the showcase's TourCamera. The next walk is built while the current one plays. setPhase() of any
-- other phase ends it at once and puts the dollhouse camera, cutaway, roof, ceilings, lights,
-- doors and floor marks back. Only the own plot is touched.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Units = require(ReplicatedStorage.Shared.Units)
local Recipe = require(ReplicatedStorage.Shared.furniture.Recipe)
local EditsCodec = require(ReplicatedStorage.Shared.house.EditsCodec)
local HouseGeo = require(ReplicatedStorage.Shared.house.HouseGeo)
local LobbyWalk = require(ReplicatedStorage.Shared.round.LobbyWalk)
local TourPath = require(ReplicatedStorage.Shared.round.TourPath)
local TourShot = require(ReplicatedStorage.Shared.round.TourShot)
local Zones = require(ReplicatedStorage.Shared.zones.Zones)
local CeilingGuard = require("../camera/CeilingGuard")
local Cutaway = require("../camera/Cutaway")
local DollhouseCamera = require("../camera/DollhouseCamera")
local RoofGuard = require("../camera/RoofGuard")
local RoomMarks = require("../camera/RoomMarks")
local LightController = require("../lighting/LightController")
local DoorSwing = require("./DoorSwing")
local RoundClient = require("./RoundClient")
local TourCamera = require("./TourCamera")
local ZoneClient = require("./ZoneClient")

local LobbyTour = {}

local SLICE = 0.004 -- seconds of path building per frame
local RETRY = 1 -- seconds before another try when no walk could be built
local TAIL = 0.5 -- seconds the next walk is ready before the current one ends

local plot: Model? = nil
local origin = CFrame.identity
local generation = 0 -- bumped to end the running loop
local running = false
local showing = false -- the camera is walking: something to put back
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
	local st = RoundClient.state()
	local ok, path = pcall(function(): TourPath.Path?
		local room = house:FindFirstChild("Room")
		local text: any = if room then room:GetAttribute("WallEdits") else nil
		local geo = HouseGeo.shared(Zones.house, EditsCodec.decode(text))
		local made = LobbyWalk.build(
			geo,
			Zones.house.scopes,
			if st then st.round else 0,
			count,
			obstaclesOf(house:FindFirstChild("Furniture")),
			if room then room:GetAttribute("DeckRenovated") == true else false,
			tick
		)
		return made
	end)
	if not ok then
		if mine == generation then
			warn("LobbyTour: tour path failed: " .. tostring(path))
		end
		return nil
	end
	return path :: TourPath.Path?
end

-- Starts the walk along `path`; returns its length in seconds.
local function walk(house: Model, path: TourPath.Path): number
	local seconds = LobbyWalk.durationFor(path)
	if not showing then
		showing = true
		Cutaway.stop() -- the walls stay whole at eye level
		RoomMarks.stop()
		RoofGuard.setToured(house)
		CeilingGuard.setShown(house, true)
		LightController.setViewed(house)
		LightController.setEye(true)
	end
	local began = os.clock()
	TourCamera.beginWalk(path, origin, function(): (number, number)
		return math.min(os.clock() - began, seconds), seconds
	end)
	DoorSwing.apply(house:FindFirstChild("Furniture"), origin, path)
	return seconds
end

local function loop(mine: number)
	local ready: TourPath.Path? = nil
	while mine == generation do
		local house = plot
		if house == nil then
			break
		end
		local path = ready or build(mine, house)
		ready = nil
		if mine ~= generation then
			return
		end
		if path == nil then
			task.wait(RETRY)
		else
			local began = os.clock()
			local seconds = walk(house, path)
			ready = build(mine, house) -- while this one plays
			if mine ~= generation then
				return
			end
			task.wait(math.max(0, seconds - TAIL - (os.clock() - began)))
		end
	end
end

-- True while the phase changing to is the showcase: its tour takes the own house's roof over.
local handoff = false

local function stop()
	generation += 1
	running = false
	if not showing then
		return
	end
	showing = false
	DoorSwing.restore()
	TourCamera.stop() -- also stops the dollhouse camera, which starts again below
	LightController.setEye(false)
	if not handoff then
		RoofGuard.setToured(nil) -- the showcase keeps the own roof off through its lead
	end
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
	-- deferred: the caller finishes setting up the phase's camera first
	task.defer(loop, mine)
end

-- The player's own plot and the world CFrame of its room-local (0, 0).
function LobbyTour.setHouse(house: Instance, at: CFrame)
	plot = house :: Model
	origin = at
end

-- Call first thing on every phase change. The lobby and the brief share one running walk.
function LobbyTour.setPhase(to: Types.RoundPhase?)
	handoff = to == "showcase"
	if to == "lobby" or to == "brief" then
		if not running then
			start()
		end
	elseif running then
		stop()
	end
end

-- The zone changed and the caller restarted the dollhouse camera and cutaway: take them over again
-- with a fresh walk.
function LobbyTour.zoneChanged()
	if running then
		stop()
		start()
	end
end

-- True while the camera walks (the dollhouse camera is off, ceilings are owned here).
function LobbyTour.isWalking(): boolean
	return showing
end

return LobbyTour
