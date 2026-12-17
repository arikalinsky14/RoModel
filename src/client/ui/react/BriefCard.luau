--!strict
-- Brief card: client line, two style words, tier word, budget and a countdown, centred over the
-- orbiting house. Shows during brief and fades out over FADE seconds once the phase moves on.
-- Words and numbers only (hard rule 3). One dot per house, no names.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local BriefLines = require(ReplicatedStorage.Shared.ui.BriefLines)
local Types = require(ReplicatedStorage.Shared.Types)
local Zones = require(ReplicatedStorage.Shared.zones.Zones)
local Metrics = require("./Metrics")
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

local FADE = 0.6

-- The brief to draw and how opaque it is: held while phase is brief, then fades and drops. The
-- held brief lives in a ref and the fade effect depends only on being in brief, so a state push
-- during the fade does not restart it.
local function useShown(round: Types.RoundPublic?): (Types.RoundPublic?, number)
	local heldRef = useRef(nil :: Types.RoundPublic?)
	local _, setTick = useState(0)
	local alpha, setAlpha = useState(1)
	local inBrief = round ~= nil and round.phase == "brief" and round.brief ~= nil
	if inBrief then
		heldRef.current = round
	end
	useEffect(function(): any
		if inBrief then
			setAlpha(1)
			return nil
		end
		if heldRef.current == nil then
			return nil
		end
		local alive = true
		task.spawn(function()
			local start = os.clock()
			while alive do
				local a = BriefLines.fade(os.clock() - start, FADE)
				setAlpha(a)
				if a <= 0 then
					heldRef.current = nil
					setTick(function(n: number)
						return n + 1
					end)
					return
				end
				task.wait()
			end
		end)
		return function()
			alive = false
		end
	end, { inBrief } :: { any })
	if inBrief then
		return round, 1
	end
	return heldRef.current, alpha
end

local function BriefCard()
	local theme = useTheme()
	local round = useUi(function(s)
		return s.round
	end)
	local viewport = useViewport()
	local edges = useEdges()
	local now = useServerNow(0.25)
	local shown, alpha = useShown(round)
	if shown == nil or shown.brief == nil then
		return nil
	end
	local big = Metrics.isBig(viewport.Y)
	local lines = BriefLines.lines(shown.brief)
	local seconds = BriefLines.seconds(shown.endsAt, now)
	local pad = math.max(edges.cornerPad, edges.sideSafe) + 16
	local title = if big then 40 else 26
	local body = if big then 28 else 20
	local houses = shown.houseCount or 0
	-- the zone shows as an icon only; an empty icon string draws nothing (hard rule 3)
	local zoneIcon = ""
	if Zones.isZoneId(shown.brief.zone) and table.find(Zones.available(), shown.brief.zone) ~= nil then
		zoneIcon = Zones.get(shown.brief.zone).icon
	end

	local function word(text: string, order: number, filled: boolean)
		return e("TextLabel", {
			LayoutOrder = order,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, Theme.minTouch),
			BackgroundColor3 = if filled then theme.accent else theme.track,
			BackgroundTransparency = if filled then 0 else theme.trackTransparency,
			BorderSizePixel = 0,
			FontFace = Theme.fontBold,
			Text = text,
			TextSize = body,
			TextColor3 = if filled then theme.accentInk else theme.ink,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Pad = e("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }),
		})
	end

	local function row(order: number, children: { [string]: any })
		children.Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 10),
		})
		return e("Frame", {
			LayoutOrder = order,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, Theme.minTouch),
		}, children)
	end

	local dots: { [string]: any } = {}
	for i = 1, houses do
		dots["Dot" .. i] = e("Frame", {
			LayoutOrder = i,
			Size = UDim2.fromOffset(10, 10),
			BackgroundColor3 = theme.ink,
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
		}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	end

	return e("Frame", {
		Name = "BriefCard",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 18,
	}, {
		Card = e("CanvasGroup", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0.8, -2 * pad, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			GroupTransparency = 1 - alpha,
			BackgroundColor3 = theme.panel,
			BackgroundTransparency = theme.panelTransparency,
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
			Stroke = e("UIStroke", { Color = theme.stroke, Thickness = 2, Transparency = theme.strokeTransparency }),
			Limit = e("UISizeConstraint", { MinSize = Vector2.new(240, 0), MaxSize = Vector2.new(640, math.huge) }),
			Pad = e("UIPadding", {
				PaddingLeft = UDim.new(0, 20),
				PaddingRight = UDim.new(0, 20),
				PaddingTop = UDim.new(0, 16),
				PaddingBottom = UDim.new(0, 16),
			}),
			Layout = e("UIListLayout", {
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 12),
			}),
			ZoneIcon = if zoneIcon ~= ""
				then e("ImageLabel", {
					Name = "ZoneIcon",
					LayoutOrder = 0,
					BackgroundTransparency = 1,
					Size = UDim2.fromOffset(title + 16, title + 16),
					Image = zoneIcon,
					ImageColor3 = theme.ink,
				})
				else nil,
			Client = e("TextLabel", {
				LayoutOrder = 1,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, title + 8),
				FontFace = Theme.fontBold,
				Text = lines.client,
				TextSize = title,
				TextColor3 = theme.ink,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}),
			Styles = row(2, {
				One = word(lines.styles[1] or "", 1, true),
				Two = word(lines.styles[2] or "", 2, true),
			}),
			Money = row(3, {
				Tier = word(lines.tier, 1, false),
				Budget = word(lines.budget, 2, false),
			}),
			Count = if seconds ~= nil
				then e("TextLabel", {
					Name = "Countdown",
					LayoutOrder = 4,
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, title + 8),
					FontFace = Theme.fontBold,
					Text = tostring(seconds),
					TextSize = title,
					TextColor3 = theme.accent,
				})
				else nil,
			Houses = if houses > 0
				then e("Frame", {
					Name = "Houses",
					LayoutOrder = 5,
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 12),
				}, {
					Layout = e("UIListLayout", {
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 8),
					}),
					Dots = e(React.Fragment, nil, dots),
				})
				else nil,
		}),
	})
end

return BriefCard
