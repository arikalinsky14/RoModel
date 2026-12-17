--!strict
-- Timer pill (top centre) and the budget bar with the points chip and report clipboard under it
-- (top right). The ReactHud ScreenGui uses
-- CoreUISafeInsets, so everything here already sits below Roblox's top bar buttons and clear of
-- the notch. No explanatory text: dollars, one state word, signed points, glyphs, m:ss.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local React = require(ReplicatedStorage.Packages.React)
local Budget = require(ReplicatedStorage.Shared.reno.Budget)
local Money = require(ReplicatedStorage.Shared.ui.Money)
local Scoring = require(ReplicatedStorage.Shared.Scoring)
local TestZone = require(ReplicatedStorage.Shared.zones.TestZone)
local Haptics = require("../Haptics")
local InputActions = require("../../input/InputActions")
local Icon = require("./Icon")
local Icons = require("../Icons")
local InspectorReport = require("./InspectorReport")
local Metrics = require("./Metrics")
local Theme = require("../Theme")
local UiStore = require("../UiStore")
local useTheme = require("./useTheme")
local useUi = require("./useUi")
local useViewport = require("./useViewport")

local e = React.createElement
-- the React package types its hooks loosely; treat them as untyped
local useState: any = React.useState
local useEffect: any = React.useEffect

local BAR_CAP = 1.25 -- the track spans this multiple of the budget
local URGENT_SECONDS = 60
local DASH, GAP, THICK = 6, 4, 2
local RECEIPT_WIDTH = 200

local function stateColor(theme: Theme.Tokens, state: string): Color3
	if state == "Under" then
		return theme.under
	elseif state == "Near" then
		return theme.points
	end
	return theme.over
end

local fixIconById: { [string]: string } = {}
for _, fix in TestZone.fixes or {} do
	fixIconById[fix.id] = fix.icon
end

local function signed(n: number): string
	if n > 0 then
		return "+" .. tostring(n)
	end
	return tostring(n) -- "0" or "-62"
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

-- Dashed rectangle outline, drawn as short frames along the four edges.
local function DashedBorder(props: { color: Color3, size: Vector2 })
	local children: { [string]: any } = {}
	local w, h = props.size.X, props.size.Y
	local function edge(name: string, x: number, y: number, horizontal: boolean, length: number)
		local pos = 0
		local i = 0
		while pos < length do
			local seg = math.min(DASH, length - pos)
			i += 1
			children[name .. i] = e("Frame", {
				BackgroundColor3 = props.color,
				BorderSizePixel = 0,
				Position = if horizontal then UDim2.fromOffset(x + pos, y) else UDim2.fromOffset(x, y + pos),
				Size = if horizontal then UDim2.fromOffset(seg, THICK) else UDim2.fromOffset(THICK, seg),
			})
			pos += DASH + GAP
		end
	end
	if w > 0 and h > 0 then
		edge("t", 0, 0, true, w)
		edge("b", 0, h - THICK, true, w)
		edge("l", 0, 0, false, h)
		edge("r", w - THICK, 0, false, h)
	end
	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
	}, children)
end

-- A panel with a muted, dashed outline that measures itself.
local function DashedPanel(props: { children: any, size: UDim2?, order: number?, auto: boolean? })
	local theme = useTheme()
	local abs, setAbs = useState(Vector2.zero)
	return e("Frame", {
		BackgroundColor3 = theme.panel,
		BackgroundTransparency = theme.panelTransparency,
		BorderSizePixel = 0,
		AutomaticSize = if props.auto then Enum.AutomaticSize.XY else Enum.AutomaticSize.None,
		Size = props.size or UDim2.fromOffset(0, 0),
		LayoutOrder = props.order or 0,
		[React.Change.AbsoluteSize] = function(rbx: Frame)
			setAbs(rbx.AbsoluteSize)
		end,
	}, {
		Border = e(DashedBorder, { color = theme.muted, size = abs }),
		Content = e(React.Fragment, nil, props.children),
	})
end

local function row(order: number, height: number, children: any)
	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, height),
		LayoutOrder = order,
	}, {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		}),
		Items = e(React.Fragment, nil, children),
	})
end

local function label(text: string, size: number, color: Color3, order: number, width: number?)
	return e("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = Theme.fontBold,
		Text = text,
		TextSize = size,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutomaticSize = if width then Enum.AutomaticSize.Y else Enum.AutomaticSize.XY,
		Size = if width then UDim2.fromOffset(width, size + 4) else UDim2.fromOffset(0, 0),
		LayoutOrder = order,
	})
end

-- Star outline with the preview star count inside it.
local function StarWithFour(props: { size: number, color: Color3, order: number })
	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(props.size, props.size),
		LayoutOrder = props.order,
	}, {
		Star = e(Icon, { make = Icons.star, color = props.color, size = props.size }),
		Four = e("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0, 0.06),
			FontFace = Theme.fontBold,
			Text = tostring(math.floor(Budget.PREVIEW_STARS)),
			TextSize = math.floor(props.size * 0.5),
			TextColor3 = props.color,
		}),
	})
end

-- A compact card with an explicit width and height, so the rows and the rule (scale width) fill
-- the card and not the screen. Rows are not touch targets, so phones pack them tight enough for
-- every line to fit under the points chip.
local function DraftReceipt(props: { receipt: Scoring.Receipt, m: any, order: number })
	local theme = useTheme()
	local m = props.m
	local rowHeight = if m.big then 32 else 20
	local iconSize = if m.big then m.icon else 18
	local rowGap = if m.big then 2 else 1
	local padY = if m.big then 6 else 4
	-- every line plus the total row, the rule, and the gaps between them
	local rowCount = #props.receipt.lines + 1
	local height = rowCount * rowHeight + THICK + rowCount * rowGap + 2 * padY
	local rows: { [string]: any } = {}
	local order = 0
	for _, line in props.receipt.lines do
		order += 1
		local glyph
		if line.kind == "Design" then
			glyph = e(StarWithFour, { size = iconSize, color = theme.muted, order = 1 })
		elseif line.kind == "UnfixedFix" then
			local name = fixIconById[line.fixId or ""] or "clipboard"
			local make = (Icons :: any)[name] or Icons.clipboard
			glyph = e(Icon, { make = make, color = theme.muted, size = iconSize, order = 1 })
		else
			glyph = e("TextLabel", {
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(iconSize, iconSize),
				FontFace = Theme.fontMedium,
				Text = "$",
				TextSize = m.text,
				TextColor3 = theme.muted,
				LayoutOrder = 1,
			})
		end
		rows["Line" .. order] = row(order, rowHeight, {
			Glyph = glyph,
			Points = label(
				if line.kind == "Design" then tostring(line.points) else signed(line.points),
				m.text,
				theme.ink,
				2
			),
		})
	end
	rows.Rule = e("Frame", {
		BackgroundColor3 = theme.muted,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, THICK),
		LayoutOrder = order + 1,
	})
	rows.Total = row(order + 2, rowHeight, {
		Total = label(tostring(props.receipt.final), m.text, theme.ink, 1),
	})
	return e(DashedPanel, { size = UDim2.fromOffset(RECEIPT_WIDTH, height), order = props.order }, {
		Draft = e("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
		}, {
			Layout = e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, rowGap) }),
			Pad = e("UIPadding", {
				PaddingLeft = UDim.new(0, 10),
				PaddingRight = UDim.new(0, 10),
				PaddingTop = UDim.new(0, padY),
				PaddingBottom = UDim.new(0, padY),
			}),
			Rows = e(React.Fragment, nil, rows),
		}),
	})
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
local function TimerPill(props: { m: any, seconds: number, urgent: boolean, margin: number })
	local theme = useTheme()
	local m = props.m
	local digits = useDigitWidth(m.text)
	local pad, gap = 10, 6
	local color = if props.urgent then theme.over else theme.ink
	return e("Frame", {
		Name = "Timer",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, props.margin),
		Size = UDim2.fromOffset(2 * pad + m.icon + gap + digits, m.row),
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
			reportOpen = s.reportOpen,
			receiptOpen = s.receiptOpen,
		}
	end)
	local viewport = useViewport()
	local m = metricsFor(viewport)
	local margin = Metrics.margin(viewport.Y)
	local open = ui.receiptOpen
	local function setOpen(v: boolean)
		UiStore.set({ receiptOpen = v })
	end
	local hovering, setHovering = useState(false)
	local remaining = useRemaining(ui.endsAt, ui.locked)

	local hoverOk = InputActions.preferred() == "KeyboardAndMouse"
	local hasBudget = ui.budget > 0

	local extra = ui.delta or ui.ghostCost or 0
	local landing = ui.spent + extra
	local shown = if extra ~= 0 then landing else ui.spent
	local safeBudget = if hasBudget then ui.budget else 1
	local state = Scoring.barState(shown, safeBudget)
	local color = stateColor(theme, state)
	local points = Budget.previewPoints(shown, safeBudget, ui.fixes)
	local receipt = Budget.draftReceipt(shown, safeBudget, ui.fixes)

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

	-- opening the report closes the draft receipt
	useEffect(function()
		if ui.reportOpen then
			setOpen(false)
		end
	end, { ui.reportOpen } :: { any })

	if not hasBudget then
		return nil
	end

	local fillRatio = math.min(ui.spent / ui.budget, BAR_CAP) / BAR_CAP
	local landRatio = math.min(math.max(landing, 0) / ui.budget, BAR_CAP) / BAR_CAP
	local lo, hi = math.min(fillRatio, landRatio), math.max(fillRatio, landRatio)
	local urgent = remaining <= URGENT_SECONDS and not ui.locked
	local showReceipt = (open or hovering) and not ui.reportOpen

	local pointsText = signed(points)

	local bar = e("Frame", {
		Name = "Budget",
		BackgroundTransparency = 1,
		ZIndex = 5,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -margin, 0, margin),
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
	}, {
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 6),
		}),
		Budget = e("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(m.barWidth, m.row),
			LayoutOrder = 1,
		}, {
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
			State = e("TextLabel", {
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 0, 0, m.text + 4),
				Size = UDim2.new(0.28, 0, 0, m.barHeight + 4),
				FontFace = Theme.fontMedium,
				Text = state,
				TextSize = m.small,
				TextColor3 = color,
				TextXAlignment = Enum.TextXAlignment.Right,
			}),
		}),
		Chips = e("Frame", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.fromOffset(0, 0),
			LayoutOrder = 2,
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 8),
			}),
			Points = e("TextButton", {
				AutoButtonColor = false,
				BackgroundTransparency = 1,
				Text = "",
				AutomaticSize = Enum.AutomaticSize.XY,
				Size = UDim2.fromOffset(0, m.row),
				LayoutOrder = 1,
				[React.Event.Activated] = function()
					-- the report and the draft receipt never show together
					UiStore.set({ reportOpen = false })
					setOpen(not open)
				end,
				[React.Event.MouseEnter] = if hoverOk
					then function()
						setHovering(true)
					end
					else nil,
				[React.Event.MouseLeave] = if hoverOk
					then function()
						setHovering(false)
					end
					else nil,
			}, {
				Panel = e(DashedPanel, { auto = true }, {
					Row = e("Frame", {
						BackgroundTransparency = 1,
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, m.row),
					}, {
						Layout = e("UIListLayout", {
							FillDirection = Enum.FillDirection.Horizontal,
							VerticalAlignment = Enum.VerticalAlignment.Center,
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 6),
						}),
						Pad = e("UIPadding", {
							PaddingLeft = UDim.new(0, 10),
							PaddingRight = UDim.new(0, 10),
						}),
						Star = e(StarWithFour, { size = m.icon, color = theme.muted, order = 1 }),
						Points = label(pointsText, m.text, theme.ink, 2),
					}),
				}),
			}),
			Clipboard = e(InspectorReport.Button, { m = m, order = 2 }),
		}),
		Report = e(InspectorReport.Panel, { m = m, order = 3 }),
		Receipt = if showReceipt then e(DraftReceipt, { receipt = receipt, m = m, order = 4 }) else nil,
	})
	-- tap away closes the draft receipt
	return e(React.Fragment, nil, {
		Away = if open
			then e("TextButton", {
				AutoButtonColor = false,
				BackgroundTransparency = 1,
				Text = "",
				Size = UDim2.fromScale(1, 1),
				ZIndex = 1,
				[React.Event.Activated] = function()
					setOpen(false)
				end,
			})
			else nil,
		Timer = e(TimerPill, { m = m, seconds = remaining, urgent = urgent, margin = margin }),
		Bar = bar,
	})
end

return TopBar
