--!strict
-- Clipboard button and the inspector report panel. The button sits left of the timer in the top
-- bar; the panel drops below the top bar chips, top right, clear of the belt and the commit
-- cluster. Rows: fix glyph, one word, a tick when done. No fly-to (decision 25).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Report = require(ReplicatedStorage.Shared.ui.Report)
local TestZone = require(ReplicatedStorage.Shared.zones.TestZone)
local Icons = require("../Icons")
local Theme = require("../Theme")
local UiStore = require("../UiStore")
local useUi = require("./useUi")

local e = React.createElement
local useEffect: any = React.useEffect
local useRef: any = React.useRef

local InspectorReport = {}

export type Metrics = { text: number, row: number, icon: number }

-- Hosts a code-built icon Frame (Icons.luau) inside a React tree.
local function Icon(props: { make: (Color3?) -> Frame, color: Color3?, size: number, order: number? })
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
		Size = UDim2.fromOffset(props.size, props.size),
		LayoutOrder = props.order or 0,
	})
end

local function iconFor(name: string): (Color3?) -> Frame
	local make = (Icons :: any)[name]
	return if type(make) == "function" then make else Icons.clipboard
end

-- The clipboard button. Pulses until the report has been opened once (teaching).
function InspectorReport.Button(props: { m: Metrics, order: number })
	local ui = useUi(function(s)
		return { open = s.reportOpen, seen = s.reportSeen }
	end)
	local scaleRef = useRef(nil :: UIScale?)
	local pulse = not ui.seen
	useEffect(function()
		local scale = scaleRef.current
		if not pulse or scale == nil then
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
	end, { pulse } :: { any })

	local m = props.m
	return e("TextButton", {
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = if ui.open then Theme.blueprint else Theme.plaster,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(m.row, m.row),
		LayoutOrder = props.order,
		[React.Event.Activated] = function()
			UiStore.set({ reportOpen = not UiStore.get().reportOpen, reportSeen = true })
		end,
	}, {
		Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
		Stroke = e("UIStroke", {
			Color = if pulse then Theme.orange else Theme.muted,
			Thickness = if pulse then 4 else 2,
			Transparency = if pulse then 0 else 0.4,
		}),
		Scale = e("UIScale", { ref = scaleRef }),
		Glyph = e("Frame", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(m.icon, m.icon),
		}, {
			Icon = e(Icon, {
				make = Icons.clipboard,
				color = if ui.open then Theme.plaster else Theme.charcoal,
				size = m.icon,
			}),
		}),
	})
end

-- An empty tick box that fills with a check once the fix is done.
local function Tick(props: { done: boolean, size: number, order: number })
	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(props.size, props.size),
		LayoutOrder = props.order,
	}, {
		Box = e("Frame", {
			BackgroundTransparency = if props.done then 0.7 else 1,
			BackgroundColor3 = Theme.sage,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.2, 0) }),
			Stroke = e("UIStroke", {
				Color = if props.done then Theme.sage else Theme.muted,
				Thickness = 2,
			}),
		}),
		Check = if props.done then e(Icon, { make = Icons.check, color = Theme.charcoal, size = props.size }) else nil,
	})
end

-- The panel. Renders nothing while closed. Not a full-screen layer, so the belt stays tappable.
function InspectorReport.Panel(props: { m: Metrics, order: number })
	local ui = useUi(function(s)
		return { open = s.reportOpen, fixes = s.snapshot.fixes }
	end)
	if not ui.open then
		return nil
	end
	local m = props.m
	local rowHeight = math.max(m.icon + 8, 34)
	local rows = Report.rows(TestZone.fixes or {}, ui.fixes)
	local children: { [string]: any } = {
		Layout = e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }),
		Pad = e("UIPadding", {
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
			PaddingTop = UDim.new(0, 6),
			PaddingBottom = UDim.new(0, 6),
		}),
	}
	for i, row in rows do
		children["Row" .. i] = e("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(0, rowHeight),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = i,
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 8),
			}),
			Glyph = e(Icon, { make = iconFor(row.icon), color = Theme.charcoal, size = m.icon, order = 1 }),
			Word = e("TextLabel", {
				BackgroundTransparency = 1,
				Font = Theme.font,
				Text = row.label,
				TextSize = m.text,
				TextColor3 = if row.done then Theme.muted else Theme.charcoal,
				TextXAlignment = Enum.TextXAlignment.Left,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, m.text + 4),
				LayoutOrder = 2,
			}),
			Tick = e(Tick, { done = row.done, size = m.icon, order = 3 }),
		})
	end
	return e("Frame", {
		BackgroundColor3 = Theme.plaster,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		LayoutOrder = props.order,
	}, {
		Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
		Stroke = e("UIStroke", { Color = Theme.muted, Thickness = 2, Transparency = 0.3 }),
		Rows = e(React.Fragment, nil, children),
	})
end

return InspectorReport
