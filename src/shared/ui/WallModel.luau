--!strict
-- What the wall tool's belt shows (phase 5 task 9). Pure. Icons only: the model names the tool of
-- each button, the cost shown above it (money only) and whether pressing it is refused right now.
-- Buttons exist only for the actions WallEdit says apply to the selected wall.
local WallDraw = require("../house/WallDraw")

export type Tool = "remove" | "cutDoor" | "closeDoor" | "move"
export type Button = { tool: Tool, cost: number?, refused: boolean }
export type Model = {
	mode: "tool" | "selected" | "drawing" | "door",
	buttons: { Button },
}

local WallModel = {}

function WallModel.build(mode: "tool" | "selected" | "drawing" | "door", actions: WallDraw.Actions?): Model
	local buttons: { Button } = {}
	if mode == "selected" and actions ~= nil then
		-- remove, cut door, close door, move (the order of the design)
		local order: { { tool: Tool, state: WallDraw.ActionState } } = {
			{ tool = "remove", state = actions.remove },
			{ tool = "cutDoor", state = actions.door },
			{ tool = "closeDoor", state = actions.close },
			{ tool = "move", state = actions.move },
		}
		for _, entry in order do
			if entry.state.show then
				table.insert(buttons, { tool = entry.tool, cost = entry.state.cost, refused = entry.state.refused })
			end
		end
	end
	return { mode = mode, buttons = buttons }
end

-- True when two models draw the same belt (so a store write can be skipped).
function WallModel.same(a: Model?, b: Model?): boolean
	if a == nil or b == nil then
		return a == b
	end
	if a.mode ~= b.mode or #a.buttons ~= #b.buttons then
		return false
	end
	for i, x in a.buttons do
		local y = b.buttons[i]
		if x.tool ~= y.tool or x.cost ~= y.cost or x.refused ~= y.refused then
			return false
		end
	end
	return true
end

return WallModel
