--!strict
-- Runs the showcase camera (phase 3 decisions 13 and 14, task 11). begin(show) follows the tour
-- by server time: each house from its startsAt, before view until afterAt, and while compare is
-- held. The cutaway runs on the real room, or on the before-view clone while that is shown.
-- setCompare(held) is the hold-to-compare input for the key (here) and the vote bar (task 12).
-- Phase 6 task 9: each house opens with the overhead shot (the cutaway shot above), then the
-- camera walks the house at eye level along a TourPath built once per slot (the edited house and,
-- for the before view, the start house), with the house's ceilings shown and its lights on. The
-- tour owns CeilingGuard for the toured plot while it runs. Shot timing is TourShot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RoundTuning = require(ReplicatedStorage.Shared.round.RoundTuning)
local TourPath = require(ReplicatedStorage.Shared.round.TourPath)
local TourShot = require(ReplicatedStorage.Shared.round.TourShot)
local TourSchedule = require(ReplicatedStorage.Shared.round.TourSchedule)
local Types = require(ReplicatedStorage.Shared.Types)
local Grid = require(ReplicatedStorage.Shared.placement.Grid)
local EditsCodec = require(ReplicatedStorage.Shared.house.EditsCodec)
local HouseGeo = require(ReplicatedStorage.Shared.house.HouseGeo)
local Recipe = require(ReplicatedStorage.Shared.furniture.Recipe)
local Units = require(ReplicatedStorage.Shared.Units)
local Zones = require(ReplicatedStorage.Shared.zones.Zones)
local ZoneView = require(ReplicatedStorage.Shared.zones.ZoneView)
local ZoneClient = require("./ZoneClient")
local RoofGuard = require("../camera/RoofGuard")
local CeilingGuard = require("../camera/CeilingGuard")
local RoundClient = require("./RoundClient")
local Cutaway = require("../camera/Cutaway")
local BeforeView = require("./BeforeView")
local LightController = require("../lighting/LightController")
local TourCamera = require("./TourCamera")

local ShowcaseTour = {}

local show: { Types.ShowSlot } = {}
local active = false
local conn: RBXScriptConnection? = nil
local compare = false
local tourSlot: number? = nil
local tourZone: Types.ZoneDef? = nil
local ROOM_EDITS = "WallEdits" -- attribute on a plot's Room, set by HouseService (EditsCodec)
local beforeOn = false
local atHome = false
local homeFn: (() -> ())? = nil
local walking = false
local cloneRoot: Instance? = nil -- the before clone's container while it is up
local PREBUILD = 0.4 -- seconds into the slot when the walk path gets built
local PREBUILD_OTHER = 1.0 -- seconds into the slot when the other (before or after) path gets built
local DATA_WAIT = 1.0 -- seconds the plot's edits and furniture get to arrive before the path is built
local tourSince = 0 -- os.clock() when the toured slot started
local ceilingsOn: { Instance } = {} -- what this tour shows ceilings of
-- Paths of the toured slot, built once when first needed. false: no route could be built.
local paths: { after: TourPath.Path | false | nil, before: TourPath.Path | false | nil } = {}
local beforeGeo: { scope: Types.ScopeId, geo: HouseGeo.Geo }? = nil

local function plotOf(slot: number): Model?
	local plots = workspace:FindFirstChild("Plots")
	local p = if plots then plots:FindFirstChild("Plot_" .. slot) else nil
	return if p and p:IsA("Model") then p else nil
end

local function originOf(slot: number): CFrame
	return CFrame.new(RoundTuning.slotX(slot), 0, 0)
end

-- The zone of the toured plot: its own wall edits (the server's WallEdits attribute on the plot's
-- Room, no owner in it) on this round's scope, not the viewer's live zone. Cached per edits string.
local zoneCache: { text: string, scope: string, zone: Types.ZoneDef }? = nil
local function zoneOf(plot: Model): Types.ZoneDef
	local room = plot:FindFirstChild("Room")
	local text: any = if room then room:GetAttribute(ROOM_EDITS) else nil
	local scope = ZoneClient.id()
	local c = zoneCache
	if c ~= nil and type(text) == "string" and c.text == text and c.scope == scope then
		return c.zone
	end
	local zone = ZoneView.forEncoded(scope, text)
	if type(text) == "string" then
		zoneCache = { text = text, scope = scope, zone = zone }
	end
	return zone
end

local function floorRects(origin: CFrame, folder: Instance?): { TourPath.Rect }
	local out: { TourPath.Rect } = {}
	if folder == nil then
		return out
	end
	for _, m in folder:GetChildren() do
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

local function startRects(zone: Types.ZoneDef): { TourPath.Rect }
	local out: { TourPath.Rect } = {}
	for _, p in zone.startItems or {} do
		local info = Recipe.mountInfo(p.itemId)
		local fp = Recipe.footprintOf(p.itemId)
		local c = if fp then Grid.center(p, fp, zone) else nil
		if info and fp and c and info.mount == "floor" then
			table.insert(out, TourShot.obstacle(c.x, c.z, fp.x, fp.z, Grid.angle(p.rot)))
		end
	end
	return out
end

local function buildPath(
	geo: HouseGeo.Geo,
	scope: Types.ScopeId,
	seed: number,
	obstacles: { TourPath.Rect }
): TourPath.Path | false
	local def = Zones.house.scopes[scope]
	if def == nil then
		return false
	end
	local rooms = HouseGeo.scopeRooms(geo, def.seeds)
	local focus = TourShot.focusPoint(geo.zone.rooms, rooms)
	local opts: TourPath.Options = { focus = focus, obstacles = obstacles, eagerClear = nil }
	local ok, path = pcall(TourPath.build, geo, rooms, seed, opts)
	if not ok then
		warn("ShowcaseTour: tour path failed: " .. tostring(path))
		return false
	end
	return (path :: TourPath.Path?) or false
end

-- The walk of the toured house after its edits, or of the start house when `before`. Built the
-- first time a slot asks, then kept until the slot changes.
-- nil: the plot's edits or furniture have not arrived yet (waits up to DATA_WAIT, then builds with
-- what exists), so every viewer builds from the same data when it can.
local function pathOf(plot: Model, origin: CFrame, slot: number, before: boolean): (TourPath.Path | false)?
	local cached = if before then paths.before else paths.after
	if cached ~= nil then
		return cached
	end
	if not before and os.clock() - tourSince < DATA_WAIT then
		local room = plot:FindFirstChild("Room")
		local furniture = plot:FindFirstChild("Furniture")
		if room == nil or room:GetAttribute(ROOM_EDITS) == nil or furniture == nil or #furniture:GetChildren() == 0 then
			return nil
		end
	end
	local scope = ZoneClient.id()
	local st = RoundClient.state()
	local seed = TourShot.seed(if st then st.round else 0, slot)
	local made: TourPath.Path | false
	if before then
		local bg = beforeGeo
		if bg == nil or bg.scope ~= scope then
			bg = { scope = scope, geo = HouseGeo.build(Zones.house, nil) }
			beforeGeo = bg
		end
		made = buildPath((bg :: any).geo, scope, seed, startRects(Zones.get(scope)))
		paths.before = made
	else
		local room = plot:FindFirstChild("Room")
		local text: any = if room then room:GetAttribute(ROOM_EDITS) else nil
		local edits = EditsCodec.decode(text)
		local ok, geo = pcall(HouseGeo.shared, Zones.house, edits)
		if ok then
			made = buildPath(geo :: HouseGeo.Geo, scope, seed, floorRects(origin, plot:FindFirstChild("Furniture")))
		else
			made = false
		end
		paths.after = made
	end
	return made
end

local function setCeilings(list: { Instance })
	for _, inst in ceilingsOn do
		if not table.find(list, inst) then
			CeilingGuard.setShown(inst, false)
		end
	end
	for _, inst in list do
		CeilingGuard.setShown(inst, true)
	end
	ceilingsOn = list
end

-- Ceilings are shown while the camera walks: the toured plot's, or the before clone's.
local function refreshCeilings(plot: Model)
	if not walking then
		setCeilings({})
	elseif beforeOn and cloneRoot ~= nil then
		setCeilings({ cloneRoot })
	else
		setCeilings({ plot })
	end
end

local function cutawayOn(room: Model?, origin: CFrame, zone: Types.ZoneDef)
	Cutaway.stop()
	if room then
		task.spawn(Cutaway.start, room, origin, zone)
	end
end

local function clearTour()
	Cutaway.stop() -- first: it owns the real room's transparency while it runs
	RoofGuard.setToured(nil)
	BeforeView.destroy()
	LightController.setViewed(nil)
	TourCamera.stop()
	setCeilings({})
	table.clear(paths)
	LightController.setEye(false)
	tourSlot, beforeOn, tourZone, walking, cloneRoot = nil, false, nil, false, nil
end

-- The slot the camera frames and its plot: the one on show, or when its plot is gone (owner
-- left) the next slot in the tour whose plot is still there. nil when none is left.
local function targetFor(frame: TourSchedule.Frame): (number?, Model?)
	local plot = plotOf(frame.slot)
	if plot ~= nil then
		return frame.slot, plot
	end
	for i = frame.index + 1, #show do
		local later = plotOf(show[i].slot)
		if later ~= nil then
			return show[i].slot, later
		end
	end
	return nil, nil
end

local function reconcile()
	if not active then
		return
	end
	local frame = TourSchedule.at(show, workspace:GetServerTimeNow())
	if frame == nil then
		return
	end
	local slot, plot = targetFor(frame)
	if slot == nil or plot == nil then
		-- nothing left to show: drop the before view and park the camera on the player's own house
		clearTour()
		if not atHome then
			atHome = true
			if homeFn then
				homeFn()
			end
		end
		return
	end
	atHome = false
	local origin = originOf(slot)
	local now = workspace:GetServerTimeNow()
	local entry: Types.ShowSlot = show[frame.index]
	for _, e in show do
		if e.slot == slot then
			entry = e
		end
	end
	local wantBefore = (frame.before and slot == frame.slot) or compare
	if tourSlot ~= slot then
		clearTour()
		tourSlot = slot
		tourSince = os.clock()
		-- the tour looks from above: this plot's roof stays off while it orbits and walks
		RoofGuard.setToured(plot)
		tourZone = zoneOf(plot)
		LightController.setViewed(plot)
		TourCamera.start(tourZone, origin)
		beforeOn = false
		cutawayOn(plot:FindFirstChild("Room") :: Model?, origin, tourZone)
	end
	local into = now - entry.startsAt
	-- the paths are built a moment into the slot, so the cut to the walk and the before to after
	-- switch have no hitch
	if not walking then
		local shot = TourShot.at(entry, now) -- only until the walk starts
		if shot.stage == "walk" or into >= PREBUILD then
			local path = pathOf(plot, origin, slot, wantBefore)
			if shot.stage == "walk" and path then
				Cutaway.stop() -- the walls stay whole at eye level
				walking = true
				LightController.setEye(true)
				TourCamera.beginWalk(path, origin, function(): (number, number)
					return TourShot.walkClock(entry, workspace:GetServerTimeNow())
				end)
				refreshCeilings(plot)
			end
		end
	end
	if into >= PREBUILD_OTHER then
		if wantBefore then
			if paths.after == nil then
				pathOf(plot, origin, slot, false)
			end
		elseif paths.before == nil then
			pathOf(plot, origin, slot, true)
		end
	end
	if wantBefore and not beforeOn then
		Cutaway.stop()
		beforeOn = true
		-- the before house is the start house, whatever the plot's edits
		local clone = BeforeView.show(plot, origin)
		LightController.setViewed(clone)
		cloneRoot = if clone then clone.Parent else nil
		if walking then
			local path = pathOf(plot, origin, slot, true)
			if path then
				TourCamera.setPath(path)
			end
			refreshCeilings(plot)
		else
			cutawayOn(clone, origin, Zones.get(ZoneClient.id()))
		end
	elseif not wantBefore and beforeOn then
		Cutaway.stop()
		BeforeView.hide()
		beforeOn = false
		cloneRoot = nil
		LightController.setViewed(plot)
		if walking then
			local path = pathOf(plot, origin, slot, false)
			if path then
				TourCamera.setPath(path)
			end
			refreshCeilings(plot)
		else
			cutawayOn(plot:FindFirstChild("Room") :: Model?, origin, tourZone or ZoneClient.get())
		end
	end
end

-- Called when the tour has no plot left to frame: the caller puts the camera on the player's own
-- house. Runs once per such stretch.
function ShowcaseTour.setHome(fn: () -> ())
	homeFn = fn
end

-- True while a tour runs and this slot's plot is gone (owner left), so the vote bar can treat
-- the house as inactive.
function ShowcaseTour.isGone(slot: number): boolean
	return active and plotOf(slot) == nil
end

-- Starts or updates the tour. Safe to call again with a new list.
function ShowcaseTour.begin(list: { Types.ShowSlot })
	show = list
	if active then
		return
	end
	active = true
	conn = RunService.Heartbeat:Connect(reconcile)
	reconcile()
end

-- Ends the tour and the before view, restoring the real houses. Returns true when a tour was
-- running, so the caller knows to restart the camera on the player's own house.
function ShowcaseTour.finish(): boolean
	local was = active
	if was then
		active = false
		if conn then
			conn:Disconnect()
			conn = nil
		end
		clearTour()
	end
	compare = false
	atHome = false
	return was
end

-- Hold to compare: the before view stays on while held.
function ShowcaseTour.setCompare(held: boolean)
	compare = held
	reconcile()
end

function ShowcaseTour.isActive(): boolean
	return active
end

return ShowcaseTour
