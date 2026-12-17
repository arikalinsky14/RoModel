--!strict
-- One chip per room, top centre. The chip of the room holding the camera focus is highlighted.
-- Tap eases the camera to that room. Room names are the only text. The ReactHud ScreenGui uses
-- CoreUISafeInsets, so the chips already sit below Roblox's top bar buttons.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local RoomRules = require(ReplicatedStorage.Shared.ui.RoomChips)
local TestZone = require(ReplicatedStorage.Shared.zones.TestZone)
local DollhouseCamera = require("../../camera/DollhouseCamera")
local Icon = require("./Icon")
local Icons = require("../Icons")
local Metrics = require("./Metrics")
local Theme = require("../Theme")
local UiStore = require("../UiStore")
local useTheme = require("./useTheme")
local useUi = require("./useUi")
local useViewport = require("./useViewport")

local e = React.createElement
local useState: any = React.useState
local useEffect: any = React.useEffect

-- Id of the room holding the camera focus, refreshed on every camera change.
local function useFocusedRoom(): string?
	local focused, setFocused = useState(function()
		return RoomRules.focusedRoom(TestZone.rooms, DollhouseCamera.getFocus())
	end)
	useEffect(function()
		return DollhouseCamera.onChanged(function()
			setFocused(RoomRules.focusedRoom(TestZone.rooms, DollhouseCamera.getFocus()))
		end)
	end, {})
	return focused
end

local function RoomChips()
	local theme = useTheme()
	local mode = useUi(function(s)
		return s.mode
	end)
	local viewport = useViewport()
	local focused = useFocusedRoom()
	if not RoomRules.visible(mode, viewport.Y) then
		return nil
	end
	local big = Metrics.isBig(viewport.Y)
	local textSize = if big then 18 else 14
	local icon = if big then 28 else 22
	local height = if big then 52 else Theme.minTouch

	local chips: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
	}
	for i, room in TestZone.rooms do
		local active = room.id == focused
		local fg = if active then theme.panel else theme.ink
		chips["Room_" .. room.id] = e("TextButton", {
			AutoButtonColor = false,
			Text = "",
			BackgroundColor3 = if active then theme.secondaryIcon else theme.panel,
			BackgroundTransparency = if active then 0 else theme.panelTransparency,
			BorderSizePixel = 0,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, height),
			LayoutOrder = i,
			[React.Event.Activated] = function()
				UiStore.set({ reportOpen = false, receiptOpen = false })
				DollhouseCamera.focusRoom(room.id)
			end,
		}, {
			Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
			Stroke = e("UIStroke", {
				Color = if active then theme.secondaryIcon else theme.stroke,
				Transparency = if active then 0 else theme.strokeTransparency,
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			Pad = e("UIPadding", {
				PaddingLeft = UDim.new(0, 10),
				PaddingRight = UDim.new(0, 12),
			}),
			Row = e("Frame", {
				BackgroundTransparency = 1,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, height),
			}, {
				Layout = e("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 6),
				}),
				Glyph = e(Icon, { make = Icons.room, color = fg, size = icon, order = 1 }),
				Name = e("TextLabel", {
					BackgroundTransparency = 1,
					FontFace = Theme.fontMedium,
					Text = room.name,
					TextSize = textSize,
					TextColor3 = fg,
					AutomaticSize = Enum.AutomaticSize.XY,
					Size = UDim2.fromOffset(0, 0),
					LayoutOrder = 2,
				}),
			}),
		})
	end
	return e("Frame", {
		BackgroundTransparency = 1,
		ZIndex = 4,
		-- top centre, under the timer pill
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(
			0.5,
			0,
			0,
			Metrics.margin(viewport.Y) + Metrics.beltSize(viewport.Y) + Metrics.gap(viewport.Y)
		),
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
	}, chips)
end

return RoomChips
