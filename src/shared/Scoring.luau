--!strict
-- Pure scoring math. No requires, so it runs in Roblox and under Lune.

export type Ballots = { [number]: { [number]: number } } -- voterUserId -> houseOwnerUserId -> stars
export type ReceiptLine = {
	kind: "Design" | "OverBudget" | "UnderBudget" | "UnfixedFix",
	points: number, -- whole points, signed
	stars: number?, -- Design only, rounded to one decimal for display
	percent: number?, -- budget lines only, whole percent, always positive
	fixId: string?, -- UnfixedFix only
}
export type Receipt = { lines: { ReceiptLine }, final: number }
export type BarState = "Under" | "Near" | "Over"

local Tuning = table.freeze({
	PriorVotes = 3,
	PriorStars = 3.0,
	OverRate = 0.85,
	Grace = 0.05,
	OverStep = 0.10,
	UnderSlope = 0.25,
	UnderCap = 0.05,
	FixCost = 0.10,
	PointsPerStar = 200,
	NearAt = 0.90,
	OverAt = 1.05,
})

local Scoring = {}
Scoring.Tuning = Tuning

-- Bayesian-style average: the prior counts as PriorVotes votes of PriorStars.
function Scoring.adjustedStars(starsList: { number }): number
	local sum = Tuning.PriorVotes * Tuning.PriorStars
	for _, stars in starsList do
		sum += stars
	end
	return sum / (Tuning.PriorVotes + #starsList)
end

local function isValidStars(stars: any): boolean
	return type(stars) == "number" and stars == math.floor(stars) and stars >= 1 and stars <= 5
end

-- Drops self-votes and invalid stars, then ignores voters who gave 2 or more
-- houses the same rating. Every house named in any ballot gets a value.
-- Houses nobody voted on are absent from the result; callers default them to
-- Tuning.PriorStars.
function Scoring.adjustedStarsByHouse(ballots: Ballots): { [number]: number }
	local starsByHouse: { [number]: { number } } = {}
	for voterId, ballot in ballots do
		local valid: { [number]: number } = {}
		local count = 0
		local first: number? = nil
		local flat = true
		for houseId, stars in ballot do
			if starsByHouse[houseId] == nil then
				starsByHouse[houseId] = {}
			end
			if houseId ~= voterId and isValidStars(stars) then
				valid[houseId] = stars
				count += 1
				if first == nil then
					first = stars
				elseif stars ~= first then
					flat = false
				end
			end
		end
		if not (count >= 2 and flat) then
			for houseId, stars in valid do
				table.insert(starsByHouse[houseId], stars)
			end
		end
	end
	local result: { [number]: number } = {}
	for houseId, list in starsByHouse do
		result[houseId] = Scoring.adjustedStars(list)
	end
	return result
end

function Scoring.overrun(spent: number, budget: number): number
	if budget ~= budget or spent ~= spent or math.abs(budget) == math.huge or math.abs(spent) == math.huge then
		error("budget and spent must be finite")
	end
	if budget <= 0 then
		error("budget must be positive")
	end
	if spent < 0 then
		error("spent must not be negative")
	end
	return (spent - budget) / budget
end

function Scoring.budgetMultiplier(r: number): number
	if r < 0 then
		return 1 + math.min(Tuning.UnderCap, Tuning.UnderSlope * math.abs(r))
	end
	return Tuning.OverRate ^ (math.max(0, r - Tuning.Grace) / Tuning.OverStep)
end

-- Rounds half away from zero.
local function roundHalfAway(x: number): number
	if x < 0 then
		return -math.floor(-x + 0.5)
	end
	return math.floor(x + 0.5)
end

-- Each line is the difference between rounded running totals, so lines always
-- sum to final and each fix costs a flat round(base * M * FixCost), floored at 0. Multipliers never
-- leave this function.
function Scoring.buildReceipt(vAdj: number, spent: number, budget: number, unfixed: { string }): Receipt
	if vAdj ~= vAdj or math.abs(vAdj) == math.huge then
		error("vAdj must be finite")
	end
	local r = Scoring.overrun(spent, budget)
	local m = Scoring.budgetMultiplier(r)
	local lines: { ReceiptLine } = {}

	local base = Tuning.PointsPerStar * vAdj
	local running = roundHalfAway(base)
	local design: ReceiptLine = {
		kind = "Design",
		points = running,
		stars = roundHalfAway(vAdj * 10) / 10,
	}
	table.insert(lines, design)

	local afterBudget = roundHalfAway(base * m)
	local budgetPoints = afterBudget - running
	if budgetPoints ~= 0 then
		local kind: "OverBudget" | "UnderBudget" = if r < 0 then "UnderBudget" else "OverBudget"
		local line: ReceiptLine = {
			kind = kind,
			points = budgetPoints,
			percent = math.max(1, roundHalfAway(math.abs(r) * 100)),
		}
		table.insert(lines, line)
	end
	running = afterBudget

	-- Each unfixed fix costs the same flat share (10 percent) of the points after the
	-- budget step, so a row never depends on its position or on which other fixes are done.
	-- The share is rounded once, so final can differ from the exact formula by a few points.
	local flat = roundHalfAway(base * m * Tuning.FixCost)
	for _, fixId in unfixed do
		local cost = math.min(flat, math.max(0, running))
		local fixLine: ReceiptLine = {
			kind = "UnfixedFix",
			points = -cost,
			fixId = fixId,
		}
		table.insert(lines, fixLine)
		running -= cost
	end

	return { lines = lines, final = running }
end

function Scoring.barState(spent: number, budget: number): BarState
	Scoring.overrun(spent, budget) -- validates inputs
	local ratio = spent / budget
	if ratio < Tuning.NearAt then
		return "Under"
	elseif ratio <= Tuning.OverAt then
		return "Near"
	end
	return "Over"
end

-- Budget line points if the player stopped now, given current design points.
-- Takes rounded design points, so it may differ by 1 point from the final receipt.
function Scoring.previewBudgetPoints(designPoints: number, spent: number, budget: number): number
	local m = Scoring.budgetMultiplier(Scoring.overrun(spent, budget))
	return roundHalfAway(designPoints * m) - designPoints
end

return Scoring
