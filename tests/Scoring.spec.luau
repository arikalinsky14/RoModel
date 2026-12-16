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
for name, bad in { self = 1, zero = 0, six = 6, half = 4.5 } do
	local by = Scoring.adjustedStarsByHouse({ [1] = { [bad == 1 and 1 or 10] = bad == 1 and 5 or bad } })
	local id = bad == 1 and 1 or 10
	check("dropped " .. name, by[id] ~= nil and near(by[id], 3.0))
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
check("tuning frozen", table.isfrozen(Scoring.Tuning))

if failures > 0 then
	error(failures .. " check(s) failed")
end
print("all checks passed")
