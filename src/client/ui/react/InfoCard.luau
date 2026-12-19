--!strict
-- The info card (phase 2 task 20): condition of a target, or the condition that locks a belt
-- button. It sits in one fixed spot above the tool belt (and above the option picker), never at
-- the finger. One row per unfixed piece: piece glyph, condition glyph, one word, a painted-over
-- mark, the clipboard when the piece is a required fix; or a single Good row. Showing and hiding
-- is driven by UiStore.info (Main for touch holds and mouse hover, the belt for locked buttons).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local SafeEdges = require(ReplicatedStorage.Shared.ui.SafeEdges)
local Ladder = require(ReplicatedStorage.Shared.reno.Ladder)
local InfoRows = require(ReplicatedStorage.Shared.ui.InfoRows)
local LadderModel = require(ReplicatedStorage.Shared.ui.LadderModel)
local ZoneClient = require("../../round/ZoneClient")
local Icon = require("./Icon")
local Metrics = require("./Metrics")
local Theme = require("../Theme")
local useTheme = require("./useTheme")
local useUi = require("./useUi")
local useEdges = require("./useEdges")
local useViewport = require("./useViewport")

local e = React.createElement

local MAX_ROWS = 5

local function condColors(t: Theme.Tokens): { [string]: Color3 }
	return { good = t.under, worn = t.points, damaged = t.accent, broken = t.over }
end

local TIER_ICON: { [string]: string } = {
	keep = "revert",
	clean = "sponge",
	repaint = "roller",
	refinish = "sander",
	reface = "cabinetDoor",
	replace = "catalog",
	remove = "sledgehammer",
}

local function Row(props: {
	order: number,
	icons: { { name: string, color: Color3? } },
	word: string,
	text: number,
	icon: number,
})
	local theme = useTheme()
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
		FontFace = Theme.fontMedium,
		Text = props.word,
		TextSize = props.text,
		TextColor3 = theme.ink,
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

function InfoCard.Card()
	local theme = useTheme()
	local COND_COLOR = condColors(theme)
	local ui = useUi(function(s)
		return { info = s.info, snapshot = s.snapshot, mode = s.mode, target = s.target, preview = s.preview }
	end)
	local viewport = useViewport()
	local edges = useEdges()
	local info = ui.info
	if info == nil then
		return nil
	end
	local big = Metrics.isBig(viewport.Y)
	local textSize = if big then 20 else 16
	local iconSize = if big then 30 else 24
	local rows: { any } = {}
	if info.kind == "lock" then
		table.insert(rows, {
			icons = {
				{ name = TIER_ICON[info.tier] or "good", color = theme.ink },
				{ name = info.cond, color = COND_COLOR[info.cond] },
			},
			word = InfoRows.word(info.cond),
		})
	else
		local model = InfoRows.build(info.id, ui.snapshot, ZoneClient.get())
		if model.good then
			table.insert(rows, { icons = { { name = "good", color = COND_COLOR.good } }, word = InfoRows.word("good") })
		end
		for i, r in model.rows do
			if i > MAX_ROWS then
				break
			end
			local icons: { { name: string, color: Color3? } } = {
				{ name = InfoRows.pieceIcon(r.pieceKind), color = theme.ink },
				{ name = r.cond, color = COND_COLOR[r.cond] },
			}
			if r.paintedOver then
				table.insert(icons, { name = "roller", color = theme.muted })
			end
			if r.required then
				table.insert(icons, { name = "clipboard", color = theme.secondaryIcon })
			end
			table.insert(rows, { icons = icons, word = r.word })
		end
	end
	local pickerUp = false
	if ui.mode == "previewing" and ui.preview ~= nil and ui.target ~= nil then
		local kind = "floor"
		local itemId: string? = nil
		for _, p in ui.snapshot.placements do
			if p.id == ui.target then
				kind = "item"
				itemId = p.itemId
			end
		end
		if kind ~= "item" then
			for _, s in ui.snapshot.surfaces do
				if s.id == ui.target then
					kind = s.kind
				end
			end
		end
		local current = if kind == "ceiling"
			then LadderModel.currentCeilingFinish({ ui.target }, ui.snapshot, ZoneClient.startLook)
			else nil
		pickerUp = #Ladder.options(
			kind,
			ui.preview.tier,
			itemId,
			current,
			LadderModel.isDeckTargets({ ui.target }, ui.snapshot)
		) > 0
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
		Stroke = e("UIStroke", { Color = theme.stroke, Thickness = 2, Transparency = theme.strokeTransparency }),
	}
	for i, row in rows do
		children["Row" .. i] =
			e(Row, { order = i, icons = row.icons, word = row.word, text = textSize, icon = iconSize })
	end
	return e("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(
			0,
			SafeEdges.beltLeft(edges),
			1,
			-Metrics.cardBottomAt(edges, if pickerUp then Metrics.beltSize(viewport.Y) + Metrics.COST_H else nil)
		),
		BackgroundColor3 = theme.panel,
		BackgroundTransparency = theme.panelTransparency,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		Active = false,
	}, children)
end

return InfoCard
