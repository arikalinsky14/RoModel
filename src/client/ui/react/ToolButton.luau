--!strict
-- One belt button: a panel face with a glyph, an optional cost label above it, an optional key cap
-- and lock glyph, and a pulse ring. Shared by the renovation belt and the wall tool (phase 5 task 9).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Money = require(ReplicatedStorage.Shared.ui.Money)
local Icon = require("./Icon")
local Icons = require("../Icons")
local Metrics = require("./Metrics")
local Theme = require("../Theme")
local useTheme = require("./useTheme")

local e = React.createElement
local useEffect: any = React.useEffect
local useRef: any = React.useRef

local LOCK_ICON: { [string]: (Color3?) -> Frame } = {
	good = Icons.good,
	worn = Icons.worn,
	damaged = Icons.damaged,
	broken = Icons.broken,
}

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

export type ToolButtonProps = {
	order: number,
	keyCap: string?,
	size: number,
	width: number,
	make: (Color3?) -> Frame,
	bg: Color3,
	fg: Color3,
	cost: number?,
	locked: boolean?,
	lockIcon: string?,
	pulse: boolean?,
	-- Tier tile (icons plan decision 3): no panel stroke, a 1.5 px inner cream stroke, locked glyph at 38% opacity.
	tile: boolean?,
	-- Armed ring colour (3 px) and face scale, for the armed tier tile.
	ring: Color3?,
	scale: number?,
	onActivated: (button: GuiObject) -> (),
	onPress: (() -> ())?,
	onInputBegan: ((_rbx: GuiObject, input: InputObject) -> ())?,
	onInputEnded: ((_rbx: GuiObject, input: InputObject) -> ())?,
	onInputChanged: ((_rbx: GuiObject, input: InputObject) -> ())?,
	onMouseEnter: (() -> ())?,
	onMouseLeave: (() -> ())?,
}

-- Locked tile glyph is 38% opaque (icons plan decision 3).
local LOCKED_GLYPH_TRANSPARENCY = 0.62

local function ToolButton(props: ToolButtonProps)
	local theme = useTheme()
	local ref = useRef(nil :: TextButton?)
	local scaleRef = useRef(nil :: UIScale?)
	useEffect(function()
		local scale = scaleRef.current
		if not props.pulse or scale == nil then
			return function() end
		end
		local base = props.scale or 1
		local info = TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		local tween = TweenService:Create(scale, info, { Scale = base * 1.12 })
		tween:Play()
		return function()
			tween:Cancel()
			tween:Destroy()
			scale.Scale = base
		end
	end, { props.pulse, props.scale } :: { any })

	local locked = props.locked == true
	local width = props.width
	local children: { [string]: any } = {
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
		}),
		Face = e("Frame", {
			LayoutOrder = 1,
			Size = UDim2.fromOffset(props.size, props.size),
			BackgroundColor3 = props.bg,
			BackgroundTransparency = if locked and props.tile ~= true then 0.55 else 0,
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
			Stroke = e("UIStroke", {
				Color = if props.pulse then theme.accent elseif props.ring ~= nil then props.ring else theme.stroke,
				Thickness = if props.pulse then 4 elseif props.ring ~= nil then 3 else 2,
				Transparency = if props.pulse or props.ring ~= nil
					then 0
					elseif props.tile == true then 1
					else theme.strokeTransparency,
			}),
			Scale = e("UIScale", { ref = scaleRef, Scale = props.scale or 1 }),
			Inner = if props.tile == true
				then e("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.new(1, -3, 1, -3),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
				}, {
					Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
					Stroke = e("UIStroke", {
						Color = theme.tileInk,
						Thickness = 1.5,
						Transparency = 0.78,
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					}),
				})
				else nil,
			Glyph = e(Icon, {
				make = props.make,
				color = if props.tile == true then props.fg elseif locked then theme.muted else props.fg,
				transparency = if props.tile == true and locked then LOCKED_GLYPH_TRANSPARENCY else nil,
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
	if props.cost ~= nil then
		children.Cost = e("TextLabel", {
			LayoutOrder = 0,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(width, Metrics.LABEL_H),
			FontFace = Theme.fontMedium,
			Text = Money.format(props.cost),
			TextSize = 12,
			TextColor3 = if locked then theme.muted else theme.ink,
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
		[React.Event.InputBegan] = function(rbx: GuiObject, input: InputObject)
			if isPress(input) and props.onPress ~= nil then
				props.onPress()
			end
			if props.onInputBegan ~= nil then
				props.onInputBegan(rbx, input)
			end
		end,
		[React.Event.InputEnded] = props.onInputEnded,
		[React.Event.InputChanged] = props.onInputChanged,
		[React.Event.MouseEnter] = props.onMouseEnter,
		[React.Event.MouseLeave] = props.onMouseLeave,
	}, children)
end

return ToolButton
