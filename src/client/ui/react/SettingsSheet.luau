--!strict
-- More (three dots) button (top left, after undo and redo) and the small sheet under it: sun for light, moon for dark. The current
-- mode is drawn in accent with accentInk. No text. Tapping outside the sheet or the button again
-- closes it. A tap on a mode applies it locally at once and tells the server.
local Players = game:GetService("Players")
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

-- Alpha debug section: short labels, drawn only while the server set DebugAllowed on the player.
-- Each entry is a Debug remote call (action, arg).
local DEBUG_ROWS: { { { label: string, action: string, arg: any } } } = {
	{ { label = "Skip", action = "skip", arg = nil }, { label = "+1 min", action = "addTime", arg = 60 } },
	{
		{ label = "Reno 2m", action = "setRenovate", arg = 120 },
		{ label = "Reno 8m", action = "setRenovate", arg = 480 },
	},
	{ { label = "Fast on", action = "fast", arg = true }, { label = "Fast off", action = "fast", arg = false } },
}

local function SettingsSheet(props: {
	onPick: (mode: Theme.Mode) -> (),
	onOpen: (() -> ())?,
	onDebug: ((action: string, arg: any) -> ())?,
})
	local theme = useTheme()
	local open, setOpen = useState(false)
	local viewport = useViewport()
	local size = Metrics.beltSize(viewport.Y)
	local edges = useEdges()
	local mode = Theme.mode()
	local player = Players.LocalPlayer
	local debugAllowed, setDebugAllowed = useState(player:GetAttribute("DebugAllowed") == true)
	useEffect(function()
		local function read()
			setDebugAllowed(player:GetAttribute("DebugAllowed") == true)
		end
		read()
		local conn = player:GetAttributeChangedSignal("DebugAllowed"):Connect(read)
		return function()
			conn:Disconnect()
		end
	end, {} :: { any })
	local showDebug = debugAllowed and props.onDebug ~= nil
	local debugH = math.max(44, math.floor(size * 0.6)) -- never under touch size
	local debugW = math.max(44, size)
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

	local function debugRow(index: number, row: { { label: string, action: string, arg: any } })
		local buttons: { [string]: any } = {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		}
		for i, entry in row do
			buttons[entry.action .. entry.label] = e("TextButton", {
				LayoutOrder = i,
				Size = UDim2.fromOffset(debugW, debugH),
				AutoButtonColor = false,
				Text = entry.label,
				FontFace = Theme.fontBold,
				TextSize = math.max(12, math.floor(debugH * 0.42)),
				TextColor3 = theme.ink,
				BackgroundColor3 = theme.panel,
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
				[React.Event.Activated] = function()
					if props.onDebug then
						props.onDebug(entry.action, entry.arg)
					end
				end,
			}, {
				Corner = e("UICorner", { CornerRadius = Theme.cornerRadius }),
				Stroke = e("UIStroke", {
					Color = theme.stroke,
					Transparency = theme.strokeTransparency,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
			})
		end
		return e("Frame", {
			Name = "DebugRow" .. index,
			LayoutOrder = 1 + index,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(debugW * 2 + GAP, debugH),
		}, buttons)
	end

	local sheetChildren: { [string]: any } = {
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
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Modes = e("Frame", {
			LayoutOrder = 1,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(size * 2 + GAP, size),
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Sun = modeButton("sun", "light", 1),
			Moon = modeButton("moon", "dark", 2),
		}),
	}
	local sheetHeight = size + GAP * 2
	if showDebug then
		for i, row in DEBUG_ROWS do
			sheetChildren["Debug" .. i] = debugRow(i, row)
			sheetHeight += debugH + GAP
		end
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
					Size = UDim2.fromOffset((if showDebug then debugW else size) * 2 + GAP * 3, sheetHeight),
					BackgroundColor3 = theme.panel,
					BackgroundTransparency = theme.panelTransparency,
					BorderSizePixel = 0,
					ZIndex = Z_BUTTON - 1,
				}, sheetChildren)
				else nil,
		}),
	})
end

return SettingsSheet
