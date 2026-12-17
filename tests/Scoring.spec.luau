--!strict
local Scoring = require("../src/shared/Scoring")

local failures = 0
local function check(name: string, ok: boolean)
	if not ok then
		failures += 1
		print("FAIL " .. name)
	end
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

check("no votes is 3.0", near(Scoring.adjustedStars({}), 3.0))
check("5,5,5 is 4.0", near(Scoring.adjustedStars({ 5, 5, 5 }), 4.0))

local function house(ballots: Scoring.Ballots, id: number): number
	local v = Scoring.adjustedStarsByHouse(ballots)[id]
	return v or -1
end

-- flat voter ignored (rated 2 houses, both 5)
check("flat voter ignored", near(house({ [1] = { [10] = 5, [11] = 5 } }, 10), 3.0))
-- varied voter counted
check("varied voter counted", near(house({ [1] = { [10] = 5, [11] = 1 } }, 10), 14 / 4))
-- single house voter kept
check("single house kept", near(house({ [1] = { [10] = 5 } }, 10), 14 / 4))
-- bad ballots dropped but house still present
local function droppedStillPresent(ballots: Scoring.Ballots, id: number): boolean
	local v = Scoring.adjustedStarsByHouse(ballots)[id]
	return v ~= nil and near(v, 3.0)
end
check("dropped self-vote", droppedStillPresent({ [1] = { [1] = 5 } }, 1))
check("dropped 0 stars", droppedStillPresent({ [1] = { [10] = 0 } }, 10))
check("dropped 6 stars", droppedStillPresent({ [1] = { [10] = 6 } }, 10))
check("dropped 4.5 stars", droppedStillPresent({ [1] = { [10] = 4.5 } }, 10))
-- drop first, then flat check
check("drop then flat: invalid 0 not counted", near(house({ [1] = { [10] = 5, [11] = 5, [12] = 0 } }, 10), 3.0))
check("drop then flat: self vote leaves one house", near(house({ [1] = { [1] = 5, [10] = 5 } }, 10), 3.5))
-- flat voter ignored, varied voter counted, across two houses
do
	local by = Scoring.adjustedStarsByHouse({
		[1] = { [10] = 5, [11] = 5 },
		[2] = { [10] = 5, [11] = 1 },
	})
	check("combined house 10", by[10] ~= nil and near(by[10], 14 / 4))
	check("combined house 11", by[11] ~= nil and near(by[11], 10 / 4))
end
-- self-vote does not make a varied pair flat or count
check("self vote dropped, other kept", near(house({ [1] = { [1] = 5, [10] = 4 } }, 10), 13 / 4))

local cases: { { number } } = {
	{ -0.30, 1.05 },
	{ -0.20, 1.05 },
	{ -0.10, 1.025 },
	{ 0, 1.0 },
	{ 0.05, 1.0 },
	{ 0.15, 0.85 },
	{ 0.20, 0.85 ^ 1.5 },
	{ 1.00, 0.85 ^ 9.5 },
}
for _, c in cases do
	check("multiplier " .. tostring(c[1]), near(Scoring.budgetMultiplier(c[1]), c[2]))
end

local prev = math.huge
local monotonic = true
for i = -30, 100 do
	local m = Scoring.budgetMultiplier(i / 100)
	if m > prev + 1e-12 then
		monotonic = false
	end
	prev = m
end
check("non-increasing", monotonic)

check("overrun value", near(Scoring.overrun(120, 100), 0.2))
check("overrun budget 0 errors", not pcall(Scoring.overrun, 1, 0))
check("overrun negative budget errors", not pcall(Scoring.overrun, 1, -5))
check("overrun negative spent errors", not pcall(Scoring.overrun, -1, 100))
check("overrun NaN budget errors", not pcall(Scoring.overrun, 1, 0 / 0))
check("overrun NaN spent errors", not pcall(Scoring.overrun, 0 / 0, 100))
check("overrun inf budget errors", not pcall(Scoring.overrun, 1, math.huge))
check("overrun inf spent errors", not pcall(Scoring.overrun, math.huge, 100))
check("receipt NaN vAdj errors", not pcall(Scoring.buildReceipt, 0 / 0, 100, 100, {}))
check("receipt inf vAdj errors", not pcall(Scoring.buildReceipt, math.huge, 100, 100, {}))
check("tuning frozen", table.isfrozen(Scoring.Tuning))

-- receipts
local function roundHalfAway(x: number): number
	if x < 0 then
		return -math.floor(-x + 0.5)
	end
	return math.floor(x + 0.5)
end

do
	local rc = Scoring.buildReceipt(4.6, 120, 100, { "leak" })
	check("example line count", #rc.lines == 3)
	check("example design", rc.lines[1].kind == "Design" and rc.lines[1].points == 920 and rc.lines[1].stars == 4.6)
	check(
		"example budget",
		rc.lines[2].kind == "OverBudget" and rc.lines[2].points == -199 and rc.lines[2].percent == 20
	)
	check("example fix", rc.lines[3].kind == "UnfixedFix" and rc.lines[3].points == -72 and rc.lines[3].fixId == "leak")
	check("example final", rc.final == 649)

	local under = Scoring.buildReceipt(4.6, 80, 100, {})
	check("under line", #under.lines == 2 and under.lines[2].kind == "UnderBudget")
	check("under points", under.lines[2].points == 46 and under.lines[2].percent == 20)
	check("under final", under.final == 966)

	local grace = Scoring.buildReceipt(4.6, 103, 100, {})
	check("grace no budget line", #grace.lines == 1 and grace.final == 920)

	local exact = Scoring.buildReceipt(4.6, 105, 100, {})
	check("grace exactly 105 no budget line", #exact.lines == 1 and exact.final == 920)

	local tiny = Scoring.buildReceipt(4.6, 997, 1000, {})
	check(
		"tiny under percent at least 1",
		#tiny.lines == 2 and tiny.lines[2].kind == "UnderBudget" and tiny.lines[2].percent == 1
	)

	local zero = Scoring.buildReceipt(1.0, 1000, 100, { "a", "b", "c" })
	local zeroSum, hasZero, zeroCount = 0, false, 0
	for _, line in zero.lines do
		zeroSum += line.points
		if line.kind == "UnfixedFix" then
			zeroCount += 1
			if line.points == 0 then
				hasZero = true
			end
		end
	end
	check("zero fix lines kept", zeroCount == 3)
	check("zero fix line exists", hasZero)
	check("zero fix lines sum to final", zeroSum == zero.final)

	local small = Scoring.buildReceipt(1.2, 300, 100, { "a", "b", "c" })
	local smallSum = 0
	for _, line in small.lines do
		smallSum += line.points
	end
	check("small receipt three fix lines", #small.lines == 5 and smallSum == small.final)

	local three = Scoring.buildReceipt(4.0, 100, 100, { "a", "b", "c" })
	check("three fixes lines", #three.lines == 4)
	check(
		"three fixes ids",
		three.lines[2].fixId == "a" and three.lines[3].fixId == "b" and three.lines[4].fixId == "c"
	)
	check(
		"three fixes points are equal",
		three.lines[2].points == -80 and three.lines[3].points == -80 and three.lines[4].points == -80
	)
	check("three fixes final", three.final == 560)

	for k = 0, 4 do
		local ids: { string } = {}
		for i = 1, k do
			table.insert(ids, "f" .. i)
		end
		local krc = Scoring.buildReceipt(4.0, 100, 100, ids)
		check("k=" .. k .. " final", krc.final == 800 - 80 * k)
	end

	local over = Scoring.buildReceipt(4.6, 120, 100, { "a", "b", "c", "d" })
	local overFlat, overSame = nil, true
	for _, line in over.lines do
		if line.kind == "UnfixedFix" then
			overFlat = overFlat or line.points
			overSame = overSame and line.points == overFlat
		end
	end
	check("over budget with fixes: rows equal", overSame and overFlat == -72)
	check("over budget with fixes: final", over.final == 721 - 4 * 72)

	local under2 = Scoring.buildReceipt(4.6, 80, 100, { "a", "b" })
	check("under budget with fixes", under2.final == 966 - 2 * 97 and under2.lines[3].points == -97)

	local many: { string } = {}
	for i = 1, 12 do
		table.insert(many, "m" .. i)
	end
	local floored = Scoring.buildReceipt(4.0, 100, 100, many)
	local flooredSum = 0
	for _, line in floored.lines do
		flooredSum += line.points
	end
	check("12 fixes floor at 0", floored.final == 0 and flooredSum == 0)
end

do
	local allowed = { kind = true, points = true, stars = true, percent = true, fixId = true }
	local sumOk, finalOk, fieldsOk = true, true, true
	for si = 10, 50 do
		local vAdj = si / 10
		for pi = 0, 40 do
			local spent = pi * 5
			for k = 0, 3 do
				local ids: { string } = {}
				for i = 1, k do
					table.insert(ids, "fix" .. i)
				end
				local rc = Scoring.buildReceipt(vAdj, spent, 100, ids)
				local sum = 0
				for _, line in rc.lines do
					sum += line.points
					for key in line :: any do
						if not allowed[key] then
							fieldsOk = false
						end
					end
				end
				if sum ~= rc.final then
					sumOk = false
				end
				local m = Scoring.budgetMultiplier(Scoring.overrun(spent, 100))
				if math.abs(rc.final - roundHalfAway(200 * vAdj * m * (1 - 0.1 * k))) > k then
					finalOk = false
				end
			end
		end
	end
	check("grid lines sum to final", sumOk)
	check("grid final matches formula", finalOk)
	check("no multiplier field", fieldsOk)
end

check("bar 0.89", Scoring.barState(89, 100) == "Under")
check("bar 0.90", Scoring.barState(90, 100) == "Near")
check("bar 1.05", Scoring.barState(105, 100) == "Near")
check("bar 1.06", Scoring.barState(106, 100) == "Over")
check("preview under", Scoring.previewBudgetPoints(920, 80, 100) == 46)
check("preview over", Scoring.previewBudgetPoints(920, 120, 100) == -199)

if failures > 0 then
	error(failures .. " check(s) failed")
end
print("all checks passed")
