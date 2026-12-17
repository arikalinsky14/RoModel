--!strict
-- Timer pill (top centre) and the budget bar with the to-do panel under it (top right). The
-- ReactHud ScreenGui ignores the Roblox insets; positions come from the live screen edges
-- (SafeEdges): in the Roblox top bar row where it is free, clear of the display corners and of
-- the island band. No explanatory text: dollars, signed points, glyphs, m:ss.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local React = require(ReplicatedStorage.Packages.React)
local Money = require(ReplicatedStorage.Shared.ui.Money)
local Scoring = require(ReplicatedStorage.Shared.Scoring)
local ZoneClient = require("../../round/ZoneClient")
local SafeEdges = require(ReplicatedStorage.Shared.ui.SafeEdges)
local TodoModel = require(ReplicatedStorage.Shared.ui.TodoModel)
local Haptics = require("../Haptics")
local Icon = require("./Icon")
local Icons = require("../Icons")
local Metrics = require("./Metrics")
local Theme = require("../Theme")
local TodoPanel = require("./TodoPanel")
local useEdges = require("./useEdges")
local useTheme = require("./useTheme")
local useUi = require("./useUi")
local useViewport = require("./useViewport")

local e = React.createElement
-- the React package types its hooks loosely; treat them as untyped
local useState: any = React.useState
local useEffect: any = React.useEffect

local BAR_CAP = 1.25 -- the track spans this multiple of the budget
local URGENT_SECONDS = 60

local function stateColor(theme: Theme.Tokens, state: string): Color3
	if state == "Under" then
		return theme.under
	elseif state == "Near" then
		return theme.points
	end
	return theme.over
end

local function clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- Sizes by viewport: phones get compact text, large screens get larger, touch targets stay 44+.
local function metricsFor(viewport: Vector2)
	local big = Metrics.isBig(viewport.Y)
	return {
		big = big,
		text = if big then 20 else 14,
		small = if big then 16 else 12,
		barWidth = math.clamp(viewport.X * 0.28, 190, 380),
		barHeight = if big then 18 else 12,
		row = if big then 52 else Theme.minTouch,
		icon = if big then 28 else 22,
	}
end

-- Seconds left until endsAt (server clock), refreshed a few times a second.
local function useRemaining(endsAt: number?, locked: boolean): number
	local now, setNow = useState(function()
		return workspace:GetServerTimeNow()
	end)
	useEffect(function()
		local alive = true
		task.spawn(function()
			while alive do
				task.wait(0.25)
				if alive then
					setNow(workspace:GetServerTimeNow())
				end
			end
		end)
		return function()
			alive = false
		end
	end, {})
	if locked or endsAt == nil then
		return 0
	end
	return math.max(0, endsAt - now)
end

-- Width of the m:ss text for "0:00" at this size, measured once per size. Falls back to an
-- estimate when the font is not ready. The label keeps this width as the digits change.
local function useDigitWidth(textSize: number): number
	local estimate = math.ceil(textSize * 2.4)
	local width, setWidth = useState(estimate)
	useEffect(function()
		local alive = true
		task.spawn(function()
			local params = Instance.new("GetTextBoundsParams")
			params.Text = "0:00"
			params.Font = Theme.fontBold
			params.Size = textSize
			params.Width = 10000
			local ok, bounds = pcall(function()
				return TextService:GetTextBoundsAsync(params)
			end)
			if alive and ok and bounds.X > 0 then
				setWidth(math.ceil(bounds.X) + 2)
			end
		end)
		return function()
			alive = false
		end
	end, { textSize } :: { any })
	return width
end

-- Clock icon and m:ss in a fixed-size pill, so a tick never moves anything.
local function TimerPill(props: { m: any, seconds: number, urgent: boolean, top: number, edges: SafeEdges.Edges })
	local theme = useTheme()
	local m = props.m
	local digits = useDigitWidth(m.text)
	local pad, gap = 10, 6
	local color = if props.urgent then theme.over else theme.ink
	local width = 2 * pad + m.icon + gap + digits
	return e("Frame", {
		Name = "Timer",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(SafeEdges.timerCenterX(props.edges, width), props.top),
		Size = UDim2.fromOffset(width, m.row),
		BackgroundColor3 = theme.panel,
		BackgroundTransparency = theme.panelTransparency,
		BorderSizePixel = 0,
		ZIndex = 5,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Stroke = e("UIStroke", {
			Color = theme.stroke,
			Transparency = theme.strokeTransparency,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		Clock = e("Frame", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, pad, 0.5, 0),
			Size = UDim2.fromOffset(m.icon, m.icon),
		}, { Icon = e(Icon, { make = Icons.clock, color = color, size = m.icon }) }),
		Time = e("TextLabel", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, pad + m.icon + gap, 0.5, 0),
			Size = UDim2.fromOffset(digits, m.text + 4),
			FontFace = Theme.fontBold,
			Text = clock(props.seconds),
			TextSize = m.text,
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
	})
end

local function TopBar()
	local theme = useTheme()
	local ui = useUi(function(s)
		return {
			spent = s.snapshot.spent,
			budget = s.snapshot.budget,
			fixes = s.snapshot.fixes,
			locked = s.snapshot.locked,
			delta = if s.preview then s.preview.delta else nil,
			ghostCost = s.ghostCost,
			endsAt = s.endsAt,
		}
	end)
	local viewport = useViewport()
	local m = metricsFor(viewport)
	local edges = useEdges()
	local remaining = useRemaining(ui.endsAt, ui.locked)

	local hasBudget = ui.budget > 0

	local extra = ui.delta or ui.ghostCost or 0
	local landing = ui.spent + extra
	local shown = if extra ~= 0 then landing else ui.spent
	local safeBudget = if hasBudget then ui.budget else 1
	local state = Scoring.barState(shown, safeBudget)
	local color = stateColor(theme, state)
	local model = TodoModel.build(ZoneClient.get(), shown, safeBudget, ui.fixes)

	-- one haptic pulse per crossing into Over, none again until it leaves Over.
	-- The first state seen with a real budget only seeds the watcher.
	local watcherRef = React.useRef(nil :: ((string) -> ())?)
	useEffect(function()
		if not hasBudget then
			return
		end
		-- only the committed spend counts, not a preview of it
		local committed = Scoring.barState(ui.spent, ui.budget)
		if watcherRef.current == nil then
			watcherRef.current = Haptics.newOverWatcher(Haptics.over, committed)
		else
			watcherRef.current(committed)
		end
	end, { ui.spent, ui.budget } :: { any })

	if not hasBudget then
		return nil
	end

	local fillRatio = math.min(ui.spent / ui.budget, BAR_CAP) / BAR_CAP
	local landRatio = math.min(math.max(landing, 0) / ui.budget, BAR_CAP) / BAR_CAP
	local lo, hi = math.min(fillRatio, landRatio), math.max(fillRatio, landRatio)
	local urgent = remaining <= URGENT_SECONDS and not ui.locked

	-- budget bar and to-do panel share one right inset, from their combined vertical span
	local spanH = m.row + 12
	if #model.rows > 0 then
		spanH += 6 + m.row + math.min(#model.rows, 4) * (m.icon + 6)
	end
	local rightInset = SafeEdges.sideForEdges(edges, edges.topRight.y, edges.topRight.y + spanH)

	local bar = e("Frame", {
		Name = "Budget",
		BackgroundTransparency = 1,
		ZIndex = 5,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -rightInset, 0, edges.topRight.y),
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
	}, {
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 6),
		}),
		Budget = e("Frame", {
			BackgroundColor3 = theme.panel,
			BackgroundTransparency = theme.panelTransparency,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(m.barWidth, m.row + 12),
			LayoutOrder = 1,
		}, {
			Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
			Stroke = e("UIStroke", { Color = theme.stroke, Thickness = 2, Transparency = theme.strokeTransparency }),
			Pad = e("UIPadding", {
				PaddingLeft = UDim.new(0, 10),
				PaddingRight = UDim.new(0, 10),
				PaddingTop = UDim.new(0, 6),
				PaddingBottom = UDim.new(0, 6),
			}),
			Figures = e("TextLabel", {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, m.text + 2),
				FontFace = Theme.fontBold,
				Text = Money.format(ui.spent) .. " / " .. Money.format(ui.budget),
				TextSize = m.text,
				TextColor3 = theme.ink,
				TextXAlignment = Enum.TextXAlignment.Right,
			}),
			Track = e("Frame", {
				BackgroundColor3 = theme.track,
				BackgroundTransparency = theme.trackTransparency,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(0, m.text + 6),
				Size = UDim2.new(0.72, 0, 0, m.barHeight),
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				Fill = e("Frame", {
					BackgroundColor3 = color,
					BorderSizePixel = 0,
					Size = UDim2.fromScale(fillRatio, 1),
				}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
				Landing = if hi > lo
					then e("Frame", {
						BackgroundColor3 = color,
						BackgroundTransparency = 0.55,
						BorderSizePixel = 0,
						Position = UDim2.fromScale(lo, 0),
						Size = UDim2.fromScale(hi - lo, 1),
					})
					else nil,
				BudgetMark = e("Frame", {
					BackgroundColor3 = theme.ink,
					BorderSizePixel = 0,
					Position = UDim2.new(1 / BAR_CAP, -1, 0, -2),
					Size = UDim2.new(0, 2, 1, 4),
				}),
			}),
			Tag = if model.tag ~= nil
				then e("TextLabel", {
					BackgroundColor3 = theme.panel,
					BackgroundTransparency = theme.panelTransparency,
					BorderSizePixel = 0,
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0.72, 6, 0, m.text + 6 + m.barHeight / 2),
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, m.barHeight + 6),
					FontFace = Theme.fontBold,
					Text = TodoModel.signed(model.tag),
					TextSize = m.small,
					TextColor3 = if model.tag < 0 then theme.over else theme.points,
				}, {
					Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
					Pad = e("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
				})
				else nil,
		}),
		Todo = e(TodoPanel, { model = model, m = m, width = m.barWidth, order = 2 }),
	})
	return e(React.Fragment, nil, {
		Timer = e(TimerPill, { m = m, seconds = remaining, urgent = urgent, top = edges.topCenterY, edges = edges }),
		Bar = bar,
	})
end

return TopBar
