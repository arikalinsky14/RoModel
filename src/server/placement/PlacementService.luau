--!strict
-- Wires the placement remotes to each player's HouseState, keeps the plot's furniture
-- models in step with that state, and pushes full snapshots to the owning player only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Remotes = require(Shared.Remotes)
local RateLimit = require(Shared.net.RateLimit)
local HouseState = require(Shared.house.HouseState)
local World = require(Shared.placement.World)
local Assembler = require(Shared.furniture.Assembler)
local Recipe = require(Shared.furniture.Recipe)
local TestZone = require(Shared.zones.TestZone)
local TestZoneSurprises = require("../zones/TestZoneSurprises")

local BUCKET_CAPACITY = 20
local BUCKET_PER_SECOND = 10

type Placement = Types.Placement
type Result = Types.Result

type Shown = { placement: Placement, model: Model }
type Session = {
	state: HouseState.State,
	origin: CFrame,
	furniture: Instance,
	shown: { [string]: Shown },
}

local PlacementService = {}

local sessions: { [Player]: Session } = {}
local limiter = RateLimit.new(BUCKET_CAPACITY, BUCKET_PER_SECOND, os.clock)
local remotesRef: Remotes.Remotes? = nil
local started = false

local function fail(reason: Types.Reason): Result
	return { ok = false, reason = reason, id = nil }
end

-- keyed by player then placement id, since ids repeat across players
local warned: { [Player]: { [string]: boolean } } = {}

local function poseOf(session: Session, p: Placement): CFrame
	local fp = Recipe.footprintOf(p.itemId) or { x = 0, z = 0 }
	return World.placementCFrame(session.origin, p, fp, TestZone)
end

-- nil or a short string; anything else (wrong type, NaN, inf, long) is bad_args.
local function validWall(wall: any): boolean
	return wall == nil or (type(wall) == "string" and #wall <= 32)
end

local function buildModel(player: Player, session: Session, p: Placement): Model?
	local ok, built = pcall(Assembler.build, p.itemId, p.swatch, nil)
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
		warn(string.format("PlacementService: could not build %s: %s", p.itemId, tostring(built)))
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
		elseif current.placement.itemId ~= p.itemId or current.placement.swatch ~= p.swatch then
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

local function push(player: Player, snapshot: Types.Snapshot)
	if remotesRef then
		remotesRef.PlacementsChanged:FireClient(player, snapshot)
	end
end

-- Shared handler body: rate limit, plot lookup, then the state call.
-- The room is hard-coded to TestZone until phase 3 (round state and room choice).
-- "bad_args" also stands in for internal errors, so the client never sees a thrown error.
local function handle(player: Player, run: (state: HouseState.State) -> Result): Result
	local ok, found = pcall(function(): Session | Result
		if not limiter:take(player) then
			return fail("rate_limited")
		end
		local session = sessions[player]
		if session == nil then
			return fail("no_plot")
		end
		return session
	end)
	if not ok then
		warn("PlacementService: handler error: " .. tostring(found))
		return fail("bad_args")
	end
	if (found :: any).reason ~= nil then
		return found :: Result
	end
	local session = found :: Session

	local stateOk, result = pcall(run, session.state)
	if not stateOk then
		warn("PlacementService: state error: " .. tostring(result))
		return fail("bad_args")
	end
	local res = result :: Result
	if res.ok then
		local snapshot = session.state:snapshot()
		local syncOk, err = pcall(sync, player, session, snapshot)
		if not syncOk then
			warn("PlacementService: model sync failed: " .. tostring(err))
		end
		push(player, snapshot)
	end
	return res
end

function PlacementService.onAssigned(player: Player, plot: Model, origin: CFrame)
	if player.Parent == nil or sessions[player] ~= nil then
		return
	end
	local furniture = plot:FindFirstChild("Furniture")
	if furniture == nil then
		warn("PlacementService: plot has no Furniture folder for " .. player.Name)
		return
	end
	local session: Session = {
		state = HouseState.new(TestZone, TestZone, TestZoneSurprises),
		origin = origin,
		furniture = furniture,
		shown = {},
	}
	sessions[player] = session
	push(player, session.state:snapshot())
end

function PlacementService.start(remotes: Remotes.Remotes)
	assert(not started, "PlacementService.start called twice")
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
		if not validWall(wall) then
			return fail("bad_args")
		end
		return handle(player, function(state)
			return state:place(itemId, swatch, cellX, cellZ, rot, wall)
		end)
	end
	remotes.Move.OnServerInvoke = function(player: Player, id: any, cellX: any, cellZ: any, rot: any, wall: any)
		if not validWall(wall) then
			return fail("bad_args")
		end
		return handle(player, function(state)
			return state:move(id, cellX, cellZ, rot, wall)
		end)
	end
	-- stubs until task 13, so a stray client call never hangs
	remotes.Renovate.OnServerInvoke = function(_player: Player)
		return { ok = false, reason = "bad_args" }
	end
	remotes.Replace.OnServerInvoke = function(_player: Player)
		return { ok = false, reason = "bad_args" }
	end
	remotes.Remove.OnServerInvoke = function(player: Player, id: any)
		return handle(player, function(state)
			return state:remove(id)
		end)
	end
	remotes.Undo.OnServerInvoke = function(player: Player)
		return handle(player, function(state)
			return state:undo()
		end)
	end
	remotes.Redo.OnServerInvoke = function(player: Player)
		return handle(player, function(state)
			return state:redo()
		end)
	end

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

return PlacementService
