--!strict
-- Results screen (phase 3 decision 15, task 13): a full-screen panel over the player's own house.
-- Act 1 ticks every house's stars and sorts the rows; act 2 opens the receipts from last place up;
-- then the podium enlarges the top three, first in the accent colour. All timing and order come
-- from ResultsModel. Names, star values and signed points only, never multipliers (hard rule 2),
-- no sentences (hard rule 3). The player's own row is outlined and matched by plot slot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Report = require(ReplicatedStorage.Shared.ui.Report)
local SafeEdges = require(ReplicatedStorage.Shared.ui.SafeEdges)
local ResultsModel = require(ReplicatedStorage.Shared.ui.ResultsModel)
local ZoneClient = require("../../round/ZoneClient")
local Types = require(ReplicatedStorage.Shared.Types)
local Icon = require("./Icon")
local Icons = require("../Icons")
local Metrics = require("./Metrics")
local Theme = require("../Theme")
local useEdges = require("./useEdges")
local useServerNow = require("./useServerNow")
local useTheme = require("./useTheme")
local useUi = require("./useUi")
local useViewport = require("./useViewport")

local e = React.createElement

export type Props = {
	-- the player's own house slot (Player attribute PlotSlot)
	ownSlot: number?,
}

local function signed(points: number): string
	if points > 0 then
		return "+" .. tostring(points)
	end
	return tostring(points) -- negatives carry their own sign
end

local function fixDef(id: string?): Report.FixDef?
	if id == nil then
		return nil
	end
	for _, def in ZoneClient.get().fixes or {} do
		if def.id == id then
			return def
		end
	end
	return nil
end

local function iconFor(name: string): (Color3?) -> Frame
	local make = (Icons :: any)[name]
	return if type(make) == "function" then make else Icons.clipboard
end

local function Receipt(props: { lines: { Types.ReceiptLineLite }, textSize: number, icon: number })
	local theme = useTheme()
	local children: { [string]: any } = {
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 4),
		}),
	}
	for i, line in props.lines do
		local def = if line.kind == "UnfixedFix" then fixDef(line.fixId) else nil
		local label: string
		local glyph: (Color3?) -> Frame
		if line.kind == "Design" then
			label = if line.stars ~= nil then string.format("%.1f", line.stars) else ""
			glyph = Icons.starFilled
		elseif line.kind == "UnfixedFix" then
			label = if def ~= nil then Report.label(def) else ""
			glyph = if def ~= nil then iconFor(def.icon) else Icons.clipboard
		elseif line.kind == "OverBudget" then
			label = "$"
			glyph = Icons.arrowUp
		else
			label = "$"
			glyph = Icons.arrowDown
		end
		children["Line" .. i] = e("Frame", {
			LayoutOrder = i,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, props.icon + 4),
		}, {
			Glyph = e(Icon, {
				make = glyph,
				color = if line.points < 0 then theme.muted else theme.ink,
				size = props.icon,
				anchor = Vector2.new(0, 0.5),
				position = UDim2.new(0, 0, 0.5, 0),
			}),
			Label = e("TextLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(props.icon + 8, 0),
				Size = UDim2.new(0.6, -(props.icon + 8), 1, 0),
				FontFace = Theme.fontMedium,
				Text = label,
				TextSize = props.textSize,
				TextColor3 = theme.ink,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			Points = e("TextLabel", {
				AnchorPoint = Vector2.new(1, 0),
				BackgroundTransparency = 1,
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.new(0.4, 0, 1, 0),
				FontFace = Theme.fontBold,
				Text = signed(line.points),
				TextSize = props.textSize,
				TextColor3 = theme.points,
				TextXAlignment = Enum.TextXAlignment.Right,
			}),
		})
	end
	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, children)
end

local function ResultRowView(props: {
	view: ResultsModel.RowView,
	order: number,
	own: boolean,
	big: boolean,
})
	local theme = useTheme()
	local v = props.view
	local first = v.podium == 1
	local scale = if v.podium ~= nil then 1.35 else 1
	local base = if props.big then 52 else 40
	local h = math.floor(base * scale)
	local text = math.floor((if props.big then 24 else 18) * scale)
	local ink = if first then theme.accentInk else theme.ink
	local bg = if first then theme.accent else theme.panel

	return e("Frame", {
		LayoutOrder = props.order,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, {
		Layout = e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }),
		Head = e("Frame", {
			LayoutOrder = 1,
			BackgroundColor3 = bg,
			BackgroundTransparency = if first then 0 else theme.panelTransparency,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, h),
		}, {
			Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
			Stroke = e("UIStroke", {
				Color = if props.own then theme.accent else theme.stroke,
				Thickness = if props.own then 4 else 2,
				Transparency = if props.own then 0 else theme.strokeTransparency,
			}),
			Pad = e("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
			Rank = if v.podium ~= nil
				then e("TextLabel", {
					BackgroundTransparency = 1,
					Size = UDim2.new(0, text * 1.5, 1, 0),
					FontFace = Theme.fontBold,
					Text = tostring(v.podium),
					TextSize = text,
					TextColor3 = ink,
				})
				else nil,
			Name = e("TextLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(if v.podium ~= nil then text * 1.5 + 4 else 0, 0),
				Size = UDim2.new(0.5, if v.podium ~= nil then -(text * 1.5 + 4) else 0, 1, 0),
				FontFace = Theme.fontBold,
				Text = v.name,
				TextSize = text,
				TextColor3 = ink,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}),
			Stars = e("Frame", {
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(if v.points ~= nil then 0.84 else 1, 0, 0, 0),
				Size = UDim2.new(0.26, 0, 1, 0),
			}, {
				Layout = e("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Right,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 4),
				}),
				Value = e("TextLabel", {
					LayoutOrder = 1,
					AutomaticSize = Enum.AutomaticSize.X,
					BackgroundTransparency = 1,
					Size = UDim2.fromOffset(0, h),
					FontFace = Theme.fontBold,
					Text = string.format("%.1f", v.stars),
					TextSize = text,
					TextColor3 = ink,
				}),
				Glyph = e(Icon, {
					order = 2,
					make = Icons.starFilled,
					color = if first then theme.accentInk else theme.points,
					size = math.floor(text * 0.9),
				}),
			}),
			Points = if v.points ~= nil
				then e("TextLabel", {
					AnchorPoint = Vector2.new(1, 0),
					BackgroundTransparency = 1,
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.new(0.16, 0, 1, 0),
					FontFace = Theme.fontBold,
					Text = signed(v.points),
					TextSize = text,
					TextColor3 = if first then theme.accentInk else theme.points,
					TextXAlignment = Enum.TextXAlignment.Right,
				})
				else nil,
		}),
		Receipt = if v.current and #v.lines > 0
			then e("Frame", {
				LayoutOrder = 2,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}, {
				Pad = e("UIPadding", { PaddingLeft = UDim.new(0, 24), PaddingRight = UDim.new(0, 12) }),
				Lines = e(
					Receipt,
					{ lines = v.lines, textSize = if props.big then 20 else 16, icon = if props.big then 24 else 20 }
				),
			})
			else nil,
	})
end

-- One plain row for a good find the player never revealed, the same look as a result row.
local function MissedRow(props: { text: string, order: number, big: boolean })
	local theme = useTheme()
	local h = if props.big then 52 else 40
	return e("Frame", {
		LayoutOrder = props.order,
		BackgroundColor3 = theme.panel,
		BackgroundTransparency = theme.panelTransparency,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, h),
	}, {
		Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
		Stroke = e("UIStroke", {
			Color = theme.stroke,
			Thickness = 2,
			Transparency = theme.strokeTransparency,
		}),
		Pad = e("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
		Text = e("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			FontFace = Theme.fontBold,
			Text = props.text,
			TextSize = if props.big then 24 else 18,
			TextColor3 = theme.ink,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
	})
end

local function ResultsScreen(props: Props)
	local theme = useTheme()
	local round = useUi(function(s)
		return s.round
	end)
	local missed = useUi(function(s)
		return s.snapshot.missed
	end)
	local viewport = useViewport()
	local edges = useEdges()
	local now = useServerNow(0.05)
	if round == nil or round.phase ~= "results" or round.results == nil then
		return nil
	end
	local rows = round.results :: { Types.ResultRow }
	-- both ends come from the server, so the client never guesses the results length
	local length = math.max(round.endsAt - round.startsAt, 0)
	local elapsed = math.clamp(now - round.startsAt, 0, length)
	local model = ResultsModel.build(rows, length, elapsed)
	local big = Metrics.isBig(viewport.Y)
	local pad = math.max(edges.cornerPad, edges.sideSafe) + 16
	local top = SafeEdges.contentTop(edges)

	local list: { [string]: any } = {
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8),
		}),
	}
	for i, view in model.rows do
		list["Row" .. view.slot] = e(ResultRowView, {
			view = view,
			order = i,
			own = props.ownSlot ~= nil and view.slot == props.ownSlot,
			big = big,
		})
	end

	if props.ownSlot ~= nil and missed ~= nil then
		for i, id in missed do
			list["Missed" .. id] =
				e(MissedRow, { text = ResultsModel.missedLabel(id), order = #model.rows + i, big = big })
		end
	end

	return e("Frame", {
		Name = "ResultsScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = theme.panel,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		ZIndex = 20,
	}, {
		Scroll = e("ScrollingFrame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, top),
			Size = UDim2.new(1, -2 * pad, 1, -(top + pad)),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 4,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
		}, {
			Limit = e("UISizeConstraint", { MaxSize = Vector2.new(720, math.huge) }),
			Pad = e(
				"UIPadding",
				{ PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingRight = UDim.new(0, 8) }
			),
			List = e("Frame", {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}, list),
		}),
	})
end

return ResultsScreen
