--!strict
-- Item names for the Instance built catalog views: mouse hover, touch long press (which does not
-- pick on release) and controller focus show a small name tag over the button.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LongPress = require(ReplicatedStorage.Shared.ui.LongPress)
local InputActions = require("../input/InputActions")
local Theme = require("./Theme")

local NameHint = {}

local TAG_H = 22

export type Tag = {
	-- hooks one button; returns "swallow", to call first in Activated (true: it was a long press)
	attach: (button: GuiButton, name: string) -> (() -> boolean, () -> ()),
	hide: () -> (),
	destroy: () -> (),
}

-- `root` holds the tag, so it is drawn over the view's buttons.
function NameHint.tag(root: GuiObject): Tag
	local label = Instance.new("TextLabel")
	label.Name = "NameTag"
	label.Visible = false
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, TAG_H)
	label.BorderSizePixel = 0
	label.FontFace = Theme.fontBold
	label.TextSize = 14
	label.ZIndex = 20
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = label
	label.Parent = root

	local owner: GuiButton? = nil
	-- pending long presses, so a scroll that takes the drag cannot pop a name up later
	local presses: { [() -> ()]: boolean } = {}
	local function hide()
		for cancel in presses do
			cancel()
		end
		owner = nil
		label.Visible = false
	end
	local function show(button: GuiButton, name: string)
		local now = Theme.tokens()
		label.BackgroundColor3 = now.tagBg
		label.TextColor3 = now.tagInk
		label.Text = name
		local at = button.AbsolutePosition - root.AbsolutePosition
		-- kept inside the view: an estimate of the half width is enough
		local half = #name * 4 + 8
		local x = math.clamp(at.X + button.AbsoluteSize.X / 2, half, math.max(root.AbsoluteSize.X - half, half))
		label.Position = UDim2.fromOffset(x, math.max(at.Y - TAG_H - 2, 0))
		label.Visible = true
		owner = button
	end

	local function attach(button: GuiButton, name: string): (() -> boolean, () -> ())
		local press = LongPress.new()
		presses[press.cancel] = true
		local conns: { RBXScriptConnection } = {}
		local function leave()
			press.cancel()
			if owner == button then
				hide()
			end
		end
		table.insert(
			conns,
			button.InputBegan:Connect(function(input: InputObject)
				if input.UserInputType ~= Enum.UserInputType.Touch then
					return
				end
				local token = press.press(input.Position.X, input.Position.Y)
				task.delay(LongPress.HOLD, function()
					if press.fire(token) and button.Parent ~= nil then
						show(button, name)
					end
				end)
			end)
		)
		table.insert(
			conns,
			button.InputChanged:Connect(function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.Touch then
					press.move(input.Position.X, input.Position.Y)
				end
			end)
		)
		table.insert(
			conns,
			button.InputEnded:Connect(function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.Touch then
					leave()
				end
			end)
		)
		table.insert(
			conns,
			button.MouseEnter:Connect(function()
				if InputActions.preferred() == "KeyboardAndMouse" then
					show(button, name)
				end
			end)
		)
		table.insert(conns, button.MouseLeave:Connect(leave))
		table.insert(
			conns,
			button.SelectionGained:Connect(function()
				show(button, name)
			end)
		)
		table.insert(conns, button.SelectionLost:Connect(leave))
		return press.consumeTap,
			function()
				leave()
				for _, c in conns do
					c:Disconnect()
				end
				table.clear(conns)
				presses[press.cancel] = nil
			end
	end

	return {
		attach = attach,
		hide = hide,
		destroy = function()
			label:Destroy()
		end,
	}
end

return NameHint
