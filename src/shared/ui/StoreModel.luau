--!strict
-- Pure model for the bottom store dock: sizes, dock rectangle and the tap and screen state of the
-- cards layout. No Roblox globals, so it is covered by Lune specs.

export type Variant = "grid" | "cards"
export type Rect = { x: number, bottom: number, w: number, h: number }
export type GridMetrics = {
	pad: number,
	gap: number,
	rail: number,
	railButton: number,
	railGap: number,
	tile: number,
	priceH: number,
	detail: number,
	rows: number,
}
export type CardMetrics = {
	pad: number,
	gap: number,
	header: number,
	cardW: number,
	cardH: number,
	selectedW: number,
	footer: number,
}
export type DockIn = { w: number, h: number, left: number, right: number, bottom: number, small: boolean }
export type Screen = "picker" | "items"
export type CardsState = { screen: Screen, tab: string?, selected: string? }
export type TapResult = "select" | "pick"

local StoreModel = {}

local MIN_SIZE = 44
local GRID_CAP = 820
local CARDS_CAP = 900

-- Category names for the cards header and picker (labels, not explanations).
StoreModel.CATEGORY_NAME = {
	kitchen = "Kitchen",
	dining = "Dining",
	living = "Living",
	bedroom = "Bedroom",
	bath = "Bath",
	light = "Lighting",
	decor = "Decor",
	deck = "Patio",
	structure = "Structure",
} :: { [string]: string }

function StoreModel.variant(preferred: string): Variant
	if preferred == "Touch" then
		return "cards"
	end
	return "grid"
end

function StoreModel.gridHeight(m: GridMetrics): number
	return 2 * m.pad + m.rows * m.tile + (m.rows - 1) * m.gap
end

function StoreModel.cardsHeight(m: CardMetrics): number
	return 2 * m.pad + m.header + m.gap + m.cardH
end

StoreModel.RAIL_COLUMNS = 3

function StoreModel.gridMetrics(small: boolean, maxH: number): GridMetrics
	-- three columns of tabs; 3 rows of 9 tabs fit the two tile rows (a longer rail scrolls)
	local railButton = if small then 28 else 36
	local railGap = 4
	local m: GridMetrics = {
		pad = 8,
		gap = 6,
		rail = StoreModel.RAIL_COLUMNS * railButton + (StoreModel.RAIL_COLUMNS - 1) * railGap,
		railButton = railButton,
		railGap = railGap,
		tile = if small then 60 else 76,
		priceH = if small then 16 else 18,
		detail = if small then 150 else 180,
		rows = 2,
	}
	if StoreModel.gridHeight(m) > maxH then
		local fixed = 2 * m.pad + (m.rows - 1) * m.gap
		m.tile = math.max(MIN_SIZE, math.floor((maxH - fixed) / m.rows))
	end
	return m
end

function StoreModel.cardMetrics(small: boolean, maxH: number): CardMetrics
	local baseW = if small then 112 else 140
	local baseH = if small then 88 else 112
	local m: CardMetrics = {
		pad = 8,
		gap = 8,
		header = 44,
		cardW = baseW,
		cardH = baseH,
		selectedW = 0,
		footer = if small then 32 else 36,
	}
	if StoreModel.cardsHeight(m) > maxH then
		m.cardH = math.max(MIN_SIZE, math.floor(maxH - (2 * m.pad + m.header + m.gap)))
		m.cardW = math.floor(baseW * m.cardH / baseH)
	end
	m.selectedW = math.floor(m.cardW * 1.3)
	return m
end

function StoreModel.dockRect(input: DockIn, variant: Variant): Rect
	local maxH = 0.45 * input.h
	local cap, h
	if variant == "grid" then
		cap = GRID_CAP
		h = StoreModel.gridHeight(StoreModel.gridMetrics(input.small, maxH))
	else
		cap = CARDS_CAP
		h = StoreModel.cardsHeight(StoreModel.cardMetrics(input.small, maxH))
	end
	return {
		x = input.left,
		bottom = input.bottom,
		w = math.min(input.w - input.left - input.right, cap),
		h = h,
	}
end

-- Orders a tab's items for display: non-ceiling items first in catalog order, then ceiling items
-- (mount == "ceiling"). dividerAfter is how many items come before the ceiling divider, or nil when
-- the tab has no ceiling item (no divider then).
function StoreModel.orderTab<T>(items: { T }): ({ T }, number?)
	local ordered: { any } = {}
	local ceiling: { any } = {}
	for _, item in items do
		if (item :: any).mount == "ceiling" then
			table.insert(ceiling, item)
		else
			table.insert(ordered, item)
		end
	end
	if #ceiling == 0 then
		return ordered, nil
	end
	local before = #ordered
	for _, item in ceiling do
		table.insert(ordered, item)
	end
	return ordered, before
end

-- A tap on the selected tile or card picks it; any other tap selects it.
function StoreModel.tap(selected: string?, id: string): TapResult
	if selected == id then
		return "pick"
	end
	return "select"
end

-- Opens on the items of the default tab, or on the picker when there is none.
function StoreModel.openCards(tabs: { string }, defaultTab: string?): CardsState
	if defaultTab ~= nil and table.find(tabs, defaultTab) then
		return { screen = "items", tab = defaultTab, selected = nil }
	end
	return { screen = "picker", tab = nil, selected = nil }
end

function StoreModel.back(s: CardsState): CardsState
	return { screen = "picker", tab = s.tab, selected = nil }
end

function StoreModel.chooseTab(_s: CardsState, tab: string): CardsState
	return { screen = "items", tab = tab, selected = nil }
end

function StoreModel.tapCard(s: CardsState, id: string): (CardsState, TapResult)
	if s.screen ~= "items" then
		return s, "select"
	end
	local result = StoreModel.tap(s.selected, id)
	if result == "pick" then
		return s, "pick"
	end
	return { screen = s.screen, tab = s.tab, selected = id }, "select"
end

return StoreModel
