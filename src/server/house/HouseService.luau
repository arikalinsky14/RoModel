--!strict
-- Wires the placement remotes to each house's HouseState, keeps the plot's furniture
-- models in step with that state, and pushes full snapshots to the owning player only.
-- Sessions are keyed by plot slot, so bots (no player) and humans share one key type.
-- A house is locked until its round unlocks it; "time_up" is only for a house that ran out.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Remotes = require(Shared.Remotes)
local RateLimit = require(Shared.net.RateLimit)
local HouseState = require(Shared.house.HouseState)
local HouseGeo = require(Shared.house.HouseGeo)
local ArgCheck = require(Shared.house.ArgCheck)
local RenovateTimer = require(Shared.house.RenovateTimer)
local Grid = require(Shared.placement.Grid)
local World = require(Shared.placement.World)
local Assembler = require(Shared.furniture.Assembler)
local PieceAssets = require(Shared.furniture.PieceAssets)
local CounterJoin = require(Shared.furniture.CounterJoin)
local Recipe = require(Shared.furniture.Recipe)
local Look = require(Shared.reno.Look)
local SurfacePainter = require(Shared.reno.SurfacePainter)
local Zones = require(Shared.zones.Zones)
local CellMap = require(Shared.house.CellMap)
local EditsCodec = require(Shared.house.EditsCodec)
local HouseBuilder = require("../plots/HouseBuilder")
local ZoneSurprises = require("../zones/ZoneSurprises")

local BUCKET_CAPACITY = 20
local BUCKET_PER_SECOND = 10
local TIMER_CHECK_SECONDS = 1

type Placement = Types.Placement
type Result = Types.Result
type Reno = Types.Reno

type Shown = { placement: Placement, model: Model, extKey: string, grey: boolean }
type SurfaceShown = { parts: { BasePart }, normal: Vector3?, reno: Reno? }
type Session = {
	slot: number,
	player: Player?,
	state: HouseState.State,
	timer: RenovateTimer.Timer?, -- set by unlock, drives the expiry check
	unlocked: boolean,
	timeUp: boolean, -- locked because renovate time ran out
	zoneId: Types.ZoneId,
	zone: Types.ZoneDef,
	plot: Model,
	origin: CFrame,
	furniture: Instance,
	shown: { [string]: Shown },
	surfaces: { [string]: SurfaceShown },
	builtEdits: Types.WallEdits, -- the wall edits the plot's shell shows
	builtKey: string,
	warnedSurfaces: { [string]: boolean },
	warned: { [string]: boolean },
}

local HouseService = {}

local sessions: { [number]: Session } = {}
local slotOfPlayer: { [Player]: number } = {}
local limiter = RateLimit.new(BUCKET_CAPACITY, BUCKET_PER_SECOND, os.clock)
-- Wall edits rebuild the whole house geometry: 2 per second, burst 5.
local EDIT_WALL_BURST = 5
local EDIT_WALL_PER_SECOND = 2
local editLimiter = RateLimit.new(EDIT_WALL_BURST, EDIT_WALL_PER_SECOND, os.clock)
local remotesRef: Remotes.Remotes? = nil
local started = false

local function startSurfaceOf(zone: Types.ZoneDef, id: string): Types.StartSurface?
	for _, ss in zone.startSurfaces or {} do
		if ss.id == id then
			return ss
		end
	end
	return nil
end

local function fail(reason: Types.Reason): Result
	return { ok = false, reason = reason, id = nil }
end

local function poseOf(session: Session, p: Placement, placements: { Placement }): CFrame
	local fp = Recipe.footprintOf(p.itemId) or { x = 0, z = 0 }
	return World.placementCFrame(session.origin, p, fp, session.zone, Grid.elevation(p, Recipe.mountInfo, placements))
end

-- Compares every field of Types.Reno; add a line here when Reno gains a field.
local function renoEqual(a: Reno?, b: Reno?): boolean
	local x: Reno = a or {}
	local y: Reno = b or {}
	return x.cleaned == y.cleaned
		and x.paint == y.paint
		and x.finish == y.finish
		and x.front == y.front
		and x.replaced == y.replaced
end

local function damageEqual(a: { Types.PieceDamage }?, b: { Types.PieceDamage }?): boolean
	local x = a or {}
	local y = b or {}
	if #x ~= #y then
		return false
	end
	for i, d in x do
		local e = y[i]
		if d.part ~= e.part or d.cond ~= e.cond or d.flaw ~= e.flaw then
			return false
		end
	end
	return true
end

-- True when a recipe piece has an uploaded asset that is not loaded yet, so the model is greybox.
local function usesGreybox(p: Placement): boolean
	local folder = ReplicatedStorage:FindFirstChild("Assets")
	local pieces = if folder then folder:FindFirstChild("Pieces") else nil
	local recipe = Look.recipe(p.itemId, p.reno)
	local base = Recipe.get(p.itemId)
	local resolved = if recipe ~= nil and recipe ~= base then Recipe.resolve(recipe) else Recipe.resolved(p.itemId)
	if resolved == nil then
		return false
	end
	for _, part in resolved.parts do
		if
			(PieceAssets :: { [string]: number })[part.piece] ~= nil
			and (pieces == nil or pieces:FindFirstChild(part.piece) == nil)
		then
			return true
		end
	end
	return false
end

-- The wall run a door item stands in, so the client's cutaway hides it with the wall (nil for
-- everything else: wall items are not tagged yet).
local function mountedOn(session: Session, p: Placement): string?
	local info = Recipe.mountInfo(p.itemId)
	if info == nil or info.mount ~= "doorway" or p.wall == nil then
		return nil
	end
	local doorways = session.zone.doorways
	local doorway = if doorways ~= nil then doorways[p.wall] else nil
	return if doorway ~= nil then doorway.run else nil
end

local function buildModel(
	session: Session,
	p: Placement,
	placements: { Placement },
	ext: CounterJoin.Extension?
): Model?
	local opts: Assembler.Options = { damage = p.damage, reno = p.reno, topSwatch = p.topSwatch, topExtend = ext }
	local ok, built = pcall(Assembler.build, p.itemId, p.swatch, opts)
	if not ok then
		if session.warned[p.id] then
			return nil
		end
		session.warned[p.id] = true
		warn(string.format("HouseService: could not build %s: %s", p.itemId, tostring(built)))
		return nil
	end
	local model = built :: Model
	model.Name = p.id
	model:SetAttribute("PlacementId", p.id)
	model:SetAttribute("ItemId", p.itemId)
	model:SetAttribute("Swatch", p.swatch)
	model:SetAttribute("MountedOn", mountedOn(session, p))
	model:PivotTo(poseOf(session, p, placements))
	model.Parent = session.furniture
	return model
end

-- Diff the new snapshot against what is shown, keyed by placement id.
local function sync(session: Session, snapshot: Types.Snapshot)
	local seen: { [string]: boolean } = {}
	-- Counters that join: tops stretch over small gaps, so a neighbour changing rebuilds this model.
	local joins = CounterJoin.compute(session.zone, snapshot.placements)
	for _, p in snapshot.placements do
		seen[p.id] = true
		local current = session.shown[p.id]
		local ext = joins[p.id]
		local extKey = CounterJoin.key(ext)
		if current == nil then
			local model = buildModel(session, p, snapshot.placements, ext)
			if model then
				session.shown[p.id] = { placement = p, model = model, extKey = extKey, grey = usesGreybox(p) }
			end
		elseif
			current.extKey ~= extKey
			or current.placement.itemId ~= p.itemId
			or current.placement.swatch ~= p.swatch
			or current.placement.topSwatch ~= p.topSwatch
			or not renoEqual(current.placement.reno, p.reno)
			or not damageEqual(current.placement.damage, p.damage)
		then
			current.model:Destroy()
			session.shown[p.id] = nil
			local model = buildModel(session, p, snapshot.placements, ext)
			if model then
				session.shown[p.id] = { placement = p, model = model, extKey = extKey, grey = usesGreybox(p) }
			end
		elseif
			current.placement.cellX ~= p.cellX
			or current.placement.cellZ ~= p.cellZ
			or current.placement.rot ~= p.rot
			or current.placement.wall ~= p.wall
			or current.placement.face ~= p.face
			or current.placement.surface ~= p.surface
		then
			current.model:SetAttribute("MountedOn", mountedOn(session, p))
			current.model:PivotTo(poseOf(session, p, snapshot.placements))
			current.placement = p
		end
	end
	for id, shown in session.shown do
		if not seen[id] then
			shown.model:Destroy()
			session.shown[id] = nil
		end
	end
end

-- Repaint every surface whose reno differs from what is painted (all of them on first sync).
local function syncSurfaces(session: Session, snapshot: Types.Snapshot)
	for _, sf in snapshot.surfaces do
		local shown = session.surfaces[sf.id]
		local start = startSurfaceOf(session.zone, sf.id)
		if shown ~= nil and start == nil and not session.warnedSurfaces[sf.id] then
			session.warnedSurfaces[sf.id] = true
			warn("HouseService: surface " .. sf.id .. " has no start entry, not painted")
		end
		if shown ~= nil and start ~= nil and (shown.reno == nil or not renoEqual(shown.reno, sf.reno)) then
			local look = Look.surface({
				id = sf.id,
				kind = sf.kind,
				cond = sf.cond,
				flaw = sf.flaw,
				reno = sf.reno,
				color = start.color,
				material = start.material,
				materialId = start.materialId,
			})
			SurfacePainter.apply(shown.parts, look, if shown.normal then { normal = shown.normal } else nil)
			shown.reno = {
				cleaned = sf.reno.cleaned,
				paint = sf.reno.paint,
				finish = sf.reno.finish,
				front = sf.reno.front,
				replaced = sf.reno.replaced,
			}
		end
		if sf.id == "floor_deck" then
			-- the tour walks the deck when its floor was renovated, not only when an item stands on it
			local r = sf.reno
			local done = r.cleaned == true or r.paint ~= nil or r.finish ~= nil or r.replaced ~= nil
			local room = session.plot:FindFirstChild("Room")
			if room ~= nil and room:GetAttribute("DeckRenovated") ~= done then
				room:SetAttribute("DeckRenovated", done)
			end
		end
	end
end

-- Find the wall and floor parts of the plot's Room by their SurfaceId attribute.
local function collectSurfaces(plot: Model): { [string]: SurfaceShown }
	local out: { [string]: SurfaceShown } = {}
	local room = plot:FindFirstChild("Room")
	if room == nil then
		return out
	end
	for _, inst in room:GetDescendants() do
		local id = inst:GetAttribute("SurfaceId")
		if inst:IsA("BasePart") and type(id) == "string" then
			local entry: SurfaceShown? = out[id]
			if entry == nil then
				local normal: Vector3? = nil
				-- run faces carry their own normal, exterior walls take their model's
				local holder: Instance? = if inst:GetAttribute("NormalX") ~= nil then inst else inst.Parent
				if holder ~= nil then
					local nx, nz = holder:GetAttribute("NormalX"), holder:GetAttribute("NormalZ")
					if type(nx) == "number" and type(nz) == "number" then
						-- the wall model's normal points away from its room; the painter wants into the room
						normal = -Vector3.new(nx, 0, nz)
					end
				end
				entry = { parts = {}, normal = normal, reno = nil }
				out[id] = entry :: SurfaceShown
			end
			table.insert((entry :: SurfaceShown).parts, inst)
		end
	end
	for _, entry in out do
		-- "Full" sorts before "Stub", so the flaw mark lands on the full wall
		table.sort(entry.parts, function(a: BasePart, b: BasePart): boolean
			return a.Name < b.Name
		end)
	end
	return out
end

local function push(player: Player?, snapshot: Types.Snapshot)
	if remotesRef and player ~= nil and player.Parent ~= nil then
		remotesRef.PlacementsChanged:FireClient(player, snapshot)
	end
end

-- Wall edits change the shell: rebuild the runs and floor pieces they touch, then take fresh
-- surface entries for the recreated parts (reno nil, so syncSurfaces repaints them) and keep
-- the entries of everything else.
local function syncShell(session: Session, edits: Types.WallEdits, geo: HouseGeo.Geo?)
	local key = HouseBuilder.editsKey(edits)
	if key == session.builtKey then
		return
	end
	local room = session.plot:FindFirstChild("Room")
	if room == nil or not room:IsA("Model") then
		return
	end
	local looks: { [string]: Types.StartSurface } = {}
	for _, ss in session.zone.startSurfaces or {} do
		looks[ss.id] = ss
	end
	local ok, touched =
		pcall(HouseBuilder.update, room, session.builtEdits, edits, looks, if geo then geo.graph else nil)
	if not ok then
		warn("HouseService: shell update failed (slot " .. tostring(session.slot) .. "): " .. tostring(touched))
		return
	end
	local fresh = collectSurfaces(session.plot)
	for id, entry in fresh do
		local old = session.surfaces[id]
		if old ~= nil and not (touched :: { [string]: boolean })[id] then
			fresh[id] = old
		else
			entry.reno = nil
		end
	end
	session.surfaces = fresh
	session.builtEdits = edits
	session.builtKey = key
	-- the tour rebuilds this house's rooms from it; it names runs and cells, never an owner
	room:SetAttribute("WallEdits", EditsCodec.encode(edits))
end

-- Bring models and surfaces in line with the state, then push the snapshot to the owner.
local function publish(session: Session)
	-- wall edits change the geometry: models and counter joins read the state's live zone
	session.zone = session.state:zone()
	local snapshot = session.state:snapshot()
	local syncOk, err = pcall(function()
		syncShell(session, snapshot.walls, session.state:geometry())
		sync(session, snapshot)
		syncSurfaces(session, snapshot)
	end)
	if not syncOk then
		warn("HouseService: model sync failed: " .. tostring(err))
	end
	-- the owner's own push names each revealed surprise (label, good) for the notice; nothing
	-- unrevealed is ever listed, and no other player gets this snapshot
	for i, r in snapshot.revealed do
		local entry = ZoneSurprises.entry(session.zoneId, r.id)
		if entry then
			snapshot.revealed[i] =
				{ id = r.id, target = r.target, cost = r.cost, label = entry.label, good = entry.good }
		end
	end
	push(session.player, snapshot)
end

-- Lock the house once the timer is up; returns true when this call did the locking.
local function lockIfExpired(session: Session): boolean
	local timer = session.timer
	if session.unlocked and timer ~= nil and timer:expired() and not session.state:isLocked() then
		session.state:lock()
		session.timeUp = true
		publish(session)
		return true
	end
	return false
end

-- Shared handler body: rate limit first, then argument shape, plot lookup and the state call.
-- The room is the session's zone, set by attach and beginRound.
-- "bad_args" also stands in for internal errors, so the client never sees a thrown error.
local function handle(
	player: Player,
	valid: () -> boolean,
	run: (state: HouseState.State) -> Result,
	bucket: typeof(limiter)?
): Result
	local ok, found = pcall(function(): Session | Result
		if not (bucket or limiter):take(player) then
			return fail("rate_limited")
		end
		if not valid() then
			return fail("bad_args")
		end
		local slot = slotOfPlayer[player]
		local session = if slot ~= nil then sessions[slot] else nil
		if session == nil then
			return fail("no_plot")
		end
		return session
	end)
	if not ok then
		warn("HouseService: handler error: " .. tostring(found))
		return fail("bad_args")
	end
	if (found :: any).reason ~= nil then
		return found :: Result
	end
	local session = found :: Session
	-- the once-a-second check can lag by up to a second
	local lockOk, lockErr = pcall(lockIfExpired, session)
	if not lockOk then
		warn("HouseService: expiry check error: " .. tostring(lockErr))
	end
	-- before the round unlocks the house the reason is "locked"; "time_up" only after it ran out
	if session.state:isLocked() and not session.timeUp then
		return fail("locked")
	end

	local stateOk, result = pcall(run, session.state)
	if not stateOk then
		warn("HouseService: state error: " .. tostring(result))
		return fail("bad_args")
	end
	local res = result :: Result
	if res.ok then
		publish(session)
	end
	return res
end

-- Lobby houses (attach) have no surprises; the round draw comes from RoundService.
local function newState(zoneId: Types.ZoneId, budget: number?, surprises: { ZoneSurprises.Drawn }?): HouseState.State
	local zone = Zones.get(zoneId)
	local content: HouseState.Content = {
		budget = budget or zone.reference,
		startItems = zone.startItems,
		startSurfaces = zone.startSurfaces,
		fixes = zone.fixes,
	}
	local state = HouseState.new(zone, content, surprises or {}, Zones.house)
	state:lock()
	return state
end

-- Register a house. It starts locked on the zone's reference budget; beginRound resets it.
function HouseService.attach(slot: number, plot: Model, origin: CFrame, player: Player?)
	if sessions[slot] ~= nil or (player ~= nil and player.Parent == nil) then
		return
	end
	local furniture = plot:FindFirstChild("Furniture")
	if furniture == nil then
		warn("HouseService: plot has no Furniture folder for slot " .. tostring(slot))
		return
	end
	-- the plot's room carries the zone it was built with; anything unexpected falls back to kitchen
	local room = plot:FindFirstChild("Room")
	local tag: any = if room ~= nil then room:GetAttribute("ZoneId") else nil
	local zoneId: Types.ZoneId = if Zones.isZoneId(tag) and table.find(Zones.available(), tag) ~= nil
		then tag :: Types.ZoneId
		else "kitchen"
	local session: Session = {
		slot = slot,
		player = player,
		state = newState(zoneId, nil),
		zoneId = zoneId,
		zone = Zones.get(zoneId),
		plot = plot,
		timer = nil,
		unlocked = false,
		timeUp = false,
		origin = origin,
		furniture = furniture,
		shown = {},
		surfaces = collectSurfaces(plot),
		builtEdits = CellMap.noEdits(),
		builtKey = HouseBuilder.editsKey(CellMap.noEdits()),
		warnedSurfaces = {},
		warned = {},
	}
	sessions[slot] = session
	if room ~= nil then
		-- houses without wall edits still publish the no-edits value, so the tour builds their path ahead
		room:SetAttribute("WallEdits", EditsCodec.encode(CellMap.noEdits()))
		room:SetAttribute("DeckRenovated", false)
	end
	if player ~= nil then
		slotOfPlayer[player] = slot
	end
	publish(session) -- builds the starting items and paints the starting surfaces
end

function HouseService.detach(slot: number)
	local session = sessions[slot]
	if session == nil then
		return
	end
	sessions[slot] = nil
	if session.player ~= nil then
		slotOfPlayer[session.player] = nil
	end
	for _, shown in session.shown do
		shown.model:Destroy()
	end
	table.clear(session.shown)
end

-- Fresh state for the round: locked at once, models and paint reset, snapshot pushed to a human owner.
-- The plot's room shell must already be built for zoneId (PlotService.setZone runs first).
function HouseService.beginRound(
	slot: number,
	budget: number,
	zoneId: Types.ZoneId,
	surprises: { ZoneSurprises.Drawn }?
)
	local session = sessions[slot]
	if session == nil then
		return
	end
	if not Zones.isZoneId(zoneId) or table.find(Zones.available(), zoneId) == nil then
		error("HouseService.beginRound: zone not available " .. tostring(zoneId))
	end
	session.zoneId = zoneId
	session.zone = Zones.get(zoneId)
	session.surfaces = collectSurfaces(session.plot) -- the shell as last built; publish below syncs it to the new state
	table.clear(session.warnedSurfaces)
	session.state = newState(zoneId, budget, surprises)
	session.timer = nil
	session.unlocked = false
	session.timeUp = false
	publish(session)
end

-- Open one house for editing until endsAt (server time, workspace:GetServerTimeNow base).
function HouseService.unlock(slot: number, endsAt: number)
	local session = sessions[slot]
	if session == nil then
		return
	end
	local ok, err = pcall(function()
		session.state:unlock()
	end)
	if not ok then
		warn("HouseService: unlock failed: " .. tostring(err))
		return
	end
	session.unlocked = true
	session.timeUp = false
	session.timer = RenovateTimer.new(endsAt - workspace:GetServerTimeNow(), function()
		return workspace:GetServerTimeNow()
	end)
	if session.player ~= nil then
		session.player:SetAttribute("RenovateEndsAt", endsAt)
	end
	publish(session)
end

-- Debug: the renovate end moved. Houses still open get a new timer and RenovateEndsAt; one whose
-- time already ran out opens again until the new end.
function HouseService.moveDeadline(endsAt: number)
	for slot, session in sessions do
		if session.timeUp then
			HouseService.unlock(slot, endsAt)
		elseif session.unlocked then
			session.timer = RenovateTimer.new(endsAt - workspace:GetServerTimeNow(), function()
				return workspace:GetServerTimeNow()
			end)
			if session.player ~= nil then
				session.player:SetAttribute("RenovateEndsAt", endsAt)
			end
		end
	end
end

function HouseService.unlockAll(endsAt: number)
	for slot in sessions do
		HouseService.unlock(slot, endsAt)
	end
end

-- Renovate is over for everyone: lock. Remotes now report "locked"; "time_up" only comes from
-- lockIfExpired during renovate.
function HouseService.lockAll()
	for _, session in sessions do
		session.state:lock()
		session.unlocked = false
		session.timeUp = false
		publish(session)
	end
end

function HouseService.state(slot: number): HouseState.State?
	local session = sessions[slot]
	return if session then session.state else nil
end

function HouseService.snapshot(slot: number): Types.Snapshot?
	local session = sessions[slot]
	return if session then session.state:snapshot() else nil
end

-- Sync models and surfaces after something changed the state outside a remote (a bot plan).
function HouseService.republish(slot: number)
	local session = sessions[slot]
	if session then
		publish(session)
	end
end

-- Rebuild the models that were drawn greybox, once, after PieceLoader finished.
function HouseService.rebuildGreybox()
	for _, session in sessions do
		local snapshot = session.state:snapshot()
		local joins = CounterJoin.compute(session.zone, snapshot.placements)
		for id, shown in session.shown do
			if shown.grey then
				local p = shown.placement
				shown.model:Destroy()
				local model = buildModel(session, p, snapshot.placements, joins[id])
				-- overwrite in place: assigning to an existing key is safe while iterating.
				-- Clients may hold references to the old models for the first seconds, which
				-- is why the snapshot is pushed again below.
				if model then
					session.shown[id] =
						{ placement = p, model = model, extKey = CounterJoin.key(joins[id]), grey = usesGreybox(p) }
				else
					shown.grey = false
				end
			end
		end
		push(session.player, snapshot)
	end
end

function HouseService.start(remotes: Remotes.Remotes)
	assert(not started, "HouseService.start called twice")
	started = true
	remotesRef = remotes
	-- server-to-client only; a no-op handler stops stray client fires from queuing
	remotes.PlotAssigned.OnServerEvent:Connect(function() end)
	remotes.PlacementsChanged.OnServerEvent:Connect(function() end)

	remotes.Place.OnServerInvoke = function(
		player: Player,
		itemId: any,
		swatch: any,
		cellX: any,
		cellZ: any,
		rot: any,
		wall: any,
		face: any,
		surface: any,
		topSwatch: any
	)
		return handle(player, function()
			return ArgCheck.place(itemId, swatch, cellX, cellZ, rot, wall, face, surface, topSwatch)
		end, function(state)
			return state:place(itemId, swatch, cellX, cellZ, rot, wall, face, surface, topSwatch)
		end)
	end
	remotes.Move.OnServerInvoke = function(
		player: Player,
		id: any,
		cellX: any,
		cellZ: any,
		rot: any,
		wall: any,
		face: any,
		surface: any
	)
		return handle(player, function()
			return ArgCheck.move(id, cellX, cellZ, rot, wall, face, surface)
		end, function(state)
			return state:move(id, cellX, cellZ, rot, wall, face, surface)
		end)
	end
	remotes.Renovate.OnServerInvoke = function(player: Player, targetId: any, tier: any, option: any)
		return handle(player, function()
			return ArgCheck.renovate(targetId, tier, option)
		end, function(state)
			return state:renovate(targetId, tier, option)
		end)
	end
	-- one tier on up to 32 surfaces or items, all or nothing; it draws from the same bucket as Renovate
	remotes.RenovateMany.OnServerInvoke = function(player: Player, targets: any, tier: any, option: any)
		return handle(player, function()
			return ArgCheck.renovateMany(targets, tier, option)
		end, function(state)
			return state:renovateMany(targets, tier, option)
		end)
	end
	remotes.Replace.OnServerInvoke = function(
		player: Player,
		oldId: any,
		itemId: any,
		swatch: any,
		cellX: any,
		cellZ: any,
		rot: any,
		wall: any,
		face: any,
		surface: any,
		topSwatch: any
	)
		return handle(player, function()
			return ArgCheck.replace(oldId, itemId, swatch, cellX, cellZ, rot, wall, face, surface, topSwatch)
		end, function(state)
			return state:replace(oldId, itemId, swatch, cellX, cellZ, rot, wall, face, surface, topSwatch)
		end)
	end
	remotes.Remove.OnServerInvoke = function(player: Player, id: any)
		return handle(player, function()
			return ArgCheck.remove(id)
		end, function(state)
			return state:remove(id)
		end)
	end
	-- Undo and redo of a walls step rebuild the house geometry like EditWall does, so they draw from
	-- the EditWall limiter; every other step uses the normal one.
	local function historyBucket(player: Player, redo: boolean): typeof(limiter)
		-- read inside a pcall: a state error here must not escape the remote handler
		local ok, walls = pcall(function(): boolean
			local slot = slotOfPlayer[player]
			local session = if slot ~= nil then sessions[slot] else nil
			return session ~= nil and session.state:topIsWalls(redo)
		end)
		if not ok then
			warn("HouseService: history bucket error: " .. tostring(walls))
			return limiter
		end
		return if walls then editLimiter else limiter
	end
	remotes.Undo.OnServerInvoke = function(player: Player)
		return handle(player, function()
			return true
		end, function(state)
			return state:undo()
		end, historyBucket(player, false))
	end
	remotes.Redo.OnServerInvoke = function(player: Player)
		return handle(player, function()
			return true
		end, function(state)
			return state:redo()
		end, historyBucket(player, true))
	end

	-- Wall edits (phase 5): the rules are WallEdit's, the state keeps the history.
	remotes.EditWall.OnServerInvoke = function(
		player: Player,
		action: any,
		p1: any,
		p2: any,
		p3: any,
		p4: any,
		p5: any,
		...: any
	)
		local extra = select("#", ...)
		return handle(player, function()
			return ArgCheck.editWall(action, p1, p2, p3, p4, p5, extra)
		end, function(state)
			return state:editWall(action, p1, p2, p3, p4, p5)
		end, editLimiter)
	end

	-- One check per second, not per frame (decision 16).
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < TIMER_CHECK_SECONDS then
			return
		end
		acc = 0
		for _, session in sessions do
			local ok, err = pcall(lockIfExpired, session)
			if not ok then
				warn("HouseService: timer error: " .. tostring(err))
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		limiter:forget(player)
		editLimiter:forget(player)
		-- the house is detached by PlotService (onDetach), the only detach path
	end)
end

return HouseService
