--!strict
-- Surprise notice card (phase 4 decision 15): one line under the timer, "Good news: <label>!" or
-- "Bad news: <label>!", the money change, an X, and a thin bar that drains over 5 seconds. Shows
-- the first queued notice; the rest wait their turn. This text is the named exception to hard
-- rule 3. Green tint for good, red for bad (theme under and over tokens). Never a multiplier.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local NoticeModel = require(ReplicatedStorage.Shared.ui.NoticeModel)
local Metrics = require("./Metrics")
local Theme = require("../Theme")
local UiStore = require("../UiStore")
local useEdges = require("./useEdges")
local useTheme = require("./useTheme")
local useUi = require("./useUi")
local useViewport = require("./useViewport")

local e = React.createElement
local useState: any = React.useState
local useEffect: any = React.useEffect

local function dismiss(id: string)
	local queue = UiStore.get().notices
	if queue[1] ~= nil and queue[1].id == id then
		UiStore.set({ notices = NoticeModel.dismiss(queue) })
	end
end

local function SurpriseNotice()
	local theme = useTheme()
	local viewport = useViewport()
	local edges = useEdges()
	local queue = useUi(function(s)
		return s.notices
	end)
	local notice = queue[1]
	local id = if notice then notice.id else ""
	local left, setLeft = useState(1)

	-- restart the countdown for each notice shown; closing by X or timeout drops it from the queue
	useEffect(function(): any
		if id == "" then
			return nil
		end
		setLeft(1)
		local alive = true
		task.spawn(function()
			local start = os.clock()
			while alive do
				local r = NoticeModel.remaining(os.clock() - start)
				if r <= 0 then
					dismiss(id)
					return
				end
				setLeft(r)
				task.wait()
			end
		end)
		return function()
			alive = false
		end
	end, { id } :: { any })

	if notice == nil then
		return nil
	end
	local big = Metrics.isBig(viewport.Y)
	local row = if big then 52 else Theme.minTouch
	local text = if big then 20 else 14
	local tint = if notice.good then theme.under else theme.over
	local top = edges.topCenterY + row + Metrics.gap(viewport.Y)
	local width = math.min(viewport.X - 2 * Metrics.margin(viewport.Y), if big then 640 else 460)

	return e("Frame", {
		Name = "SurpriseNotice",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(viewport.X / 2, top),
		Size = UDim2.fromOffset(width, row),
		BackgroundColor3 = theme.panel,
		BackgroundTransparency = theme.panelTransparency,
		BorderSizePixel = 0,
		ZIndex = 6,
	}, {
		Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
		Stroke = e("UIStroke", { Color = tint, Thickness = 2 }),
		Tint = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = tint,
			BackgroundTransparency = 0.82,
			BorderSizePixel = 0,
		}, { Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }) }),
		Headline = e("TextLabel", {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -(12 + 90 + Theme.minTouch + 8), 1, -4),
			BackgroundTransparency = 1,
			FontFace = Theme.fontBold,
			Text = NoticeModel.headline(notice),
			TextSize = text,
			TextColor3 = theme.ink,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 7,
		}),
		Amount = e("TextLabel", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -(Theme.minTouch + 8), 0, 0),
			Size = UDim2.new(0, 90, 1, -4),
			BackgroundTransparency = 1,
			FontFace = Theme.fontBold,
			Text = NoticeModel.amount(notice),
			TextSize = text,
			TextColor3 = tint,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 7,
		}),
		Close = e("TextButton", {
			Name = "Close",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -2, 0.5, -2),
			Size = UDim2.fromOffset(Theme.minTouch, Theme.minTouch),
			BackgroundTransparency = 1,
			FontFace = Theme.fontBold,
			Text = "X",
			TextSize = text + 4,
			TextColor3 = theme.ink,
			AutoButtonColor = false,
			ZIndex = 8,
			[React.Event.Activated] = function()
				dismiss(id)
			end,
		}),
		Bar = e("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 8, 1, -3),
			Size = UDim2.new(left, -16 * left, 0, 3),
			BackgroundColor3 = tint,
			BorderSizePixel = 0,
			ZIndex = 7,
		}),
	})
end

return SurpriseNotice
