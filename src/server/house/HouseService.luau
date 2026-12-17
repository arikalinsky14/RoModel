--!strict
-- Wires the placement remotes to each player's HouseState, keeps the plot's furniture
-- models in step with that state, and pushes full snapshots to the owning player only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Remotes = require(Shared.Remotes)
local RateLimit = require(Shared.net.RateLimit)
local HouseState = require(Shared.house.HouseState)
local ArgCheck = require(Shared.house.ArgCheck)
local RenovateTimer = require(Shared.house.RenovateTimer)
local World = require(Shared.placement.World)
local Assembler = require(Shared.furniture.Assembler)
local Recipe = require(Shared.furniture.Recipe)
local Look = require(Shared.reno.Look)
local SurfacePainter = require(Shared.reno.SurfacePainter)
local TestZone = require(Shared.zones.TestZone)
local TestZoneSurprises = require("../zones/TestZoneSurprises")

local BUCKET_CAPACITY = 20
local BUCKET_PER_SECOND = 10
local TIMER_CHECK_SECONDS = 1

type Placement = Types.Placement
type Result = Types.Result
type Reno = Types.Reno

type Shown = { placement: Placement, model: Model }
type SurfaceShown = { parts: { BasePart }, normal: Vector3?, reno: Reno? }
type Session = {
	state: HouseState.State,
	timer: RenovateTimer.Timer,
	origin: CFrame,
	furniture: Instance,
	shown: { [string]: Shown },
	surfaces: { [string]: SurfaceShown },
	warnedSurfaces: { [string]: boolean },
}

local HouseService = {}

local sessions: { [Player]: Session } = {}
local limiter = RateLimit.new(BUCKET_CAPACITY, BUCKET_PER_SECOND, os.clock)
local remotesRef: Remotes.Remotes? = nil
local started = false

local startSurfaceById: { [string]: Types.StartSurface } = {}
for _, ss in TestZone.startSurfaces or {} do
	startSurfaceById[ss.id] = ss
end

local function fail(reason: Types.Reason): Result
	return { ok = false, reason = reason, id = nil }
end

-- keyed by player then placement id, since ids repeat across players
local warned: { [Player]: { [string]: boolean } } = {}

local function poseOf(session: Session, p: Placement): CFrame
	local fp = Recipe.footprintOf(p.itemId) or { x = 0, z = 0 }
	return World.placementCFrame(session.origin, p, fp, TestZone)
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

local function buildModel(player: Player, session: Session, p: Placement): Model?
	local opts: Assembler.Options = { damage = p.damage, reno = p.reno }
	local ok, built = pcall(Assembler.build, p.itemId, p.swatch, opts)
	if not ok then
		local w = warned[player]
		if w == nil then
			w = {}
			warned[player] = w
		end
		if w[p.id] then
			return nil
		end
		w[p.id] = true
		warn(string.format("HouseService: could not build %s: %s", p.itemId, tostring(built)))
		return nil
	end
	local model = built :: Model
	model.Name = p.id
	model:SetAttribute("PlacementId", p.id)
	model:SetAttribute("ItemId", p.itemId)
	model:SetAttribute("Swatch", p.swatch)
	model:PivotTo(poseOf(session, p))
	model.Parent = session.furniture
	return model
end

-- Diff the new snapshot against what is shown, keyed by placement id.
local function sync(player: Player, session: Session, snapshot: Types.Snapshot)
	local seen: { [string]: boolean } = {}
	for _, p in snapshot.placements do
		seen[p.id] = true
		local current = session.shown[p.id]
		if current == nil then
			local model = buildModel(player, session, p)
			if model then
				session.shown[p.id] = { placement = p, model = model }
			end
		elseif
			current.placement.itemId ~= p.itemId
			or current.placement.swatch ~= p.swatch
			or not renoEqual(current.placement.reno, p.reno)
		then
			current.model:Destroy()
			session.shown[p.id] = nil
			local model = buildModel(player, session, p)
			if model then
				session.shown[p.id] = { placement = p, model = model }
			end
		elseif
			current.placement.cellX ~= p.cellX
			or current.placement.cellZ ~= p.cellZ
			or current.placement.rot ~= p.rot
			or current.placement.wall ~= p.wall
		then
			current.model:PivotTo(poseOf(session, p))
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
		local start = startSurfaceById[sf.id]
		if shown ~= nil and start == nil and not session.warnedSurfaces[sf.id] then
			session.warnedSurfaces[sf.id] = true
			warn("HouseService: surface " .. sf.id .. " has no start entry, not painted")
		end
		if shown ~= nil and start ~= nil and (shown.reno == nil or not renoEqual(shown.reno, sf.reno)) then
			local look = Look.surface({
				kind = sf.kind,
				cond = sf.cond,
				flaw = sf.flaw,
				reno = sf.reno,
				color = start.color,
				material = start.material,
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
				local parent = inst.Parent
				if parent ~= nil then
					local nx, nz = parent:GetAttribute("NormalX"), parent:GetAttribute("NormalZ")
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

local function push(player: Player, snapshot: Types.Snapshot)
	if remotesRef then
		remotesRef.PlacementsChanged:FireClient(player, snapshot)
	end
end

-- Bring models and surfaces in line with the state, then push the snapshot to the owner.
local function publish(player: Player, session: Session)
	local snapshot = session.state:snapshot()
	local syncOk, err = pcall(function()
		sync(player, session, snapshot)
		syncSurfaces(session, snapshot)
	end)
	if not syncOk then
		warn("HouseService: model sync failed: " .. tostring(err))
	end
	push(player, snapshot)
end

-- Lock the house once the timer is up; returns true when this call did the locking.
local function lockIfExpired(player: Player, session: Session): boolean
	if session.timer:expired() and not session.state:isLocked() then
		session.state:lock()
		publish(player, session)
		return true
	end
	return false
end

-- Shared handler body: rate limit first, then argument shape, plot lookup and the state call.
-- The room is hard-coded to TestZone until phase 3 (round state and room choice).
-- "bad_args" also stands in for internal errors, so the client never sees a thrown error.
local function handle(player: Player, valid: () -> boolean, run: (state: HouseState.State) -> Result): Result
	local ok, found = pcall(function(): Session | Result
		if not limiter:take(player) then
			return fail("rate_limited")
		end
		if not valid() then
			return fail("bad_args")
		end
		local session = sessions[player]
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
	local lockOk, lockErr = pcall(lockIfExpired, player, session)
	if not lockOk then
		warn("HouseService: expiry check error: " .. tostring(lockErr))
	end

	local stateOk, result = pcall(run, session.state)
	if not stateOk then
		warn("HouseService: state error: " .. tostring(result))
		return fail("bad_args")
	end
	local res = result :: Result
	if res.ok then
		publish(player, session)
	end
	return res
end

local function renovateSeconds(): number
	if RunService:IsStudio() then
		local override = workspace:GetAttribute("RenovateSeconds")
		if override ~= nil then
			return RenovateTimer.clampOverride(override)
		end
	end
	return RenovateTimer.DEFAULT_SECONDS
end

function HouseService.onAssigned(player: Player, plot: Model, origin: CFrame)
	if player.Parent == nil or sessions[player] ~= nil then
		return
	end
	local furniture = plot:FindFirstChild("Furniture")
	if furniture == nil then
		warn("HouseService: plot has no Furniture folder for " .. player.Name)
		return
	end
	local timer = RenovateTimer.new(renovateSeconds(), function()
		return workspace:GetServerTimeNow()
	end)
	local session: Session = {
		state = HouseState.new(TestZone, TestZone, TestZoneSurprises),
		timer = timer,
		origin = origin,
		furniture = furniture,
		shown = {},
		surfaces = collectSurfaces(plot),
		warnedSurfaces = {},
	}
	sessions[player] = session
	player:SetAttribute("RenovateEndsAt", timer:endsAt())
	publish(player, session) -- builds the starting items and paints the starting surfaces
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
		wall: any
	)
		return handle(player, function()
			return ArgCheck.place(itemId, swatch, cellX, cellZ, rot, wall)
		end, function(state)
			return state:place(itemId, swatch, cellX, cellZ, rot, wall)
		end)
	end
	remotes.Move.OnServerInvoke = function(player: Player, id: any, cellX: any, cellZ: any, rot: any, wall: any)
		return handle(player, function()
			return ArgCheck.move(id, cellX, cellZ, rot, wall)
		end, function(state)
			return state:move(id, cellX, cellZ, rot, wall)
		end)
	end
	remotes.Renovate.OnServerInvoke = function(player: Player, targetId: any, tier: any, option: any)
		return handle(player, function()
			return ArgCheck.renovate(targetId, tier, option)
		end, function(state)
			return state:renovate(targetId, tier, option)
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
		wall: any
	)
		return handle(player, function()
			return ArgCheck.replace(oldId, itemId, swatch, cellX, cellZ, rot, wall)
		end, function(state)
			return state:replace(oldId, itemId, swatch, cellX, cellZ, rot, wall)
		end)
	end
	remotes.Remove.OnServerInvoke = function(player: Player, id: any)
		return handle(player, function()
			return ArgCheck.remove(id)
		end, function(state)
			return state:remove(id)
		end)
	end
	remotes.Undo.OnServerInvoke = function(player: Player)
		return handle(player, function()
			return true
		end, function(state)
			return state:undo()
		end)
	end
	remotes.Redo.OnServerInvoke = function(player: Player)
		return handle(player, function()
			return true
		end, function(state)
			return state:redo()
		end)
	end

	-- One check per second, not per frame (decision 16).
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < TIMER_CHECK_SECONDS then
			return
		end
		acc = 0
		for player, session in sessions do
			local ok, err = pcall(lockIfExpired, player, session)
			if not ok then
				warn("HouseService: timer error: " .. tostring(err))
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		sessions[player] = nil
		limiter:forget(player)
		warned[player] = nil
		if session then
			for _, shown in session.shown do
				shown.model:Destroy()
			end
			table.clear(session.shown)
		end
	end)
end

return HouseService
