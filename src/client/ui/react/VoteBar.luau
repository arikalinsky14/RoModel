--!strict
-- Showcase vote bar (phase 3 decisions 11 and 13, task 12), bottom centre inside the safe edges:
-- one dot per house for the tour position, then the compare button and five star buttons. The
-- stars are dimmed and inactive until the house's unlock time, pulse once at unlock and show the
-- player's pick filled. On the player's own house a house glyph takes the stars' place. Keys 1 to
-- 5 vote; their caps show only when the preferred input is keyboard and mouse. The compare button
-- holds the before view while pressed (touch and mouse); the B key is bound in Main. No words.
-- A vote is sent off the render path. The pick shows at once; a rejected vote shakes the row and
-- puts the earlier pick back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local React = require(ReplicatedStorage.Packages.React)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local VoteBarModel = require(ReplicatedStorage.Shared.ui.VoteBarModel)
local InputActions = require("../../input/InputActions")
local ShowcaseTour = require("../../round/ShowcaseTour")
local Icon = require("./Icon")
local Icons = require("../Icons")
local Metrics = require("./Metrics")
local Shake = require("../Shake")
local Theme = require("../Theme")
local useEdges = require("./useEdges")
local useServerNow = require("./useServerNow")
local useTheme = require("./useTheme")
local useUi = require("./useUi")
local useViewport = require("./useViewport")

local e = React.createElement
local useState: any = React.useState
local useEffect: any = React.useEffect
local useRef: any = React.useRef

local GAP = 8
local DOT = 8
local DOT_ROW = 16
local STAR_KEYS: { { Enum.KeyCode } } = {
	{ Enum.KeyCode.One, Enum.KeyCode.KeypadOne },
	{ Enum.KeyCode.Two, Enum.KeyCode.KeypadTwo },
	{ Enum.KeyCode.Three, Enum.KeyCode.KeypadThree },
	{ Enum.KeyCode.Four, Enum.KeyCode.KeypadFour },
	{ Enum.KeyCode.Five, Enum.KeyCode.KeypadFive },
}

export type Props = {
	-- the player's own house slot (Player attribute PlotSlot)
	ownSlot: number?,
}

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

local CAP_ROOM = 22 -- cap offset 3 + height 16 + 3 px clearance

local function KeyCap(props: { text: string })
	local theme = useTheme()
	return e("TextLabel", {
		-- hangs just under the button, centred, so it never covers the glyph
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 3),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = theme.panel,
		BorderSizePixel = 0,
		FontFace = Theme.fontMedium,
		Text = props.text,
		TextSize = 11,
		TextColor3 = theme.ink,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 3) }),
		Stroke = e("UIStroke", { Color = theme.stroke, Thickness = 1, Transparency = theme.strokeTransparency }),
	})
end

type CellProps = {
	order: number,
	size: number,
	make: (Color3?) -> Frame,
	bg: Color3,
	fg: Color3,
	dim: boolean,
	keyCap: string?,
	onActivated: (() -> ())?,
	onInputBegan: ((_rbx: GuiObject, input: InputObject) -> ())?,
	onInputEnded: ((_rbx: GuiObject, input: InputObject) -> ())?,
}

local function Cell(props: CellProps)
	local theme = useTheme()
	return e("TextButton", {
		LayoutOrder = props.order,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = props.bg,
		BackgroundTransparency = if props.dim then 0.55 else 0,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(props.size, props.size),
		[React.Event.Activated] = props.onActivated,
		[React.Event.InputBegan] = props.onInputBegan,
		[React.Event.InputEnded] = props.onInputEnded,
	}, {
		Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
		Stroke = e("UIStroke", {
			Color = theme.stroke,
			Thickness = 2,
			Transparency = theme.strokeTransparency,
		}),
		Glyph = e(Icon, {
			make = props.make,
			color = if props.dim then theme.muted else props.fg,
			size = math.floor(props.size * 0.6),
			anchor = Vector2.new(0.5, 0.5),
			position = UDim2.fromScale(0.5, 0.5),
		}),
		Key = if props.keyCap ~= nil then e(KeyCap, { text = props.keyCap }) else nil,
	})
end

local function VoteBar(props: Props)
	local theme = useTheme()
	local round = useUi(function(s)
		return s.round
	end)
	local viewport = useViewport()
	local edges = useEdges()
	local now = useServerNow(0.1)
	local preferred = usePreferred()
	local picks, setPicks = useState({} :: { [number]: number })
	local picksRef = useRef({} :: { [number]: number })
	local rowRef = useRef(nil :: Frame?)
	local scaleRef = useRef(nil :: UIScale?)
	local modelRef = useRef(nil :: VoteBarModel.Model?)
	local seen = useRef({ slot = -1, unlocked = false })

	local show = if round ~= nil and round.phase == "showcase" then round.show else nil
	local model: VoteBarModel.Model? = nil
	if show ~= nil then
		model = VoteBarModel.build(show, props.ownSlot, now, picks, ShowcaseTour.isGone)
	end
	modelRef.current = model

	local function setPick(slot: number, stars: number?)
		local next = table.clone(picksRef.current)
		next[slot] = stars
		picksRef.current = next
		setPicks(next)
	end

	-- Sends the vote off the render path; the pick shows at once and a rejection undoes it.
	local function vote(stars: number)
		local m = modelRef.current
		if m == nil then
			return
		end
		local row = rowRef.current
		if not m.active then
			if row ~= nil then
				Shake.play(row)
			end
			return
		end
		local slot = m.slot
		local before = picksRef.current[slot]
		setPick(slot, stars)
		task.spawn(function()
			local ok, res = pcall(function()
				return Remotes.get().Vote:InvokeServer(slot, stars)
			end)
			local result = res :: Types.Result?
			if ok and type(result) == "table" and result.ok then
				return
			end
			-- a later pick for the same house already replaced this one: leave it alone
			if picksRef.current[slot] == stars then
				setPick(slot, before)
			end
			local r = rowRef.current
			if r ~= nil then
				Shake.play(r)
			end
		end)
	end
	local voteRef = useRef(vote)
	voteRef.current = vote

	-- keys 1 to 5
	useEffect(function()
		for n, keys in STAR_KEYS do
			InputActions.bindKey("vote" .. n, keys, function()
				voteRef.current(n)
			end)
		end
		return function()
			for n in STAR_KEYS do
				InputActions.unbind("vote" .. n)
			end
		end
	end, {})

	-- Compare holds while the press lasts, even when the finger or mouse slides off the button
	-- before letting go: the press input's own state and UserInputService.InputEnded both release.
	local holdConns = useRef({} :: { RBXScriptConnection })
	local function releaseCompare()
		for _, c in holdConns.current do
			c:Disconnect()
		end
		holdConns.current = {}
		ShowcaseTour.setCompare(false)
	end
	local function holdCompare(input: InputObject)
		for _, c in holdConns.current do
			c:Disconnect()
		end
		ShowcaseTour.setCompare(true)
		holdConns.current = {
			input:GetPropertyChangedSignal("UserInputState"):Connect(function()
				if
					input.UserInputState == Enum.UserInputState.End
					or input.UserInputState == Enum.UserInputState.Cancel
				then
					releaseCompare()
				end
			end),
			UserInputService.InputEnded:Connect(function(ended: InputObject)
				if ended == input or (isPress(ended) and ended.UserInputType == input.UserInputType) then
					releaseCompare()
				end
			end),
		}
	end

	-- release the compare hold when the bar goes away
	useEffect(function()
		return function()
			releaseCompare()
		end
	end, {})

	-- one pulse when the house on show unlocks (a house first seen already open does not pulse)
	local slotNow = if model ~= nil then model.slot else -1
	local unlockedNow = model ~= nil and model.active
	useEffect(function()
		local last = seen.current
		local pulse = last.slot == slotNow and not last.unlocked and unlockedNow
		seen.current = { slot = slotNow, unlocked = unlockedNow }
		local scale = scaleRef.current
		if not pulse or scale == nil then
			return function() end
		end
		local info = TweenInfo.new(0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 1, true)
		local tween = TweenService:Create(scale, info, { Scale = 1.12 })
		tween:Play()
		return function()
			tween:Cancel()
			tween:Destroy()
			scale.Scale = 1
		end
	end, { slotNow, unlockedNow } :: { any })

	if model == nil then
		return nil
	end
	local m = model :: VoteBarModel.Model
	local size = if Metrics.isBig(viewport.Y) then 52 else Theme.minTouch
	local rowW = 6 * size + 5 * GAP
	local showKeys = preferred == "KeyboardAndMouse"

	local dots: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
		}),
	}
	for i, d in m.dots do
		local current = d.state == "current"
		local d1 = if current then DOT + 4 else DOT
		dots["Dot" .. i] = e("Frame", {
			LayoutOrder = i,
			Size = UDim2.fromOffset(d1, d1),
			BackgroundColor3 = if current then theme.accent elseif d.state == "past" then theme.ink else theme.track,
			BackgroundTransparency = if d.state == "past" then 0.4 else 0,
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Stroke = if d.state == "ahead"
				then e("UIStroke", { Color = theme.stroke, Thickness = 1, Transparency = theme.strokeTransparency })
				else nil,
		})
	end

	local row: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, GAP),
		}),
		Compare = e(Cell, {
			order = 1,
			size = size,
			make = Icons.compare,
			bg = theme.panel,
			fg = theme.secondaryIcon,
			dim = false,
			keyCap = if showKeys then "B" else nil,
			onInputBegan = function(_rbx: GuiObject, input: InputObject)
				if isPress(input) then
					holdCompare(input)
				end
			end,
			onInputEnded = function(_rbx: GuiObject, input: InputObject)
				if isPress(input) then
					releaseCompare()
				end
			end,
		}),
	}
	local starsW = 5 * size + 4 * GAP
	if m.own then
		row.Own = e("Frame", {
			LayoutOrder = 2,
			Size = UDim2.fromOffset(starsW, size),
			BackgroundColor3 = theme.panel,
			BackgroundTransparency = 0.3,
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
			Stroke = e("UIStroke", { Color = theme.stroke, Thickness = 2, Transparency = theme.strokeTransparency }),
			Glyph = e(Icon, {
				make = Icons.house,
				color = theme.accent,
				size = math.floor(size * 0.6),
				anchor = Vector2.new(0.5, 0.5),
				position = UDim2.fromScale(0.5, 0.5),
			}),
		})
	else
		local stars: { [string]: any } = {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, GAP),
			}),
			Scale = e("UIScale", { ref = scaleRef }),
		}
		for n = 1, VoteBarModel.STARS do
			local lit = VoteBarModel.isLit(m, n)
			stars["Star" .. n] = e(Cell, {
				order = n,
				size = size,
				make = if lit then Icons.starFilled else Icons.star,
				bg = if lit then theme.accent else theme.panel,
				fg = if lit then theme.accentInk else theme.secondaryIcon,
				dim = not m.active,
				keyCap = if showKeys then tostring(n) else nil,
				onActivated = function()
					vote(n)
				end,
			})
		end
		row.Stars = e("Frame", {
			ref = rowRef,
			LayoutOrder = 2,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(starsW, size),
		}, stars)
	end

	return e("Frame", {
		Name = "VoteBar",
		AnchorPoint = Vector2.new(0.5, 1),
		-- centred between the safe left and right margins
		-- key caps hang 19 px under the buttons, so lift the bar by that much when they show
		Position = UDim2.new(
			0.5,
			(edges.bottomLeft.x - edges.bottomRight.x) / 2,
			1,
			-edges.bottomLeft.y - (if showKeys then CAP_ROOM else 0)
		),
		Size = UDim2.fromOffset(rowW, size + DOT_ROW + GAP),
		BackgroundTransparency = 1,
	}, {
		Dots = e("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, DOT_ROW),
		}, dots),
		Row = e("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(rowW, size),
		}, row),
	})
end

return VoteBar
