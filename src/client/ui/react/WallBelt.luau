--!strict
-- The wall tool's controls (phase 5 task 9). Two pieces, both icon only, name tag over a pressed
-- button like every other tool:
--   the wall tool button, in the bottom-left stack above the catalog button (it drops to the belt
--   line when a placement or a drawn run hides the catalog button); pressed it is the accent;
--   the action row of a selected wall at the belt position: remove, cut door, close door, move.
--   It renders WallModel, so a button exists only when WallEdit says the action applies. Costs show
--   as money above the button. A refused button (an item in the way, a room shut in) is dimmed;
--   pressing it shakes and the controller pulses the cause.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local BeltLayout = require(ReplicatedStorage.Shared.ui.BeltLayout)
local HudLayout = require(ReplicatedStorage.Shared.ui.HudLayout)
local LadderModel = require(ReplicatedStorage.Shared.ui.LadderModel)
local SafeEdges = require(ReplicatedStorage.Shared.ui.SafeEdges)
local WallModel = require(ReplicatedStorage.Shared.ui.WallModel)
local Icons = require("../Icons")
local InputActions = require("../../input/InputActions")
local Metrics = require("./Metrics")
local Shake = require("../Shake")
local Theme = require("../Theme")
local ToolButton = require("./ToolButton")
local useEdges = require("./useEdges")
local useTheme = require("./useTheme")
local useUi = require("./useUi")
local useViewport = require("./useViewport")

local e = React.createElement
local useState: any = React.useState
local useEffect: any = React.useEffect
local useRef: any = React.useRef

local TAG_SECONDS = 1
local TAG_H = 22

local TOOL_ICON: { [string]: (Color3?) -> Frame } = {
	remove = Icons.sledgehammer,
	cutDoor = Icons.doorCut,
	closeDoor = Icons.doorClose,
	move = Icons.move,
}

export type Props = {
	-- the wall tool button: turns the tool on, or steps back one level
	onTool: () -> (),
	-- an action of a selected wall; `refused` is true for a dimmed button
	onAction: (tool: WallModel.Tool, refused: boolean) -> (),
}

local function WallBelt(props: Props)
	local theme = useTheme()
	local ui = useUi(function(s)
		return { mode = s.mode, wall = s.wall, drawerOpen = s.drawerOpen }
	end)
	local viewport = useViewport()
	local edges = useEdges()
	-- name tag over the pressed button: the tool and the screen position of its centre
	local tag, setTag = useState(nil :: { name: string, x: number, bottom: number }?)
	local tagToken = useRef(0)
	local hovering = useRef(false) -- a mouse is over a button: its tag stays until it leaves
	useEffect(function()
		return function()
			tagToken.current += 1
		end
	end, {})

	local small = not Metrics.isBig(viewport.Y)
	local size = Metrics.beltSize(viewport.Y)
	local layout = BeltLayout.belt(viewport.X, small, size, Metrics.PAD, SafeEdges.beltLeft(edges), edges.bottomRight.x)
	local width = layout.cell
	local visible = BeltLayout.wallToolVisible(ui.mode, ui.drawerOpen)
	if not visible then
		return nil
	end

	local function showTag(tool: string, x: number, bottom: number)
		local name = LadderModel.toolName(tool)
		if name == nil then
			return
		end
		tagToken.current += 1
		local mine = tagToken.current
		setTag({ name = name, x = x, bottom = bottom })
		task.delay(TAG_SECONDS, function()
			if tagToken.current == mine and not hovering.current then
				setTag(nil)
			end
		end)
	end
	-- mouse hover shows the same tag the press shows and keeps it until the cursor leaves
	local function hoverTag(tool: string, x: number, bottom: number)
		if InputActions.preferred() ~= "KeyboardAndMouse" then
			return
		end
		hovering.current = true
		showTag(tool, x, bottom)
	end
	local function hoverLeave()
		if not hovering.current then
			return
		end
		hovering.current = false
		tagToken.current += 1
		setTag(nil)
	end

	local on = ui.wall ~= nil
	local stackBottom =
		BeltLayout.wallToolBottom(SafeEdges.beltBottom(edges), HudLayout.button(small), HudLayout.gap(small), ui.mode)
	-- the button face lines up with the catalog button above or below it
	local toolX = edges.bottomLeft.x - (width - size) / 2
	local children: { [string]: any } = {
		Tool = e("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, toolX, 1, -stackBottom),
			Size = UDim2.fromOffset(width, size + Metrics.LABEL_H),
			BackgroundTransparency = 1,
		}, {
			Button = e(ToolButton, {
				order = 1,
				size = size,
				width = width,
				make = Icons.wallTool,
				bg = if on then theme.accent else theme.panel,
				fg = if on then theme.accentInk else theme.secondaryIcon,
				onPress = function()
					showTag("wall", edges.bottomLeft.x + size / 2, stackBottom + size + 2)
				end,
				onMouseEnter = function()
					hoverTag("wall", edges.bottomLeft.x + size / 2, stackBottom + size + 2)
				end,
				onMouseLeave = hoverLeave,
				onActivated = function()
					props.onTool()
				end,
			}),
		}),
	}

	local wall = ui.wall
	if wall ~= nil and #wall.buttons > 0 then
		local beltLeft = SafeEdges.beltLeft(edges)
		local rowW = BeltLayout.rowWidth(#wall.buttons, layout)
		local row: { [string]: any } = {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				SortOrder = Enum.SortOrder.LayoutOrder,
				VerticalAlignment = Enum.VerticalAlignment.Top,
				Padding = UDim.new(0, layout.gap),
			}),
		}
		local baseline = SafeEdges.beltBottom(edges)
		for i, b in wall.buttons do
			local centre = beltLeft + (i - 1) * (width + layout.gap) + width / 2
			row["Action_" .. b.tool] = e(ToolButton, {
				order = i,
				size = size,
				width = width,
				make = TOOL_ICON[b.tool],
				bg = theme.panel,
				fg = if b.tool == "remove" then theme.over else theme.secondaryIcon,
				cost = b.cost,
				locked = b.refused,
				onPress = function()
					showTag(b.tool, centre, baseline + size + Metrics.LABEL_H + 2)
				end,
				onMouseEnter = function()
					hoverTag(b.tool, centre, baseline + size + Metrics.LABEL_H + 2)
				end,
				onMouseLeave = hoverLeave,
				onActivated = function(button: GuiObject)
					if b.refused then
						Shake.play(button)
					end
					props.onAction(b.tool, b.refused)
				end,
			})
		end
		children.Actions = e("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, beltLeft, 1, -baseline),
			Size = UDim2.fromOffset(math.min(rowW, layout.maxW), size + Metrics.LABEL_H),
			BackgroundTransparency = 1,
		}, row)
	end

	if tag ~= nil then
		children.Tag = e("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0, tag.x, 1, -tag.bottom),
			Size = UDim2.fromOffset(0, TAG_H),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = theme.tagBg,
			BorderSizePixel = 0,
			FontFace = Theme.fontBold,
			Text = tag.name,
			TextSize = 14,
			TextColor3 = theme.tagInk,
			ZIndex = 10,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 6) }),
			Pad = e("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
		})
	end

	return e("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, children)
end

return WallBelt
