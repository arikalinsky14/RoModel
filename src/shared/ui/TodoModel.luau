--!strict
-- Pure model for the to-do panel (decision F6): one row per fix still to do with the points it
-- would earn, the header total, and the budget tag. Values come from the draft receipt, so the
-- design line and the base never appear and no multiplier reaches the UI. No Roblox globals.
local Types = require("../Types")
local Budget = require("../reno/Budget")
local Report = require("./Report")
local TestZone = require("../zones/TestZone")

export type Row = { id: string, icon: string, label: string, points: number }
export type Model = { rows: { Row }, header: number, tag: number? }

local TodoModel = {}

-- spent is the value the top bar shows (committed, or landing while a preview is active).
function TodoModel.build(spent: number, budget: number, fixes: { Types.FixStatus }): Model
	local receipt = Budget.draftReceipt(spent, budget, fixes)
	local lost: { [string]: number } = {}
	local tag: number? = nil
	for _, line in receipt.lines do
		if line.kind == "UnfixedFix" and line.fixId ~= nil then
			lost[line.fixId] = math.abs(line.points)
		elseif (line.kind == "OverBudget" or line.kind == "UnderBudget") and line.points ~= 0 then
			tag = line.points
		end
	end
	local rows: { Row } = {}
	local header = 0
	for _, def in TestZone.fixes or {} do
		local points = lost[def.id]
		if points ~= nil then
			table.insert(rows, { id = def.id, icon = def.icon, label = Report.label(def), points = points })
			header += points
		end
	end
	return { rows = rows, header = header, tag = tag }
end

function TodoModel.signed(n: number): string
	if n > 0 then
		return "+" .. tostring(n)
	end
	return tostring(n)
end

return TodoModel
