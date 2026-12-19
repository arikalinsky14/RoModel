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

-- A preview needs the bottom of the screen for its commit controls and its option picker. The open
-- catalog dock sits where the belt would be, so the belt hides while it is open.
function BeltLayout.beltVisible(mode: string, drawerOpen: boolean?): boolean
	return mode ~= "previewing" and drawerOpen ~= true
end

-- The picker keeps clear of the action cluster on its right.
function BeltLayout.pickerMaxWidth(areaW: number, small: boolean, left: number?, rightEdge: number?): number
	local right = HudLayout.clusterWidth(small, rightEdge) + HudLayout.gap(small)
	return math.max(MIN_W, areaW - (left or HudLayout.beltLeft(small)) - right)
end

BeltLayout.CLOSE = 44 -- the picker's close button, a touch target
local PICKER_MIN_W = 160

-- Picker panel width: its chips plus side padding and the close button, never wider than maxW
-- (the chips scroll then). Returns the panel width and the width left for the chip row.
function BeltLayout.pickerWidth(chipsW: number, maxW: number): (number, number)
	local width = math.min(math.max(chipsW + BeltLayout.CLOSE, PICKER_MIN_W), maxW)
	return width, width - BeltLayout.CLOSE
end

-- Phase 5 wall tool. Its action row (the Wall card of the structure tab arms it) hides in a preview
-- and while the catalog drawer is open over the belt.
function BeltLayout.catalogShown(mode: string): boolean
	return mode ~= "placing" and mode ~= "previewing" and mode ~= "drawing"
end

function BeltLayout.wallToolVisible(mode: string, drawerOpen: boolean): boolean
	if mode == "previewing" or mode == "locked" then
		return false
	end
	return not (drawerOpen and BeltLayout.catalogShown(mode))
end

-- Width of a row of n belt buttons.
function BeltLayout.rowWidth(n: number, l: Layout): number
	if n <= 0 then
		return 0
	end
	return n * l.cell + (n - 1) * l.gap
end

return BeltLayout
