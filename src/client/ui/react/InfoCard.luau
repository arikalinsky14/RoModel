--!strict
-- The info card (phase 2 task 20): condition of a target, or the condition that locks a belt
-- button. It sits in one fixed spot above the tool belt (and above the option picker), never at
-- the finger. One row per unfixed piece: piece glyph, condition glyph, one word, a painted-over
-- mark, the clipboard when the piece is a required fix; or a single Good row. Showing and hiding
-- is driven by UiStore.info (Main for touch holds and mouse hover, the belt for locked buttons).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Ladder = require(ReplicatedStorage.Shared.reno.Ladder)
local InfoRows = require(ReplicatedStorage.Shared.ui.InfoRows)
local TestZone = require(ReplicatedStorage.Shared.zones.TestZone)
local Icons = require("../Icons")
local Theme = require("../Theme")
local useUi = require("./useUi")

local e = React.createElement
local useEffect: any = React.useEffect
local useRef: any = React.useRef
local useState: any = React.useState

local MAX_ROWS = 5

local COND_COLOR: { [string]: Color3 } = {
	good = Theme.sage,
	worn = Theme.amber,
	damaged = Theme.orange,
	broken = Theme.brick,
}

local TIER_ICON: { [string]: string } = {
	keep = "revert",
	clean = "sponge",
	repaint = "roller",
	refinish = "sander",
	reface = "cabinetDoor",
	replace = "crate",
	remove = "sledgehammer",
}

local function Icon(props: { name: string, color: Color3?, size: number, order: number })
	local ref = useRef(nil :: Frame?)
	useEffect(function()
		local host = ref.current
		if host == nil then
			return function() end
		end
		local make = (Icons :: any)[props.name]
		if type(make) ~= "function" then
			make = Icons.good
		end
		local icon = make(props.color)
		icon.Parent = host
		return function()
			icon:Destroy()
		end
	end, { props.name, props.color } :: { any })
	return e("Frame", {
		ref = ref,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(props.size, props.size),
		LayoutOrder = props.order,
	})
end

local function useViewport(): Vector2
	local size, setSize = useState(function()
		local cam = workspace.CurrentCamera
		return if cam then cam.ViewportSize else Vector2.new(1280, 720)
	end)
	useEffect(function()
		local cam = workspace.CurrentCamera
		if not cam then
			return function() end
		end
		local conn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			setSize(cam.ViewportSize)
		end)
		return function()
			conn:Disconnect()
		end
	end, {})
	return size
end

local function Row(props: {
	order: number,
	icons: { { name: string, color: Color3? } },
	word: string,
	text: number,
	icon: number,
})
	local children: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
	}
	for i, ic in props.icons do
		children["Icon" .. i] = e(Icon, { name = ic.name, color = ic.color, size = props.icon, order = i })
	end
	children.Word = e("TextLabel", {
		BackgroundTransparency = 1,
		Font = Theme.font,
		Text = props.word,
		TextSize = props.text,
		TextColor3 = Theme.charcoal,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.fromOffset(props.text * 5, props.text + 4),
		LayoutOrder = 10,
	})
	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, props.icon + 6),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = props.order,
	}, children)
end

local InfoCard = {}

-- Distance above the belt's bottom edge (0.97 of the height) to the card, clear of the belt and, while a tier with
-- options is previewed, of the option picker (sizes mirror ToolBelt and OptionPicker).
local function bottomOffset(viewportY: number, picker: boolean): number
	local size = if viewportY >= 700 then 56 else Theme.minTouch
	local belt = size + 28 + 16 + 8
	local pickerH = if picker then size + 14 + 12 + 8 else 0
	return belt + pickerH + 8
end

function InfoCard.Card()
	local ui = useUi(function(s)
		return { info = s.info, snapshot = s.snapshot, mode = s.mode, target = s.target, preview = s.preview }
	end)
	local viewport = useViewport()
	local info = ui.info
	if info == nil then
		return nil
	end
	local big = viewport.Y >= 700
	local textSize = if big then 20 else 16
	local iconSize = if big then 30 else 24
	local rows: { any } = {}
	if info.kind == "lock" then
		table.insert(rows, {
			icons = {
				{ name = TIER_ICON[info.tier] or "good", color = Theme.charcoal },
				{ name = info.cond, color = COND_COLOR[info.cond] },
			},
			word = InfoRows.word(info.cond),
		})
	else
		local model = InfoRows.build(info.id, ui.snapshot, TestZone)
		if model.good then
			table.insert(rows, { icons = { { name = "good", color = COND_COLOR.good } }, word = "Good" })
		end
		for i, r in model.rows do
			if i > MAX_ROWS then
				break
			end
			local icons: { { name: string, color: Color3? } } = {
				{ name = InfoRows.pieceIcon(r.pieceKind), color = Theme.charcoal },
				{ name = r.cond, color = COND_COLOR[r.cond] },
			}
			if r.paintedOver then
				table.insert(icons, { name = "roller", color = Theme.muted })
			end
			if r.required then
				table.insert(icons, { name = "clipboard", color = Theme.blueprint })
			end
			table.insert(rows, { icons = icons, word = r.word })
		end
	end
	local pickerUp = false
	if ui.mode == "previewing" and ui.preview ~= nil and ui.target ~= nil then
		local kind = "floor"
		for _, p in ui.snapshot.placements do
			if p.id == ui.target then
				kind = "item"
			end
		end
		if kind ~= "item" then
			for _, s in ui.snapshot.surfaces do
				if s.id == ui.target then
					kind = s.kind
				end
			end
		end
		pickerUp = #Ladder.options(kind, ui.preview.tier) > 0
	end

	local children: { [string]: any } = {
		Layout = e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }),
		Pad = e("UIPadding", {
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 12),
			PaddingTop = UDim.new(0, 6),
			PaddingBottom = UDim.new(0, 6),
		}),
		Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
		Stroke = e("UIStroke", { Color = Theme.muted, Thickness = 2, Transparency = 0.3 }),
	}
	for i, row in rows do
		children["Row" .. i] =
			e(Row, { order = i, icons = row.icons, word = row.word, text = textSize, icon = iconSize })
	end
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.97, -bottomOffset(viewport.Y, pickerUp)),
		BackgroundColor3 = Theme.plaster,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		Active = false,
	}, children)
end

return InfoCard
