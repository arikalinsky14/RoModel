--!strict
-- Phase 1 HUD. Plain Instances built in code. Landscape layout, everything on the safe-area
-- edges (sizes and margins in shared/ui/HudLayout):
--   top left: undo, redo (the React gear follows); bottom left: catalog button, then the React
--   tool belt; the catalog drawer opens from the left edge above the belt;
--   bottom right: action cluster (rotate or compare, X, Confirm).
-- The timer and budget (top) belong to the React top bar. No text except swatch names, prices
-- and key caps. There are no on-screen nudge arrows; the arrow keys still nudge.
-- The selected-target belt (Move, Rotate, ladder, Remove) is the React ToolBelt; the Hud only
-- fires onMove, onRotate and onRemove for it and owns the action cluster.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Assembler = require(ReplicatedStorage.Shared.furniture.Assembler)
local Budget = require(ReplicatedStorage.Shared.reno.Budget)
local Catalog = require(ReplicatedStorage.Shared.furniture.Catalog)
local CatalogTabs = require(ReplicatedStorage.Shared.ui.CatalogTabs)
local Types = require(ReplicatedStorage.Shared.Types)
local HudLayout = require(ReplicatedStorage.Shared.ui.HudLayout)
local SafeEdges = require(ReplicatedStorage.Shared.ui.SafeEdges)
local Edges = require("./Edges")
local Money = require(ReplicatedStorage.Shared.ui.Money)
local Viewport = require(ReplicatedStorage.Shared.ui.Viewport)
local InputActions = require("../input/InputActions")
local GuiHit = require("./GuiHit")
local Icons = require("./Icons")
local LadderModel = require(ReplicatedStorage.Shared.ui.LadderModel)
local Shake = require("./Shake")
local Theme = require("./Theme")

-- "wall" is the wall tool (tool or a selected wall); "drawing" is a ghost wall or doorway with Confirm
export type Mode = "idle" | "placing" | "selected" | "previewing" | "wall" | "drawing"
export type Signal<T...> = {
	connect: ((T...) -> ()) -> () -> (),
	fire: (T...) -> (),
}

export type Hud = {
	gui: ScreenGui,
	onCatalogPick: Signal<string, number, number?>,
	-- the Wall card of the structure tab: arm wall drawing
	onWallPick: Signal<>,
	-- fire when the catalog drawer goes from closed to open, and from open to closed
	onDrawerOpened: Signal<>,
	onDrawerClosed: Signal<>,
	onConfirm: Signal<>,
	onCancel: Signal<>,
	-- "tap" fires on release of a short press. "hold" fires repeatedly while held past the delay.
	onRotate: Signal<string>,
	onUndo: Signal<>,
	onRedo: Signal<>,
	onMove: Signal<>,
	onRemove: Signal<>,
	-- true while the compare button is held (show the before state), false on release
	onCompare: Signal<boolean>,
	setMode: (self: Hud, mode: Mode) -> (),
	setCanUndo: (self: Hud, b: boolean) -> (),
	setCanRedo: (self: Hud, b: boolean) -> (),
	setBlocked: (self: Hud, b: boolean) -> (),
	-- A locked house hides the catalog toggle and closes the drawer, whatever the mode.
	setLocked: (self: Hud, b: boolean) -> (),
	-- Shows or hides the whole HUD (it shows only in the renovate phase). Hiding closes the
	-- catalog drawer and stops any pulse.
	setVisible: (self: Hud, b: boolean) -> (),
	-- True when (x, y) in input pixels is over a visible, drawn HUD object.
	isOver: (self: Hud, x: number, y: number) -> boolean,
	-- Control names: catalog, confirm, cancel, rotate, compare, undo, redo.
	pulse: (self: Hud, control: string) -> (),
	stopPulse: (self: Hud) -> (),
	-- Wiggles every button of a control (a refused confirm) and opens the catalog drawer.
	shake: (self: Hud, control: string) -> (),
	-- Where the drawer gets the category of the room in view each time it opens (nil: keep the last tab).
	setFocusCategory: (self: Hud, fn: () -> Types.Category?) -> (),
	openCatalog: (self: Hud) -> (),
	closeCatalog: (self: Hud) -> (),
	destroy: (self: Hud) -> (),
}

local HOLD_DELAY = 0.4
local HOLD_REPEAT = 0.2

local KEYCAP_SMALL, KEYCAP_BIG = 10, 12

local function newSignal<T...>(): Signal<T...>
	local fns: { (T...) -> () } = {}
	local function connect(fn: (T...) -> ()): () -> ()
		table.insert(fns, fn)
		return function()
			local i = table.find(fns, fn)
			if i then
				table.remove(fns, i)
			end
		end
	end
	local function fire(...: T...)
		for _, fn in table.clone(fns) do
			fn(...)
		end
	end
	return { connect = connect, fire = fire }
end

-- Small follows the camera viewport height, the same cut every React bar uses.
local function smallNow(): boolean
	local cam = workspace.CurrentCamera
	return Viewport.isSmall(if cam then cam.ViewportSize.Y else 720)
end

local function corner(parent: Instance)
	local c = Instance.new("UICorner")
	c.CornerRadius = Theme.cornerRadius
	c.Parent = parent
end

local function frame(name: string, parent: Instance): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function list(parent: Instance, horizontal: boolean, padding: number): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, padding)
	l.Parent = parent
	return l
end

type ButtonOpts = {
	accent: boolean?,
	iconColor: Color3?,
	kind: string?,
	key: string?,
	order: number?,
	round: boolean?,
	capBelow: boolean?,
}

type Button = {
	root: TextButton,
	face: CanvasGroup,
	size: UISizeConstraint,
	kind: string, -- "normal" or "confirm"
}

local function Hud_new(): Hud
	local small = smallNow()
	local cleanups: { () -> () } = {}
	-- Paint functions, run once at build and again after every theme change.
	local repaints: { () -> () } = {}
	local function bind(fn: () -> ())
		fn()
		table.insert(repaints, fn)
	end
	local buttons: { Button } = {}
	local controls: { [string]: { Button } } = {}
	local keycaps: { { frame: Frame, label: TextLabel? } } = {}
	local gaps: { UIListLayout } = {}
	local rotateStops: { () -> () } = {}

	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	-- No Roblox insets: relayout places everything from the true screen edges (ui/Edges).
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local self: Hud = {
		gui = gui,
		onCatalogPick = newSignal(),
		onWallPick = newSignal(),
		onDrawerOpened = newSignal(),
		onDrawerClosed = newSignal(),
		onConfirm = newSignal(),
		onCancel = newSignal(),
		onRotate = newSignal(),
		onUndo = newSignal(),
		onRedo = newSignal(),
		onMove = newSignal(),
		onRemove = newSignal(),
		onCompare = newSignal(),
	} :: any

	-- Key caps -------------------------------------------------------------------------

	-- spec is text, or the name of an arrow icon ("arrowUp" ...).
	local function addKeycap(button: Button, spec: string, below: boolean?)
		local tk = Theme.tokens()
		local cap = Instance.new("Frame")
		cap.Name = "KeyCap"
		-- hangs off the bottom right corner, or under the button for a row of neighbours
		cap.AnchorPoint = if below then Vector2.new(0.5, 0) else Vector2.new(1, 1)
		cap.Position = if below then UDim2.new(0.5, 0, 1, 2) else UDim2.fromScale(1.05, 1.05)
		cap.AutomaticSize = Enum.AutomaticSize.XY
		cap.Size = UDim2.fromOffset(0, 0)
		cap.BackgroundColor3 = tk.track
		cap.BackgroundTransparency = tk.trackTransparency
		cap.ZIndex = 5
		corner(cap)
		local stroke = Instance.new("UIStroke")
		stroke.Color = tk.ink
		stroke.Thickness = 1
		stroke.Parent = cap
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 4)
		pad.PaddingRight = UDim.new(0, 4)
		pad.PaddingTop = UDim.new(0, 1)
		pad.PaddingBottom = UDim.new(0, 1)
		pad.Parent = cap
		local entry: { frame: Frame, label: TextLabel? } = { frame = cap, label = nil }
		local iconFn = (Icons :: any)[spec]
		if type(iconFn) == "function" then
			local holder = frame("Glyph", cap)
			holder.Size = UDim2.fromOffset(12, 12)
			bind(function()
				holder:ClearAllChildren()
				local icon = (iconFn :: (Color3?) -> Frame)(Theme.tokens().ink)
				icon.Parent = holder
			end)
		else
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.AutomaticSize = Enum.AutomaticSize.XY
			label.Size = UDim2.fromOffset(0, 0)
			label.FontFace = Theme.fontMedium
			label.Text = spec
			label.TextSize = if small then KEYCAP_SMALL else KEYCAP_BIG
			local limit = Instance.new("UITextSizeConstraint")
			limit.MinTextSize = 9
			limit.MaxTextSize = 16
			limit.Parent = label
			label.Parent = cap
			entry.label = label
		end
		bind(function()
			local now = Theme.tokens()
			cap.BackgroundColor3 = now.track
			cap.BackgroundTransparency = now.trackTransparency
			stroke.Color = now.ink
			if entry.label then
				entry.label.TextColor3 = now.ink
			end
		end)
		cap.Visible = InputActions.preferred() == "KeyboardAndMouse"
		cap.Parent = button.root
		table.insert(keycaps, entry)
	end

	-- Buttons --------------------------------------------------------------------------

	local function addButton(name: string, parent: Instance, iconFn: (Color3?) -> Frame, opts: ButtonOpts?): Button
		local o: ButtonOpts = opts or {}
		local kind = o.kind or "normal"
		local rootBtn = Instance.new("TextButton")
		rootBtn.Name = name
		rootBtn.Text = ""
		rootBtn.AutoButtonColor = false
		rootBtn.BackgroundTransparency = 1
		rootBtn.BorderSizePixel = 0
		rootBtn.LayoutOrder = o.order or 0
		local constraint = Instance.new("UISizeConstraint")
		constraint.MinSize = Vector2.new(Theme.minTouch, Theme.minTouch)
		constraint.Parent = rootBtn

		local face = Instance.new("CanvasGroup")
		face.Name = "Face"
		face.Size = UDim2.fromScale(1, 1)
		face.BorderSizePixel = 0
		corner(face)
		if o.round then
			(face:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(0.5, 0)
		end
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Parent = face
		local iconHolder = frame("IconHolder", face)
		iconHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		iconHolder.Position = UDim2.fromScale(0.5, 0.5)
		iconHolder.Size = UDim2.fromScale(0.6, 0.6)
		bind(function()
			local now = Theme.tokens()
			face.BackgroundColor3 = if o.accent then now.accent else now.panel
			face.BackgroundTransparency = if o.accent then 0 else now.panelTransparency
			stroke.Color = now.stroke
			stroke.Transparency = now.strokeTransparency
			iconHolder:ClearAllChildren()
			local iconColor = o.iconColor or (if o.accent then now.accentInk else now.ink)
			iconFn(iconColor).Parent = iconHolder
		end)
		face.Parent = rootBtn

		local button: Button = { root = rootBtn, face = face, size = constraint, kind = kind }
		table.insert(buttons, button)
		controls[name] = controls[name] or {}
		table.insert(controls[name], button)
		if o.key then
			addKeycap(button, o.key, o.capBelow)
		end
		rootBtn.Parent = parent
		return button
	end

	local function setEnabled(button: Button, enabled: boolean)
		button.face.GroupTransparency = if enabled then 0 else 0.6
		button.root.Interactable = enabled
	end

	local function onClick(button: Button, fn: () -> ())
		local conn = button.root.Activated:Connect(function()
			fn()
		end)
		table.insert(cleanups, function()
			conn:Disconnect()
		end)
	end

	-- Short press: "tap" through Activated, which fires only when released inside the button.
	-- Held past HOLD_DELAY: "hold" repeats until release, hide or a mode change; no tap then.
	local function bindRotate(button: Button)
		local token = 0
		local held = false
		local function isVisible(): boolean
			local parent = button.root.Parent
			return button.root.Visible and parent ~= nil and parent:IsA("GuiObject") and parent.Visible
		end
		local function stop()
			token += 1
		end
		table.insert(rotateStops, stop)
		local conn1 = button.root.InputBegan:Connect(function(input: InputObject)
			if
				input.UserInputType ~= Enum.UserInputType.Touch
				and input.UserInputType ~= Enum.UserInputType.MouseButton1
			then
				return
			end
			token += 1
			local mine = token
			held = false
			task.delay(HOLD_DELAY, function()
				while token == mine and isVisible() do
					held = true
					self.onRotate.fire("hold")
					task.wait(HOLD_REPEAT)
				end
			end)
		end)
		local conn2 = button.root.InputEnded:Connect(function(input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			then
				stop()
			end
		end)
		local conn3 = button.root.Activated:Connect(function()
			if not held then
				self.onRotate.fire("tap")
			end
			held = false
		end)
		table.insert(cleanups, function()
			stop()
			conn1:Disconnect()
			conn2:Disconnect()
			conn3:Disconnect()
		end)
	end

	-- Containers -----------------------------------------------------------------------

	-- Catalog button, bottom left. The React tool belt starts after it.
	local toggle = addButton("catalog", gui, Icons.catalog, {})
	toggle.root.AnchorPoint = Vector2.new(0, 1)

	-- Action cluster, bottom right: rotate (or compare), X, then Confirm, the one large button.
	local cluster = frame("Commit", gui)
	cluster.AnchorPoint = Vector2.new(1, 1)
	cluster.AutomaticSize = Enum.AutomaticSize.XY
	cluster.Size = UDim2.fromOffset(0, 0)
	local clusterList = list(cluster, true, 8)
	clusterList.VerticalAlignment = Enum.VerticalAlignment.Bottom
	table.insert(gaps, clusterList)
	local rotateBtn = addButton("rotate", cluster, Icons.rotate, { order = 1, key = "R", round = true })
	local compareBtn = addButton("compare", cluster, Icons.revert, { order = 2 })
	local cancelBtn = addButton("cancel", cluster, Icons.cross, { order = 3, key = "Bksp" })
	local confirmBtn =
		addButton("confirm", cluster, Icons.check, { order = 4, accent = true, kind = "confirm", key = "Enter" })

	-- Undo and redo, top left; the React gear follows them.
	local history = frame("History", gui)
	history.AutomaticSize = Enum.AutomaticSize.XY
	history.Size = UDim2.fromOffset(0, 0)
	table.insert(gaps, list(history, true, 8))
	local undoBtn = addButton("undo", history, Icons.undo, { order = 1, key = "Ctrl Z", capBelow = true })
	local redoBtn = addButton("redo", history, Icons.redo, { order = 2, key = "Ctrl Y", capBelow = true })

	-- Confirm glow: a soft accent ring that breathes while a placement waits for a decision.
	local glow = Instance.new("Frame")
	glow.Name = "ConfirmGlow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.new(1, 8, 1, 8)
	glow.BackgroundTransparency = 1
	glow.ZIndex = 0
	glow.Visible = false
	corner(glow)
	local glowStroke = Instance.new("UIStroke")
	glowStroke.Thickness = 4
	glowStroke.Transparency = 0.8
	glowStroke.Parent = glow
	bind(function()
		glowStroke.Color = Theme.tokens().accent
	end)
	glow.Parent = confirmBtn.root
	local glowTween = TweenService:Create(
		glowStroke,
		TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Transparency = 0.2 }
	)
	table.insert(cleanups, function()
		glowTween:Cancel()
		glowTween:Destroy()
	end)
	local glowWanted, glowBlocked = false, false
	local function updateGlow()
		local on = glowWanted and not glowBlocked
		glow.Visible = on
		if on then
			glowTween:Play()
		else
			glowTween:Cancel()
			glowStroke.Transparency = 0.8
		end
	end

	-- Drawer ---------------------------------------------------------------------------

	local drawer = Instance.new("Frame")
	drawer.Name = "Drawer"
	-- Opens from the left edge, above the belt and under the undo row (sized in relayout).
	drawer.AnchorPoint = Vector2.new(0, 1)
	drawer.Visible = false
	bind(function()
		local now = Theme.tokens()
		drawer.BackgroundColor3 = now.panel
		drawer.BackgroundTransparency = now.panelTransparency
	end)
	corner(drawer)
	local drawerLimit = Instance.new("UISizeConstraint")
	-- The 170 floor is dropped on Small (see relayout) so the drawer never exceeds 30% of the width.
	drawerLimit.MinSize = Vector2.new(170, 0)
	drawerLimit.MaxSize = Vector2.new(340, math.huge)
	drawerLimit.Parent = drawer
	local drawerPad = Instance.new("UIPadding")
	drawerPad.PaddingLeft = UDim.new(0, 8)
	drawerPad.PaddingRight = UDim.new(0, 8)
	drawerPad.PaddingTop = UDim.new(0, 8)
	drawerPad.PaddingBottom = UDim.new(0, 8)
	drawerPad.Parent = drawer
	-- Icon-only category tabs across the top, one per category with a sold item.
	local TAB_ROW = Theme.minTouch
	local tabRow = Instance.new("ScrollingFrame")
	tabRow.Name = "Tabs"
	tabRow.BackgroundTransparency = 1
	tabRow.BorderSizePixel = 0
	tabRow.Size = UDim2.new(1, 0, 0, TAB_ROW)
	tabRow.ScrollBarThickness = 0
	tabRow.ScrollingDirection = Enum.ScrollingDirection.X
	tabRow.AutomaticCanvasSize = Enum.AutomaticSize.X
	tabRow.CanvasSize = UDim2.fromOffset(0, 0)
	list(tabRow, true, 4)
	tabRow.Parent = drawer
	local tabCats = CatalogTabs.tabs(Catalog.items)
	local tabButtons: { [string]: TextButton } = {}
	local selectedTab: string? = nil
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
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Items"

	scroll.Position = UDim2.fromOffset(0, TAB_ROW + 6)
	scroll.Size = UDim2.new(1, 0, 1, -(TAB_ROW + 6))
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	list(scroll, false, 10)
	scroll.Parent = drawer
	drawer.Parent = gui

	type Thumb = { viewport: ViewportFrame, camera: Camera, model: Model? }
	local thumbs: { [string]: Thumb } = {}
	local chosen: { [string]: number } = {}
	local chosenTop: { [string]: number } = {}
	local picks: { TextButton } = {}

	-- Pick height is an offset (scale inside an AutomaticSize card collapses to 0):
	-- card content width (scroll width, scrollbar, 12px card padding) over 1.4.
	-- Cards with a counter top row use a flatter picture, so both dot rows sit inside a phone-height list.
	local function pickHeight(flat: boolean?): number
		local w = scroll.AbsoluteSize.X - scroll.ScrollBarThickness - 12
		return math.max(math.floor(w / (if flat == true then 2.6 else 1.4)), 60)
	end
	local function resizePicks()
		for _, p in picks do
			p.Size = UDim2.new(1, 0, 0, pickHeight(p:GetAttribute("Flat") == true))
		end
	end
	local scrollSizeConn = scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizePicks)
	table.insert(cleanups, function()
		scrollSizeConn:Disconnect()
	end)

	local function renderThumb(itemId: string, swatchIndex: number, topIndex: number?)
		local thumb = thumbs[itemId]
		if thumb == nil then
			return
		end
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

	local CEILING_ROW = 1000
	local focusCategory: (() -> Types.Category?)? = nil
	local builtCats: { [string]: boolean } = {}
	local cardsByCat: { [string]: { Frame } } = {}
	local setDrawerOpen: (boolean) -> ()

	local function buildCategory(cat: string)
		if builtCats[cat] then
			return
		end
		builtCats[cat] = true
		local made: { Frame } = {}
		cardsByCat[cat] = made
		do
			if cat == CatalogTabs.STRUCTURE then
				-- the Wall card: arms wall drawing, same press and drag as the old wall tool
				local card = Instance.new("Frame")
				card.Name = "Wall"
				card.LayoutOrder = 0
				card.AutomaticSize = Enum.AutomaticSize.Y
				card.Size = UDim2.fromScale(1, 0)
				corner(card)
				local cardPad = Instance.new("UIPadding")
				cardPad.PaddingLeft = UDim.new(0, 6)
				cardPad.PaddingRight = UDim.new(0, 6)
				cardPad.PaddingTop = UDim.new(0, 6)
				cardPad.PaddingBottom = UDim.new(0, 6)
				cardPad.Parent = card
				local cardList = list(card, false, 4)
				cardList.HorizontalAlignment = Enum.HorizontalAlignment.Center
				local pick = Instance.new("TextButton")
				pick.Name = "Pick"
				pick.Text = ""
				pick.AutoButtonColor = false
				pick.LayoutOrder = 1
				pick:SetAttribute("Flat", false)
				pick.Size = UDim2.new(1, 0, 0, pickHeight(false))
				table.insert(picks, pick)
				pick.BorderSizePixel = 0
				corner(pick)
				pick.Parent = card
				local nameLabel = Instance.new("TextLabel")
				nameLabel.Name = "SwatchName"
				nameLabel.LayoutOrder = 2
				nameLabel.BackgroundTransparency = 1
				nameLabel.Size = UDim2.new(1, 0, 0, 18)
				nameLabel.FontFace = Theme.fontMedium
				nameLabel.TextSize = 14
				nameLabel.Text = "Wall"
				local nameLimit = Instance.new("UITextSizeConstraint")
				nameLimit.MinTextSize = 10
				nameLimit.MaxTextSize = 18
				nameLimit.Parent = nameLabel
				nameLabel.Parent = card
				bind(function()
					local now = Theme.tokens()
					card.BackgroundColor3 = now.track
					card.BackgroundTransparency = now.trackTransparency
					pick.BackgroundColor3 = now.panel
					pick.BackgroundTransparency = now.panelTransparency
					nameLabel.TextColor3 = now.ink
					local old = pick:FindFirstChild("Icon")
					if old then
						old:Destroy()
					end
					local icon = Icons.wallTool(now.ink)
					icon.AnchorPoint = Vector2.new(0.5, 0.5)
					icon.Position = UDim2.fromScale(0.5, 0.5)
					icon.Size = UDim2.fromScale(0.5, 0.5)
					icon.Parent = pick
				end)
				local pc = pick.Activated:Connect(function()
					self.onWallPick.fire()
					setDrawerOpen(false)
				end)
				table.insert(cleanups, function()
					pc:Disconnect()
				end)
				card.Parent = scroll
				table.insert(made, card)
			end
			if cat == "light" then
				-- the Ceiling row: a divider with the ceiling icon heads the ceiling fixtures, which
				-- sort after the lamps (their cards use LayoutOrder CEILING_ROW + index)
				local hasCeiling = false
				for _, item in Catalog.items do
					if item.dated ~= true and item.category == "light" and item.mount == "ceiling" then
						hasCeiling = true
					end
				end
				if hasCeiling then
					local rowHead = Instance.new("Frame")
					rowHead.Name = "CeilingRow"
					rowHead.LayoutOrder = CEILING_ROW
					rowHead.Size = UDim2.new(1, 0, 0, Theme.minTouch)
					rowHead.BorderSizePixel = 0
					corner(rowHead)
					bind(function()
						local now = Theme.tokens()
						rowHead.BackgroundColor3 = now.track
						rowHead.BackgroundTransparency = now.trackTransparency
						local old = rowHead:FindFirstChild("Icon")
						if old then
							old:Destroy()
						end
						local icon = Icons.ceiling(now.ink)
						icon.AnchorPoint = Vector2.new(0.5, 0.5)
						icon.Position = UDim2.fromScale(0.5, 0.5)
						icon.Size = UDim2.fromOffset(28, 28)
						icon.Parent = rowHead
					end)
					rowHead.Parent = scroll
					table.insert(made, rowHead)
				end
			end
			for index, item in Catalog.items do
				if item.dated == true or CatalogTabs.tabOf(item.category) ~= cat then
					continue
				end
				chosen[item.id] = 1
				if item.topSwatches ~= nil then
					chosenTop[item.id] = 1
				end
				local card = Instance.new("Frame")
				card.Name = item.id
				card.LayoutOrder = index + (if item.mount == "ceiling" then CEILING_ROW else 0)
				card.AutomaticSize = Enum.AutomaticSize.Y
				card.Size = UDim2.fromScale(1, 0)
				corner(card)
				local cardPad = Instance.new("UIPadding")
				cardPad.PaddingLeft = UDim.new(0, 6)
				cardPad.PaddingRight = UDim.new(0, 6)
				cardPad.PaddingTop = UDim.new(0, 6)
				cardPad.PaddingBottom = UDim.new(0, 6)
				cardPad.Parent = card
				local cardList = list(card, false, 4)
				cardList.HorizontalAlignment = Enum.HorizontalAlignment.Center

				local pick = Instance.new("TextButton")
				pick.Name = "Pick"
				pick.Text = ""
				pick.AutoButtonColor = false
				pick.LayoutOrder = 1
				pick:SetAttribute("Flat", item.topSwatches ~= nil)
				pick.Size = UDim2.new(1, 0, 0, pickHeight(item.topSwatches ~= nil))
				table.insert(picks, pick)
				pick.BorderSizePixel = 0
				corner(pick)
				local viewport = Instance.new("ViewportFrame")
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
				viewport.Parent = pick
				pick.Parent = card
				thumbs[item.id] = { viewport = viewport, camera = camera, model = nil }

				local nameLabel = Instance.new("TextLabel")
				nameLabel.Name = "SwatchName"
				nameLabel.LayoutOrder = 2
				nameLabel.BackgroundTransparency = 1
				nameLabel.Size = UDim2.new(1, 0, 0, 18)
				nameLabel.FontFace = Theme.fontMedium
				nameLabel.TextSize = 14
				nameLabel.Text = item.swatches[1].name
				local nameLimit = Instance.new("UITextSizeConstraint")
				nameLimit.MinTextSize = 10
				nameLimit.MaxTextSize = 18
				nameLimit.Parent = nameLabel
				nameLabel.Parent = card

				local priceLabel = Instance.new("TextLabel")
				priceLabel.Name = "Price"
				priceLabel.LayoutOrder = 5
				priceLabel.BackgroundTransparency = 1
				priceLabel.Size = UDim2.new(1, 0, 0, 18)
				priceLabel.FontFace = Theme.fontMedium
				priceLabel.TextSize = 14
				priceLabel.Text = Money.format(Budget.itemPrice(item.id))
				local priceLimit = Instance.new("UITextSizeConstraint")
				priceLimit.MinTextSize = 10
				priceLimit.MaxTextSize = 18
				priceLimit.Parent = priceLabel
				priceLabel.Parent = card
				bind(function()
					local now = Theme.tokens()
					card.BackgroundColor3 = now.track
					card.BackgroundTransparency = now.trackTransparency
					pick.BackgroundColor3 = now.panel
					pick.BackgroundTransparency = now.panelTransparency
					nameLabel.TextColor3 = now.ink
					priceLabel.TextColor3 = now.ink
				end)

				local dots = frame("Swatches", card)
				dots.LayoutOrder = 3
				dots.AutomaticSize = Enum.AutomaticSize.XY
				dots.Size = UDim2.fromOffset(0, 0)
				local dotList = list(dots, true, 4)
				dotList.HorizontalAlignment = Enum.HorizontalAlignment.Center
				local dotStrokes: { UIStroke } = {}
				for si, swatch in item.swatches do
					local dot = Instance.new("TextButton")
					dot.Name = "Dot" .. si
					dot.Text = ""
					dot.AutoButtonColor = false
					dot.BackgroundTransparency = 1
					dot.LayoutOrder = si
					dot.Size = UDim2.fromOffset(Theme.minTouch, Theme.minTouch)
					local dotLimit = Instance.new("UISizeConstraint")
					dotLimit.MinSize = Vector2.new(Theme.minTouch, Theme.minTouch)
					dotLimit.Parent = dot
					local disc = Instance.new("Frame")
					disc.AnchorPoint = Vector2.new(0.5, 0.5)
					disc.Position = UDim2.fromScale(0.5, 0.5)
					disc.Size = UDim2.fromScale(0.6, 0.6)
					disc.BorderSizePixel = 0
					local fin = swatch.finishes
					local shown = fin.paint or fin.wood or fin.metal or fin.stone or fin.steel
					disc.BackgroundColor3 = Color3.fromHex(if shown then shown.color else "#B0B0B0")
					local round = Instance.new("UICorner")
					round.CornerRadius = UDim.new(0.5, 0)
					round.Parent = disc
					local ring = Instance.new("UIStroke")
					ring.Thickness = 3
					ring.Enabled = si == 1
					ring.Parent = disc
					bind(function()
						ring.Color = Theme.tokens().secondaryIcon
					end)
					dotStrokes[si] = ring
					disc.Parent = dot
					dot.Parent = dots
					local c = dot.Activated:Connect(function()
						chosen[item.id] = si
						for i, s in dotStrokes do
							s.Enabled = i == si
						end
						nameLabel.Text = swatch.name
						renderThumb(item.id, si, chosenTop[item.id])
					end)
					table.insert(cleanups, function()
						c:Disconnect()
					end)
				end
				-- Second, smaller row: counter top finishes. Discs are drawn small, hit areas stay 44 px.
				local topSwatches = item.topSwatches
				if topSwatches ~= nil then
					local topDots = frame("TopSwatches", card)
					topDots.LayoutOrder = 4
					topDots.AutomaticSize = Enum.AutomaticSize.XY
					topDots.Size = UDim2.fromOffset(0, 0)
					-- Four 44 px hit areas overlap by 8 px so the row fits a 184 px phone card (4 * 44 - 24 = 152).
					local topList = list(topDots, true, -8)
					topList.HorizontalAlignment = Enum.HorizontalAlignment.Center
					local topStrokes: { UIStroke } = {}
					for ti, top in topSwatches do
						local dot = Instance.new("TextButton")
						dot.Name = "TopDot" .. ti
						dot.Text = ""
						dot.AutoButtonColor = false
						dot.BackgroundTransparency = 1
						dot.LayoutOrder = ti
						dot.Size = UDim2.fromOffset(Theme.minTouch, Theme.minTouch)
						local dotLimit = Instance.new("UISizeConstraint")
						dotLimit.MinSize = Vector2.new(Theme.minTouch, Theme.minTouch)
						dotLimit.Parent = dot
						local disc = Instance.new("Frame")
						disc.AnchorPoint = Vector2.new(0.5, 0.5)
						disc.Position = UDim2.fromScale(0.5, 0.5)
						disc.Size = UDim2.fromScale(0.42, 0.42)
						disc.BorderSizePixel = 0
						disc.BackgroundColor3 = Color3.fromHex(top.finishes.stone.color)
						local round = Instance.new("UICorner")
						round.CornerRadius = UDim.new(0.5, 0)
						round.Parent = disc
						local ring = Instance.new("UIStroke")
						ring.Thickness = 2
						ring.Enabled = ti == 1
						ring.Parent = disc
						bind(function()
							ring.Color = Theme.tokens().secondaryIcon
						end)
						topStrokes[ti] = ring
						disc.Parent = dot
						dot.Parent = topDots
						local tc = dot.Activated:Connect(function()
							chosenTop[item.id] = ti
							for i, st in topStrokes do
								st.Enabled = i == ti
							end
							renderThumb(item.id, chosen[item.id], ti)
						end)
						table.insert(cleanups, function()
							tc:Disconnect()
						end)
					end
				end
				local pc = pick.Activated:Connect(function()
					-- pick first: a close handler must not clear state the pick still needs
					self.onCatalogPick.fire(item.id, chosen[item.id], chosenTop[item.id])
					setDrawerOpen(false)
				end)
				table.insert(cleanups, function()
					pc:Disconnect()
				end)
				card.Parent = scroll
				table.insert(made, card)
				renderThumb(item.id, 1, chosenTop[item.id])
			end
		end
	end

	local function selectTab(cat: string)
		local prev = selectedTab
		selectedTab = cat
		local built, buildErr = pcall(buildCategory, cat)
		if not built then
			warn("Hud: catalog tab " .. cat .. " failed to build: " .. tostring(buildErr))
		end
		for c, cards in cardsByCat do
			for _, card in cards do
				card.Visible = c == cat
			end
		end
		for tabCat in tabButtons do
			paintTab(tabCat)
		end
		if prev ~= cat then
			scroll.CanvasPosition = Vector2.zero
		end
		local btn = tabButtons[cat]
		if btn then
			tabRow.CanvasPosition = Vector2.new(math.max(btn.AbsolutePosition.X - tabRow.AbsolutePosition.X, 0), 0)
		end
	end
	for i, cat in tabCats do
		local btn = Instance.new("TextButton")
		btn.Name = "Tab_" .. cat
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.BorderSizePixel = 0
		btn.LayoutOrder = i
		btn.Size = UDim2.fromOffset(Theme.minTouch, Theme.minTouch)
		corner(btn)
		btn.Parent = tabRow
		tabButtons[cat] = btn
		local c = btn.Activated:Connect(function()
			selectTab(cat)
		end)
		table.insert(cleanups, function()
			c:Disconnect()
		end)
	end
	bind(function()
		for cat in tabButtons do
			paintTab(cat)
		end
	end)

	setDrawerOpen = function(open: boolean)
		local wasOpen = drawer.Visible
		drawer.Visible = open
		if open and not wasOpen then
			self.onDrawerOpened.fire()
		elseif wasOpen and not open then
			self.onDrawerClosed.fire()
		end
		if open and not wasOpen then
			local cat = CatalogTabs.defaultTab(tabCats, if focusCategory then focusCategory() else nil, selectedTab)
			if cat ~= nil then
				selectTab(cat)
			end
		end
	end

	-- Name tag right of the catalog button for about a second, same look as the belt tag.
	local tagLabel = Instance.new("TextLabel")
	tagLabel.Name = "NameTag"
	tagLabel.AnchorPoint = Vector2.new(0, 0.5)
	tagLabel.Position = UDim2.new(1, 6, 0.5, 0)
	tagLabel.Size = UDim2.fromOffset(0, 22)
	tagLabel.AutomaticSize = Enum.AutomaticSize.X
	tagLabel.BorderSizePixel = 0
	tagLabel.FontFace = Theme.fontBold
	tagLabel.Text = LadderModel.toolName("catalog") or ""
	tagLabel.TextSize = 14
	tagLabel.ZIndex = 5
	tagLabel.Visible = false
	corner(tagLabel)
	local tagPad = Instance.new("UIPadding")
	tagPad.PaddingLeft = UDim.new(0, 8)
	tagPad.PaddingRight = UDim.new(0, 8)
	tagPad.Parent = tagLabel
	bind(function()
		local now = Theme.tokens()
		tagLabel.BackgroundColor3 = now.tagBg
		tagLabel.TextColor3 = now.tagInk
	end)
	tagLabel.Parent = toggle.root
	local tagToken = 0
	table.insert(cleanups, function()
		tagToken += 1
	end)
	-- A mouse over the button shows the same tag until the cursor leaves.
	local tagHover = false
	onClick(toggle, function()
		setDrawerOpen(not drawer.Visible)
		tagToken += 1
		local mine = tagToken
		tagLabel.Visible = true
		task.delay(1, function()
			if tagToken == mine and not tagHover then
				tagLabel.Visible = false
			end
		end)
	end)
	local enterConn = toggle.root.MouseEnter:Connect(function()
		if InputActions.preferred() == "KeyboardAndMouse" then
			tagHover = true
			tagToken += 1
			tagLabel.Visible = true
		end
	end)
	local leaveConn = toggle.root.MouseLeave:Connect(function()
		if tagHover then
			tagHover = false
			tagToken += 1
			tagLabel.Visible = false
		end
	end)
	table.insert(cleanups, function()
		enterConn:Disconnect()
		leaveConn:Disconnect()
	end)

	-- Wiring ---------------------------------------------------------------------------

	onClick(confirmBtn, function()
		self.onConfirm.fire()
	end)
	onClick(cancelBtn, function()
		self.onCancel.fire()
	end)
	bindRotate(rotateBtn)
	onClick(undoBtn, function()
		self.onUndo.fire()
	end)
	onClick(redoBtn, function()
		self.onRedo.fire()
	end)

	-- Hold to compare: the before state shows while a finger or the mouse button is down.
	local comparing = false
	local function setComparing(down: boolean)
		if comparing ~= down then
			comparing = down
			self.onCompare.fire(down)
		end
	end
	local cmpBegan = compareBtn.root.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			setComparing(true)
		end
	end)
	local cmpEnded = compareBtn.root.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			setComparing(false)
		end
	end)
	table.insert(cleanups, function()
		cmpBegan:Disconnect()
		cmpEnded:Disconnect()
		setComparing(false)
	end)
	-- Layout variants ------------------------------------------------------------------

	local function relayout()
		local sm = smallNow()
		small = sm
		local btn, gap = HudLayout.button(sm), HudLayout.gap(sm)
		local edges = Edges.get()
		for _, b in buttons do
			if b.kind == "confirm" then
				local c = HudLayout.confirm(sm)
				b.root.Size = UDim2.fromOffset(c, c)
			else
				b.root.Size = UDim2.fromOffset(btn, btn)
			end
		end
		for _, l in gaps do
			l.Padding = UDim.new(0, gap)
		end
		for _, k in keycaps do
			if k.label then
				k.label.TextSize = if sm then KEYCAP_SMALL else KEYCAP_BIG
			end
		end
		history.Position = UDim2.fromOffset(edges.topLeftRow.x, edges.topLeftRow.y)
		toggle.root.Position = UDim2.new(0, edges.bottomLeft.x, 1, -SafeEdges.beltBottom(edges))
		cluster.Position = UDim2.new(1, -edges.bottomRight.x, 1, -edges.bottomRight.y)
		-- above the belt buttons, under the undo row; clear of the island when it spans that band
		local drawerBottom = SafeEdges.beltBottom(edges) + btn + gap
		local drawerTop = SafeEdges.drawerTop(edges, InputActions.preferred() == "KeyboardAndMouse")
		local drawerLeft = SafeEdges.sideForEdges(edges, drawerTop, edges.h - drawerBottom)
		drawer.Position = UDim2.new(0, drawerLeft, 1, -drawerBottom)
		drawer.Size = UDim2.new(0.3, 0, 1, -(drawerBottom + drawerTop))
		drawerLimit.MinSize = Vector2.new(if sm then 0 else 170, 0)
	end
	local camConn: RBXScriptConnection? = nil
	local function watchCamera()
		if camConn then
			camConn:Disconnect()
			camConn = nil
		end
		local cam = workspace.CurrentCamera
		if cam then
			camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(relayout)
		end
		relayout()
	end
	watchCamera()
	local camSwapConn = workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	local edgesOff = Edges.onChanged(relayout)
	table.insert(cleanups, function()
		edgesOff()
		camSwapConn:Disconnect()
		if camConn then
			camConn:Disconnect()
		end
	end)

	-- Key hints swap live with the preferred input.
	local function applyHints(p: InputActions.Preferred)
		for _, k in keycaps do
			k.frame.Visible = p == "KeyboardAndMouse"
		end
		relayout() -- the drawer top depends on the key labels
	end
	applyHints(InputActions.preferred())
	table.insert(cleanups, InputActions.onPreferredChanged(applyHints))

	local isLocked = false

	-- Setters --------------------------------------------------------------------------

	self.setLocked = function(_: Hud, b: boolean)
		isLocked = b
		if b then
			toggle.root.Visible = false
			setDrawerOpen(false)
		else
			toggle.root.Visible = not cluster.Visible
		end
	end
	self.setVisible = function(hud: Hud, b: boolean)
		if not b then
			setDrawerOpen(false)
			hud:stopPulse()
		end
		gui.Enabled = b
	end
	self.setMode = function(_: Hud, m: Mode)
		for _, stop in rotateStops do
			stop()
		end
		setComparing(false)
		local pending = m == "placing" or m == "previewing" or m == "drawing"
		cluster.Visible = pending
		-- placing turns the ghost (rotate); previewing compares before and after
		rotateBtn.root.Visible = m == "placing"
		compareBtn.root.Visible = m == "previewing"
		toggle.root.Visible = not pending and not isLocked
		if pending or isLocked then
			setDrawerOpen(false)
		end
		-- a pending placement, preview or drawn wall: Confirm breathes
		glowWanted = pending
		updateGlow()
	end
	self.setCanUndo = function(_: Hud, b: boolean)
		setEnabled(undoBtn, b)
	end
	self.setCanRedo = function(_: Hud, b: boolean)
		setEnabled(redoBtn, b)
	end
	self.setBlocked = function(_: Hud, b: boolean)
		setEnabled(confirmBtn, not b)
		glowBlocked = b
		updateGlow()
	end
	self.isOver = function(_: Hud, x: number, y: number): boolean
		local pg = gui.Parent
		if not (pg and pg:IsA("PlayerGui")) then
			return false
		end
		return GuiHit.over(pg, x, y, gui)
	end

	-- Pulse ----------------------------------------------------------------------------

	local pulseTweens: { Tween } = {}
	local pulseObjects: { Instance } = {}
	local pulseScales: { UIScale } = {}

	self.shake = function(_: Hud, control: string)
		for _, b in controls[control] or {} do
			Shake.play(b.root)
		end
	end
	self.setFocusCategory = function(_: Hud, fn: () -> Types.Category?)
		focusCategory = fn
	end
	self.openCatalog = function(_: Hud)
		setDrawerOpen(true)
	end
	self.closeCatalog = function(_: Hud)
		setDrawerOpen(false)
	end

	self.stopPulse = function(_: Hud)
		for _, t in pulseTweens do
			t:Cancel()
			t:Destroy()
		end
		for _, s in pulseScales do
			s.Scale = 1
		end
		for _, o in pulseObjects do
			o:Destroy()
		end
		table.clear(pulseTweens)
		table.clear(pulseObjects)
		table.clear(pulseScales)
	end

	self.pulse = function(hud: Hud, control: string)
		hud:stopPulse()
		local group = controls[control]
		if group == nil then
			return
		end
		local info = TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		for _, b in group do
			local scale = Instance.new("UIScale")
			scale.Name = "PulseScale"
			scale.Parent = b.root
			local ring = Instance.new("Frame")
			ring.Name = "PulseRing"
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.Position = UDim2.fromScale(0.5, 0.5)
			ring.Size = UDim2.new(1, 10, 1, 10)
			ring.BackgroundTransparency = 1
			ring.ZIndex = 0
			corner(ring)
			local stroke = Instance.new("UIStroke")
			stroke.Color = Theme.tokens().accent
			stroke.Thickness = 4
			stroke.Transparency = 0.8
			stroke.Parent = ring
			ring.Parent = b.root
			table.insert(pulseObjects, scale)
			table.insert(pulseObjects, ring)
			table.insert(pulseScales, scale)
			local t1 = TweenService:Create(scale, info, { Scale = 1.1 })
			local t2 = TweenService:Create(stroke, info, { Transparency = 0.2 })
			table.insert(pulseTweens, t1)
			table.insert(pulseTweens, t2)
			t1:Play()
			t2:Play()
		end
	end

	self.destroy = function(hud: Hud)
		hud:stopPulse()
		for _, fn in cleanups do
			fn()
		end
		table.clear(cleanups)
		gui:Destroy()
	end

	local disconnectTheme = Theme.changed(function()
		for _, fn in repaints do
			fn()
		end
		for _, o in pulseObjects do
			local pulseStroke = o:FindFirstChildOfClass("UIStroke")
			if pulseStroke then
				pulseStroke.Color = Theme.tokens().accent
			end
		end
	end)
	table.insert(cleanups, disconnectTheme)

	self:setMode("idle")
	self:setCanUndo(false)
	self:setCanRedo(false)

	local player = Players.LocalPlayer
	if player then
		gui.Parent = player:WaitForChild("PlayerGui")
	end
	return self
end

local HudModule = {}

function HudModule.new(): Hud
	return Hud_new()
end

return HudModule
