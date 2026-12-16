--!strict
-- The renovation belt for the selected target, bottom centre: Move and Rotate (items), the
-- ladder left to right in a light-to-dark blueprint ramp, Remove apart in brick. It only renders
-- LadderModel. Picking a tier writes UiStore.preview and mode "previewing"; showing the preview
-- and sending Renovate belong to task 18. No words: icons, dollars and a $ band chip.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Ladder = require(ReplicatedStorage.Shared.reno.Ladder)
local LadderModel = require(ReplicatedStorage.Shared.ui.LadderModel)
local Money = require(ReplicatedStorage.Shared.ui.Money)
local Store = require(ReplicatedStorage.Shared.ui.Store)
local TestZone = require(ReplicatedStorage.Shared.zones.TestZone)
local Types = require(ReplicatedStorage.Shared.Types)
local InputActions = require("../../input/InputActions")
local Icons = require("../Icons")
local Metrics = require("./Metrics")
local Shake = require("../Shake")
local Theme = require("../Theme")
local UiStore = require("../UiStore")
local OptionPicker = require("./OptionPicker")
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
local GAP = 6
-- room around the row so a pulse (scale) or a shake (rotation) is not clipped by the scroll frame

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

-- Hosts a code-built icon Frame (Icons.luau) inside a React tree.
local function Icon(
	props: { make: (Color3?) -> Frame, color: Color3?, size: number, position: UDim2?, anchor: Vector2? }
)
	local ref = useRef(nil :: Frame?)
	useEffect(function()
		local host = ref.current
		if host == nil then
			return function() end
		end
		local icon = props.make(props.color)
		icon.Parent = host
		return function()
			icon:Destroy()
		end
	end, { props.make, props.color } :: { any })
	return e("Frame", {
		ref = ref,
		BackgroundTransparency = 1,
		AnchorPoint = props.anchor or Vector2.zero,
		Position = props.position or UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(props.size, props.size),
	})
end

-- Light-to-dark blueprint ramp over the ladder buttons (index 1 of n).
local function ramp(i: number, n: number): (Color3, Color3)
	local t = if n <= 1 then 0 else (i - 1) / (n - 1)
	local light = Theme.blueprint:Lerp(Color3.new(1, 1, 1), 0.8)
	local dark = Theme.blueprint:Lerp(Color3.new(0, 0, 0), 0.25)
	local bg = light:Lerp(dark, t)
	return bg, if t < 0.5 then Theme.charcoal else Theme.plaster
end

type ToolButtonProps = {
	order: number,
	keyCap: string?,
	size: number,
	make: (Color3?) -> Frame,
	bg: Color3,
	fg: Color3,
	cost: number?,
	band: number?,
	locked: boolean?,
	lockIcon: string?,
	pulse: boolean?,
	dim: boolean?,
	onActivated: (button: GuiObject) -> (),
	onInputBegan: ((input: InputObject) -> ())?,
	onInputEnded: ((input: InputObject) -> ())?,
	onInputChanged: ((input: InputObject) -> ())?,
	onMouseEnter: (() -> ())?,
	onMouseLeave: (() -> ())?,
}

local function ToolButton(props: ToolButtonProps)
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
	local width = props.size + 8
	local children: { [string]: any } = {
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
		Face = e("Frame", {
			LayoutOrder = 1,
			Size = UDim2.fromOffset(props.size, props.size),
			BackgroundColor3 = props.bg,
			BackgroundTransparency = if locked or props.dim then 0.55 else 0,
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
			Stroke = e("UIStroke", {
				Color = if props.pulse then Theme.orange else Theme.charcoal,
				Thickness = if props.pulse then 4 else 2,
				Transparency = if props.pulse then 0 else 0.6,
			}),
			Scale = e("UIScale", { ref = scaleRef }),
			Glyph = e(Icon, {
				make = props.make,
				color = if locked then Theme.muted else props.fg,
				size = math.floor(props.size * 0.6),
				anchor = Vector2.new(0.5, 0.5),
				position = UDim2.fromScale(0.5, 0.5),
			}),
			Key = if props.keyCap ~= nil
				then e("TextLabel", {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, 3, 1, -3),
					Size = UDim2.fromOffset(16, 16),
					BackgroundColor3 = Theme.plaster,
					BorderSizePixel = 0,
					Font = Theme.font,
					Text = props.keyCap,
					TextSize = 11,
					TextColor3 = Theme.charcoal,
				}, {
					Corner = e("UICorner", { CornerRadius = UDim.new(0, 3) }),
					Stroke = e("UIStroke", { Color = Theme.charcoal, Thickness = 1 }),
				})
				else nil,
			Lock = if locked
					and props.lockIcon ~= nil
					and LOCK_ICON[props.lockIcon] ~= nil
				then e(Icon, {
					make = LOCK_ICON[props.lockIcon],
					color = Theme.brick,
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
			Font = Theme.font,
			Text = Money.format(props.cost),
			TextSize = 12,
			TextColor3 = if locked then Theme.muted else Theme.charcoal,
		})
		children.Band = e("TextLabel", {
			LayoutOrder = 3,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(width, 12),
			Font = Theme.font,
			Text = string.rep("$", props.band),
			TextSize = 10,
			TextColor3 = Theme.muted,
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
	local ui = useUi(function(s: UiStore.UiState)
		return { mode = s.mode, target = s.target, snapshot = s.snapshot, preview = s.preview }
	end)
	local viewport = useViewport()
	local pulsing, setPulsing = useState(false)
	local holdToken = useRef(0)
	local held = useRef(false)
	local scrollRef = useRef(nil :: ScrollingFrame?)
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
	-- a new target or a closed belt drops a lock card that was left up
	useEffect(function()
		hideLockInfo()
	end, { ui.target } :: { any })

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

	local big = viewport.Y >= 700
	local size = Metrics.beltSize(viewport.Y)
	local width = size + 8

	local previewing = ui.mode == "previewing"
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
			if not previewing then
				props.onRemove()
			end
			return
		end
		if b.tier == "replace" and kind == "item" then
			if props.onReplace ~= nil and not previewing then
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
	local function onLockMove(input: InputObject)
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
			Padding = UDim.new(0, GAP),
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
			make = Icons.move,
			bg = Theme.plaster,
			fg = Theme.charcoal,
			dim = previewing,
			onActivated = function()
				if not previewing then
					props.onMove()
				end
			end,
		})
		contentW += width + GAP
	end
	if m.rotate then
		children.Rotate = e(ToolButton, {
			order = nextOrder(),
			size = size,
			make = Icons.rotate,
			bg = Theme.plaster,
			fg = Theme.charcoal,
			dim = previewing,
			keyCap = if preferred == "KeyboardAndMouse" then "R" else nil,
			onActivated = function()
				if previewing then
					return
				end
				if not held.current then
					props.onRotate("tap")
				end
				held.current = false
			end,
			onInputBegan = function(input: InputObject)
				if not isPress(input) or previewing then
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
			onInputEnded = function(input: InputObject)
				if isPress(input) then
					holdToken.current += 1
				end
			end,
		})
		contentW += width + GAP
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
		local bg, fg = ramp(i, #ladderButtons)
		offsets[b.tier] = contentW + Metrics.PAD
		children["Tier_" .. b.tier] = e(ToolButton, {
			order = nextOrder(),
			size = size,
			make = TIER_ICON[b.tier],
			bg = bg,
			fg = fg,
			cost = b.cost,
			band = b.band,
			locked = b.locked,
			lockIcon = b.lockIcon,
			pulse = pulsing and b.works,
			dim = ui.preview ~= nil and ui.preview.tier ~= b.tier,
			onActivated = function(button: GuiObject)
				onTier(b, button)
			end,
			onInputBegan = function(input: InputObject)
				onLockPress(b, input)
			end,
			onInputEnded = function(input: InputObject)
				onLockRelease(input)
			end,
			onInputChanged = onLockMove,
			onMouseEnter = function()
				onLockEnter(b)
			end,
			onMouseLeave = onLockLeave,
		})
		contentW += width + GAP
	end
	if removeButton ~= nil then
		local rb = removeButton :: LadderModel.Button
		contentW += GAP * 3 -- the spacer and its list gap
		children.Gap = e("Frame", {
			LayoutOrder = nextOrder(),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(GAP * 2, 1),
		})
		children.Remove = e(ToolButton, {
			order = nextOrder(),
			size = size,
			make = TIER_ICON.remove,
			bg = Theme.brick,
			dim = previewing,
			fg = Theme.plaster,
			cost = rb.cost,
			band = rb.band,
			locked = rb.locked,
			lockIcon = rb.lockIcon,
			onActivated = function(button: GuiObject)
				onTier(rb, button)
			end,
			onInputBegan = function(input: InputObject)
				onLockPress(rb, input)
			end,
			onInputEnded = function(input: InputObject)
				onLockRelease(input)
			end,
			onInputChanged = onLockMove,
			onMouseEnter = function()
				onLockEnter(rb)
			end,
			onMouseLeave = onLockLeave,
		})
		contentW += width + GAP
	end

	-- Fits, or scrolls horizontally. The sides keep clear of the catalog toggle and the commit
	-- cluster, so the belt is centred and no wider than the space between them.
	contentW = math.max(contentW - GAP, 1)
	local reserve = if big then 280 else 190
	local maxW = math.max(160, viewport.X - 2 * reserve)
	local beltW = math.min(contentW, maxW)
	local beltH = size + Metrics.LABEL_H

	local showPicker = ui.mode == "previewing" and ui.preview ~= nil and #Ladder.options(kind, ui.preview.tier) > 0

	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	}, {
		Belt = e("ScrollingFrame", {
			ref = scrollRef,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 0.97),
			Size = UDim2.fromOffset(beltW + 2 * Metrics.PAD, beltH + 2 * Metrics.PAD),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.fromOffset(contentW + 2 * Metrics.PAD, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			ScrollingDirection = Enum.ScrollingDirection.X,
			ScrollBarThickness = 3,
			ClipsDescendants = false,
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
				maxWidth = math.max(160, viewport.X - 2 * reserve),
				bottomOffset = beltH + 2 * Metrics.PAD + 8,
			})
			else nil,
	})
end

return ToolBelt
