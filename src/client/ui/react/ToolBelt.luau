--!strict
-- The renovation belt for the selected target, bottom left after the catalog button: Move and Rotate (items), the
-- ladder left to right in a light-to-dark blueprint ramp, Remove apart in brick. It only renders
-- LadderModel. Picking a tier writes UiStore.preview and mode "previewing"; showing the preview
-- and sending Renovate belong to task 18. No words: icons, dollars and a $ band chip.
-- While previewing only the option picker shows, so nothing competes with the Hud's commit cluster.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local BeltLayout = require(ReplicatedStorage.Shared.ui.BeltLayout)
local Ladder = require(ReplicatedStorage.Shared.reno.Ladder)
local LadderModel = require(ReplicatedStorage.Shared.ui.LadderModel)
local Money = require(ReplicatedStorage.Shared.ui.Money)
local Store = require(ReplicatedStorage.Shared.ui.Store)
local TestZone = require(ReplicatedStorage.Shared.zones.TestZone)
local Types = require(ReplicatedStorage.Shared.Types)
local InputActions = require("../../input/InputActions")
local Icon = require("./Icon")
local Icons = require("../Icons")
local Metrics = require("./Metrics")
local Shake = require("../Shake")
local Theme = require("../Theme")
local UiStore = require("../UiStore")
local OptionPicker = require("./OptionPicker")
local useTheme = require("./useTheme")
local useUi = require("./useUi")
local useViewport = require("./useViewport")

local e = React.createElement
local useState: any = React.useState
local useEffect: any = React.useEffect
local useRef: any = React.useRef
local useMemo: any = React.useMemo

local HOLD_DELAY = 0.4
local HOLD_REPEAT = 0.2
local LOCK_HIDE = 0.3
local LOCK_SLOP = 10
local PULSE_SECONDS = 1

local TIER_ICON: { [string]: (Color3?) -> Frame } = {
	keep = Icons.revert,
	clean = Icons.sponge,
	repaint = Icons.roller,
	refinish = Icons.sander,
	reface = Icons.cabinetDoor,
	replace = Icons.crate,
	remove = Icons.sledgehammer,
}

local LOCK_ICON: { [string]: (Color3?) -> Frame } = {
	good = Icons.good,
	worn = Icons.worn,
	damaged = Icons.damaged,
	broken = Icons.broken,
}

export type Props = {
	onMove: () -> (),
	onRotate: (kind: string) -> (),
	onRemove: () -> (),
	-- items only: opens the catalog in a pick-to-replace state
	onReplace: (() -> ())?,
}

-- Panel-to-secondary-icon ramp over the ladder buttons (index 1 of n).
local function ramp(theme: Theme.Tokens, i: number, n: number): (Color3, Color3)
	local t = if n <= 1 then 0 else (i - 1) / (n - 1)
	-- panel colour toward the secondary icon colour; text flips at the midpoint
	local bg = theme.panel:Lerp(theme.secondaryIcon, 0.15 + 0.85 * t)
	return bg, if t < 0.5 then theme.ink else theme.panel
end

type ToolButtonProps = {
	order: number,
	keyCap: string?,
	size: number,
	width: number,
	make: (Color3?) -> Frame,
	bg: Color3,
	fg: Color3,
	cost: number?,
	band: number?,
	locked: boolean?,
	lockIcon: string?,
	pulse: boolean?,
	onActivated: (button: GuiObject) -> (),
	onInputBegan: ((_rbx: GuiObject, input: InputObject) -> ())?,
	onInputEnded: ((_rbx: GuiObject, input: InputObject) -> ())?,
	onInputChanged: ((_rbx: GuiObject, input: InputObject) -> ())?,
	onMouseEnter: (() -> ())?,
	onMouseLeave: (() -> ())?,
}

local function ToolButton(props: ToolButtonProps)
	local theme = useTheme()
	local ref = useRef(nil :: TextButton?)
	local scaleRef = useRef(nil :: UIScale?)
	useEffect(function()
		local scale = scaleRef.current
		if not props.pulse or scale == nil then
			return function() end
		end
		local info = TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		local tween = TweenService:Create(scale, info, { Scale = 1.12 })
		tween:Play()
		return function()
			tween:Cancel()
			tween:Destroy()
			scale.Scale = 1
		end
	end, { props.pulse } :: { any })

	local locked = props.locked == true
	local width = props.width
	local children: { [string]: any } = {
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
		Face = e("Frame", {
			LayoutOrder = 1,
			Size = UDim2.fromOffset(props.size, props.size),
			BackgroundColor3 = props.bg,
			BackgroundTransparency = if locked then 0.55 else 0,
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
			Stroke = e("UIStroke", {
				Color = if props.pulse then theme.accent else theme.stroke,
				Thickness = if props.pulse then 4 else 2,
				Transparency = if props.pulse then 0 else theme.strokeTransparency,
			}),
			Scale = e("UIScale", { ref = scaleRef }),
			Glyph = e(Icon, {
				make = props.make,
				color = if locked then theme.muted else props.fg,
				size = math.floor(props.size * 0.6),
				anchor = Vector2.new(0.5, 0.5),
				position = UDim2.fromScale(0.5, 0.5),
			}),
			Key = if props.keyCap ~= nil
				then e("TextLabel", {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, 3, 1, -3),
					Size = UDim2.fromOffset(16, 16),
					BackgroundColor3 = theme.panel,
					BorderSizePixel = 0,
					FontFace = Theme.fontMedium,
					Text = props.keyCap,
					TextSize = 11,
					TextColor3 = theme.ink,
				}, {
					Corner = e("UICorner", { CornerRadius = UDim.new(0, 3) }),
					Stroke = e(
						"UIStroke",
						{ Color = theme.stroke, Thickness = 1, Transparency = theme.strokeTransparency }
					),
				})
				else nil,
			Lock = if locked
					and props.lockIcon ~= nil
					and LOCK_ICON[props.lockIcon] ~= nil
				then e(Icon, {
					make = LOCK_ICON[props.lockIcon],
					color = theme.over,
					size = 18,
					anchor = Vector2.new(1, 0),
					position = UDim2.new(1, -2, 0, 2),
				})
				else nil,
		}),
	}
	if props.cost ~= nil and props.band ~= nil then
		children.Cost = e("TextLabel", {
			LayoutOrder = 2,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(width, 14),
			FontFace = Theme.fontMedium,
			Text = Money.format(props.cost),
			TextSize = 12,
			TextColor3 = if locked then theme.muted else theme.ink,
		})
		children.Band = e("TextLabel", {
			LayoutOrder = 3,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(width, 12),
			FontFace = Theme.fontMedium,
			Text = string.rep("$", props.band),
			TextSize = 10,
			TextColor3 = theme.muted,
		})
	end
	return e("TextButton", {
		ref = ref,
		LayoutOrder = props.order,
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(width, props.size + Metrics.LABEL_H),
		[React.Event.Activated] = function()
			local button = ref.current
			if button ~= nil then
				props.onActivated(button)
			end
		end,
		[React.Event.InputBegan] = props.onInputBegan,
		[React.Event.InputEnded] = props.onInputEnded,
		[React.Event.InputChanged] = props.onInputChanged,
		[React.Event.MouseEnter] = props.onMouseEnter,
		[React.Event.MouseLeave] = props.onMouseLeave,
	}, children)
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

local function usePreferred(): string
	local value, setValue = useState(InputActions.preferred())
	useEffect(function()
		return InputActions.onPreferredChanged(function(p: string)
			setValue(p)
		end)
	end, {})
	return value
end

local function ToolBelt(props: Props)
	local theme = useTheme()
	local ui = useUi(function(s: UiStore.UiState)
		return {
			mode = s.mode,
			target = s.target,
			snapshot = s.snapshot,
			preview = s.preview,
			drawerOpen = s.drawerOpen,
		}
	end)
	local viewport = useViewport()
	local pulsing, setPulsing = useState(false)
	local holdToken = useRef(0)
	local held = useRef(false)
	local scrollRef = useRef(nil :: ScrollingFrame?)
	-- width of the safe area, which a notch makes narrower than the camera viewport
	local areaW, setAreaW = useState(0)
	local preferred = usePreferred()
	-- info card for a locked button: touch hold shows it until finger up, mouse hover until 0.3 s
	-- after the cursor leaves. lockToken invalidates pending timers; lockHeld swallows the tap
	-- that follows a hold.
	local lockToken = useRef(0)
	local lockHeld = useRef(false)
	local lockStart = useRef(Vector2.zero)

	local active = (ui.mode == "selected" or ui.mode == "previewing") and ui.target ~= nil
	local model: LadderModel.Model? = useMemo(function(): LadderModel.Model?
		if not active then
			return nil
		end
		return LadderModel.build(ui.target :: string, ui.snapshot, TestZone)
	end, { active, ui.target, ui.snapshot } :: { any })

	-- leaving the target or the mode cancels a pending pulse
	useEffect(function()
		setPulsing(false)
	end, { ui.target } :: { any })

	local pulseToken = useRef(0)
	local function pulseWorking()
		pulseToken.current += 1
		local mine = pulseToken.current
		setPulsing(true)
		task.delay(PULSE_SECONDS, function()
			if pulseToken.current == mine then
				setPulsing(false)
			end
		end)
	end
	local function hideLockInfo()
		lockToken.current += 1
		local info = UiStore.get().info
		if info ~= nil and info.kind == "lock" then
			UiStore.set({ info = Store.CLEAR })
		end
	end
	useEffect(function()
		return function()
			pulseToken.current += 1
			holdToken.current += 1
			hideLockInfo()
		end
	end, {})
	-- a new target or a hidden or closed belt drops a lock card that was left up
	useEffect(function()
		hideLockInfo()
	end, { ui.target, ui.mode } :: { any })

	if not active or model == nil or #model.buttons == 0 then
		return nil
	end
	local m = model :: LadderModel.Model
	local target = ui.target :: string
	local kind: "item" | "wall" | "floor" = "floor"
	for _, p in ui.snapshot.placements do
		if p.id == target then
			kind = "item"
		end
	end
	if kind ~= "item" then
		for _, s in ui.snapshot.surfaces do
			if s.id == target then
				kind = s.kind
			end
		end
	end

	local small = not Metrics.isBig(viewport.Y)
	local size = Metrics.beltSize(viewport.Y)
	local screenW = if areaW > 0 then areaW else viewport.X
	local layout = BeltLayout.belt(screenW, small, size, Metrics.PAD)
	local width = layout.cell

	-- first button x of each tier inside the row, filled while building; used to scroll to it
	local offsets: { [string]: number } = {}

	local function scrollToWorking()
		local scroll = scrollRef.current
		if scroll == nil then
			return
		end
		local first: number? = nil
		for _, b in m.buttons do
			local x = offsets[b.tier]
			if b.works and x ~= nil and (first == nil or x < first) then
				first = x
			end
		end
		if first ~= nil then
			local view = scroll.AbsoluteSize.X
			local x = first - Metrics.PAD
			if x < scroll.CanvasPosition.X or x + width > scroll.CanvasPosition.X + view then
				scroll.CanvasPosition = Vector2.new(x, 0)
			end
		end
	end

	local function startPreview(tier: Types.Tier, option: string?, cost: number?)
		UiStore.set({
			preview = { tier = tier, option = option, delta = cost or 0 },
			mode = "previewing",
		})
	end

	local function showLockInfo(b: LadderModel.Button)
		if b.locked and b.lockIcon ~= nil then
			UiStore.set({ info = { kind = "lock", tier = b.tier, cond = b.lockIcon } })
		end
	end

	local function onTier(b: LadderModel.Button, button: GuiObject)
		if lockHeld.current and b.locked then
			-- the release after a long press already showed the card; no shake
			lockHeld.current = false
			return
		end
		if b.locked then
			Shake.play(button)
			pulseWorking()
			scrollToWorking()
			return
		end
		if b.tier == "remove" then
			props.onRemove()
			return
		end
		if b.tier == "replace" and kind == "item" then
			if props.onReplace ~= nil then
				props.onReplace()
			end
			return
		end
		local options = Ladder.options(kind, b.tier)
		if #options > 0 then
			startPreview(b.tier, options[1], LadderModel.optionCost(target, ui.snapshot, TestZone, b.tier, options[1]))
		else
			startPreview(b.tier, nil, b.cost)
		end
	end

	local function onLockPress(b: LadderModel.Button, input: InputObject)
		if not b.locked or input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		lockToken.current += 1
		local mine = lockToken.current
		lockHeld.current = false
		lockStart.current = Vector2.new(input.Position.X, input.Position.Y)
		task.delay(HOLD_DELAY, function()
			if lockToken.current == mine then
				lockHeld.current = true
				showLockInfo(b)
			end
		end)
	end
	-- a finger that slides off (belt scroll) is not a long press
	local function onLockMove(_rbx: GuiObject, input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch or lockHeld.current then
			return
		end
		local moved = Vector2.new(input.Position.X, input.Position.Y) - lockStart.current
		if moved.Magnitude > LOCK_SLOP then
			lockToken.current += 1
		end
	end
	local function onLockRelease(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			hideLockInfo()
			-- Activated, when it fires, comes right after this; a drag off the button never fires it,
			-- so the swallow flag must not outlive the release
			task.delay(0.15, function()
				lockHeld.current = false
			end)
		end
	end
	local function onLockEnter(b: LadderModel.Button)
		if b.locked and preferred == "KeyboardAndMouse" then
			lockToken.current += 1
			showLockInfo(b)
		end
	end
	local function onLockLeave()
		if preferred ~= "KeyboardAndMouse" then
			return
		end
		lockToken.current += 1
		local mine = lockToken.current
		task.delay(LOCK_HIDE, function()
			if lockToken.current == mine then
				hideLockInfo()
			end
		end)
	end

	local children: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Top,
			Padding = UDim.new(0, layout.gap),
		}),
	}
	local contentW = 0
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	if m.move then
		children.Move = e(ToolButton, {
			order = nextOrder(),
			size = size,
			width = width,
			make = Icons.move,
			bg = theme.panel,
			fg = theme.ink,
			onActivated = function()
				props.onMove()
			end,
		})
		contentW += width + layout.gap
	end
	if m.rotate then
		children.Rotate = e(ToolButton, {
			order = nextOrder(),
			size = size,
			width = width,
			make = Icons.rotate,
			bg = theme.panel,
			fg = theme.ink,
			keyCap = if preferred == "KeyboardAndMouse" then "R" else nil,
			onActivated = function()
				if not held.current then
					props.onRotate("tap")
				end
				held.current = false
			end,
			onInputBegan = function(_rbx: GuiObject, input: InputObject)
				if not isPress(input) then
					return
				end
				holdToken.current += 1
				local mine = holdToken.current
				held.current = false
				task.delay(HOLD_DELAY, function()
					while holdToken.current == mine do
						held.current = true
						props.onRotate("hold")
						task.wait(HOLD_REPEAT)
					end
				end)
			end,
			onInputEnded = function(_rbx: GuiObject, input: InputObject)
				if isPress(input) then
					holdToken.current += 1
				end
			end,
		})
		contentW += width + layout.gap
	end

	local ladderButtons: { LadderModel.Button } = {}
	local removeButton: LadderModel.Button? = nil
	for _, b in m.buttons do
		if b.tier == "remove" then
			removeButton = b
		else
			table.insert(ladderButtons, b)
		end
	end
	for i, b in ladderButtons do
		local bg, fg = ramp(theme, i, #ladderButtons)
		offsets[b.tier] = contentW + Metrics.PAD
		children["Tier_" .. b.tier] = e(ToolButton, {
			order = nextOrder(),
			size = size,
			width = width,
			make = TIER_ICON[b.tier],
			bg = bg,
			fg = fg,
			cost = b.cost,
			band = b.band,
			locked = b.locked,
			lockIcon = b.lockIcon,
			pulse = pulsing and b.works,
			onActivated = function(button: GuiObject)
				onTier(b, button)
			end,
			onInputBegan = function(_rbx: GuiObject, input: InputObject)
				onLockPress(b, input)
			end,
			onInputEnded = function(_rbx: GuiObject, input: InputObject)
				onLockRelease(input)
			end,
			onInputChanged = onLockMove,
			onMouseEnter = function()
				onLockEnter(b)
			end,
			onMouseLeave = onLockLeave,
		})
		contentW += width + layout.gap
	end
	if removeButton ~= nil then
		local rb = removeButton :: LadderModel.Button
		contentW += layout.spacer + layout.gap
		children.Gap = e("Frame", {
			LayoutOrder = nextOrder(),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(layout.spacer, 1),
		})
		children.Remove = e(ToolButton, {
			order = nextOrder(),
			size = size,
			width = width,
			make = TIER_ICON.remove,
			bg = theme.over,
			fg = theme.panel,
			cost = rb.cost,
			band = rb.band,
			locked = rb.locked,
			lockIcon = rb.lockIcon,
			onActivated = function(button: GuiObject)
				onTier(rb, button)
			end,
			onInputBegan = function(_rbx: GuiObject, input: InputObject)
				onLockPress(rb, input)
			end,
			onInputEnded = function(_rbx: GuiObject, input: InputObject)
				onLockRelease(input)
			end,
			onInputChanged = onLockMove,
			onMouseEnter = function()
				onLockEnter(rb)
			end,
			onMouseLeave = onLockLeave,
		})
		contentW += width + layout.gap
	end

	-- Fits, or scrolls horizontally, no wider than the space between the catalog button and the
	-- right margin.
	contentW = math.max(contentW - layout.gap, 1)
	local beltW = math.min(contentW, layout.maxW)
	local beltH = size + Metrics.LABEL_H

	local showPicker = ui.mode == "previewing" and ui.preview ~= nil and #Ladder.options(kind, ui.preview.tier) > 0

	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		[React.Change.AbsoluteSize] = function(rbx: Frame)
			setAreaW(rbx.AbsoluteSize.X)
		end,
	}, {
		Belt = e("ScrollingFrame", {
			Visible = BeltLayout.beltVisible(ui.mode),
			ref = scrollRef,
			AnchorPoint = Vector2.new(0, 1),
			-- the belt buttons line up with the catalog button; the cost labels hang below them
			Position = UDim2.new(
				0,
				Metrics.beltLeft(viewport.Y) - Metrics.PAD,
				1,
				-(Metrics.margin(viewport.Y) - Metrics.PAD)
			),
			Size = UDim2.fromOffset(beltW + 2 * Metrics.PAD, beltH + 2 * Metrics.PAD),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.fromOffset(contentW + 2 * Metrics.PAD, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			ScrollingDirection = Enum.ScrollingDirection.X,
			ScrollBarThickness = 3,
			ClipsDescendants = true,
		}, {
			Row = e("Frame", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(Metrics.PAD, Metrics.PAD),
				Size = UDim2.fromOffset(contentW, beltH),
			}, children),
		}),
		Picker = if showPicker
			then e(OptionPicker, {
				kind = kind,
				target = target,
				snapshot = ui.snapshot,
				preview = ui.preview,
				size = size,
				maxWidth = BeltLayout.pickerMaxWidth(screenW, small),
				viewportY = viewport.Y,
			})
			else nil,
	})
end

return ToolBelt
