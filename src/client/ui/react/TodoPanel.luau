--!strict
-- To-do panel (decision F6), directly under the budget block and as wide as it. Header: star and
-- the points still to earn. Rows: fix glyph, short name, value. A finished fix shows a tick, fades
-- out over FADE seconds, then leaves, and the header counts to its new value. The first render
-- (join or rejoin) animates nothing. Hidden when every fix is done. A tap or click on the header
-- folds the rows away (the count stays) and unfolds them again; the choice lasts for the session.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local ZoneClient = require("../../round/ZoneClient")
local TodoModel = require(ReplicatedStorage.Shared.ui.TodoModel)
local Icon = require("./Icon")
local Icons = require("../Icons")
local Theme = require("../Theme")
local useTheme = require("./useTheme")

local e = React.createElement
local useState: any = React.useState
local useEffect: any = React.useEffect
local useRef: any = React.useRef

local FADE = 0.4
local COUNT = 0.4
local MAX_ROWS = 4

-- Kept for the session only (module scope), so it survives the panel remounting between rounds.
local collapsedState = false

local function iconFor(name: string): (Color3?) -> Frame
	local make = (Icons :: any)[name]
	return if type(make) == "function" then make else Icons.clipboard
end

-- Number that eases to its target; the first value is shown as is.
local function useCounted(target: number): number
	local shown, setShown = useState(target)
	local fromRef = useRef(target)
	useEffect(function()
		local from = fromRef.current
		if from == target then
			return function() end
		end
		local alive = true
		task.spawn(function()
			local start = os.clock()
			while alive do
				local a = math.min((os.clock() - start) / COUNT, 1)
				local v = math.floor(from + (target - from) * a + 0.5)
				fromRef.current = v
				setShown(v)
				if a >= 1 then
					break
				end
				task.wait()
			end
			if alive then
				fromRef.current = target
			end
		end)
		return function()
			alive = false
		end
	end, { target } :: { any })
	return shown
end

local function TodoRow(props: {
	row: TodoModel.Row,
	m: any,
	order: number,
	leaving: boolean,
	onGone: (string) -> (),
})
	local theme = useTheme()
	local m = props.m
	local groupRef = useRef(nil :: CanvasGroup?)
	local leaving = props.leaving
	useEffect(function()
		local group = groupRef.current
		if not leaving or group == nil then
			return function() end
		end
		local tween = TweenService:Create(group, TweenInfo.new(FADE), { GroupTransparency = 1 })
		tween:Play()
		local alive = true
		task.delay(FADE, function()
			if alive then
				props.onGone(props.row.id)
			end
		end)
		return function()
			alive = false
			tween:Cancel()
			tween:Destroy()
		end
	end, { leaving } :: { any })
	local rowH = m.icon + 6
	return e("CanvasGroup", {
		ref = groupRef,
		BackgroundTransparency = 1,
		GroupTransparency = 0,
		Size = UDim2.new(1, 0, 0, rowH),
		LayoutOrder = props.order,
	}, {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
		Glyph = e(Icon, {
			make = if leaving then Icons.check else iconFor(props.row.icon),
			color = if leaving then theme.under else theme.ink,
			size = m.icon,
			order = 1,
		}),
		Name = e("TextLabel", {
			BackgroundTransparency = 1,
			FontFace = Theme.fontMedium,
			Text = props.row.label,
			TextSize = m.small,
			TextColor3 = theme.ink,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Size = UDim2.new(1, -(m.icon + 16 + m.text * 3), 0, rowH),
			LayoutOrder = 2,
		}),
		Value = e("TextLabel", {
			BackgroundTransparency = 1,
			FontFace = Theme.fontBold,
			Text = TodoModel.signed(props.row.points),
			TextSize = m.small,
			TextColor3 = theme.points,
			TextXAlignment = Enum.TextXAlignment.Right,
			Size = UDim2.fromOffset(m.text * 3, rowH),
			LayoutOrder = 3,
		}),
	})
end

local function TodoPanel(props: { model: TodoModel.Model, m: any, width: number, order: number })
	local theme = useTheme()
	local m = props.m
	local rows = props.model.rows
	local header = useCounted(props.model.header)
	local leaving, setLeaving = useState({} :: { [string]: TodoModel.Row })
	local prevRef = useRef(rows)
	local collapsed, setCollapsed = useState(collapsedState)

	-- rows present last render and gone now are finished fixes: keep them for the fade
	useEffect(function()
		local now: { [string]: boolean } = {}
		for _, r in rows do
			now[r.id] = true
		end
		local gone: { TodoModel.Row } = {}
		for _, r in prevRef.current do
			if not now[r.id] then
				table.insert(gone, r)
			end
		end
		prevRef.current = rows
		local back = false
		for id in leaving do
			if now[id] then
				back = true
			end
		end
		if #gone == 0 and not back then
			return
		end
		setLeaving(function(old: { [string]: TodoModel.Row })
			local nextLeaving = {}
			for id, r in old do
				if not now[id] then
					nextLeaving[id] = r
				end
			end
			for _, r in gone do
				nextLeaving[r.id] = r
			end
			return nextLeaving
		end)
	end)

	local function onGone(id: string)
		setLeaving(function(old: { [string]: TodoModel.Row })
			local nextLeaving = table.clone(old)
			nextLeaving[id] = nil
			return nextLeaving
		end)
	end

	-- merge in zone order: the model's rows, with leaving rows at their old place
	local ordered: { { row: TodoModel.Row, leaving: boolean } } = {}
	local live: { [string]: TodoModel.Row } = {}
	for _, r in rows do
		live[r.id] = r
	end
	for _, def in ZoneClient.get().fixes or {} do
		if live[def.id] then
			table.insert(ordered, { row = live[def.id], leaving = false })
		elseif leaving[def.id] then
			table.insert(ordered, { row = leaving[def.id], leaving = true })
		end
	end
	if #ordered == 0 then
		return nil
	end

	local children: { [string]: any } = {
		Layout = e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }),
		Pad = e("UIPadding", {
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
			PaddingTop = UDim.new(0, 6),
			PaddingBottom = UDim.new(0, 6),
		}),
		Header = e("TextButton", {
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Text = "",
			Size = UDim2.new(1, 0, 0, m.icon + 6),
			LayoutOrder = 0,
			[React.Event.Activated] = function()
				collapsedState = not collapsedState
				setCollapsed(collapsedState)
			end,
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 6),
			}),
			Star = e(Icon, { make = Icons.star, color = theme.points, size = m.icon, order = 1 }),
			Total = e("TextLabel", {
				BackgroundTransparency = 1,
				FontFace = Theme.fontBold,
				Text = "+" .. tostring(header),
				TextSize = m.text,
				TextColor3 = theme.points,
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.new(1, -(m.icon + 6), 0, m.icon + 6),
				LayoutOrder = 2,
			}),
		}),
	}
	for i, item in ordered do
		if i > MAX_ROWS or collapsed then
			break
		end
		children["Row_" .. item.row.id] = e(TodoRow, {
			row = item.row,
			m = m,
			order = i,
			leaving = item.leaving,
			onGone = onGone,
		})
	end
	return e("Frame", {
		BackgroundColor3 = theme.panel,
		BackgroundTransparency = theme.panelTransparency,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.fromOffset(props.width, 0),
		LayoutOrder = props.order,
	}, {
		Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
		Stroke = e("UIStroke", { Color = theme.stroke, Thickness = 2, Transparency = theme.strokeTransparency }),
		Content = e("Frame", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
		}, children),
	})
end

return TodoPanel
