--!strict
-- Studio autopilot (round autotest decision 10). Plays one whole round as the local player through
-- the real remotes, so a Studio session can watch the client react as for a real player. Active only
-- in Studio and only when the Workspace attribute AutoPlay is true; otherwise start() does nothing.
-- It never touches UI and never shows text in game: every line goes to the output, starting with
-- "AUTOPLAY ". It ends with AUTOPLAY PASS or AUTOPLAY FAIL <reasons> and plays no second round.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RoundProbe = require(ReplicatedStorage.Shared.round.RoundProbe)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTRIBUTE = "AutoPlay"
local HOLD_ATTRIBUTE = "AutoPlayHold" -- seconds to stay in lobby, brief and the finished house before each skip
local HOLD_MAX = 20 -- renovate gets ADD_TIME extra, so a hold never runs into the end
local LOBBY_NAMES = 4 -- skip the lobby once this many names are listed
local LOBBY_WAIT = 15 -- or after this many seconds
local BRIEF_WAIT = 1
local ADD_TIME = 60 -- the fast 30 s renovate must not cut the plan
local DEBUG_GAP = 0.6 -- the Debug remote allows 2 calls per second
local HOUSE_GAP = 0.15 -- house remotes allow 10 per second
local WALL_GAP = 0.6 -- EditWall allows 2 per second, burst 5
local UNLOCK_WAIT = 20
local PHASE_WAIT = 45
local RUN_LIMIT = 300
local MAX_ARGS = 10
local FIRST_STARS = 5
local OTHER_STARS = 3

local AutoPlay = {}

-- A watcher (the Studio runbook) sets AutoPlayHold so it has time to take a screenshot of each phase.
local function holdSeconds(): number
	local v = workspace:GetAttribute(HOLD_ATTRIBUTE)
	if type(v) ~= "number" or v ~= v or v <= 0 then
		return 0
	end
	return math.min(v, HOLD_MAX)
end

local started = false

local function say(text: string)
	print("AUTOPLAY " .. text)
end

-- Remote name for a probe op (the op name equals the remote name, first letter up).
local REMOTE_OF: { [string]: string } = {
	place = "Place",
	renovate = "Renovate",
	renovateMany = "RenovateMany",
	remove = "Remove",
	undo = "Undo",
	redo = "Redo",
	editWall = "EditWall",
	replace = "Replace",
	move = "Move",
}
local GAP_OF: { [string]: number } = { EditWall = WALL_GAP }

local function run(remotes: Remotes.Remotes)
	local player = Players.LocalPlayer
	local fails: { string } = {}
	local startedAt = os.clock()
	local function fail(reason: string)
		table.insert(fails, reason)
		say("problem " .. reason)
	end

	-- round state: pushes plus one GetRound for a late start
	local state: Types.RoundPublic? = nil
	local lastLocked: boolean? = nil
	remotes.RoundState.OnClientEvent:Connect(function(s: any)
		if type(s) == "table" and type(s.phase) == "string" and type(s.round) == "number" then
			state = s :: Types.RoundPublic
		end
	end)
	remotes.PlacementsChanged.OnClientEvent:Connect(function(s: any)
		if type(s) == "table" and type(s.locked) == "boolean" then
			lastLocked = s.locked
		end
	end)
	for _ = 1, 5 do
		local ok, res = pcall(function()
			return remotes.GetRound:InvokeServer()
		end)
		if ok and type(res) == "table" and type(res.phase) == "string" then
			if state == nil then
				state = res :: Types.RoundPublic
			end
			break
		end
		task.wait(1)
	end

	-- wait until pred() holds; false on timeout
	local function waitFor(pred: () -> boolean, timeout: number): boolean
		local deadline = os.clock() + timeout
		while not pred() do
			if os.clock() > deadline then
				return false
			end
			task.wait(0.1)
		end
		return true
	end
	local function phase(): string?
		local s = state
		return if s then s.phase else nil
	end
	local function inPhase(name: string): () -> boolean
		return function()
			return phase() == name
		end
	end

	-- one remote call; on rate_limited wait and retry once
	local function call(remote: RemoteFunction, ...: any): Types.Result?
		local args = table.pack(...)
		for attempt = 1, 2 do
			local ok, res = pcall(function()
				return remote:InvokeServer(table.unpack(args, 1, args.n))
			end)
			if not ok then
				fail(remote.Name .. " threw " .. tostring(res))
				return nil
			end
			if type(res) ~= "table" then
				fail(remote.Name .. " returned " .. typeof(res))
				return nil
			end
			if res.reason == "rate_limited" and attempt == 1 then
				task.wait(1.2)
			else
				return res :: Types.Result
			end
		end
		return nil
	end
	local function debug(action: string, arg: any)
		local res = call(remotes.Debug, action, arg)
		say(`debug {action} {tostring(arg)} -> {if res then tostring(res.reason) else "no result"}`)
		task.wait(DEBUG_GAP)
		if res and not res.ok then
			fail(`debug {action} refused: {tostring(res.reason)}`)
		end
	end

	-- Hold the phase for the watcher, then skip it if it is still running. Lobby and brief are
	-- pushed back first (fast lengths are 5 and 3 s); renovate already has ADD_TIME extra.
	local function holdThenSkip(phaseName: string)
		local n = holdSeconds()
		if n > 0 then
			if phaseName ~= "renovate" then
				debug("addTime", math.max(10, math.ceil(n) + 5))
			end
			say(`hold {phaseName} {n}s`)
			task.wait(n)
		end
		if phase() == phaseName then
			debug("skip", nil)
		end
	end

	local ownSlot = player:GetAttribute("PlotSlot")
	local ownName = player.DisplayName
	say(`start player={ownName} slot={tostring(ownSlot)} phase={tostring(phase())}`)
	if state == nil then
		fail("no round state")
		return say("FAIL " .. table.concat(fails, "; "))
	end

	-- lobby
	if phase() == "lobby" then
		debug("fast", true)
		local waited = waitFor(function()
			local s = state
			return s ~= nil and (s.phase ~= "lobby" or (s.humans ~= nil and #s.humans >= LOBBY_NAMES))
		end, LOBBY_WAIT)
		local s = state :: Types.RoundPublic
		if s.phase == "lobby" then
			say(`lobby names={table.concat(s.humans or {}, ",")} full={tostring(waited)}`)
			holdThenSkip("lobby")
		end
	end

	-- brief
	if not waitFor(function()
		return phase() == "brief" or phase() == "renovate"
	end, PHASE_WAIT) then
		fail("no brief")
		return say("FAIL " .. table.concat(fails, "; "))
	end
	local brief: Types.Brief? = (state :: Types.RoundPublic).brief
	if phase() == "brief" then
		say(`brief zone={if brief then brief.zone else "?"} budget={if brief then brief.budget else 0}`)
		task.wait(BRIEF_WAIT)
		holdThenSkip("brief")
	end

	-- renovate
	if not waitFor(inPhase("renovate"), PHASE_WAIT) then
		fail("no renovate")
		return say("FAIL " .. table.concat(fails, "; "))
	end
	local roundNumber = (state :: Types.RoundPublic).round
	brief = (state :: Types.RoundPublic).brief
	if brief == nil then
		fail("renovate without a brief")
		return say("FAIL " .. table.concat(fails, "; "))
	end
	debug("addTime", ADD_TIME)
	-- the house unlocks with the renovate push; wait for a snapshot that says so
	if not waitFor(function()
		return phase() ~= "renovate" or lastLocked == false
	end, UNLOCK_WAIT) then
		fail("own house never unlocked")
	end
	task.wait(1) -- the zone shell and the first snapshot settle
	local steps = RoundProbe.plan(brief.zone, brief.budget, roundNumber)
	say(`renovate zone={brief.zone} budget={brief.budget} steps={#steps}`)
	local okSteps = 0
	for i, step in steps do
		if phase() ~= "renovate" then
			fail(`phase left renovate at step {i}`)
			break
		end
		local name = REMOTE_OF[step.op]
		local remote = if name then (remotes :: any)[name] else nil
		if remote == nil then
			fail(`step {i} {step.kind}: no remote for op {step.op}`)
			continue
		end
		-- EditWall counts its arguments exactly; the others take nil for the rest
		local n = if step.op == "editWall" then #step.args else MAX_ARGS
		local res = call(remote, table.unpack(step.args, 1, n))
		local reason = if res then tostring(res.reason) else "no result"
		say(`step {i} {step.kind} ({step.op}) -> {reason}`)
		if res and res.ok then
			okSteps += 1
		else
			fail(`step {i} {step.kind} refused: {reason}`)
		end
		task.wait(GAP_OF[name :: string] or HOUSE_GAP)
	end
	say(`renovate done steps={okSteps}/{#steps}`)
	task.wait(1) -- a moment on the finished house before the showcase
	holdThenSkip("renovate")

	-- showcase: real time, never skipped
	if not waitFor(inPhase("showcase"), PHASE_WAIT) then
		fail("no showcase")
		return say("FAIL " .. table.concat(fails, "; "))
	end
	local show = (state :: Types.RoundPublic).show
	if show == nil or #show == 0 then
		fail("showcase without a show list")
	else
		say(`showcase houses={#show}`)
		local first = true
		for _, entry in show do
			if phase() ~= "showcase" then
				fail(`phase left showcase before slot {entry.slot}`)
				break
			end
			local mine = entry.slot == ownSlot
			if
				not waitFor(function()
					return phase() ~= "showcase" or workspace:GetServerTimeNow() >= entry.unlockAt
				end, PHASE_WAIT)
			then
				fail(`voting never opened for slot {entry.slot}`)
				continue
			end
			if phase() ~= "showcase" then
				fail(`showcase ended before voting on slot {entry.slot}`)
				break
			end
			local stars = if first then FIRST_STARS else OTHER_STARS
			local res = call(remotes.Vote, entry.slot, stars)
			local reason = if res then tostring(res.reason) else "no result"
			if mine then
				say(`vote slot={entry.slot} (own house) -> {reason} (refusal expected)`)
				if res and res.ok then
					fail("own house vote was accepted")
				end
			else
				say(`vote slot={entry.slot} stars={stars} -> {reason}`)
				if not (res and res.ok) then
					fail(`vote on slot {entry.slot} refused: {reason}`)
				end
				first = false
			end
			task.wait(HOUSE_GAP)
		end
	end

	-- results
	if not waitFor(inPhase("results"), PHASE_WAIT) then
		fail("no results")
	else
		local rows = (state :: Types.RoundPublic).results or {}
		local expected = if show then #show else 0
		say(`results rows={#rows} houses={expected}`)
		local found = false
		for _, row in rows do
			say(
				`row rank={row.rank} slot={row.slot} name={row.name} stars={row.stars} votes={row.votes} final={row.receipt.final}`
			)
			if row.name == ownName then
				found = true
			end
		end
		if #rows ~= expected then
			fail(`results has {#rows} rows for {expected} houses`)
		end
		if not found then
			fail("own row missing from results")
		end
	end

	if os.clock() - startedAt > RUN_LIMIT then
		fail("run took longer than " .. RUN_LIMIT .. " s")
	end
	if #fails == 0 then
		say("PASS")
	else
		say("FAIL " .. table.concat(fails, "; "))
	end
end

function AutoPlay.start()
	if started or not RunService:IsStudio() then
		return
	end
	local function go()
		if started or workspace:GetAttribute(ATTRIBUTE) ~= true then
			return
		end
		started = true
		task.spawn(function()
			local ok, err = pcall(function()
				run(Remotes.get())
			end)
			if not ok then
				say("FAIL error " .. tostring(err))
			end
		end)
	end
	go()
	if not started then
		workspace:GetAttributeChangedSignal(ATTRIBUTE):Connect(go)
	end
end

return AutoPlay
