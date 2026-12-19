--!strict
-- Runs the round loop on the server (phase 3 decisions 1 to 12 and 16): ticks the machine,
-- draws the brief, brings bots into the lobby, resets and unlocks houses, collects votes, builds results and
-- broadcasts the public state. Pure rules live in shared/round; bots live in BotService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Remotes = require(Shared.Remotes)
local RateLimit = require(Shared.net.RateLimit)
local RenovateTimer = require(Shared.house.RenovateTimer)
local Ballots = require(Shared.round.Ballots)
local RoundBrief = require(Shared.round.RoundBrief)
local DebugArgs = require(Shared.round.DebugArgs)
local RoundMachine = require(Shared.round.RoundMachine)
local RoundTuning = require(Shared.round.RoundTuning)
local Zones = require(Shared.zones.Zones)
local HouseService = require("../house/HouseService")
local ZoneSurprises = require("../zones/ZoneSurprises")
local PlotService = require("../plots/PlotService")
local BotService = require("./BotService")
local DebugService = require("./DebugService")

-- same settings as HouseService's limiter, separate buckets
local BUCKET_CAPACITY = 20
local BUCKET_PER_SECOND = 10
local JOIN_EARLIEST = 0.15 -- bots join the lobby between these fractions of the countdown
local JOIN_LATEST = 0.85

local RoundService = {}

local started = false
local remotesRef: Remotes.Remotes? = nil
local machine: RoundMachine.Machine
local rng = Random.new()
local ballots = Ballots.new()
local limiter = RateLimit.new(BUCKET_CAPACITY, BUCKET_PER_SECOND, os.clock)
local debugLimiter = RateLimit.new(2, 2, os.clock) -- the Debug remote: 2 per second
local debugFast: boolean? = nil -- set by the debug menu; overrides RoundFast in every server
local debugRenovate: number? = nil -- set by the debug menu; overrides RenovateSeconds

local brief: Types.Brief? = nil
local roundSurprises: { ZoneSurprises.Drawn } = {} -- drawn once per round, shared by every house
local participants: { [number]: boolean } = {}
local show: { Types.ShowSlot } = {}
local order: { number } = {}
local results: { Types.ResultRow }? = nil
local renovateEndsAt = 0
local showEndsAt = 0
local entering = false -- a phase entry is running; onPhase broadcasts once at its end
local cachedBase: RoundTuning.Lengths? = nil -- Studio override cache, so Heartbeat does not clone
local cachedSeconds = 0
local cachedLengths: RoundTuning.Lengths? = nil
local latest: Types.RoundPublic
local lobbyJoins: { number } = {} -- server times when scheduled bots join, ascending
local lobbyScheduled = false -- bots were scheduled for this countdown
local joinCounter = 0 -- orders lobby joins; humans and bots share it
local humanJoin: { [Player]: number } = {}
local botJoin: { [number]: number } = {}
local phaseStartedAt = 0

local function nextJoin(): number
	joinCounter += 1
	return joinCounter
end

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Fast mode and the renovate override: the Studio attributes, or the debug menu for permitted
-- players (any server). Read when a lobby starts and right after a debug change.
local function currentLengths(): RoundTuning.Lengths
	local studio = RunService:IsStudio()
	local fast: boolean = if debugFast ~= nil
		then debugFast
		else (studio and workspace:GetAttribute("RoundFast") == true)
	local lengths = RoundTuning.lengths(fast)
	local seconds: number? = debugRenovate
	if seconds == nil and studio then
		local override = workspace:GetAttribute("RenovateSeconds")
		if override ~= nil then
			seconds = RenovateTimer.clampOverride(override)
		end
	end
	if seconds ~= nil then
		local cached = cachedLengths
		if cached ~= nil and cachedBase == lengths and cachedSeconds == seconds then
			return cached
		end
		local copy = table.clone(lengths)
		copy.renovate = seconds
		cachedBase, cachedSeconds, cachedLengths = lengths, seconds, copy
		return copy
	end
	return lengths
end

local function participantHouses(): { PlotService.HouseRef }
	local out: { PlotService.HouseRef } = {}
	for _, house in PlotService.houses() do
		if participants[house.slot] then
			table.insert(out, house)
		end
	end
	return out
end

type LobbyEntry = { at: number, name: string }

local function build(): Types.RoundPublic
	local phase = machine:phase()
	local state: Types.RoundPublic = {
		round = machine:round(),
		phase = phase,
		startsAt = phaseStartedAt,
		endsAt = machine:endsAt(),
	}
	if phase == "lobby" then
		-- one list in join order, humans and bots interleaved
		local entries: { LobbyEntry } = {}
		for _, player in Players:GetPlayers() do
			table.insert(entries, { at = humanJoin[player] or 0, name = player.DisplayName })
		end
		local nameOf: { [number]: string } = {}
		for _, house in PlotService.houses() do
			nameOf[house.slot] = house.name
		end
		for _, slot in PlotService.botSlots() do
			table.insert(entries, { at = botJoin[slot] or 0, name = nameOf[slot] or "" })
		end
		table.sort(entries, function(a: LobbyEntry, b: LobbyEntry): boolean
			return a.at < b.at
		end)
		local names: { string } = {}
		for _, entry in entries do
			table.insert(names, entry.name)
		end
		state.humans = names
	else
		state.brief = brief
		if phase ~= "showcase" and phase ~= "results" then
			state.houseCount = #participantHouses() -- a count only: blind voting, no slots or names
		end
	end
	if phase == "showcase" then
		state.show = show
	elseif phase == "results" then
		state.results = results
	end
	return state
end

local function broadcast()
	latest = build()
	if remotesRef then
		remotesRef.RoundState:FireAllClients(latest)
	end
end

local function defaultHumans(): number
	return #Players:GetPlayers()
end

local humanCount: () -> number = defaultHumans -- set by start; server code only

local function clearLobbyBots()
	table.clear(lobbyJoins)
	lobbyScheduled = false
end

-- Houses the lobby would have once every scheduled bot has joined.
local function plannedHouses(): number
	return humanCount() + #PlotService.botSlots() + #lobbyJoins
end

-- A human joined: drop scheduled bots first, then bots that already joined. Returns whether
-- the lobby name list changed.
local function trimLobbyBots(): boolean
	local changed = false
	while plannedHouses() > RoundTuning.MIN_HOUSES do
		if #lobbyJoins > 0 then
			table.remove(lobbyJoins)
		elseif BotService.removeOne() then
			changed = true
		else
			break
		end
	end
	return changed
end

-- Lobby countdown running: bots fill up to MIN_HOUSES, each at a random moment of the
-- countdown. Returns whether the lobby name list changed.
local function stepLobbyBots(): boolean
	local endsAt = machine:endsAt()
	if endsAt == 0 then
		local had = lobbyScheduled and #PlotService.botSlots() > 0
		if lobbyScheduled then
			BotService.removeAll() -- nobody is left, so the bots leave too
			clearLobbyBots()
		end
		return had
	end
	if not lobbyScheduled then
		lobbyScheduled = true
		local length = currentLengths().lobby
		local start = endsAt - length
		for _ = 1, RoundTuning.MIN_HOUSES - plannedHouses() do
			table.insert(
				lobbyJoins,
				start + length * (JOIN_EARLIEST + (JOIN_LATEST - JOIN_EARLIEST) * rng:NextNumber())
			)
		end
		table.sort(lobbyJoins)
	end
	local changed = false
	local t = now()
	while #lobbyJoins > 0 and lobbyJoins[1] <= t do
		table.remove(lobbyJoins, 1)
		local slot = if plannedHouses() < RoundTuning.MIN_HOUSES then BotService.addOne(rng) else nil
		if slot ~= nil then
			botJoin[slot] = nextJoin()
			changed = true
		end
	end
	return changed
end

local function enterBrief()
	clearLobbyBots()
	local drawn = RoundBrief.drawRound(rng, Zones.available(), function(id)
		return Zones.get(id).reference
	end)
	brief = drawn
	-- rebuild room shells before the houses reset; a failure keeps the previous zone and the round
	-- carries on with it
	local zoneOk, zoneErr = pcall(PlotService.setZone, drawn.zone)
	if not zoneOk then
		warn("RoundService: setZone failed, keeping " .. PlotService.zoneId() .. ": " .. tostring(zoneErr))
		local kept = PlotService.zoneId()
		drawn = RoundBrief.draw(Zones.get(kept).reference, rng, kept)
		brief = drawn
	end
	roundSurprises = ZoneSurprises.draw(drawn.zone, rng)
	ballots = Ballots.new()
	results = nil
	show = {}
	order = {}
	table.clear(participants)
	local budget = (brief :: Types.Brief).budget
	local function begin(slot: number)
		local ok, err = pcall(HouseService.beginRound, slot, budget, drawn.zone, roundSurprises)
		if ok then
			participants[slot] = true
		else
			warn(string.format("RoundService: beginRound failed for slot %d: %s", slot, tostring(err)))
		end
	end
	for _, house in PlotService.houses() do
		begin(house.slot)
	end
	for _, slot in BotService.fill(RoundTuning.MIN_HOUSES, rng) do
		begin(slot)
	end
end

local function enterRenovate()
	renovateEndsAt = machine:endsAt()
	HouseService.unlockAll(renovateEndsAt)
	BotService.beginRenovate(
		Zones.get((brief :: Types.Brief).zone),
		(brief :: Types.Brief).budget,
		renovateEndsAt - now(),
		rng
	)
end

local function houseInfo(slot: number, refs: { [number]: PlotService.HouseRef }): Ballots.HouseInfo?
	local snap = HouseService.snapshot(slot)
	local ref = refs[slot]
	if snap == nil or ref == nil then
		return nil
	end
	local unfixed: { string } = {}
	for _, fix in snap.fixes do
		if not fix.done then
			table.insert(unfixed, fix.id)
		end
	end
	return { name = ref.name, spent = snap.spent, budget = snap.budget, unfixed = unfixed }
end

local function enterShowcase()
	BotService.applyPlans() -- before the lock: bots build their whole plan at the end
	HouseService.lockAll()
	local slots: { number } = {}
	for _, house in participantHouses() do
		table.insert(slots, house.slot)
	end
	show = machine:beginShowcase(slots, function(n: number)
		return rng:NextInteger(1, n)
	end)
	order = {}
	for _, s in show do
		table.insert(order, s.slot)
	end
	showEndsAt = machine:endsAt()
	BotService.scheduleVotes(order, show, Zones.get((brief :: Types.Brief).zone), rng)
end

local function enterResults()
	-- votes due before the showcase ended still count; later ones are dropped
	BotService.castDue(showEndsAt, ballots, function(at: number)
		return machine:currentShow(at)
	end)
	BotService.clearVotes()
	local refs: { [number]: PlotService.HouseRef } = {}
	for _, house in PlotService.houses() do
		refs[house.slot] = house
	end
	local present: { number } = {}
	local infos: { [number]: Ballots.HouseInfo } = {}
	for _, slot in order do
		local info = if participants[slot] then houseInfo(slot, refs) else nil
		if info ~= nil then
			infos[slot] = info
			table.insert(present, slot)
		end
	end
	order = present
	results = Ballots.results(order, ballots:counted(order), infos)
end

local function enterLobby()
	clearLobbyBots()
	BotService.removeAll()
	table.clear(participants)
	brief = nil
	show = {}
	order = {}
	results = nil
	machine:setLengths(currentLengths())
end

local function onPhase(phase: Types.RoundPhase)
	phaseStartedAt = now()
	entering = true
	PlotService.setRoofShown(RoundTuning.roofShown(phase))
	PlotService.setShared(RoundTuning.plotsShared(phase, machine:endsAt() - now()))
	local ok, err = pcall(function()
		if phase == "brief" then
			enterBrief()
		elseif phase == "renovate" then
			enterRenovate()
		elseif phase == "showcase" then
			enterShowcase()
		elseif phase == "results" then
			enterResults()
		else
			enterLobby()
		end
	end)
	entering = false
	if not ok then
		warn(string.format("RoundService: entering %s failed: %s", phase, tostring(err)))
	end
	print(string.format("RoundService: round %d %s", machine:round(), phase))
	broadcast()
end

-- PlotService attached a house (after HouseService.attach). Humans who join in brief or
-- renovate play the round; later ones watch with a locked house.
function RoundService.onAttach(slot: number, player: Player?)
	local phase = machine:phase()
	if player ~= nil and (phase == "brief" or phase == "renovate") and brief ~= nil then
		participants[slot] = true
		HouseService.beginRound(slot, brief.budget, brief.zone, roundSurprises)
		if phase == "renovate" then
			HouseService.unlock(slot, renovateEndsAt)
		end
		if not entering then
			broadcast() -- the lobby broadcasts on PlayerAdded, bots ride on onPhase
		end
	end
end

function RoundService.onDetach(slot: number)
	local wasBot = BotService.isBot(slot)
	participants[slot] = nil
	ballots:drop(slot)
	BotService.onDetach(slot)
	if not wasBot and not entering then
		broadcast()
	end
end

-- Spectators (no participating house) vote under a key that cannot collide with a slot, even
-- for Studio test players with negative UserIds.
local function spectatorKey(player: Player): number
	return -(RoundTuning.MAX_SLOTS + math.abs(player.UserId))
end

local function castVote(player: Player, slot: any, stars: any): Types.Result
	if not limiter:take(player) then
		return { ok = false, reason = "rate_limited", id = nil }
	end
	if machine:phase() ~= "showcase" then
		return { ok = false, reason = "wrong_phase", id = nil }
	end
	if type(slot) ~= "number" or not participants[slot] then
		return { ok = false, reason = "bad_args", id = nil }
	end
	local t = now()
	local own = PlotService.slotOf(player)
	local voterKey = spectatorKey(player)
	local ownSlot: number? = nil
	if own ~= nil and participants[own] then
		voterKey = own
		ownSlot = own
	end
	local reason = ballots:vote(voterKey, ownSlot, machine:currentShow(t), t, slot, stars)
	return { ok = reason == "ok", reason = reason, id = nil }
end

local function clearDebugOverrides()
	debugFast = nil
	debugRenovate = nil
	machine:setLengths(currentLengths())
end

-- Debug effects shared by the Debug remote and server code (tests). The remote handler does the
-- rate limit and the access check first; `who` is only for the log line.
function RoundService.debug(action: any, arg: any, who: string): Types.Result
	local function result(ok: boolean, reason: Types.Reason): Types.Result
		return { ok = ok, reason = reason, id = nil }
	end
	local parsed = DebugArgs.parse(action, arg)
	if parsed == nil then
		return result(false, "bad_args")
	end
	local phase = machine:phase()
	if parsed.action == "addTime" and phase == "showcase" then
		return result(false, "wrong_phase") -- the show is timed per house; extra time would desync it
	end
	if parsed.action == "skip" or parsed.action == "addTime" then
		local moved = if parsed.action == "skip" then machine:skip() else machine:addTime(parsed.seconds)
		if not moved then
			return result(false, "wrong_phase") -- the lobby is waiting for a human
		end
		if phase == "renovate" then
			renovateEndsAt = machine:endsAt()
			HouseService.moveDeadline(renovateEndsAt)
		end
		print(string.format("RoundService: debug %s by %s", parsed.action, who))
		broadcast() -- the clients take the new end from the round state
	elseif parsed.action == "setRenovate" then
		debugRenovate = parsed.seconds
		machine:setLengths(currentLengths())
		print(string.format("RoundService: debug setRenovate %d by %s", parsed.seconds, who))
	elseif parsed.action == "fast" then
		debugFast = parsed.on
		machine:setLengths(currentLengths())
		print(string.format("RoundService: debug fast %s by %s", tostring(parsed.on), who))
	else
		clearDebugOverrides()
		print(string.format("RoundService: debug clear by %s", who))
	end
	return result(true, "ok")
end

-- Debug remote (alpha menu). Access is decided here on every call, never by the client.
local function debugAction(player: Player, action: any, arg: any): Types.Result
	if not debugLimiter:take(player) then
		return { ok = false, reason = "rate_limited", id = nil } -- before the access check: no rank lookup spam
	end
	if not DebugService.allowed(player) then
		return { ok = false, reason = "forbidden", id = nil }
	end
	return RoundService.debug(action, arg, player.Name)
end

-- Latest broadcast state, for tests and logs.
function RoundService.public(): Types.RoundPublic
	return latest
end

-- Playing slots, sorted. For tests and logs.
function RoundService.participants(): { number }
	local out: { number } = {}
	for slot in participants do
		table.insert(out, slot)
	end
	table.sort(out)
	return out
end

function RoundService.start(remotes: Remotes.Remotes, options: { humans: (() -> number)? }?)
	assert(not started, "RoundService.start called twice")
	started = true
	local provider = if options then options.humans else nil
	humanCount = provider or defaultHumans
	remotesRef = remotes
	-- A place saved from Studio can carry RoundFast or RenovateSeconds; clear them so it never ships
	-- fast rounds. A Studio test sets KeepDebugAttributes = true to keep them.
	local studio = RunService:IsStudio()
	local keep = studio and workspace:GetAttribute(RoundTuning.KEEP_FLAG) == true
	for _, name in
		RoundTuning.staleDebugAttributes(function(n: string): boolean
			return workspace:GetAttribute(n) ~= nil
		end, studio, keep)
	do
		workspace:SetAttribute(name, nil)
	end
	machine = RoundMachine.new(currentLengths(), now)
	phaseStartedAt = now()
	for _, player in Players:GetPlayers() do
		humanJoin[player] = nextJoin()
	end
	latest = build()

	remotes.GetRound.OnServerInvoke = function(player: Player): Types.RoundPublic?
		if not limiter:take(player) then
			return nil
		end
		return latest
	end
	remotes.RoundState.OnServerEvent:Connect(function() end)
	remotes.Vote.OnServerInvoke = function(player: Player, slot: any, stars: any): Types.Result
		local ok, res = pcall(castVote, player, slot, stars)
		if ok then
			return res
		end
		warn("RoundService: vote failed: " .. tostring(res))
		return { ok = false, reason = "bad_args", id = nil }
	end

	remotes.Debug.OnServerInvoke = function(player: Player, action: any, arg: any): Types.Result
		local ok, res = pcall(debugAction, player, action, arg)
		if ok then
			return res
		end
		warn("RoundService: debug failed: " .. tostring(res))
		return { ok = false, reason = "bad_args", id = nil }
	end
	DebugService.start(function(player: Player, anyAllowed: boolean)
		debugLimiter:forget(player)
		if not anyAllowed and (debugFast ~= nil or debugRenovate ~= nil) then
			clearDebugOverrides() -- nobody left who can undo them
			print("RoundService: debug overrides reset, no permitted player left")
		end
	end)

	Players.PlayerAdded:Connect(function(player: Player)
		humanJoin[player] = nextJoin()
		if machine:phase() == "lobby" then
			local ok, err = pcall(trimLobbyBots)
			if not ok then
				warn("RoundService: trimming lobby bots failed: " .. tostring(err))
			end
			broadcast()
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		limiter:forget(player)
		humanJoin[player] = nil
		ballots:drop(spectatorKey(player))
		if machine:phase() == "lobby" then
			task.defer(broadcast) -- the player is gone from GetPlayers next frame
		end
	end)

	RunService.Heartbeat:Connect(function()
		local phase = machine:phase()
		if phase == "lobby" and machine:endsAt() == 0 then
			machine:setLengths(currentLengths()) -- pick up RoundFast while the lobby waits
		end
		local changed = machine:tick(humanCount())
		if changed ~= nil then
			onPhase(changed)
		elseif phase == "renovate" then
			PlotService.setShared(RoundTuning.plotsShared(phase, machine:endsAt() - now()))
		elseif phase == "lobby" then
			local ok, listChanged = pcall(stepLobbyBots)
			if not ok then
				warn("RoundService: lobby bots failed: " .. tostring(listChanged))
				listChanged = false
			end
			if listChanged or machine:endsAt() ~= latest.endsAt then
				broadcast() -- one broadcast per change: bot list, countdown start or reset
			end
		elseif phase == "showcase" then
			BotService.castDue(now(), ballots, function(at: number)
				return machine:currentShow(at)
			end)
		end
	end)
	print("RoundService: started")
end

return RoundService
