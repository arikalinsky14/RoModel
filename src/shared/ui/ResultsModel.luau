--!strict
-- View model for the results screen (phase 3 decision 15), pure. Given the result rows, the
-- phase length and the seconds since results began, says each row's shown stars, the display
-- order, how many receipt lines are open and whether the podium has started.
-- Act 1: stars tick from START_STARS to the adjusted value, rows sorted by shown stars.
-- Act 2: rows open from last place up, one at a time, lines in order. Then the podium.
-- Timings are written for a 40 s phase and scale with the length (12 s in Studio fast mode).

local Types = require("../Types")

export type Timings = {
	tickEnd: number, -- the stars reach their adjusted values
	act1End: number, -- act 2 starts, rows go to rank order
	rowSeconds: number, -- time each row spends opening
	act2End: number, -- the podium starts
}

export type RowView = {
	slot: number,
	name: string,
	rank: number,
	stars: number, -- shown, one decimal
	target: number, -- adjusted stars
	votes: number,
	lines: { Types.ReceiptLineLite }, -- the lines shown so far, in order
	linesTotal: number,
	opened: boolean, -- act 2 has reached this row
	current: boolean, -- the row opening right now
	done: boolean, -- every line shown
	points: number?, -- sum of the shown lines (the final once done); nil before the row opens
	podium: number?, -- 1 to 3 once the podium starts
}

export type Model = {
	act: number, -- 1 stars, 2 receipts, 3 podium
	rows: { RowView }, -- in display order
	podium: boolean,
}

local ResultsModel = {}

ResultsModel.START_STARS = 3.0
ResultsModel.BASE_LENGTH = 40
ResultsModel.PODIUM_SIZE = 3

local BASE_TICK = 6
local BASE_ACT1 = 8
local BASE_ROW = 3
local BASE_PODIUM = 3

function ResultsModel.timings(length: number, rowCount: number): Timings
	local k = math.max(length, 1) / ResultsModel.BASE_LENGTH
	local act1End = BASE_ACT1 * k
	local rowSeconds = BASE_ROW * k
	if rowCount > 0 then
		rowSeconds = math.min(rowSeconds, (length - act1End - BASE_PODIUM * k) / rowCount)
	end
	rowSeconds = math.max(rowSeconds, 0.1)
	return {
		tickEnd = BASE_TICK * k,
		act1End = act1End,
		rowSeconds = rowSeconds,
		act2End = act1End + rowCount * rowSeconds,
	}
end

local function round1(v: number): number
	return math.floor(v * 10 + 0.5) / 10
end

-- Stars shown at elapsed seconds: linear from the start value, exactly the target once done.
function ResultsModel.shownStars(target: number, elapsed: number, tickEnd: number): number
	if elapsed >= tickEnd then
		return target
	end
	local p = math.max(elapsed, 0) / tickEnd
	return round1(ResultsModel.START_STARS + (target - ResultsModel.START_STARS) * p)
end

-- Lines open at `local` seconds into a row of `rowSeconds`: line i opens at (i - 1) / (n + 1)
-- of the row, so the last line has a beat before the next row starts.
local function linesOpen(total: number, localT: number, rowSeconds: number): number
	if total == 0 then
		return 0
	end
	local open = math.floor(localT / rowSeconds * (total + 1)) + 1
	return math.clamp(open, 0, total)
end

function ResultsModel.build(rows: { Types.ResultRow }, length: number, elapsed: number): Model
	local count = #rows
	local tm = ResultsModel.timings(length, count)
	local act = if elapsed >= tm.act2End then 3 elseif elapsed >= tm.act1End then 2 else 1
	local podium = act == 3

	-- rank order, last place first, decides which row opens when
	local byRank = table.clone(rows)
	table.sort(byRank, function(a: Types.ResultRow, b: Types.ResultRow): boolean
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		return a.slot < b.slot
	end)
	local openIndex: { [number]: number } = {}
	for i = 1, count do
		openIndex[byRank[count - i + 1].slot] = i -- 1 opens first
	end

	local views: { RowView } = {}
	for _, r in rows do
		local idx = openIndex[r.slot]
		local start = tm.act1End + (idx - 1) * tm.rowSeconds
		local opened = elapsed >= start
		local total = #r.receipt.lines
		local open = 0
		local done = false
		local current = false
		if elapsed >= start + tm.rowSeconds then
			open = total
			done = true
		elseif opened then
			open = linesOpen(total, elapsed - start, tm.rowSeconds)
			current = true
			done = open == total and total == 0
		end
		local shown: { Types.ReceiptLineLite } = {}
		local sum = 0
		for i = 1, open do
			table.insert(shown, r.receipt.lines[i])
			sum += r.receipt.lines[i].points
		end
		local points: number? = nil
		if done then
			points = r.receipt.final
		elseif opened then
			points = sum
		end
		table.insert(views, {
			slot = r.slot,
			name = r.name,
			rank = r.rank,
			stars = ResultsModel.shownStars(r.stars, elapsed, tm.tickEnd),
			target = r.stars,
			votes = r.votes,
			lines = shown,
			linesTotal = total,
			opened = opened,
			current = current,
			done = done,
			points = points,
			podium = if podium and r.rank <= ResultsModel.PODIUM_SIZE then r.rank else nil,
		})
	end

	table.sort(views, function(a: RowView, b: RowView): boolean
		if act == 1 and a.stars ~= b.stars then
			return a.stars > b.stars
		end
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		return a.slot < b.slot
	end)
	return { act = act, rows = views, podium = podium }
end

-- The line for a hidden find the owner never revealed ("Missed: Hardwood"). Ids are surprise ids
-- ("hardwood"); an id with no entry reads as itself with the first letter capitalised.
local MISSED_NAMES: { [string]: string } = { hardwood = "Hardwood" }

function ResultsModel.missedLabel(id: string): string
	local name = MISSED_NAMES[id]
	if name == nil then
		name = string.upper(string.sub(id, 1, 1)) .. string.gsub(string.sub(id, 2), "_", " ")
	end
	return "Missed: " .. name
end

return ResultsModel
