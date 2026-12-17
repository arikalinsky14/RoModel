--!strict
-- Pure ballot box and result rows (phase 3 decisions 11 and 12).
-- A ballot is identified by a voter key: a house owner uses their own slot, a
-- spectator uses a negative number (for example -UserId) so it never equals a slot.
local Scoring = require("../Scoring")
local Types = require("../Types")

type Reason = Types.Reason
type ShowSlot = Types.ShowSlot
type ResultRow = Types.ResultRow

export type HouseInfo = {
	name: string,
	bot: boolean,
	spent: number,
	budget: number,
	unfixed: { string },
}

type Ballot = { ownSlot: number?, ratings: { [number]: number } }

local Ballots = {}
Ballots.__index = Ballots

export type Box = typeof(setmetatable({} :: { ballots: { [number]: Ballot } }, Ballots))

function Ballots.new(): Box
	return setmetatable({ ballots = {} }, Ballots)
end

local function finite(x: any): boolean
	return type(x) == "number" and x == x and math.abs(x) ~= math.huge
end

-- Check order: types (finite numbers), stars integer 1..5, phase and timing
-- (show nil, before unlockAt, at or after endsAt), slot equals show.slot, own house.
function Ballots.vote(
	self: Box,
	voterKey: number,
	ownSlot: number?,
	show: ShowSlot?,
	at: number,
	slot: any,
	stars: any
): Reason
	if not finite(slot) or not finite(stars) or not finite(at) or not finite(voterKey) then
		return "bad_args"
	end
	if stars ~= math.floor(stars) or stars < 1 or stars > 5 then
		return "bad_args"
	end
	if show == nil or at < show.unlockAt or at >= show.endsAt then
		return "wrong_phase"
	end
	if slot ~= show.slot then
		return "bad_args"
	end
	if ownSlot ~= nil and slot == ownSlot then
		return "own_house"
	end
	local ballot = self.ballots[voterKey]
	if ballot == nil then
		ballot = { ownSlot = ownSlot, ratings = {} }
		self.ballots[voterKey] = ballot
	end
	ballot.ownSlot = ownSlot
	ballot.ratings[slot] = stars
	return "ok"
end

function Ballots.drop(self: Box, voterKey: number)
	self.ballots[voterKey] = nil
end

-- Only ballots that rate every slot in order except the voter's own are kept,
-- and only those ratings are passed on.
function Ballots.counted(self: Box, order: { number }): Scoring.Ballots
	local out: Scoring.Ballots = {}
	for key, ballot in self.ballots do
		local ratings: { [number]: number } = {}
		local n = 0
		local complete = true
		for _, slot in order do
			if slot ~= ballot.ownSlot then
				local stars = ballot.ratings[slot]
				if stars == nil then
					complete = false
					break
				end
				ratings[slot] = stars
				n += 1
			end
		end
		if complete and n > 0 then
			out[key] = ratings
		end
	end
	return out
end

-- Same rule as Scoring.adjustedStarsByHouse, replicated here to get vote counts:
-- drop self votes, then drop voters who gave 2 or more houses the same rating.
local function voteCounts(counted: Scoring.Ballots): { [number]: number }
	local counts: { [number]: number } = {}
	for key, ballot in counted do
		local n = 0
		local first: number? = nil
		local flat = true
		for houseId, stars in ballot do
			if houseId ~= key then
				n += 1
				if first == nil then
					first = stars
				elseif stars ~= first then
					flat = false
				end
			end
		end
		if not (n >= 2 and flat) then
			for houseId in ballot do
				if houseId ~= key then
					counts[houseId] = (counts[houseId] or 0) + 1
				end
			end
		end
	end
	return counts
end

type Draft = { row: ResultRow, final: number, exact: number, spent: number, slot: number }

function Ballots.results(order: { number }, counted: Scoring.Ballots, houses: { [number]: HouseInfo }): { ResultRow }
	local adjusted = Scoring.adjustedStarsByHouse(counted)
	local counts = voteCounts(counted)
	local drafts: { Draft } = {}
	for _, slot in order do
		local info = houses[slot]
		if info ~= nil then
			local exact = adjusted[slot] or Scoring.Tuning.PriorStars
			local receipt = Scoring.buildReceipt(exact, info.spent, info.budget, info.unfixed)
			local lines: { Types.ReceiptLineLite } = {}
			for _, l in receipt.lines do
				table.insert(lines, {
					kind = l.kind,
					points = l.points,
					stars = l.stars,
					percent = l.percent,
					fixId = l.fixId,
				})
			end
			table.insert(drafts, {
				exact = exact,
				final = receipt.final,
				slot = slot,
				spent = info.spent,
				row = {
					slot = slot,
					name = info.name,
					bot = info.bot,
					stars = math.floor(exact * 10 + 0.5) / 10,
					votes = counts[slot] or 0,
					receipt = { lines = lines, final = receipt.final },
					rank = 0,
				},
			})
		end
	end
	table.sort(drafts, function(a: Draft, b: Draft): boolean
		if a.final ~= b.final then
			return a.final > b.final
		end
		if a.exact ~= b.exact then
			return a.exact > b.exact
		end
		if a.spent ~= b.spent then
			return a.spent < b.spent
		end
		return a.slot < b.slot
	end)
	local rows: { ResultRow } = {}
	for i, d in drafts do
		d.row.rank = i
		table.insert(rows, d.row)
	end
	return rows
end

return Ballots
