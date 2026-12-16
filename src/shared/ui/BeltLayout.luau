--!strict
-- Pure layout rules for the tool belt and the option picker, so neither shares screen space with
-- the Hud's history buttons, commit cluster or catalog drawer. Both are centred, so each side
-- reserve applies twice.
local BeltLayout = {}

export type Layout = {
	cell: number, -- width of one button slot
	gap: number,
	spacer: number, -- extra frame before Remove
	maxW: number, -- widest row before the belt scrolls, without the frame padding
}

local MIN_W = 160
local BIG_SIDE = 280
-- Small: undo and redo take 104 px of a 667 px wide screen
local SMALL_HISTORY_SIDE = 106
-- Small: compare or rotate, cancel and confirm take 170 px of a 667 px wide screen
local SMALL_COMMIT_SIDE = 178

function BeltLayout.belt(areaW: number, small: boolean, size: number, pad: number): Layout
	if small then
		return {
			cell = size,
			gap = 4,
			spacer = 4,
			maxW = math.max(MIN_W, areaW - 2 * SMALL_HISTORY_SIDE - 2 * pad),
		}
	end
	return { cell = size + 8, gap = 6, spacer = 12, maxW = math.max(MIN_W, areaW - 2 * BIG_SIDE) }
end

-- A preview needs the bottom of the screen for its commit controls. On Small the open catalog
-- drawer reaches down into the belt's row.
function BeltLayout.beltVisible(mode: string, small: boolean, drawerOpen: boolean): boolean
	return mode ~= "previewing" and not (small and drawerOpen)
end

function BeltLayout.pickerMaxWidth(areaW: number, small: boolean): number
	return math.max(MIN_W, areaW - 2 * (if small then SMALL_COMMIT_SIDE else BIG_SIDE))
end

return BeltLayout
