--!strict
-- Layout B of the catalog dock: category icon rail on the left, two rows of picture and price tiles
-- that scroll sideways, and a detail pane on the right (name, price, colour dots, Buy).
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

local GridView = {}

local WALL = "@wall" -- id of the Wall tile (not a catalog id)
local DOT_HIT = 24

type Tile = { button: TextButton, stroke: UIStroke, pic: Frame, price: TextLabel }

function GridView.new(deps: Parts.ViewDeps): Parts.View
	local conns: { RBXScriptConnection } = {}
	local metrics = StoreModel.gridMetrics(false, math.huge)
	local rect: StoreModel.Rect = { x = 0, bottom = 0, w = 0, h = 0 }

	local itemById: { [string]: Types.CatalogItem } = {}
	for _, item in Catalog.items do
		itemById[item.id] = item
	end

	local root = Instance.new("Frame")
	root.Name = "GridView"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = deps.parent
	local tag = NameHint.tag(root)
	local detaches: { () -> () } = {}

	local function divider(name: string): Frame
		local d = Instance.new("Frame")
		d.Name = name
		d.BorderSizePixel = 0
		d.Parent = root
		deps.bind(function()
			local now = Theme.tokens()
			d.BackgroundColor3 = now.track
			d.BackgroundTransparency = now.trackTransparency
		end)
		return d
	end
	local railDivider = divider("RailDivider")
	local detailDivider = divider("DetailDivider")

	-- Rail ---------------------------------------------------------------------------------

	local rail = Instance.new("ScrollingFrame")
	rail.Name = "Rail"
	rail.BackgroundTransparency = 1
	rail.BorderSizePixel = 0
	rail.ScrollBarThickness = 0
	rail.ScrollingDirection = Enum.ScrollingDirection.Y
	rail.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rail.CanvasSize = UDim2.fromOffset(0, 0)
	local railList = Instance.new("UIGridLayout")
	railList.SortOrder = Enum.SortOrder.LayoutOrder
	railList.FillDirection = Enum.FillDirection.Horizontal
	railList.FillDirectionMaxCells = StoreModel.RAIL_COLUMNS
	railList.Parent = rail
	rail.Parent = root

	local selectedTab: string? = nil
	local scrollRailTo: (string) -> ()
	local tabButtons: { [string]: TextButton } = {}
	local function paintTab(cat: string)
		local btn = tabButtons[cat]
		local now = Theme.tokens()
		local on = cat == selectedTab
		btn.BackgroundColor3 = if on then now.accent else now.track
		btn.BackgroundTransparency = if on then 0 else now.trackTransparency
		local old = btn:FindFirstChild("Icon")
		if old then
			old:Destroy()
		end
		local make = (Icons :: any)[cat] :: ((Color3) -> Frame)?
		if make then
			local icon = make(if on then now.accentInk else now.ink)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5)
			icon.Size = UDim2.fromScale(0.6, 0.6)
			icon.Parent = btn
		end
	end

	-- Tile grid ----------------------------------------------------------------------------

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Items"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 3
	scroll.ScrollingDirection = Enum.ScrollingDirection.X
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.FillDirection = Enum.FillDirection.Vertical
	gridLayout.FillDirectionMaxCells = metrics.rows
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = scroll
	scroll.Parent = root
	table.insert(conns, scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(tag.hide))
	deps.bind(function()
		scroll.ScrollBarImageColor3 = Theme.tokens().secondaryIcon
	end)

	local tiles: { [string]: Tile } = {}
	local tabIds: { [string]: { string } } = {}
	local tabTiles: { [string]: { GuiObject } } = {}
	local used: { string } = {} -- item ids whose thumbnail sits in this view
	local selected: string? = nil

	-- Detail pane --------------------------------------------------------------------------

	local detail = Instance.new("Frame")
	detail.Name = "Detail"
	detail.BackgroundTransparency = 1
	detail.BorderSizePixel = 0
	detail.Parent = root
	local info = Instance.new("Frame")
	info.Name = "Info"
	info.BackgroundTransparency = 1
	info.BorderSizePixel = 0
	info.Size = UDim2.fromScale(1, 1)
	info.Parent = detail
	local infoList = Instance.new("UIListLayout")
	infoList.SortOrder = Enum.SortOrder.LayoutOrder
	infoList.Padding = UDim.new(0, 2)
	infoList.Parent = info

	local function label(name: string, order: number, bold: boolean): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.LayoutOrder = order
		l.BackgroundTransparency = 1
		l.Size = UDim2.new(1, 0, 0, 18)
		l.FontFace = if bold then Theme.fontBold else Theme.fontMedium
		l.TextSize = 14
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextTruncate = Enum.TextTruncate.AtEnd
		l.Text = ""
		l.Parent = info
		return l
	end
	local nameLabel = label("Name", 1, true)
	local priceLabel = label("Price", 2, false)
	nameLabel.Size = UDim2.new(1, -36, 0, 18)
	priceLabel.Size = UDim2.new(1, -36, 0, 18)

	-- Wall tool icon fills the body of the Wall tile's pane, where the dots would be.
	local wallBody = Instance.new("Frame")
	wallBody.Name = "WallIcon"
	wallBody.LayoutOrder = 3
	wallBody.BackgroundTransparency = 1
	wallBody.BorderSizePixel = 0
	wallBody.Size = UDim2.new(1, 0, 0, 72)
	wallBody.Visible = false
	wallBody.Parent = info
	deps.bind(function()
		local old = wallBody:FindFirstChild("Icon")
		if old then
			old:Destroy()
		end
		local icon = Icons.wallTool(Theme.tokens().ink)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = UDim2.fromOffset(64, 64)
		icon.Parent = wallBody
	end)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "Close"
	closeBtn.Text = ""
	closeBtn.AutoButtonColor = false
	closeBtn.BorderSizePixel = 0
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.fromScale(1, 0)
	closeBtn.Size = UDim2.fromOffset(32, 32)
	closeBtn.ZIndex = 2
	Parts.corner(closeBtn, UDim.new(0.5, 0))
	closeBtn.Parent = detail
	deps.bind(function()
		local now = Theme.tokens()
		closeBtn.BackgroundColor3 = now.track
		closeBtn.BackgroundTransparency = now.trackTransparency
		local old = closeBtn:FindFirstChild("Icon")
		if old then
			old:Destroy()
		end
		local icon = Icons.cross(now.ink)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = UDim2.fromScale(0.7, 0.7)
		icon.ZIndex = 3
		icon.Parent = closeBtn
	end)
	table.insert(
		conns,
		closeBtn.Activated:Connect(function()
			deps.close()
		end)
	)
	deps.bind(function()
		local now = Theme.tokens()
		nameLabel.TextColor3 = now.ink
		priceLabel.TextColor3 = now.accent
	end)

	local buy = Instance.new("TextButton")
	buy.Name = "Buy"
	buy.AutoButtonColor = false
	buy.AnchorPoint = Vector2.new(0, 1)
	buy.Position = UDim2.fromScale(0, 1)
	buy.BorderSizePixel = 0
	buy.FontFace = Theme.fontBold
	buy.TextSize = 16
	buy.Text = "Buy"
	Parts.corner(buy)
	buy.Parent = detail
	deps.bind(function()
		local now = Theme.tokens()
		buy.BackgroundColor3 = now.accent
		buy.TextColor3 = now.accentInk
	end)

	local mainDots: Parts.Dots? = nil
	local topDots: Parts.Dots? = nil
	local function clearDots()
		if mainDots then
			mainDots.destroy()
			mainDots = nil
		end
		if topDots then
			topDots.destroy()
			topDots = nil
		end
	end

	local function updateDetail()
		clearDots()
		local id = selected
		wallBody.Visible = id == WALL
		if id == nil then
			nameLabel.Text = ""
			priceLabel.Text = ""
			buy.Visible = false
			return
		end
		buy.Visible = true
		if id == WALL then
			nameLabel.Text = "Wall"
			priceLabel.Text = ""
			return
		end
		local item = itemById[id]
		if item == nil then
			return
		end
		nameLabel.Text = item.name
		priceLabel.Text = Money.format(Budget.itemPrice(id))
		local colors: { Color3 } = {}
		local names: { string } = {}
		for _, sw in item.swatches do
			table.insert(colors, Parts.swatchColor(sw))
			table.insert(names, sw.name)
		end
		mainDots = Parts.dots({
			parent = info,
			name = "Swatches",
			names = names,
			tag = tag,
			order = 3,
			colors = colors,
			selected = deps.choice.swatch[id] or 1,
			hit = DOT_HIT,
			disc = 0.6,
			ring = 2,
			gap = 2,
			bind = deps.bind,
			onSelect = function(i: number)
				deps.choice.swatch[id] = i
				deps.thumbs.render(id, i, deps.choice.top[id])
			end,
		})
		local tops = item.topSwatches
		if tops ~= nil then
			local topColors: { Color3 } = {}
			local topNames: { string } = {}
			for _, top in tops do
				table.insert(topColors, Parts.topColor(top))
				table.insert(topNames, top.name)
			end
			topDots = Parts.dots({
				parent = info,
				name = "TopSwatches",
				names = topNames,
				tag = tag,
				order = 4,
				colors = topColors,
				selected = deps.choice.top[id] or 1,
				hit = DOT_HIT,
				disc = 0.42,
				ring = 2,
				gap = 2,
				bind = deps.bind,
				onSelect = function(i: number)
					deps.choice.top[id] = i
					deps.thumbs.render(id, deps.choice.swatch[id] or 1, i)
				end,
			})
		end
	end

	local function selectItem(id: string?)
		selected = id
		for tid, tile in tiles do
			tile.stroke.Enabled = tid == id
		end
		updateDetail()
	end

	local function activate(id: string)
		if StoreModel.tap(selected, id) == "pick" then
			if id == WALL then
				deps.pickWall()
			else
				deps.pick(id)
			end
		else
			selectItem(id)
		end
	end

	table.insert(
		conns,
		buy.Activated:Connect(function()
			local id = selected
			if id == WALL then
				deps.pickWall()
			elseif id ~= nil then
				deps.pick(id)
			end
		end)
	)

	-- Tab building -------------------------------------------------------------------------

	local function addTile(id: string, order: number, cat: string): Tile
		local button = Instance.new("TextButton")
		button.Name = if id == WALL then "Wall" else id
		button.LayoutOrder = order
		button.Text = ""
		button.AutoButtonColor = false
		button.BorderSizePixel = 0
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
		pic.Size = UDim2.new(1, 0, 1, -metrics.priceH)
		local picPad = Instance.new("UIPadding")
		picPad.PaddingLeft = UDim.new(0, 3)
		picPad.PaddingRight = UDim.new(0, 3)
		picPad.PaddingTop = UDim.new(0, 3)
		picPad.Parent = pic
		pic.Parent = button
		local price = Instance.new("TextLabel")
		price.Name = "Price"
		price.BackgroundTransparency = 1
		price.AnchorPoint = Vector2.new(0, 1)
		price.Position = UDim2.fromScale(0, 1)
		price.Size = UDim2.new(1, 0, 0, metrics.priceH)
		price.FontFace = Theme.fontBold
		price.TextSize = 12
		price.Parent = button
		deps.bind(function()
			local now = Theme.tokens()
			button.BackgroundColor3 = now.track
			button.BackgroundTransparency = now.trackTransparency
			stroke.Color = now.accent
			price.TextColor3 = now.accent
		end)
		local tile: Tile = { button = button, stroke = stroke, pic = pic, price = price }
		tiles[id] = tile
		local item = itemById[id]
		local swallow, detach = tag.attach(button, if item ~= nil then item.name else "Wall")
		table.insert(detaches, detach)
		table.insert(
			conns,
			button.Activated:Connect(function()
				if swallow() then
					return
				end
				activate(id)
			end)
		)
		button.Parent = scroll
		table.insert(tabTiles[cat], button)
		table.insert(tabIds[cat], id)
		return tile
	end

	-- Non-interactive tile heading the ceiling fixtures. Not in tiles or tabIds, so it is never
	-- selected, picked or the first item on open.
	local function addCeilingDivider(order: number, cat: string)
		local frame = Instance.new("Frame")
		frame.Name = "CeilingRow"
		frame.LayoutOrder = order
		frame.BorderSizePixel = 0
		Parts.corner(frame)
		deps.bind(function()
			local now = Theme.tokens()
			frame.BackgroundColor3 = now.track
			frame.BackgroundTransparency = now.trackTransparency
			local old = frame:FindFirstChild("Icon")
			if old then
				old:Destroy()
			end
			local icon = Icons.ceiling(now.ink)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5)
			icon.Size = UDim2.fromScale(0.6, 0.6)
			icon.Parent = frame
		end)
		frame.Parent = scroll
		table.insert(tabTiles[cat], frame)
	end

	local function buildTab(cat: string)
		if tabIds[cat] ~= nil then
			return
		end
		tabIds[cat] = {}
		tabTiles[cat] = {}
		if cat == CatalogTabs.STRUCTURE then
			local tile = addTile(WALL, 0, cat)
			tile.price.Text = "Wall"
			deps.bind(function()
				local old = tile.pic:FindFirstChild("Icon")
				if old then
					old:Destroy()
				end
				local icon = Icons.wallTool(Theme.tokens().ink)
				icon.AnchorPoint = Vector2.new(0.5, 0.5)
				icon.Position = UDim2.fromScale(0.5, 0.5)
				icon.Size = UDim2.fromScale(0.6, 0.6)
				icon.Parent = tile.pic
			end)
		end
		local sold: { Types.CatalogItem } = {}
		for _, item in Catalog.items do
			if item.dated ~= true and CatalogTabs.tabOf(item.category) == cat then
				table.insert(sold, item)
			end
		end
		local ordered, dividerAfter = StoreModel.orderTab(sold)
		local order = 0
		for index, item in ordered do
			if dividerAfter ~= nil and index == dividerAfter + 1 then
				order += 1
				addCeilingDivider(order, cat)
			end
			order += 1
			Parts.initChoice(deps.choice, item)
			local tile = addTile(item.id, order, cat)
			tile.price.Text = Money.format(Budget.itemPrice(item.id))
			local viewport = deps.thumbs.thumb(item.id)
			viewport.Parent = tile.pic
			table.insert(used, item.id)
			deps.thumbs.ensure(item.id, deps.choice.swatch[item.id], deps.choice.top[item.id])
		end
	end

	-- Scrolls the rail (the fallback on a clamped short dock) so the tab's row is in view.
	scrollRailTo = function(cat: string)
		local index = table.find(deps.tabs, cat)
		if index == nil then
			return
		end
		local row = math.ceil(index / StoreModel.RAIL_COLUMNS) - 1
		local top = row * (metrics.railButton + metrics.railGap)
		local bottom = top + metrics.railButton
		local cur = rail.CanvasPosition.Y
		local viewH = rail.AbsoluteSize.Y
		if viewH <= 0 then
			return
		end
		if bottom > cur + viewH then
			rail.CanvasPosition = Vector2.new(0, bottom - viewH)
		elseif top < cur then
			rail.CanvasPosition = Vector2.new(0, top)
		end
	end

	local function show(tab: string?)
		local cat = tab or deps.tabs[1]
		if cat == nil then
			return
		end
		local prev = selectedTab
		selectedTab = cat
		tag.hide()
		local built, buildErr = pcall(buildTab, cat)
		if not built then
			warn("CatalogDock: catalog tab " .. cat .. " failed to build: " .. tostring(buildErr))
		end
		for c, list in tabTiles do
			for _, button in list do
				button.Visible = c == cat
			end
		end
		for tabCat in tabButtons do
			paintTab(tabCat)
		end
		if prev ~= cat then
			scroll.CanvasPosition = Vector2.zero
		end
		scrollRailTo(cat)
		local ids = tabIds[cat]
		selectItem(if ids then ids[1] else nil)
		deps.onTab(cat)
	end

	for i, cat in deps.tabs do
		local btn = Instance.new("TextButton")
		btn.Name = "Tab_" .. cat
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.BorderSizePixel = 0
		btn.LayoutOrder = i
		Parts.corner(btn)
		btn.Parent = rail
		tabButtons[cat] = btn
		table.insert(
			conns,
			btn.Activated:Connect(function()
				show(cat)
			end)
		)
	end
	deps.bind(function()
		for cat in tabButtons do
			paintTab(cat)
		end
	end)

	local function layout(newRect: StoreModel.Rect, newMetrics: any)
		rect = newRect
		metrics = newMetrics :: StoreModel.GridMetrics
		local m = metrics
		local pad = m.pad
		rail.Position = UDim2.fromOffset(pad, pad)
		rail.Size = UDim2.new(0, m.rail, 1, -2 * pad)
		for _, btn in tabButtons do
			btn.Size = UDim2.fromOffset(m.railButton, m.railButton)
		end
		railList.CellSize = UDim2.fromOffset(m.railButton, m.railButton)
		railList.CellPadding = UDim2.fromOffset(m.railGap, m.railGap)
		local gridX = 2 * pad + m.rail + 2
		railDivider.Position = UDim2.fromOffset(pad + m.rail + math.floor(pad / 2), pad)
		railDivider.Size = UDim2.new(0, 2, 1, -2 * pad)
		local detailLeft = rect.w - pad - m.detail
		local dividerX = detailLeft - pad - 2
		detailDivider.Position = UDim2.fromOffset(dividerX, pad)
		detailDivider.Size = UDim2.new(0, 2, 1, -2 * pad)
		detail.Position = UDim2.fromOffset(detailLeft, pad)
		detail.Size = UDim2.new(0, m.detail, 1, -2 * pad)
		local gridH = m.rows * m.tile + (m.rows - 1) * m.gap
		scroll.Position = UDim2.fromOffset(gridX, pad)
		scroll.Size = UDim2.fromOffset(math.max(dividerX - pad - gridX, 0), gridH)
		gridLayout.CellSize = UDim2.fromOffset(m.tile, m.tile)
		gridLayout.CellPadding = UDim2.fromOffset(m.gap, m.gap)
		gridLayout.FillDirectionMaxCells = m.rows
		for _, tile in tiles do
			tile.pic.Size = UDim2.new(1, 0, 1, -m.priceH)
			tile.price.Size = UDim2.new(1, 0, 0, m.priceH)
			tile.price.TextSize = if m.priceH < 18 then 11 else 12
		end
		buy.Size = UDim2.new(1, 0, 0, if m.tile < 70 then 30 else 34)
		if selectedTab ~= nil then
			task.defer(scrollRailTo, selectedTab)
		end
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
			for _, detach in detaches do
				detach()
			end
			tag.destroy()
			-- thumbnails belong to the dock: leave the tiles before they are destroyed
			for _, id in used do
				deps.thumbs.thumb(id).Parent = nil
			end
			root:Destroy()
		end,
	}
end

return GridView
