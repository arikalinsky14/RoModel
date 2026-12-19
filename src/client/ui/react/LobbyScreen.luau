--!strict
-- Lobby: a full-screen panel over the orbiting house with the countdown and one chip per human.
-- Waiting (endsAt 0) shows three quiet dots and no number. No text beyond the number and names.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local BriefLines = require(ReplicatedStorage.Shared.ui.BriefLines)
local SafeEdges = require(ReplicatedStorage.Shared.ui.SafeEdges)
local Metrics = require("./Metrics")
local Theme = require("../Theme")
local useEdges = require("./useEdges")
local useServerNow = require("./useServerNow")
local useTheme = require("./useTheme")
local useUi = require("./useUi")
local useViewport = require("./useViewport")

local e = React.createElement

local MAX_CHIPS = 12

local function LobbyScreen()
	local theme = useTheme()
	local round = useUi(function(s)
		return s.round
	end)
	local viewport = useViewport()
	local edges = useEdges()
	local now = useServerNow(0.25)
	if round == nil or round.phase ~= "lobby" then
		return nil
	end
	local big = Metrics.isBig(viewport.Y)
	local seconds = BriefLines.seconds(round.endsAt, now)
	local names = BriefLines.chips(round.humans, MAX_CHIPS)
	local pad = math.max(edges.cornerPad, edges.sideSafe) + 16
	local top = SafeEdges.contentTop(edges)
	local chipH = if big then 48 else Theme.minTouch

	local chips: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Wraps = true,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Top,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
	}
	for i, name in names do
		chips["Chip" .. i] = e("Frame", {
			LayoutOrder = i,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, chipH),
			BackgroundColor3 = theme.panel,
			BackgroundTransparency = theme.panelTransparency,
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Stroke = e("UIStroke", {
				Color = theme.stroke,
				Transparency = theme.strokeTransparency,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			Pad = e("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16) }),
			Name = e("TextLabel", {
				BackgroundTransparency = 1,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromScale(0, 1),
				FontFace = Theme.fontMedium,
				Text = name,
				TextSize = if big then 22 else 16,
				TextColor3 = theme.ink,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}, { Limit = e("UISizeConstraint", { MaxSize = Vector2.new(260, math.huge) }) }),
		})
	end

	local dots: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 12),
		}),
	}
	for i = 1, 3 do
		dots["Dot" .. i] = e("Frame", {
			LayoutOrder = i,
			Size = UDim2.fromOffset(12, 12),
			BackgroundColor3 = theme.ink,
			BackgroundTransparency = 0.5,
			BorderSizePixel = 0,
		}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	end

	return e("Frame", {
		Name = "LobbyScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 20,
	}, {
		Dim = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = theme.panel,
			BackgroundTransparency = 0.78, -- a light scrim: the walk-through shows through
			BorderSizePixel = 0,
			Active = false,
		}, {
			Body = e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, top),
				Size = UDim2.new(1, -2 * pad, 1, -(top + pad)),
				BackgroundTransparency = 1,
			}, {
				Layout = e("UIListLayout", {
					SortOrder = Enum.SortOrder.LayoutOrder,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, if big then 32 else 16),
				}),
				Count = if seconds ~= nil
					then e("TextLabel", {
						Name = "Countdown",
						LayoutOrder = 1,
						BackgroundTransparency = 1,
						Size = UDim2.fromScale(1, if big then 0.3 else 0.34),
						FontFace = Theme.fontBold,
						Text = tostring(seconds),
						TextScaled = true,
						TextColor3 = theme.accent,
						TextStrokeTransparency = 0.5, -- readable over the walk
					}, { Limit = e("UITextSizeConstraint", { MinTextSize = 24, MaxTextSize = 160 }) })
					else e("Frame", {
						Name = "Waiting",
						LayoutOrder = 1,
						BackgroundTransparency = 1,
						Size = UDim2.new(1, 0, 0, 48),
					}, dots),
				Chips = e("Frame", {
					Name = "Chips",
					LayoutOrder = 2,
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
				}, chips),
			}),
		}),
	})
end

return LobbyScreen
