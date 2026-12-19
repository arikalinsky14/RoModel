--!strict
-- A whole round on a Roblox server: the real Boot and RoundService loop run on their own
-- Heartbeat with fast lengths, four bots fill the houses, one house is held and driven with the
-- RoundProbe plan, and every phase is checked (round autotest decisions 8 and 9). The showcase runs
-- in real time (4 x 6 s); every other phase is skipped. Needs no players and no Studio.
-- Failures print `FULLROUND FAIL <what>`, the end prints `FULLROUND phases=... steps=... votes=...`.
local T = require(script.Parent.Parent.T)
local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Server = ServerScriptService:WaitForChild("Server")

local Boot = require(Server.Boot) :: any
local RoundService = require(Server.round.RoundService) :: any
local BotService = require(Server.round.BotService) :: any
local HouseService = require(Server.house.HouseService) :: any
local PlotService = require(Server.plots.PlotService) :: any
local RoundProbe = require(Shared.round.RoundProbe) :: any
local RoundTuning = require(Shared.round.RoundTuning) :: any
local Scoring = require(Shared.Scoring) :: any

local WATCHED = { "RoundService", "HouseService", "BotService", "PlotService", "ZoneSurprises" }
local STEP_TIMEOUT = 20
local PHASE_ORDER = { "lobby", "brief", "renovate", "showcase", "results", "lobby" }

return function(t: T.Api)
	t.test("a whole round: lobby, brief, renovate, showcase, results, lobby", function()
		local startedAt = os.clock()
		local failures: { string } = {}
		local function fail(what: string)
			print("FULLROUND FAIL " .. what)
			table.insert(failures, what)
		end
		local function check(cond: any, what: string)
			if not cond then
				fail(what)
			end
		end

		-- warnings and errors from the game's own services
		local logged: { string } = {}
		local logConn = LogService.MessageOut:Connect(function(message: string, kind: Enum.MessageType)
			if kind ~= Enum.MessageType.MessageWarning and kind ~= Enum.MessageType.MessageError then
				return
			end
			for _, name in WATCHED do
				if string.sub(message, 1, #name) == name then
					table.insert(logged, message)
					return
				end
			end
		end)

		-- phase changes, as the round state shows them
		local seen: { string } = {}
		local lastPublic = nil
		local phaseConn: RBXScriptConnection? = nil

		local running = true
		local function waitFor(what: string, timeout: number, pred: () -> any): any
			local limit = os.clock() + timeout
			while true do
				local v = pred()
				if v then
					return v
				end
				if os.clock() > limit then
					error("timeout after " .. timeout .. " s waiting for " .. what, 0)
				end
				task.wait()
			end
		end
		local function phaseNow(): string
			return RoundService.public().phase
		end
		local function waitPhase(phase: string, timeout: number)
			waitFor("phase " .. phase, timeout, function()
				return phaseNow() == phase
			end)
		end
		local function skip(from: string)
			check(phaseNow() == from, "skip from " .. from .. " but phase is " .. phaseNow())
			local res = RoundService.debug("skip", nil, "FullRound")
			check(res.ok, "debug skip in " .. from .. " gave " .. tostring(res.reason))
		end
		local function plots(): { Instance }
			local folder = workspace:FindFirstChild("Plots")
			return if folder then folder:GetChildren() else {}
		end
		local function roofs(expected: boolean, phase: string)
			local all = plots()
			check(#all > 0, "no plots in " .. phase)
			for _, plot in all do
				check(
					plot:GetAttribute("RoofShown") == expected,
					`RoofShown on {plot.Name} in {phase} is not {expected}`
				)
			end
		end
		local function room(slot: number): Instance
			local plot = (workspace:FindFirstChild("Plots") :: Instance):FindFirstChild("Plot_" .. slot)
			return (plot :: Instance):FindFirstChild("Room") :: Instance
		end

		local steps: { any } = {}
		local totalVotes = 0
		local ok, err = pcall(function()
			Boot.start({
				humans = function()
					return if running then 1 else 0
				end,
			})
			phaseConn = RunService.Heartbeat:Connect(function()
				local pub = RoundService.public()
				if pub ~= lastPublic then
					lastPublic = pub
					if seen[#seen] ~= pub.phase then
						table.insert(seen, pub.phase)
					end
				end
			end)
			local fast = RoundService.debug("fast", true, "FullRound")
			check(fast.ok, "debug fast gave " .. tostring(fast.reason))
			check(RoundService.debug("skip", 1, "FullRound").reason == "bad_args", "debug skip with an arg is bad_args")

			-- lobby: three bots join, names are different and from the list
			check(phaseNow() == "lobby", "starts in lobby")
			local lobbyNames: { string } = waitFor("3 bots in the lobby", 30, function()
				local humans = RoundService.public().humans
				return if humans ~= nil and #humans >= 3 then table.clone(humans) else nil
			end)
			check(#lobbyNames == 3, "lobby lists 3 names, got " .. #lobbyNames)
			roofs(true, "lobby")
			local nameSet: { [string]: boolean } = {}
			for _, name in lobbyNames do
				check(table.find(RoundTuning.BOT_NAMES, name) ~= nil, "lobby name not from BOT_NAMES: " .. name)
				check(not nameSet[name], "lobby name twice: " .. name)
				nameSet[name] = true
			end
			check(#BotService.planned() == 0, "no bot plans in the lobby")
			skip("lobby")

			-- brief
			waitPhase("brief", STEP_TIMEOUT)
			local pub = RoundService.public()
			check(pub.round == 1, "round is 1, got " .. tostring(pub.round))
			check(pub.brief ~= nil, "brief has a brief")
			local brief = pub.brief
			local parts: { number } = RoundService.participants()
			check(#parts == 4, "4 participants, got " .. #parts)
			check(pub.houseCount == 4, "houseCount 4, got " .. tostring(pub.houseCount))
			roofs(true, "brief")
			local heldSlot = parts[1]
			BotService.hold(heldSlot)
			local plan = RoundProbe.plan(brief.zone, brief.budget, pub.round)
			check(#plan >= 9, "probe plan has steps, got " .. #plan)
			skip("brief")

			-- renovate
			waitPhase("renovate", STEP_TIMEOUT)
			roofs(false, "renovate")
			RoundService.debug("addTime", 60, "FullRound") -- the steps run before the fast 30 s end
			for _, slot in RoundService.participants() do
				local snap = HouseService.snapshot(slot)
				check(snap ~= nil and not snap.locked, "house " .. slot .. " unlocked in renovate")
			end
			local state = HouseService.state(heldSlot)
			check(state ~= nil, "held house has a state")
			local heldRoom = room(heldSlot)
			local furniture = (heldRoom.Parent :: Instance):FindFirstChild("Furniture") :: Instance
			local kinds: { string } = {}
			local doorId: string? = nil
			for i, step in plan do
				local args = step.args
				local before: { [string]: any } = {}
				if step.kind == "paint" then
					for _, inst in heldRoom:GetDescendants() do
						if inst:IsA("BasePart") and inst:GetAttribute("SurfaceId") == args[1] then
							before[inst:GetFullName()] = { inst.Color, inst.Material }
						end
					end
				end
				local res = (state :: any)[step.op](state, table.unpack(args, 1, 10))
				if not res.ok then
					fail(`step {i} {step.kind} ({step.op}) refused: {tostring(res.reason)}`)
					continue
				end
				table.insert(kinds, step.kind)
				HouseService.republish(heldSlot)
				local snap = HouseService.snapshot(heldSlot) :: any
				if step.kind == "door" then
					-- the doorway must show now; the later wallRemove takes it away with its run
					for _, d in snap.walls.doors do
						if d.run == args[2] and d.at == args[3] then
							doorId = d.id
						end
					end
					check(doorId ~= nil, "door step: no doorway in the snapshot walls")
					local floors = heldRoom:FindFirstChild("Floors")
					check(
						doorId ~= nil and floors ~= nil and floors:FindFirstChild("Threshold_" .. doorId) ~= nil,
						"door step: no Threshold part in the rebuilt room"
					)
				elseif step.kind == "wallRemove" then
					check(snap.walls.removed[args[2]] == true, "wallRemove: run not removed in the snapshot")
					check(
						heldRoom:FindFirstChild("Wall_" .. args[2]) == nil
							and heldRoom:FindFirstChild("Run_" .. args[2]) == nil,
						"wallRemove: the wall model of " .. args[2] .. " is still there"
					)
				elseif step.kind == "paint" then
					local changed = false
					for _, inst in heldRoom:GetDescendants() do
						if inst:IsA("BasePart") and inst:GetAttribute("SurfaceId") == args[1] then
							local old = before[inst:GetFullName()]
							if old == nil or old[1] ~= inst.Color or old[2] ~= inst.Material then
								changed = true
							end
						end
					end
					check(changed, "paint: surface " .. tostring(args[1]) .. " looks the same after the repaint")
				end
				table.insert(steps, step)
			end
			check(#kinds == #plan, `{#kinds} of {#plan} probe steps ok`)

			local snap = HouseService.snapshot(heldSlot) :: any
			local problems = RoundProbe.check(snap, plan)
			check(#problems == 0, "RoundProbe.check: " .. table.concat(problems, "; "))
			-- furniture models: one per placement, with the item id, for what the plan bought
			local byId: { [string]: Instance } = {}
			for _, child in furniture:GetChildren() do
				byId[tostring(child:GetAttribute("PlacementId"))] = child
			end
			check(
				#furniture:GetChildren() == #snap.placements,
				`{#furniture:GetChildren()} furniture models for {#snap.placements} placements`
			)
			for _, p in snap.placements do
				local model = byId[p.id]
				check(
					model ~= nil and model:GetAttribute("ItemId") == p.itemId,
					"no furniture model with ItemId for " .. p.id
				)
			end
			for _, step in plan do
				if step.kind == "place" or step.kind == "ceilingLight" then
					local itemId = if step.op == "replace" then step.args[2] else step.args[1]
					local found = false
					for _, child in furniture:GetChildren() do
						local pid = child:GetAttribute("PlacementId")
						local isStart = false
						for _, p in snap.placements do
							if p.id == pid and p.start == true then
								isStart = true
							end
						end
						if child:GetAttribute("ItemId") == itemId and not isStart then
							found = true
						end
					end
					check(found, step.kind .. ": no new Furniture model of " .. tostring(itemId))
				end
			end
			local heldSpent = snap.spent
			local heldBudget = snap.budget

			-- the other bots plan in the background, one per frame
			waitFor("bot plans", 30, function()
				return #BotService.planned() >= 3
			end)
			check(#BotService.planned() == 3, "3 other bots have plans, got " .. #BotService.planned())
			skip("renovate")

			-- showcase: real time
			waitPhase("showcase", STEP_TIMEOUT)
			roofs(true, "showcase")
			local show = RoundService.public().show
			check(show ~= nil and #show == 4, "show has 4 slots")
			local fastLengths = RoundTuning.fast
			local slotsSeen: { [number]: boolean } = {}
			for i, s in show or {} do
				check(not slotsSeen[s.slot], "slot twice in show: " .. s.slot)
				slotsSeen[s.slot] = true
				check(table.find(parts, s.slot) ~= nil, "show slot is a participant: " .. s.slot)
				check(math.abs(s.endsAt - s.startsAt - fastLengths.showcasePerHouse) < 1e-3, "show per house length")
				check(math.abs(s.afterAt - s.startsAt - fastLengths.showcaseBefore) < 1e-3, "show before length")
				check(math.abs(s.unlockAt - s.startsAt - fastLengths.showcaseUnlock) < 1e-3, "show unlock length")
				if i > 1 then
					check(math.abs(s.startsAt - show[i - 1].endsAt) < 1e-3, "show houses follow each other")
				end
			end
			for _, slot in RoundService.participants() do
				local sn = HouseService.snapshot(slot)
				check(sn ~= nil and sn.locked, "house " .. slot .. " locked in showcase")
			end
			local placeStep = nil
			for _, step in plan do
				if step.kind == "place" then
					placeStep = step
				end
			end
			if placeStep ~= nil and state ~= nil then
				local res = (state :: any)[placeStep.op](state, table.unpack(placeStep.args, 1, 10))
				check(
					not res.ok and (res.reason == "locked" or res.reason == "time_up"),
					"place on the held house in showcase gave " .. tostring(res.reason)
				)
			end
			waitPhase("results", 60)

			-- results
			roofs(true, "results")
			local results = RoundService.public().results
			check(results ~= nil and #results == 4, "4 result rows")
			local rowOf: { [number]: any } = {}
			local rowNames: { [string]: boolean } = {}
			for _, row in results or {} do
				rowOf[row.slot] = row
				rowNames[row.name] = true
				totalVotes += row.votes
				check(row.votes >= 2, `row {row.name} has {row.votes} votes`)
			end
			for i = 1, 4 do
				local found = false
				for _, row in results or {} do
					if row.rank == i then
						found = true
					end
				end
				check(found, "rank " .. i .. " present")
			end
			for _, name in lobbyNames do
				check(rowNames[name], "lobby name missing from the results: " .. name)
			end
			local held = rowOf[heldSlot]
			check(held ~= nil, "held house has a result row")
			if held ~= nil then
				-- the row carries points only; its budget line must agree with the snapshot's spent
				local r = Scoring.overrun(heldSpent, heldBudget)
				local sum = 0
				for _, line in held.receipt.lines do
					sum += line.points
					if line.kind == "OverBudget" or line.kind == "UnderBudget" then
						check(
							line.percent == math.max(1, math.floor(math.abs(r) * 100 + 0.5)),
							`budget line percent {tostring(line.percent)} does not match spent {heldSpent} of {heldBudget}`
						)
						check((line.kind == "UnderBudget") == (r < 0), "budget line kind matches spent")
					end
				end
				check(sum == held.receipt.final, "receipt lines add up to final")
				local after = HouseService.snapshot(heldSlot) :: any
				check(after.spent == heldSpent, "held house spent unchanged since renovate")
			end
			skip("results")

			-- lobby again, bots gone
			waitPhase("lobby", STEP_TIMEOUT)
			check(#PlotService.botSlots() == 0, "no bot slots in the second lobby")
			check(#plots() == 0, "no plot models in the second lobby, got " .. #plots())
			check(#(RoundService.public().humans or {}) == 0, "second lobby list is empty")
			task.wait() -- let the phase watcher see this lobby
			task.wait()
		end)
		running = false
		if phaseConn then
			phaseConn:Disconnect()
		end
		logConn:Disconnect()
		if not ok then
			fail("run stopped: " .. tostring(err))
		end

		check(#seen >= #PHASE_ORDER, "phases seen: " .. table.concat(seen, ","))
		for i, phase in PHASE_ORDER do
			check(seen[i] == phase, `phase {i} is {tostring(seen[i])}, expected {phase}`)
		end
		for _, line in logged do
			fail("logged: " .. line)
		end
		print(
			string.format(
				"FULLROUND phases=%s steps=%d votes=%d fails=%d time=%.1fs",
				table.concat(seen, ">"),
				#steps,
				totalVotes,
				#failures,
				os.clock() - startedAt
			)
		)
		t.ok(#failures == 0, table.concat(failures, " | "))
	end)
end
