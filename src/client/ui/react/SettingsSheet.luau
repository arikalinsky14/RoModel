--!strict
-- More (three dots) button (top left, after undo and redo) and the small sheet under it: sun for light, moon for dark. The current
-- mode is drawn in accent with accentInk. No text. Tapping outside the sheet or the button again
-- closes it. A tap on a mode applies it locally at once and tells the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local SafeEdges = require(ReplicatedStorage.Shared.ui.SafeEdges)
local Icon = require("./Icon")
local Theme = require("../Theme")
local Metrics = require("./Metrics")
local useTheme = require("./useTheme")
local useEdges = require("./useEdges")
local useViewport = require("./useViewport")
local useUi = require("./useUi")

local e = React.createElement

-- above the full-screen lobby and results screens (ZIndex 20) so More always takes taps first
local Z_CATCHER = 28
local Z_BUTTON = 31
local useState: any = React.useState
local useEffect: any = React.useEffect

local GAP = 8

local function SettingsSheet(props: { onPick: (mode: Theme.Mode) -> (), onOpen: (() -> ())? })
	local theme = useTheme()
	local open, setOpen = useState(false)
	local viewport = useViewport()
	local size = Metrics.beltSize(viewport.Y)
	local edges = useEdges()
	local mode = Theme.mode()
	local drawerOpen = useUi(function(s)
		return s.drawerOpen
	end)
	-- the catalog drawer opens over the same corner: it wins, the sheet closes
	useEffect(function()
		if drawerOpen then
			setOpen(false)
		end
	end, { drawerOpen } :: { any })

	local function modeButton(name: string, value: Theme.Mode, order: number)
		local selected = mode == value
		return e("TextButton", {
			Name = name,
			LayoutOrder = order,
			Size = UDim2.fromOffset(size, size),
			AutoButtonColor = false,
			Text = "",
			BackgroundColor3 = if selected then theme.accent else theme.panel,
			BackgroundTransparency = if selected then 0 else theme.panelTransparency,
			BorderSizePixel = 0,
			[React.Event.Activated] = function()
				props.onPick(value)
			end,
		}, {
			Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
			Icon = e(Icon, {
				name = name,
				color = if selected then theme.accentInk else theme.secondaryIcon,
				size = size - 20,
				anchor = Vector2.new(0.5, 0.5),
				position = UDim2.fromScale(0.5, 0.5),
			}),
		})
	end

	local catcher = if open
		then e("TextButton", {
			Name = "SettingsCatcher",
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = Z_CATCHER,
			[React.Event.Activated] = function()
				setOpen(false)
			end,
		})
		else nil

	-- full-screen catcher behind the sheet: a tap anywhere else closes it
	return e(React.Fragment, nil, {
		Catcher = catcher,
		Settings = e("Frame", {
			Name = "Settings",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(SafeEdges.gearLeft(edges), edges.topLeftRow.y),
			Size = UDim2.fromOffset(size, size),
			ZIndex = Z_BUTTON - 1,
		}, {
			More = e("TextButton", {
				Name = "More",
				Size = UDim2.fromOffset(size, size),
				AutoButtonColor = false,
				Text = "",
				BackgroundColor3 = theme.panel,
				BackgroundTransparency = theme.panelTransparency,
				BorderSizePixel = 0,
				ZIndex = Z_BUTTON,
				[React.Event.Activated] = function()
					if not open and props.onOpen then
						props.onOpen()
					end
					setOpen(not open)
				end,
			}, {
				Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
				Stroke = e("UIStroke", {
					Color = theme.stroke,
					Transparency = theme.strokeTransparency,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
				Icon = e(Icon, {
					name = "more",
					color = theme.secondaryIcon,
					size = size - 20,
					anchor = Vector2.new(0.5, 0.5),
					position = UDim2.fromScale(0.5, 0.5),
				}),
			}),
			Sheet = if open
				then e("Frame", {
					Name = "Sheet",
					Position = UDim2.fromOffset(0, size + GAP),
					Size = UDim2.fromOffset(size * 2 + GAP * 3, size + GAP * 2),
					BackgroundColor3 = theme.panel,
					BackgroundTransparency = theme.panelTransparency,
					BorderSizePixel = 0,
					ZIndex = Z_BUTTON - 1,
				}, {
					Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
					Stroke = e("UIStroke", {
						Color = theme.stroke,
						Transparency = theme.strokeTransparency,
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					}),
					Pad = e("UIPadding", {
						PaddingLeft = UDim.new(0, GAP),
						PaddingRight = UDim.new(0, GAP),
						PaddingTop = UDim.new(0, GAP),
						PaddingBottom = UDim.new(0, GAP),
					}),
					Layout = e("UIListLayout", {
						FillDirection = Enum.FillDirection.Horizontal,
						Padding = UDim.new(0, GAP),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Sun = modeButton("sun", "light", 1),
					Moon = modeButton("moon", "dark", 2),
				})
				else nil,
		}),
	})
end

return SettingsSheet
