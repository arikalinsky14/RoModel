--!strict
-- Pure layout rules for the tool belt and the option picker. Both start after the catalog button
-- at the bottom-left edge (HudLayout.beltLeft). The belt only shows while nothing is previewed,
-- so only the picker has to stay clear of the bottom-right action cluster.
local HudLayout = require("./HudLayout")

local BeltLayout = {}

export type Layout = {
	cell: number, -- width of one button slot
	gap: number,
	spacer: number, -- extra frame before Remove
	maxW: number, -- widest row before the belt scrolls, without the frame padding
}

local MIN_W = 160

-- left and right are the belt's x and the right-edge offset; they default to the plain margins.
function BeltLayout.belt(
	areaW: number,
	small: boolean,
	size: number,
	pad: number,
	left: number?,
	right: number?
): Layout
	local maxW =
		math.max(MIN_W, areaW - (left or HudLayout.beltLeft(small)) - (right or HudLayout.margin(small)) - 2 * pad)
	if small then
		return { cell = size, gap = 4, spacer = 4, maxW = maxW }
	end
	return { cell = size + 8, gap = 6, spacer = 12, maxW = maxW }
end

-- A preview needs the bottom of the screen for its commit controls and its option picker.
function BeltLayout.beltVisible(mode: string): boolean
	return mode ~= "previewing"
end

-- The picker keeps clear of the action cluster on its right.
function BeltLayout.pickerMaxWidth(areaW: number, small: boolean, left: number?, rightEdge: number?): number
	local right = HudLayout.clusterWidth(small, rightEdge) + HudLayout.gap(small)
	return math.max(MIN_W, areaW - (left or HudLayout.beltLeft(small)) - right)
end

return BeltLayout
