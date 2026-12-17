--!strict
-- Pure screen-edge anchors for the HUD. Both HUD ScreenGuis ignore the Roblox insets and place
-- themselves from the true screen edges with these numbers instead, so a notched phone keeps the
-- HUD against the glass: only the display corners, the Dynamic Island band and the Roblox top bar
-- row are avoided. All offsets are in points (GUI pixels) from the named screen edge.
local HudLayout = require("./HudLayout")

local SafeEdges = {}

export type Insets = { left: number, right: number, top: number, bottom: number }
export type Rect = { minX: number, minY: number, maxX: number, maxY: number }
export type Input = {
	w: number,
	h: number,
	safe: Insets, -- device safe insets
	topbar: Rect, -- GuiService.TopbarInset, full-screen coordinates
	small: boolean,
}
export type Point = { x: number, y: number }
export type Edges = {
	w: number,
	h: number,
	small: boolean,
	cornerPad: number,
	sideSafe: number, -- the larger of the left and right device insets
	topLeftRow: Point, -- x, y from the top-left corner: undo, redo, gear
	topCenterY: number, -- y of the timer pill
	topRight: Point, -- x from the right edge, y from the top: budget bar and to-do panel
	bottomLeft: Point, -- x from the left edge, y from the bottom: catalog button and belt
	bottomRight: Point, -- x from the right edge, y from the bottom: action cluster
}

local CORNER_PAD_NOTCHED = 16 -- clears a display corner radius of about 55 pt for a square button
local ISLAND_RELIEF = 8 -- the island ends about 8 pt inside the reported safe inset
local BAND_LO, BAND_HI = 0.3, 0.7 -- vertical band of the island (middle third, with slack)
local CENTER_REACH = 60 -- the top bar must reach this far right of centre to leave the centre free

local function cornerPadFor(input: Input): number
	if math.max(input.safe.left, input.safe.right) > 0 then
		return CORNER_PAD_NOTCHED
	end
	return HudLayout.margin(input.small)
end

-- Side inset for an element that spans yTop..yBottom (from the top edge). In the island band it
-- keeps clear of the island, elsewhere it only clears the display corner.
function SafeEdges.sideFor(input: Input, yTop: number, yBottom: number): number
	local pad = cornerPadFor(input)
	if yTop <= BAND_HI * input.h and yBottom >= BAND_LO * input.h then
		local sideSafe = math.max(input.safe.left, input.safe.right)
		return math.max(pad, sideSafe - ISLAND_RELIEF)
	end
	return pad
end

function SafeEdges.compute(input: Input): Edges
	local pad = cornerPadFor(input)
	local tb = input.topbar
	local button, gap = HudLayout.button(input.small), HudLayout.gap(input.small)
	local hasBar = tb.maxX - tb.minX > 0

	local rowX, rowY = pad, pad
	local rightY, centerY = pad, pad
	if hasBar then
		rowX = tb.minX + gap
		rowY = math.max(0, tb.minY + ((tb.maxY - tb.minY) - button) / 2)
		rightY = if tb.maxX >= input.w - pad - 1 then rowY else tb.maxY + gap
		centerY = if tb.maxX >= input.w / 2 + CENTER_REACH then rowY else tb.maxY + gap
	end

	local bottom = math.max(pad, input.safe.bottom)
	return {
		w = input.w,
		h = input.h,
		small = input.small,
		cornerPad = pad,
		sideSafe = math.max(input.safe.left, input.safe.right),
		topLeftRow = { x = rowX, y = rowY },
		topCenterY = centerY,
		topRight = { x = pad, y = rightY },
		bottomLeft = { x = pad, y = bottom },
		bottomRight = { x = pad, y = bottom },
	}
end

-- Same as SafeEdges.sideFor, from computed edges.
function SafeEdges.sideForEdges(edges: Edges, yTop: number, yBottom: number): number
	if yTop <= BAND_HI * edges.h and yBottom >= BAND_LO * edges.h then
		return math.max(edges.cornerPad, edges.sideSafe - ISLAND_RELIEF)
	end
	return edges.cornerPad
end

-- X of the gear: after undo and redo along the top row.
function SafeEdges.gearLeft(edges: Edges): number
	local b, g = HudLayout.button(edges.small), HudLayout.gap(edges.small)
	return edges.topLeftRow.x + 2 * (b + g)
end

-- Right edge of the top-left cluster (undo, redo, More).
function SafeEdges.clusterRight(edges: Edges): number
	return SafeEdges.gearLeft(edges) + HudLayout.button(edges.small)
end

-- X of the timer pill centre: the screen centre, pushed right when the top-left cluster would
-- reach the pill (a wide Roblox top bar leaves the cluster close to the middle).
function SafeEdges.timerCenterX(edges: Edges, pillW: number): number
	local minCenter = SafeEdges.clusterRight(edges) + HudLayout.gap(edges.small) + pillW / 2
	return math.max(edges.w / 2, minCenter)
end

-- Top of full-screen content (lobby, results): below the top row, so More never covers it.
function SafeEdges.contentTop(edges: Edges): number
	return edges.topLeftRow.y + HudLayout.button(edges.small) + HudLayout.gap(edges.small)
end

-- X of the belt, picker and info card: the catalog button's right edge plus the gap.
function SafeEdges.beltLeft(edges: Edges): number
	return edges.bottomLeft.x + HudLayout.button(edges.small) + HudLayout.gap(edges.small)
end

-- Distance from the bottom edge to the bottom of the belt buttons (they sit on the safe edge).
function SafeEdges.beltBottom(edges: Edges): number
	return edges.bottomLeft.y
end

-- Top of the open catalog drawer, from the top edge: under the undo and redo row plus a gap.
-- With keyboard and mouse the key labels hang under undo and redo, so the drawer also clears
-- them. Touch has no labels and keeps the full drawer height. The one drawer top formula.
function SafeEdges.drawerTop(edges: Edges, keyboard: boolean): number
	local top = edges.topLeftRow.y + HudLayout.button(edges.small) + HudLayout.gap(edges.small)
	return if keyboard then top + HudLayout.KEYCAP_ROOM else top
end

-- Width of the bottom-right action cluster from the right edge.
function SafeEdges.clusterWidth(edges: Edges): number
	return HudLayout.clusterWidth(edges.small, edges.bottomRight.x)
end

return SafeEdges
