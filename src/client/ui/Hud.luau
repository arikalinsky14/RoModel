--!strict
-- Phase 1 HUD. Plain Instances built in code. Landscape layout, everything on the safe-area
-- edges (sizes and margins in shared/ui/HudLayout):
--   top left: undo, redo (the React gear follows); bottom left: catalog button, then the React
--   tool belt; the catalog dock (ui/catalog) opens along the bottom edge, right of the catalog button;
--   bottom right: action cluster (rotate or compare, X, Confirm).
-- The timer and budget (top) belong to the React top bar. No text except swatch names, prices
-- and key caps. There are no on-screen nudge arrows; the arrow keys still nudge.
-- The selected-target belt (Move, Rotate, ladder, Remove) is the React ToolBelt; the Hud only
-- fires onMove, onRotate and onRemove for it and owns the action cluster.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local HudLayout = require(ReplicatedStorage.Shared.ui.HudLayout)
local SafeEdges = require(ReplicatedStorage.Shared.ui.SafeEdges)
local CatalogDock = require("./catalog/CatalogDock")
local Edges = require("./Edges")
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
	openCatalog: (self: Hud, tab: string?) -> (),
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
			local glyph = iconFn(iconColor)
			glyph.Parent = iconHolder
			local f = if glyph:GetAttribute("ImageGlyph") == true then Icons.IMAGE_GLYPH_FRACTION else 0.6
			iconHolder.Size = UDim2.fromScale(f, f)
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

	-- The catalog dock (ui/catalog) owns the open state, tabs, colours and thumbnails.
	local dock = CatalogDock.new({
		gui = gui,
		bind = bind,
		onPick = function(itemId: string, swatch: number, top: number?)
			self.onCatalogPick.fire(itemId, swatch, top)
		end,
		onWallPick = function()
			self.onWallPick.fire()
		end,
		onOpened = function()
			self.onDrawerOpened.fire()
		end,
		onClosed = function()
			self.onDrawerClosed.fire()
		end,
	})
	table.insert(cleanups, dock.destroy)
	local hideTag: () -> ()
	local function setDrawerOpen(open: boolean, tab: string?)
		dock.setOpen(open, tab)
		if open then
			hideTag()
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
	hideTag = function()
		tagToken += 1
		tagLabel.Visible = false
	end
	onClick(toggle, function()
		setDrawerOpen(not dock.isOpen())
		if dock.isOpen() then
			return
		end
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
		if InputActions.preferred() == "KeyboardAndMouse" and not dock.isOpen() then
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
		dock.relayout(edges)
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
		dock.setFocusCategory(fn)
	end
	self.openCatalog = function(_: Hud, tab: string?)
		setDrawerOpen(true, tab)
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
