--!strict
-- Bots for the round loop (phase 3 decisions 9 and 10): joins the lobby like a player,
-- applies a generated plan through HouseState when renovate ends, and casts noisy votes
-- during the showcase. Only this server module knows which houses are bots.
-- Everything a bot does goes through the same HouseState and Ballots checks as a player.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Ballots = require(Shared.round.Ballots)
local BotPlanner = require(Shared.round.BotPlanner)
local BotVoter = require(Shared.round.BotVoter)
local RoundTuning = require(Shared.round.RoundTuning)
local HouseService = require("../house/HouseService")
local PlotService = require("../plots/PlotService")

local VOTE_MARGIN = 0.5 -- bots vote at least this long before a house's time runs out

type Plan = { actions: { BotPlanner.Action } }
type PendingVote = { at: number, slot: number, voter: number, stars: number, show: Types.ShowSlot }

local BotService = {}

local plans: { [number]: Plan } = {}
local isBot: { [number]: boolean } = {}
local pending: { PendingVote } = {}
local held: { [number]: boolean } = {} -- bots that keep seat and votes but plan nothing (tests drive their house)
local joined: { number } = {} -- bot slots in the order they were added
local planRun = 0 -- bumped when a round's planning starts or ends, so stale planning stops

function BotService.isBot(slot: number): boolean
	return isBot[slot] == true
end

local function pickName(rng: Random): string?
	local taken: { [string]: boolean } = {}
	for _, house in PlotService.houses() do
		taken[house.name] = true
	end
	local names: { string } = {}
	for _, name in RoundTuning.BOT_NAMES do
		if not taken[name] then
			table.insert(names, name)
		end
	end
	if #names == 0 then
		return nil
	end
	return names[rng:NextInteger(1, #names)]
end

-- A held bot gets no plan in beginRenovate but still votes. removeAll and onDetach clear it.
function BotService.hold(slot: number)
	held[slot] = true
end

-- Bot slots with a plan ready, sorted.
function BotService.planned(): { number }
	local out: { number } = {}
	for slot in plans do
		table.insert(out, slot)
	end
	table.sort(out)
	return out
end

-- Add one bot with an unused name. Returns its slot, or nil when no slot or name is left.
function BotService.addOne(rng: Random): number?
	local name = pickName(rng)
	if name == nil then
		return nil
	end
	local slot = PlotService.addBot(name)
	if slot == nil then
		return nil
	end
	isBot[slot] = true -- right after addBot returns; removeAll also sweeps PlotService.botSlots()
	table.insert(joined, slot)
	return slot
end

-- Remove the most recently added bot. Returns whether one was removed.
function BotService.removeOne(): boolean
	local slot = table.remove(joined)
	if slot == nil then
		return false
	end
	PlotService.removeBot(slot) -- onDetach clears the bot data
	return true
end

-- Add bots until the server has `minHouses` houses. Returns the new bot slots.
function BotService.fill(minHouses: number, rng: Random): { number }
	local added: { number } = {}
	while #PlotService.houses() < minHouses do
		local slot = BotService.addOne(rng)
		if slot == nil then
			break
		end
		table.insert(added, slot)
	end
	return added
end

-- Renovate starts: every bot draws a personality and a plan for the phase length. Planning runs
-- the real HouseState rules, so it is spread over frames (one bot per frame, on its own Random
-- seeded from `rng`) instead of stalling the round loop. A bot whose plan is not ready when
-- renovate ends simply does nothing; a new round or a reset drops the unfinished work.
function BotService.beginRenovate(zone: Types.ZoneDef, budget: number, renovateSeconds: number, rng: Random)
	table.clear(plans)
	planRun += 1
	local run = planRun
	local slots: { number } = {}
	for slot in isBot do
		table.insert(slots, slot)
	end
	table.sort(slots)
	local own = Random.new(rng:NextInteger(1, 2147483646))
	task.spawn(function()
		for _, slot in slots do
			if planRun ~= run then
				return
			end
			if isBot[slot] and not held[slot] then
				local personality = BotPlanner.personality(own :: any)
				local ok, actions = pcall(BotPlanner.plan, zone, personality, own :: any, renovateSeconds, budget)
				if ok and planRun == run and isBot[slot] then
					plans[slot] = { actions = actions }
				elseif not ok then
					warn("BotService: planning failed for slot " .. tostring(slot) .. ": " .. tostring(actions))
				end
			end
			task.wait()
		end
	end)
end

-- Renovate is over: apply each bot's whole plan in one go, then sync the models. Every
-- action goes through HouseState, so a rejected one is skipped. Call before the houses lock.
function BotService.applyPlans()
	planRun += 1
	for slot, plan in plans do
		local state = HouseService.state(slot)
		if state ~= nil then
			state:unlock() -- HouseService may have expiry-locked this house just before; lockAll locks right after
			local ok, err = pcall(BotPlanner.run, state, plan.actions, -math.huge, math.huge)
			if not ok then
				warn("BotService: plan failed for slot " .. tostring(slot) .. ": " .. tostring(err))
			end
			HouseService.republish(slot) -- a throw may still have applied some actions
		end
	end
	table.clear(plans)
end

-- Showcase starts: each bot rates every other house and picks a moment inside that
-- house's voting window for each vote.
function BotService.scheduleVotes(order: { number }, show: { Types.ShowSlot }, zone: Types.ZoneDef, rng: Random)
	table.clear(pending)
	local showOf: { [number]: Types.ShowSlot } = {}
	local snapshots: { [number]: Types.Snapshot } = {}
	for _, s in show do
		showOf[s.slot] = s
		local snap = HouseService.snapshot(s.slot)
		if snap ~= nil then
			snapshots[s.slot] = snap
		end
	end
	for voter in isBot do
		if showOf[voter] ~= nil then
			local stars = BotVoter.ballot(snapshots, voter, order, zone, rng :: any)
			for slot, count in stars do
				local s = showOf[slot]
				if s ~= nil then
					local at = s.unlockAt + rng:NextNumber() * math.max(0, s.endsAt - VOTE_MARGIN - s.unlockAt)
					table.insert(pending, { at = at, slot = slot, voter = voter, stars = count, show = s })
				end
			end
		end
	end
	table.sort(pending, function(a: PendingVote, b: PendingVote)
		return a.at < b.at
	end)
end

-- Every frame during showcase: cast the votes that are due, judged at their own scheduled time.
function BotService.castDue(now: number, ballots: Ballots.Box, currentShow: (at: number) -> Types.ShowSlot?)
	while #pending > 0 and pending[1].at <= now do
		local v = table.remove(pending, 1) :: PendingVote
		ballots:vote(v.voter, v.voter, currentShow(v.at), v.at, v.slot, v.stars)
	end
end

function BotService.clearVotes()
	table.clear(pending)
end

-- A house left: forget its bot data.
function BotService.onDetach(slot: number)
	plans[slot] = nil
	isBot[slot] = nil
	held[slot] = nil
	local at = table.find(joined, slot)
	if at then
		table.remove(joined, at)
	end
	for i = #pending, 1, -1 do
		if pending[i].voter == slot then
			table.remove(pending, i)
		end
	end
end

-- Results are over: remove every bot plot.
function BotService.removeAll()
	local slots: { number } = PlotService.botSlots()
	for slot in isBot do
		if not table.find(slots, slot) then
			table.insert(slots, slot)
		end
	end
	for _, slot in slots do
		PlotService.removeBot(slot) -- onDetach clears the bot data
	end
	planRun += 1
	table.clear(plans)
	table.clear(isBot)
	table.clear(held)
	table.clear(joined)
	table.clear(pending)
end

return BotService
