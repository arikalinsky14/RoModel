--!strict
-- Layout C of the catalog dock: a header (back chevron, category name, colour dots of the selected
-- card) above one sideways row of cards. The row shows the items of a category, or the category
-- picker. The selected card is wider and has an accent border. Screen and selection state live in
-- StoreModel (openCards, back, chooseTab, tapCard).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Budget = require(ReplicatedStorage.Shared.reno.Budget)
local Catalog = require(ReplicatedStorage.Shared.furniture.Catalog)
local CatalogTabs = require(ReplicatedStorage.Shared.ui.CatalogTabs)
local Money = require(ReplicatedStorage.Shared.ui.Money)
local StoreModel = require(ReplicatedStorage.Shared.ui.StoreModel)
local Types = require(ReplicatedStorage.Shared.Types)
local Icons = require("../Icons")
local Theme = require("../Theme")
local NameHint = require("../NameHint")
local Parts = require("./Parts")

local CardsView = {}

local WALL = "@wall" -- id of the Wall card (not a catalog id)
local DIVIDER = "@ceiling" -- id of the ceiling divider card (not selectable)
local DIVIDER_W = 44
local MIN_TEXT = 11
local HIT = 44 -- header hit areas
local GROUP_GAP = 12 -- between the main and the top swatch dots

type Card = {
	id: string, -- item id, WALL, or the tab for a picker card
	tab: string?, -- the tab an item card belongs to, nil for a picker card
	button: TextButton,
	stroke: UIStroke,
	pic: Frame,
	footer: Frame,
	names: { TextLabel },
}

function CardsView.new(deps: Parts.ViewDeps): Parts.View
	local conns: { RBXScriptConnection } = {}
	local m: StoreModel.CardMetrics = StoreModel.cardMetrics(false, math.huge)
	local rect: StoreModel.Rect = { x = 0, bottom = 0, w = 0, h = 0 }
	local state: StoreModel.CardsState = { screen = "picker", tab = nil, selected = nil }
	local shownScreen: string? = nil
	local shownTab: string? = nil

	local itemById: { [string]: Types.CatalogItem } = {}
	for _, item in Catalog.items do
		itemById[item.id] = item
	end

	local root = Instance.new("Frame")
	root.Name = "CardsView"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = deps.parent
	local hint = NameHint.tag(root)

	-- Header -------------------------------------------------------------------------------

	local back = Instance.new("TextButton")
	back.Name = "Back"
	back.Text = ""
	back.AutoButtonColor = false
	back.BorderSizePixel = 0
	back.Size = UDim2.fromOffset(HIT, HIT)
	Parts.corner(back, UDim.new(0.5, 0))
	back.Parent = root
	deps.bind(function()
		local now = Theme.tokens()
		back.BackgroundColor3 = now.track
		back.BackgroundTransparency = now.trackTransparency
		local old = back:FindFirstChild("Icon")
		if old then
			old:Destroy()
		end
		local icon = Icons.arrowLeft(now.ink)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = UDim2.fromScale(0.5, 0.5)
		icon.Parent = back
	end)

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Category"
	nameLabel.BorderSizePixel = 0
	nameLabel.AutomaticSize = Enum.AutomaticSize.X
	nameLabel.Size = UDim2.fromOffset(0, HIT)
	nameLabel.FontFace = Theme.fontBold
	nameLabel.TextSize = 16
	nameLabel.Text = ""
	Parts.corner(nameLabel, UDim.new(0.5, 0))
	local namePad = Instance.new("UIPadding")
	namePad.PaddingLeft = UDim.new(0, 18)
	namePad.PaddingRight = UDim.new(0, 18)
	namePad.Parent = nameLabel
	nameLabel.Parent = root
	deps.bind(function()
		local now = Theme.tokens()
		nameLabel.BackgroundColor3 = now.accent
		nameLabel.TextColor3 = now.accentInk
	end)

	local dotsHolder = Instance.new("Frame")
	dotsHolder.Name = "Dots"
	dotsHolder.BackgroundTransparency = 1
	dotsHolder.BorderSizePixel = 0
	dotsHolder.AnchorPoint = Vector2.new(1, 0)
	dotsHolder.AutomaticSize = Enum.AutomaticSize.X
	dotsHolder.Size = UDim2.fromOffset(0, HIT)
	local holderList = Instance.new("UIListLayout")
	holderList.FillDirection = Enum.FillDirection.Horizontal
	holderList.SortOrder = Enum.SortOrder.LayoutOrder
	holderList.Padding = UDim.new(0, GROUP_GAP)
	holderList.Parent = dotsHolder
	dotsHolder.Parent = root

	-- Card row -----------------------------------------------------------------------------

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Cards"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 0
	scroll.ScrollingDirection = Enum.ScrollingDirection.X
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	local rowList = Instance.new("UIListLayout")
	rowList.FillDirection = Enum.FillDirection.Horizontal
	rowList.SortOrder = Enum.SortOrder.LayoutOrder
	rowList.Padding = UDim.new(0, m.gap)
	rowList.VerticalAlignment = Enum.VerticalAlignment.Center
	rowList.Parent = scroll
	-- room for the accent border, which is drawn outside the card
	local rowPad = Instance.new("UIPadding")
	rowPad.PaddingLeft = UDim.new(0, 2)
	rowPad.PaddingRight = UDim.new(0, 2)
	rowPad.PaddingTop = UDim.new(0, 2)
	rowPad.PaddingBottom = UDim.new(0, 2)
	rowPad.Parent = scroll
	scroll.Parent = root

	local pickerCards: { Card } = {}
	local itemCards: { [string]: { Card } } = {} -- by tab, built lazily
	local used: { string } = {} -- item ids whose thumbnail sits in this view

	local headerDots: { Parts.Dots } = {}
	local function clearDots()
		for _, d in headerDots do
			d.destroy()
		end
		table.clear(headerDots)
	end

	local function addCard(id: string, tab: string?, order: number): Card
		local button = Instance.new("TextButton")
		button.Name = if id == WALL then "Wall" else id
		button.LayoutOrder = order
		button.Text = ""
		button.AutoButtonColor = false
		button.BorderSizePixel = 0
		button.ClipsDescendants = true
		Parts.corner(button)
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Enabled = false
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = button
		local pic = Instance.new("Frame")
		pic.Name = "Pic"
		pic.BackgroundTransparency = 1
		pic.BorderSizePixel = 0
		pic.Size = UDim2.new(1, 0, 1, -m.footer)
		local picPad = Instance.new("UIPadding")
		picPad.PaddingLeft = UDim.new(0, 4)
		picPad.PaddingRight = UDim.new(0, 4)
		picPad.PaddingTop = UDim.new(0, 4)
		picPad.Parent = pic
		pic.Parent = button
		local footer = Instance.new("Frame")
		footer.Name = "Footer"
		footer.BorderSizePixel = 0
		footer.AnchorPoint = Vector2.new(0, 1)
		footer.Position = UDim2.fromScale(0, 1)
		footer.Size = UDim2.new(1, 0, 0, m.footer)
		footer.Parent = button
		local card: Card = {
			id = id,
			tab = tab,
			button = button,
			stroke = stroke,
			pic = pic,
			footer = footer,
			names = {},
		}
		deps.bind(function()
			local now = Theme.tokens()
			button.BackgroundColor3 = now.panel
			button.BackgroundTransparency = now.panelTransparency
			stroke.Color = now.accent
			footer.BackgroundColor3 = now.track
			footer.BackgroundTransparency = now.trackTransparency
			for _, l in card.names do
				l.TextColor3 = if l.Name == "Price" then now.accent else now.ink
			end
		end)
		button.Parent = scroll
		return card
	end

	-- Footer text: name above price (two lines); a lone name takes the whole footer. Text scales
	-- down to MIN_TEXT before it is cut.
	local function footerLabel(card: Card, name: string, text: string, y: number, h: number, align: Enum.TextXAlignment)
		local l = Instance.new("TextLabel")
		l.Name = name
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromScale(0, y)
		l.Size = UDim2.fromScale(1, h)
		l.FontFace = Theme.fontBold
		l.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MinTextSize = MIN_TEXT
		limit.MaxTextSize = if m.footer < 36 then 12 else 13
		limit.Parent = l
		l.TextXAlignment = align
		l.Text = text
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 6)
		pad.PaddingRight = UDim.new(0, 6)
		pad.Parent = l
		l.Parent = card.footer
		table.insert(card.names, l)
		l.TextColor3 = if name == "Price" then Theme.tokens().accent else Theme.tokens().ink
	end

	local function putIcon(parent: Frame, make: (Color3?) -> Frame, scale: number)
		deps.bind(function()
			local old = parent:FindFirstChild("Icon")
			if old then
				old:Destroy()
			end
			local icon = make(Theme.tokens().ink)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5)
			icon.Size = UDim2.fromScale(scale, scale)
			icon.Parent = parent
		end)
	end

	-- Placeholders for state functions defined below
	local refresh: () -> ()

	local function selectOrPick(id: string)
		local nextState, result = StoreModel.tapCard(state, id)
		if result == "pick" then
			if id == WALL then
				deps.pickWall()
			else
				deps.pick(id)
			end
			return
		end
		state = nextState
		refresh()
	end

	local function buildPicker()
		for i, tab in deps.tabs do
			local card = addCard(tab, nil, i)
			footerLabel(card, "Name", StoreModel.CATEGORY_NAME[tab] or tab, 0, 1, Enum.TextXAlignment.Center)
			local make = (Icons :: any)[tab] :: ((Color3?) -> Frame)?
			if make then
				putIcon(card.pic, make, 0.7)
			end
			table.insert(pickerCards, card)
			table.insert(
				conns,
				card.button.Activated:Connect(function()
					state = StoreModel.chooseTab(state, tab)
					deps.onTab(tab)
					refresh()
				end)
			)
		end
	end

	local function buildTab(tab: string)
		if itemCards[tab] ~= nil then
			return
		end
		local list: { Card } = {}
		itemCards[tab] = list
		if tab == CatalogTabs.STRUCTURE then
			local card = addCard(WALL, tab, 0)
			footerLabel(card, "Name", "Wall", 0, 1, Enum.TextXAlignment.Center)
			putIcon(card.pic, Icons.wallTool, 0.6)
			table.insert(list, card)
			table.insert(
				conns,
				card.button.Activated:Connect(function()
					selectOrPick(WALL)
				end)
			)
		end
		local sold: { Types.CatalogItem } = {}
		for _, item in Catalog.items do
			if item.dated ~= true and CatalogTabs.tabOf(item.category) == tab then
				table.insert(sold, item)
			end
		end
		local ordered, dividerAfter = StoreModel.orderTab(sold)
		local order = 0
		for index, item in ordered do
			if dividerAfter ~= nil and index == dividerAfter + 1 then
				order += 1
				local div = addCard(DIVIDER, tab, order)
				div.button.Active = false
				div.button.Selectable = false
				div.footer.Visible = false
				putIcon(div.pic, Icons.ceiling, 0.7)
				table.insert(list, div)
			end
			order += 1
			Parts.initChoice(deps.choice, item)
			local card = addCard(item.id, tab, order)
			footerLabel(card, "Name", item.name, 0, 0.5, Enum.TextXAlignment.Center)
			footerLabel(card, "Price", Money.format(Budget.itemPrice(item.id)), 0.5, 0.5, Enum.TextXAlignment.Center)
			local viewport = deps.thumbs.thumb(item.id)
			viewport.Parent = card.pic
			table.insert(used, item.id)
			deps.thumbs.ensure(item.id, deps.choice.swatch[item.id], deps.choice.top[item.id])
			table.insert(list, card)
			table.insert(
				conns,
				card.button.Activated:Connect(function()
					selectOrPick(item.id)
				end)
			)
		end
	end

	local function updateDots()
		clearDots()
		hint.hide()
		local id = state.selected
		if state.screen ~= "items" or id == nil or id == WALL then
			return
		end
		local item = itemById[id]
		if item == nil then
			return
		end
		local colors: { Color3 } = {}
		local names: { string } = {}
		for _, sw in item.swatches do
			table.insert(colors, Parts.swatchColor(sw))
			table.insert(names, sw.name)
		end
		table.insert(
			headerDots,
			Parts.dots({
				parent = dotsHolder,
				name = "Swatches",
				names = names,
				tag = hint,
				order = 1,
				colors = colors,
				selected = deps.choice.swatch[id] or 1,
				hit = HIT,
				disc = 0.5,
				ring = 2,
				gap = 0,
				bind = deps.bind,
				onSelect = function(i: number)
					deps.choice.swatch[id] = i
					deps.thumbs.render(id, i, deps.choice.top[id])
				end,
			})
		)
		local tops = item.topSwatches
		if tops ~= nil then
			local topColors: { Color3 } = {}
			local topNames: { string } = {}
			for _, top in tops do
				table.insert(topColors, Parts.topColor(top))
				table.insert(topNames, top.name)
			end
			table.insert(
				headerDots,
				Parts.dots({
					parent = dotsHolder,
					name = "TopSwatches",
					names = topNames,
					tag = hint,
					order = 2,
					colors = topColors,
					selected = deps.choice.top[id] or 1,
					hit = HIT,
					disc = 0.33,
					ring = 2,
					gap = 0,
					bind = deps.bind,
					onSelect = function(i: number)
						deps.choice.top[id] = i
						deps.thumbs.render(id, deps.choice.swatch[id] or 1, i)
					end,
				})
			)
		end
	end

	local function applySizes()
		for _, card in pickerCards do
			card.button.Size = UDim2.fromOffset(m.cardW, m.cardH)
		end
		for _, list in itemCards do
			for _, card in list do
				local w = if card.id == DIVIDER
					then DIVIDER_W
					elseif card.id == state.selected then m.selectedW
					else m.cardW
				card.button.Size = UDim2.fromOffset(w, m.cardH)
			end
		end
		local maxText = if m.footer < 36 then 12 else 13
		local function fit(card: Card)
			card.pic.Size = if card.id == DIVIDER then UDim2.fromScale(1, 1) else UDim2.new(1, 0, 1, -m.footer)
			card.footer.Size = UDim2.new(1, 0, 0, m.footer)
			for _, l in card.names do
				local limit = l:FindFirstChildOfClass("UITextSizeConstraint")
				if limit then
					limit.MaxTextSize = maxText
				end
			end
		end
		for _, card in pickerCards do
			fit(card)
		end
		for _, list in itemCards do
			for _, card in list do
				fit(card)
			end
		end
		rowList.Padding = UDim.new(0, m.gap)
	end

	-- Keeps the selected card fully in view. The canvas grows a frame after the card widens, so the
	-- target is computed from sizes and applied again when the canvas size changes.
	local pendingX: number? = nil
	local pendingNeed = 0
	local function applyPending()
		local x = pendingX
		if x == nil then
			return
		end
		if scroll.AbsoluteCanvasSize.X >= pendingNeed then
			pendingX = nil
		end
		scroll.CanvasPosition = Vector2.new(x, 0)
	end
	table.insert(conns, scroll:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(applyPending))
	local function revealSelected()
		local id, tab = state.selected, state.tab
		local list = if tab ~= nil then itemCards[tab] else nil
		if id == nil or list == nil then
			return
		end
		local left = 2
		for _, card in list do
			local w = if card.id == DIVIDER then DIVIDER_W elseif card.id == id then m.selectedW else m.cardW
			if card.id == id then
				local right = left + w
				local viewW = scroll.AbsoluteSize.X
				local cur = scroll.CanvasPosition.X
				local target = cur
				if right + 2 > cur + viewW then
					target = right + 2 - viewW
				elseif left - 2 < cur then
					target = math.max(left - 2, 0)
				end
				if target ~= cur then
					pendingX = target
					pendingNeed = target + viewW
					task.defer(applyPending)
				end
				return
			end
			left += w + m.gap
		end
	end

	refresh = function()
		local screen = state.screen
		local tab = state.tab
		if screen == "items" and tab ~= nil then
			local built, buildErr = pcall(buildTab, tab)
			if not built then
				warn("CatalogDock: catalog tab " .. tab .. " failed to build: " .. tostring(buildErr))
			end
		end
		for _, card in pickerCards do
			card.button.Visible = screen == "picker"
		end
		for t, list in itemCards do
			for _, card in list do
				card.button.Visible = screen == "items" and t == tab
				card.stroke.Enabled = card.id == state.selected
			end
		end
		back.Visible = screen == "items"
		nameLabel.Visible = screen == "items"
		nameLabel.Text = if tab ~= nil then (StoreModel.CATEGORY_NAME[tab] or tab) else ""
		applySizes()
		updateDots()
		if screen ~= shownScreen or tab ~= shownTab then
			scroll.CanvasPosition = Vector2.zero
			pendingX = nil
		else
			revealSelected()
		end
		shownScreen = screen
		shownTab = tab
	end

	table.insert(
		conns,
		back.Activated:Connect(function()
			state = StoreModel.back(state)
			refresh()
		end)
	)

	buildPicker()

	local function show(tab: string?)
		state = StoreModel.openCards(deps.tabs, tab)
		if state.tab ~= nil then
			deps.onTab(state.tab)
		end
		refresh()
	end

	local function layout(newRect: StoreModel.Rect, newMetrics: any)
		rect = newRect
		m = newMetrics :: StoreModel.CardMetrics
		local pad = m.pad
		back.Position = UDim2.fromOffset(pad, pad)
		nameLabel.Position = UDim2.fromOffset(pad + HIT + m.gap, pad)
		dotsHolder.Position = UDim2.fromOffset(rect.w - pad, pad)
		local rowY = pad + m.header + m.gap - 2
		scroll.Position = UDim2.fromOffset(pad - 2, rowY)
		scroll.Size = UDim2.fromOffset(math.max(rect.w - 2 * pad + 4, 0), m.cardH + 4)
		applySizes()
	end

	return {
		root = root,
		show = show,
		layout = layout,
		destroy = function()
			for _, c in conns do
				c:Disconnect()
			end
			table.clear(conns)
			clearDots()
			hint.destroy()
			-- thumbnails belong to the dock: leave the cards before they are destroyed
			for _, id in used do
				deps.thumbs.thumb(id).Parent = nil
			end
			root:Destroy()
		end,
	}
end

return CardsView
