--!strict
-- Runs the showcase camera (phase 3 decisions 13 and 14, task 11). begin(show) follows the tour
-- by server time: each house from its startsAt, before view until afterAt, and while compare is
-- held. The cutaway runs on the real room, or on the before-view clone while that is shown.
-- setCompare(held) is the hold-to-compare input for the key (here) and the vote bar (task 12).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RoundTuning = require(ReplicatedStorage.Shared.round.RoundTuning)
local TourSchedule = require(ReplicatedStorage.Shared.round.TourSchedule)
local Types = require(ReplicatedStorage.Shared.Types)
local Zones = require(ReplicatedStorage.Shared.zones.Zones)
local ZoneView = require(ReplicatedStorage.Shared.zones.ZoneView)
local ZoneClient = require("./ZoneClient")
local RoofGuard = require("../camera/RoofGuard")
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
	tourSlot, beforeOn, tourZone = nil, false, nil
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
	local wantBefore = (frame.before and slot == frame.slot) or compare
	if tourSlot ~= slot then
		clearTour()
		tourSlot = slot
		-- the tour looks from above: this plot's roof stays off while it orbits
		RoofGuard.setToured(plot)
		tourZone = zoneOf(plot)
		LightController.setViewed(plot)
		TourCamera.start(tourZone, origin)
		beforeOn = false
		cutawayOn(plot:FindFirstChild("Room") :: Model?, origin, tourZone)
	end
	if wantBefore and not beforeOn then
		Cutaway.stop()
		beforeOn = true
		-- the before house is the start house, whatever the plot's edits
		local clone = BeforeView.show(plot, origin)
		LightController.setViewed(clone)
		cutawayOn(clone, origin, Zones.get(ZoneClient.id()))
	elseif not wantBefore and beforeOn then
		Cutaway.stop()
		BeforeView.hide()
		beforeOn = false
		LightController.setViewed(plot)
		cutawayOn(plot:FindFirstChild("Room") :: Model?, origin, tourZone or ZoneClient.get())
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
