--!strict
-- Shared parts of the catalog dock views: the theme binder, the chosen colours, one thumbnail
-- ViewportFrame per item and the colour dot row. Client only (Instances).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Assembler = require(ReplicatedStorage.Shared.furniture.Assembler)
local OptionNames = require(ReplicatedStorage.Shared.ui.OptionNames)
local StoreModel = require(ReplicatedStorage.Shared.ui.StoreModel)
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require("../Theme")

local Parts = {}

-- Theme repaints of one view. The dock keeps one binder per view and clears it when the view dies,
-- so a destroyed view is never repainted.
export type Binder = {
	-- runs fn now and on every repaint; the returned function stops it
	bind: (fn: () -> ()) -> () -> (),
	run: () -> (),
	clear: () -> (),
}

function Parts.binder(): Binder
	local fns: { () -> () } = {}
	local self: Binder = {
		bind = function(fn: () -> ()): () -> ()
			fn()
			table.insert(fns, fn)
			return function()
				local at = table.find(fns, fn)
				if at then
					table.remove(fns, at)
				end
			end
		end,
		run = function()
			for _, fn in fns do
				fn()
			end
		end,
		clear = function()
			table.clear(fns)
		end,
	}
	return self
end

-- The chosen swatch and counter top swatch per item id, kept by the dock across views.
export type Choice = { swatch: { [string]: number }, top: { [string]: number } }

function Parts.newChoice(): Choice
	return { swatch = {}, top = {} }
end

-- Defaults for an item the first time a view shows it (swatch 1, top 1 when it has tops).
function Parts.initChoice(choice: Choice, item: Types.CatalogItem)
	if choice.swatch[item.id] == nil then
		choice.swatch[item.id] = 1
	end
	if item.topSwatches ~= nil and choice.top[item.id] == nil then
		choice.top[item.id] = 1
	end
end

function Parts.corner(parent: Instance, radius: UDim?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or Theme.cornerRadius
	c.Parent = parent
	return c
end

function Parts.swatchColor(swatch: Types.Swatch): Color3
	local fin = swatch.finishes
	local shown = fin.paint or fin.wood or fin.metal or fin.stone or fin.steel
	return Color3.fromHex(if shown then shown.color else "#B0B0B0")
end

function Parts.topColor(top: Types.Swatch): Color3
	return Color3.fromHex(top.finishes.stone.color)
end

-- View contract -----------------------------------------------------------------------------

-- What the dock hands to a view. pick and pickWall go through the dock, which fires the signal
-- first and then closes (pick first, then close).
export type ViewDeps = {
	parent: Frame,
	bind: (fn: () -> ()) -> () -> (),
	thumbs: Thumbs,
	choice: Choice,
	tabs: { string },
	pick: (itemId: string) -> (),
	pickWall: () -> (),
	close: () -> (),
	onTab: (tab: string) -> (),
}

-- metrics is StoreModel.GridMetrics for the grid view and StoreModel.CardMetrics for the cards view.
export type View = {
	root: GuiObject,
	show: (tab: string?) -> (),
	layout: (rect: StoreModel.Rect, metrics: any) -> (),
	destroy: () -> (),
}

-- Thumbnails ------------------------------------------------------------------------------

type Thumb = { viewport: ViewportFrame, camera: Camera, model: Model? }

export type Thumbs = {
	-- the one ViewportFrame of an item (created on first use, not yet rendered)
	thumb: (itemId: string) -> ViewportFrame,
	-- renders the item when it has no model yet
	ensure: (itemId: string, swatch: number, top: number?) -> (),
	-- renders again (a colour changed)
	render: (itemId: string, swatch: number, top: number?) -> (),
	destroy: () -> (),
}

function Parts.thumbs(): Thumbs
	local all: { [string]: Thumb } = {}

	local function get(itemId: string): Thumb
		local made = all[itemId]
		if made then
			return made
		end
		local viewport = Instance.new("ViewportFrame")
		viewport.Name = "Thumb"
		viewport.Size = UDim2.fromScale(1, 1)
		viewport.BackgroundTransparency = 1
		viewport.Ambient = Color3.fromRGB(150, 150, 150)
		viewport.LightColor = Color3.fromRGB(255, 255, 255)
		viewport.LightDirection = Vector3.new(-0.6, -1, 0.5)
		local camera = Instance.new("Camera")
		camera.FieldOfView = 30
		camera.Parent = viewport
		viewport.CurrentCamera = camera
		viewport.Active = false
		local thumb: Thumb = { viewport = viewport, camera = camera, model = nil }
		all[itemId] = thumb
		return thumb
	end

	local function render(itemId: string, swatchIndex: number, topIndex: number?)
		local thumb = get(itemId)
		if thumb.model then
			thumb.model:Destroy()
			thumb.model = nil
		end
		local ok, model = pcall(function(): Model
			return Assembler.build(itemId, swatchIndex, { ghost = false, topSwatch = topIndex })
		end)
		if not ok then
			return
		end
		local built = model :: Model
		built.Parent = thumb.viewport
		local cf, size = built:GetBoundingBox()
		local radius = size.Magnitude / 2
		local fov = thumb.camera.FieldOfView
		local dist = radius / math.sin(math.rad(fov / 2)) * 1.05
		local dir = Vector3.new(0.7, 0.55, -1).Unit
		thumb.camera.CFrame = CFrame.lookAt(cf.Position + dir * dist, cf.Position)
		thumb.model = built
	end

	local self: Thumbs = {
		thumb = function(itemId: string): ViewportFrame
			return get(itemId).viewport
		end,
		ensure = function(itemId: string, swatchIndex: number, topIndex: number?)
			if get(itemId).model == nil then
				render(itemId, swatchIndex, topIndex)
			end
		end,
		render = render,
		destroy = function()
			for _, thumb in all do
				thumb.viewport:Destroy()
			end
			table.clear(all)
		end,
	}
	return self
end

-- Name tags -------------------------------------------------------------------------------

-- One-line name above a card or tile: on mouse hover (PreferredInput = KeyboardAndMouse), or after
-- a touch is held OptionNames.HOLD_SECONDS. A press held long enough to show the name only looked:
-- `consumed()` is true once for the Activated that follows it, and the view then skips the pick.
-- A drag that scrolls the row cancels the hold.
export type NameTags = {
	attach: (button: GuiButton, name: string) -> (),
	consumed: () -> boolean,
	destroy: () -> (),
}

local TAG_H = 24
local TAG_GAP = 4

function Parts.nameTags(host: GuiObject, bind: (fn: () -> ()) -> () -> ()): NameTags
	local tag = Instance.new("TextLabel")
	tag.Name = "NameTag"
	tag.Visible = false
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.Size = UDim2.fromOffset(0, TAG_H)
	tag.BorderSizePixel = 0
	tag.FontFace = Theme.fontBold
	tag.TextSize = 14
	tag.TextWrapped = false
	tag.ZIndex = 20
	Parts.corner(tag, UDim.new(0, 6))
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = tag
	tag.Parent = host
	local unbind = bind(function()
		local now = Theme.tokens()
		tag.BackgroundColor3 = now.tagBg
		tag.TextColor3 = now.tagInk
	end)

	local conns: { RBXScriptConnection } = {}
	local token = 0
	local held = false

	local function hide()
		token += 1
		tag.Visible = false
	end
	local function show(button: GuiButton, name: string)
		tag.Text = name
		local hostPos, hostSize = host.AbsolutePosition, host.AbsoluteSize
		local x = button.AbsolutePosition.X - hostPos.X + button.AbsoluteSize.X / 2
		local top = button.AbsolutePosition.Y - hostPos.Y
		-- the tag sits above the button, or over its top edge when there is no room above
		local above = top - TAG_GAP >= TAG_H
		tag.AnchorPoint = Vector2.new(0.5, if above then 1 else 0)
		tag.Position = UDim2.fromOffset(math.clamp(x, 0, hostSize.X), if above then top - TAG_GAP else top + TAG_GAP)
		tag.Visible = true
	end

	local self: NameTags
	self = {
		attach = function(button: GuiButton, name: string)
			table.insert(
				conns,
				button.MouseEnter:Connect(function()
					if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
						show(button, name)
					end
				end)
			)
			table.insert(
				conns,
				button.MouseLeave:Connect(function()
					if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
						hide()
					end
				end)
			)
			table.insert(
				conns,
				button.InputBegan:Connect(function(input: InputObject)
					if input.UserInputType ~= Enum.UserInputType.Touch then
						return
					end
					token += 1
					local mine = token
					held = false
					local startPos = button.AbsolutePosition
					task.delay(OptionNames.HOLD_SECONDS, function()
						if token ~= mine or not button.Parent then
							return
						end
						if (button.AbsolutePosition - startPos).Magnitude > 4 then
							return
						end
						held = true
						show(button, name)
					end)
				end)
			)
			table.insert(
				conns,
				button.InputEnded:Connect(function(input: InputObject)
					if input.UserInputType == Enum.UserInputType.Touch then
						hide()
					end
				end)
			)
		end,
		consumed = function(): boolean
			if held then
				held = false
				return true
			end
			return false
		end,
		destroy = function()
			token += 1
			for _, c in conns do
				c:Disconnect()
			end
			table.clear(conns)
			unbind()
			tag.Visible = false
			tag:Destroy()
		end,
	}
	return self
end

-- Colour dots ------------------------------------------------------------------------------

export type DotsOpts = {
	parent: Instance,
	name: string,
	order: number?,
	colors: { Color3 },
	selected: number,
	hit: number, -- side of the square hit area in pixels
	disc: number, -- the drawn disc as a fraction of the hit area
	ring: number, -- selection ring thickness
	gap: number, -- list padding, negative overlaps the hit areas
	bind: (fn: () -> ()) -> () -> (),
	onSelect: (index: number) -> (),
}

export type Dots = {
	root: Frame,
	set: (index: number) -> (),
	destroy: () -> (),
}

function Parts.dots(opts: DotsOpts): Dots
	local root = Instance.new("Frame")
	root.Name = opts.name
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.LayoutOrder = opts.order or 0
	root.AutomaticSize = Enum.AutomaticSize.XY
	root.Size = UDim2.fromOffset(0, 0)
	local rowList = Instance.new("UIListLayout")
	rowList.FillDirection = Enum.FillDirection.Horizontal
	rowList.SortOrder = Enum.SortOrder.LayoutOrder
	rowList.Padding = UDim.new(0, opts.gap)
	rowList.Parent = root

	local conns: { RBXScriptConnection } = {}
	local unbinds: { () -> () } = {}
	local rings: { UIStroke } = {}
	local function set(index: number)
		for i, ring in rings do
			ring.Enabled = i == index
		end
	end
	for i, color in opts.colors do
		local dot = Instance.new("TextButton")
		dot.Name = "Dot" .. i
		dot.Text = ""
		dot.AutoButtonColor = false
		dot.BackgroundTransparency = 1
		dot.LayoutOrder = i
		dot.Size = UDim2.fromOffset(opts.hit, opts.hit)
		local disc = Instance.new("Frame")
		disc.AnchorPoint = Vector2.new(0.5, 0.5)
		disc.Position = UDim2.fromScale(0.5, 0.5)
		disc.Size = UDim2.fromScale(opts.disc, opts.disc)
		disc.BorderSizePixel = 0
		disc.BackgroundColor3 = color
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = disc
		local ring = Instance.new("UIStroke")
		ring.Thickness = opts.ring
		ring.Enabled = i == opts.selected
		ring.Parent = disc
		table.insert(
			unbinds,
			opts.bind(function()
				ring.Color = Theme.tokens().secondaryIcon
			end)
		)
		rings[i] = ring
		disc.Parent = dot
		dot.Parent = root
		table.insert(
			conns,
			dot.Activated:Connect(function()
				set(i)
				opts.onSelect(i)
			end)
		)
	end
	root.Parent = opts.parent

	return {
		root = root,
		set = set,
		destroy = function()
			for _, c in conns do
				c:Disconnect()
			end
			table.clear(conns)
			for _, unbind in unbinds do
				unbind()
			end
			table.clear(unbinds)
			root:Destroy()
		end,
	}
end

return Parts
