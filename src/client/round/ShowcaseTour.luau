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
local DoorSwing = require("./DoorSwing")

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
local PRELOAD_TAIL = 8.0 -- seconds before a slot ends when the next slot's paths and before clone get built
local DATA_WAIT = 1.0 -- seconds the plot's edits and furniture get to arrive before the path is built
local tourSince = 0 -- os.clock() when the toured slot started
-- Paths per slot, built once when first needed (the toured slot, and the next one while the
-- current slot ends). false: no route could be built.
type Paths = { after: TourPath.Path | false | nil, before: TourPath.Path | false | nil }
local pathsOf: { [number]: Paths } = {}
-- The next slot being built ahead, one step at a time, each worth about SLICE seconds a frame.
-- `job` is the step's coroutine while a path build is spread over frames.
local SLICE = 0.004
local LEAD_SLICE = 0.010 -- the showcase lead: the camera only orbits, so more work fits a frame
local HIDE_AHEAD = 1 -- seconds before a slot that its real parts are hidden ahead
type Job = { job: thread? } -- a coroutine spread over frames (Prep and the live path builds are Jobs)
type Prep = { slot: number, step: number, job: thread?, ready: boolean }
local prepared: Prep? = nil
local frameEnd = 0 -- os.clock() deadline of this frame's slice work, set once at the top of reconcile; every step shares it
local sliceEnd: number? = nil -- set while a prepare slice runs: the path build yields once it has passed
local lightsOf: { [number]: { Instance } } = {} -- plots (and before clones) whose light items were listed ahead (LightController.warm)
local ownSlot = -1 -- the viewer's own plot: the camera is on it during the lead, so it is not hidden ahead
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
	obstacles: { TourPath.Rect },
	walk: number,
	index: number,
	deckRenovated: boolean
): TourPath.Path | false
	local def = Zones.house.scopes[scope]
	if def == nil then
		return false
	end
	local scoped = HouseGeo.scopeRooms(geo, def.seeds)
	-- the deck joins the walk only when something stands on it or its floor was renovated
	local rooms = TourShot.walkRooms(geo.zone.rooms, scoped, obstacles, geo.zone.size.z, deckRenovated)
	local focus = TourShot.focusPoint(geo.zone.rooms, rooms)
	-- 0.7 m/s over the walk: a short route lingers, a long one drops its farthest rooms (not faster);
	-- only a route that cannot shrink further (one room, or the focus room) walks above 0.7, up to 1.2
	local opts: TourPath.Options = {
		focus = focus,
		obstacles = obstacles,
		eagerClear = nil,
		maxLength = TourPath.lengthFor(walk),
		minLength = TourPath.lengthFor(walk),
		viewIndex = index,
		tick = if sliceEnd ~= nil
			then function()
				local limit = sliceEnd
				if limit ~= nil and os.clock() >= limit and coroutine.isyieldable() then
					coroutine.yield()
				end
			end
			else nil,
	}
	local ok, path = pcall(TourPath.build, geo, rooms, seed, opts)
	if not ok then
		warn("ShowcaseTour: tour path failed: " .. tostring(path))
		return false
	end
	return (path :: TourPath.Path?) or false
end

-- The walk of a slot's house after its edits, or of the start house when `before`. Built the
-- first time a slot asks, then kept until the tour moves on.
-- nil: the plot's edits or furniture have not arrived yet. The toured slot returns nil for up to
-- DATA_WAIT seconds after the tour starts, then builds with whatever has arrived; `ahead` (building
-- the next slot early) never builds from partial data and returns nil until it is all there. The
-- caller asks again next frame. The before walk uses the start house and needs no plot data.
local function pathOf(
	plot: Model,
	origin: CFrame,
	slot: number,
	before: boolean,
	entry: Types.ShowSlot,
	ahead: boolean
): (TourPath.Path | false)?
	local mine: Paths = pathsOf[slot] or ({} :: Paths)
	pathsOf[slot] = mine
	local cached = if before then mine.before else mine.after
	if cached ~= nil then
		return cached
	end
	if not before and (ahead or os.clock() - tourSince < DATA_WAIT) then
		local room = plot:FindFirstChild("Room")
		local furniture = plot:FindFirstChild("Furniture")
		if room == nil or room:GetAttribute(ROOM_EDITS) == nil or furniture == nil or #furniture:GetChildren() == 0 then
			return nil
		end
	end
	local scope = ZoneClient.id()
	local st = RoundClient.state()
	local seed = TourShot.seed(if st then st.round else 0, slot)
	local _, walk = TourShot.walkClock(entry, math.huge)
	local index = table.find(show, entry) or slot
	local made: TourPath.Path | false
	if before then
		local bg = beforeGeo
		if bg == nil or bg.scope ~= scope then
			bg = { scope = scope, geo = HouseGeo.build(Zones.house, nil) }
			beforeGeo = bg
		end
		made = buildPath((bg :: any).geo, scope, seed, startRects(Zones.get(scope)), walk, index, false)
		mine.before = made
	else
		local room = plot:FindFirstChild("Room")
		local text: any = if room then room:GetAttribute(ROOM_EDITS) else nil
		local edits = EditsCodec.decode(text)
		local ok, geo = pcall(HouseGeo.shared, Zones.house, edits)
		if ok then
			made = buildPath(
				geo :: HouseGeo.Geo,
				scope,
				seed,
				floorRects(origin, plot:FindFirstChild("Furniture")),
				walk,
				index,
				if room then room:GetAttribute("DeckRenovated") == true else false
			)
		else
			made = false
		end
		mine.after = made
	end
	return made
end

-- Runs `fn` as a coroutine for about SLICE seconds of this frame (the path build yields through
-- its tick). Returns true when fn has finished. A step that fails is warned about and counts as
-- finished: the cut to that house builds what is missing the old way.
local function runSlice(prep: Job, fn: () -> ()): boolean
	local job = prep.job
	if job == nil then
		job = coroutine.create(fn)
		prep.job = job
	end
	local co = job :: thread
	sliceEnd = frameEnd
	local ok, err = coroutine.resume(co)
	sliceEnd = nil
	if not ok then
		warn("ShowcaseTour: building the next house failed: " .. tostring(err))
		prep.job = nil
		return true
	end
	if coroutine.status(co) == "dead" then
		prep.job = nil
		return true
	end
	return false
end

-- Same as pathOf for the toured slot (never ahead), spread over frames: nil until the build has
-- finished, then the cached path. The caller asks again next frame.
local liveJobs: { [string]: Job } = {}
local function pathSliced(
	plot: Model,
	origin: CFrame,
	slot: number,
	before: boolean,
	entry: Types.ShowSlot
): (TourPath.Path | false)?
	local mine = pathsOf[slot]
	local cached = if mine ~= nil then (if before then mine.before else mine.after) else nil
	if cached ~= nil then
		return cached
	end
	local key = tostring(slot) .. (if before then "b" else "a")
	local prep: Job = liveJobs[key] or { job = nil :: thread? }
	liveJobs[key] = prep
	if runSlice(prep, function()
		pathOf(plot, origin, slot, before, entry, false)
	end) then
		liveJobs[key] = nil
	end
	local paths = pathsOf[slot]
	return if paths ~= nil then (if before then paths.before else paths.after) else nil
end

local function setCeilings(list: { Instance })
	-- the tour owns the guard: every plot not listed is hidden, the own plot's eye mode state too
	CeilingGuard.hideAllBut(list)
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

-- Door leaves on the walk's route swing open (this client only); the clone's when the before house
-- is up. `applied` remembers what was swung, so syncWalk can swing again when the path, the house
-- shown or the house's items changed after the first swing (a path that was not ready at the
-- switch, doors that arrived late, leaves a rebuild posed back).
local STALE_EVERY = 0.5 -- seconds between checks that the swung leaves still hold
local applied: { furniture: Instance, path: TourPath.Path, count: number, checked: number }? = nil
local function swingDoors(plot: Model, origin: CFrame, path: TourPath.Path | false | nil)
	local root: Instance = if beforeOn and cloneRoot ~= nil then cloneRoot else plot
	local furniture = root:FindFirstChild("Furniture")
	local count = DoorSwing.apply(furniture, origin, if path then path else nil)
	applied = if furniture ~= nil and path
		then { furniture = furniture, path = path, count = count, checked = os.clock() }
		else nil
end

-- While the walk runs: the camera and the doors follow the path of the house on show. A path that
-- was still being built at the before to after switch is picked up here as soon as it exists, and
-- the doors are swung again whenever they no longer match (every slot, the first included).
local function syncWalk(plot: Model, origin: CFrame, slot: number, entry: Types.ShowSlot)
	local want = pathSliced(plot, origin, slot, beforeOn, entry)
	if not want then
		return
	end
	TourCamera.setPath(want)
	local root: Instance = if beforeOn and cloneRoot ~= nil then cloneRoot else plot
	local furniture = root:FindFirstChild("Furniture")
	local a = applied
	if a == nil or a.furniture ~= furniture or a.path ~= want then
		swingDoors(plot, origin, want)
	elseif os.clock() - a.checked >= STALE_EVERY then
		if DoorSwing.stale(a.furniture, a.count) then
			swingDoors(plot, origin, want)
		else
			a.checked = os.clock()
		end
	end
end

-- Builds a slot's zone, paths, before clone, hidden real parts, wall reads and light list ahead of
-- its turn, one step at a time and a slice of a frame each, so the cut to the house has little left
-- to do (task 15c: no step takes more than about SLICE seconds of a frame; task 15d: the clone is
-- in the world already, the real parts are hidden and the walls are read). `hideReal` is false
-- while the camera still looks at that very house (the lead before the first house).
local function prepareSlot(entry: Types.ShowSlot, hideReal: boolean)
	local plot = plotOf(entry.slot)
	if plot == nil then
		return
	end
	local prep: Prep
	local old = prepared
	if old == nil or old.slot ~= entry.slot then
		prep = { slot = entry.slot, step = 1, job = nil :: thread?, ready = false }
		prepared = prep
	else
		prep = old
	end
	local origin = originOf(entry.slot)
	if prep.step == 1 then
		zoneOf(plot) -- the toured zone (cached per edits text)
		prep.step = 2
	elseif prep.step == 2 then
		if
			runSlice(prep, function()
				prep.ready = pathOf(plot, origin, entry.slot, false, entry, true) ~= nil
			end)
		then
			if prep.ready then
				prep.step = 3
			end
		end
	elseif prep.step == 3 then
		if runSlice(prep, function()
			pathOf(plot, origin, entry.slot, true, entry, true)
		end) then
			prep.step = 4
		end
	elseif prep.step == 4 then
		if BeforeView.prepare(plot, origin, frameEnd) then
			prep.step = 5
		end
	elseif prep.step == 5 then
		lightsOf[entry.slot] = { plot }
		DoorSwing.warm(plot:FindFirstChild("Furniture")) -- door list kept ahead too
		if LightController.warm(plot, math.max(0, frameEnd - os.clock())) then
			prep.step = 6
		end
	elseif prep.step == 6 then
		-- the before clone's lights too (setViewed on its container at the cut)
		local container = BeforeView.containerOf(plot)
		if container == nil then
			prep.step = 7
		else
			local list = lightsOf[entry.slot]
			if list ~= nil and not table.find(list, container) then
				table.insert(list, container)
			end
			if LightController.warm(container, math.max(0, frameEnd - os.clock())) then
				prep.step = 7
			end
		end
	elseif prep.step == 7 then
		-- the walls of the clone (the cutaway of the before view) are read before the cut
		local container = BeforeView.containerOf(plot)
		local room = if container then container:FindFirstChild("Room") else nil
		if room == nil or Cutaway.prepare(room :: Model, origin, frameEnd) then
			prep.step = 8
		end
	elseif prep.step == 8 then
		-- and the real room's, for the switch to the after view. Not while the running cutaway owns
		-- that room (the own house during the lead): its walls are cut, a read now would keep the cut
		-- state as the original (CastShadow off) and the walls would leak light later.
		local room = plot:FindFirstChild("Room")
		if room == nil or Cutaway.isRunningOn(room :: Model) or Cutaway.prepare(room :: Model, origin, frameEnd) then
			prep.step = 9
		end
	elseif prep.step == 9 then
		-- the real house is hidden behind the before view at the cut: do the writes in the last
		-- moment before it, so a house that is not on show yet never reads as roof only
		if not hideReal then
			prep.step = 10
		elseif entry.startsAt - workspace:GetServerTimeNow() <= HIDE_AHEAD then
			if BeforeView.preHide(plot, frameEnd) then
				prep.step = 10
			end
		end
	end
end

-- The next slot while the current one ends.
local function prepareNext(frame: TourSchedule.Frame, now: number)
	local nextEntry = show[frame.index + 1]
	if nextEntry == nil or nextEntry.startsAt - now > PRELOAD_TAIL or nextEntry.startsAt <= now then
		return
	end
	prepareSlot(nextEntry, true)
end

local function cutawayOn(room: Model?, origin: CFrame, zone: Types.ZoneDef)
	Cutaway.stop()
	if room then
		task.spawn(Cutaway.start, room, origin, zone)
	end
end

-- keep: the slot whose prebuilt paths survive (the slot about to be toured), nil for none
local function clearTour(keep: number?)
	Cutaway.stop() -- first: it owns the real room's transparency while it runs
	if keep == nil then
		Cutaway.forgetPrepared(nil)
	else
		-- reads ahead for houses other than the one about to be toured are dropped
		local keepRooms: { Instance } = {}
		local keepPlot = plotOf(keep)
		if keepPlot ~= nil then
			local real = keepPlot:FindFirstChild("Room")
			if real then
				table.insert(keepRooms, real)
			end
			local container = BeforeView.containerOf(keepPlot)
			local clone = if container then container:FindFirstChild("Room") else nil
			if clone then
				table.insert(keepRooms, clone)
			end
		end
		Cutaway.forgetPrepared(keepRooms)
	end
	RoofGuard.setToured(nil)
	BeforeView.destroy()
	if keep == nil then
		BeforeView.discard()
	end
	LightController.setViewed(nil)
	TourCamera.stop()
	DoorSwing.restore()
	applied = nil
	setCeilings({})
	table.clear(liveJobs)
	for slot in pathsOf do
		if slot ~= keep then
			pathsOf[slot] = nil
		end
	end
	if keep == nil or (prepared ~= nil and prepared.slot ~= keep) then
		prepared = nil
	end
	-- light lists kept ahead for houses the tour is not on any more
	for slot, houses in lightsOf do
		if slot ~= keep then
			for _, house in houses do
				LightController.forget(house)
			end
			lightsOf[slot] = nil
		end
	end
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
	-- the lead before the first house: the camera stays where it is while the first house is built
	-- ahead, so the cut at its start has nothing left to build
	local first = show[1]
	local inLead = first ~= nil and workspace:GetServerTimeNow() < first.startsAt
	frameEnd = os.clock() + (if inLead then LEAD_SLICE else SLICE)
	if first ~= nil and inLead then
		prepareSlot(first, first.slot ~= ownSlot)
		return
	end
	local slot, plot = targetFor(frame)
	if slot == nil or plot == nil then
		-- nothing left to show: drop the before view and park the camera on the player's own house
		clearTour(nil)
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
		clearTour(slot)
		tourSlot = slot
		tourSince = os.clock()
		-- the tour looks from above: this plot's roof stays off while it orbits and walks
		RoofGuard.setToured(plot)
		tourZone = zoneOf(plot)
		TourCamera.start(tourZone, origin)
		beforeOn = false
		if not wantBefore then
			BeforeView.unhide(plot) -- parts hidden ahead for a before view that is not coming
		end
		-- a slot that opens on the before view skips the real room's lights and cutaway: the clone
		-- gets its own below, and the real room would be set up only to be torn down again
		if not wantBefore then
			LightController.setViewed(plot)
			cutawayOn(plot:FindFirstChild("Room") :: Model?, origin, tourZone)
		end
	end
	local into = now - entry.startsAt
	if slot == frame.slot then
		prepareNext(frame, now)
	end
	-- the paths are built a moment into the slot, so the cut to the walk and the before to after
	-- switch have no hitch
	if not walking then
		local shot = TourShot.at(entry, now) -- only until the walk starts
		if shot.stage == "walk" or into >= PREBUILD then
			local path = pathSliced(plot, origin, slot, wantBefore, entry)
			if shot.stage == "walk" and path then
				Cutaway.stop() -- the walls stay whole at eye level
				walking = true
				LightController.setEye(true)
				TourCamera.beginWalk(path, origin, function(): (number, number)
					return TourShot.walkClock(entry, workspace:GetServerTimeNow())
				end)
				refreshCeilings(plot)
				swingDoors(plot, origin, path)
			end
		end
	end
	if into >= PREBUILD_OTHER then
		if wantBefore then
			pathSliced(plot, origin, slot, false, entry)
		else
			pathSliced(plot, origin, slot, true, entry)
		end
	end
	if wantBefore and not beforeOn then
		Cutaway.stop()
		beforeOn = true
		-- the before house is the start house, whatever the plot's edits
		local clone = BeforeView.show(plot, origin)
		cloneRoot = if clone then clone.Parent else nil
		LightController.setViewed(cloneRoot) -- the container: the start items sit in its Furniture, not in the Room
		if walking then
			local path = pathSliced(plot, origin, slot, true, entry)
			if path then
				TourCamera.setPath(path)
			end
			refreshCeilings(plot)
			swingDoors(plot, origin, path)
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
			local path = pathSliced(plot, origin, slot, false, entry)
			if path then
				TourCamera.setPath(path)
			end
			refreshCeilings(plot)
			swingDoors(plot, origin, path)
		else
			cutawayOn(plot:FindFirstChild("Room") :: Model?, origin, tourZone or ZoneClient.get())
		end
	end
	if walking then
		syncWalk(plot, origin, slot, entry)
	end
end

-- The viewer's own slot (the lead before the first house keeps looking at it).
function ShowcaseTour.setOwnSlot(slot: number)
	ownSlot = slot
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
		clearTour(nil)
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
