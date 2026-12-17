--!strict
-- Bots for the round loop (phase 3 decisions 9 and 10): fills empty slots, plays a generated
-- plan live through HouseState during renovate, and casts noisy votes during the showcase.
-- Everything a bot does goes through the same HouseState and Ballots checks as a player.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Ballots = require(Shared.round.Ballots)
local BotPlanner = require(Shared.round.BotPlanner)
local BotVoter = require(Shared.round.BotVoter)
local RoundTuning = require(Shared.round.RoundTuning)
local TestZone = require(Shared.zones.TestZone)
local HouseService = require("../house/HouseService")
local PlotService = require("../plots/PlotService")

local VOTE_MARGIN = 0.5 -- bots vote at least this long before a house's time runs out

type Plan = { actions: { BotPlanner.Action }, lastT: number }
type PendingVote = { at: number, slot: number, voter: number, stars: number, show: Types.ShowSlot }

local BotService = {}

local plans: { [number]: Plan } = {}
local isBot: { [number]: boolean } = {}
local pending: { PendingVote } = {}
local renovateStart = 0

function BotService.isBot(slot: number): boolean
	return isBot[slot] == true
end

-- Add bots until the server has `minHouses` houses. Returns the new bot slots.
function BotService.fill(minHouses: number, rng: Random): { number }
	local taken: { [string]: boolean } = {}
	local count = 0
	for _, house in PlotService.houses() do
		taken[house.name] = true
		count += 1
	end
	local names: { string } = {}
	for _, name in RoundTuning.BOT_NAMES do
		if not taken[name] then
			table.insert(names, name)
		end
	end
	local added: { number } = {}
	while count < minHouses and #names > 0 do
		local name = table.remove(names, rng:NextInteger(1, #names)) :: string
		local slot = PlotService.addBot(name)
		if slot == nil then
			break
		end
		isBot[slot] = true -- right after addBot returns; removeAll also sweeps PlotService.houses()
		table.insert(added, slot)
		count += 1
	end
	return added
end

-- Renovate starts: every bot draws a personality and a plan for the phase length.
function BotService.beginRenovate(now: number, renovateSeconds: number, rng: Random)
	renovateStart = now
	table.clear(plans)
	for slot in isBot do
		local personality = BotPlanner.personality(rng :: any)
		plans[slot] = { actions = BotPlanner.plan(TestZone, personality, rng :: any, renovateSeconds), lastT = 0 }
	end
end

-- Once a second during renovate: run each plan's due actions, then sync the models.
function BotService.step(now: number)
	local nowT = now - renovateStart
	for slot, plan in plans do
		local state = HouseService.state(slot)
		if state ~= nil then
			local ok, done = pcall(BotPlanner.run, state, plan.actions, plan.lastT, nowT)
			plan.lastT = nowT
			if not ok then
				warn("BotService: plan failed for slot " .. tostring(slot) .. ": " .. tostring(done))
			end
			if not ok or done > 0 then
				HouseService.republish(slot) -- a throw may still have applied some actions
			end
		end
	end
end

-- Showcase starts: each bot rates every other house and picks a moment inside that
-- house's voting window for each vote.
function BotService.scheduleVotes(order: { number }, show: { Types.ShowSlot }, rng: Random)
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
			local stars = BotVoter.ballot(snapshots, voter, order, TestZone, rng :: any)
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
	for i = #pending, 1, -1 do
		if pending[i].voter == slot then
			table.remove(pending, i)
		end
	end
end

-- Results are over: remove every bot plot.
function BotService.removeAll()
	local slots: { number } = {}
	for _, house in PlotService.houses() do
		if house.bot then
			table.insert(slots, house.slot)
		end
	end
	for slot in isBot do
		if not table.find(slots, slot) then
			table.insert(slots, slot)
		end
	end
	for _, slot in slots do
		PlotService.removeBot(slot) -- onDetach clears the bot data
	end
	table.clear(plans)
	table.clear(isBot)
	table.clear(pending)
end

return BotService
