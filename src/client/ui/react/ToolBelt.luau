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
local TestZone = require(ReplicatedStorage.Shared.zones.TestZone)
local Types = require(ReplicatedStorage.Shared.Types)
local Icons = require("../Icons")
local Shake = require("../Shake")
local Theme = require("../Theme")
local UiStore = require("../UiStore")
local OptionPicker = require("./OptionPicker")
local useUi = require("./useUi")

local e = React.createElement
local useState: any = React.useState
local useEffect: any = React.useEffect
local useRef: any = React.useRef
local useMemo: any = React.useMemo

local HOLD_DELAY = 0.4
local HOLD_REPEAT = 0.2
local PULSE_SECONDS = 1
local GAP = 6
local LABEL_H = 28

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
	-- items only; the replace ghost flow arrives with a later task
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

local function useViewport(): Vector2
	local size, setSize = useState(function()
		local cam = workspace.CurrentCamera
		return if cam then cam.ViewportSize else Vector2.new(1280, 720)
	end)
	useEffect(function()
		local cam = workspace.CurrentCamera
		if not cam then
			return function() end
		end
		local conn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			setSize(cam.ViewportSize)
		end)
		return function()
			conn:Disconnect()
		end
	end, {})
	return size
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
	name: string,
	order: number,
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
		Size = UDim2.fromOffset(width, props.size + LABEL_H),
		[React.Event.Activated] = function()
			local button = ref.current
			if button ~= nil then
				props.onActivated(button)
			end
		end,
		[React.Event.InputBegan] = props.onInputBegan,
		[React.Event.InputEnded] = props.onInputEnded,
	}, children)
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

local function ToolBelt(props: Props)
	local ui = useUi(function(s: UiStore.UiState)
		return { mode = s.mode, target = s.target, snapshot = s.snapshot, preview = s.preview }
	end)
	local viewport = useViewport()
	local pulsing, setPulsing = useState(false)
	local holdToken = useRef(0)
	local held = useRef(false)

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
	useEffect(function()
		return function()
			pulseToken.current += 1
			holdToken.current += 1
		end
	end, {})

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
	local size = if big then 56 else Theme.minTouch
	local width = size + 8

	local function startPreview(tier: Types.Tier, option: string?, cost: number?)
		UiStore.set({
			preview = { tier = tier, option = option, delta = cost or 0 },
			mode = "previewing",
		})
	end

	local function onTier(b: LadderModel.Button, button: GuiObject)
		if b.locked then
			Shake.play(button)
			pulseWorking()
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
			name = "Move",
			order = nextOrder(),
			size = size,
			make = Icons.move,
			bg = Theme.plaster,
			fg = Theme.charcoal,
			onActivated = function()
				props.onMove()
			end,
		})
		contentW += width + GAP
	end
	if m.rotate then
		children.Rotate = e(ToolButton, {
			name = "Rotate",
			order = nextOrder(),
			size = size,
			make = Icons.rotate,
			bg = Theme.plaster,
			fg = Theme.charcoal,
			onActivated = function()
				if not held.current then
					props.onRotate("tap")
				end
				held.current = false
			end,
			onInputBegan = function(input: InputObject)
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
		children["Tier_" .. b.tier] = e(ToolButton, {
			name = b.tier,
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
			name = "Remove",
			order = nextOrder(),
			size = size,
			make = TIER_ICON.remove,
			bg = Theme.brick,
			fg = Theme.plaster,
			cost = rb.cost,
			band = rb.band,
			locked = rb.locked,
			lockIcon = rb.lockIcon,
			onActivated = function(button: GuiObject)
				onTier(rb, button)
			end,
		})
		contentW += width + GAP
	end

	-- Fits, or scrolls horizontally. The sides keep clear of the catalog toggle and the commit
	-- cluster, so the belt is centred and no wider than the space between them.
	contentW = math.max(contentW - GAP, 1)
	local reserve = if big then 280 else 190
	local maxW = math.max(160, viewport.X - 2 * reserve)
	local beltW = math.min(contentW, maxW)
	local beltH = size + LABEL_H

	local showPicker = ui.mode == "previewing" and ui.preview ~= nil and #Ladder.options(kind, ui.preview.tier) > 0

	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	}, {
		Belt = e("ScrollingFrame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 0.97),
			Size = UDim2.fromOffset(beltW, beltH + 4),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.fromOffset(contentW, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			ScrollingDirection = Enum.ScrollingDirection.X,
			ScrollBarThickness = 3,
			ClipsDescendants = false,
		}, {
			Row = e("Frame", {
				BackgroundTransparency = 1,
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
				bottomOffset = beltH + 12,
			})
			else nil,
	})
end

return ToolBelt
