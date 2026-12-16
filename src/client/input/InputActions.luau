--!strict
-- One place to bind keys and read the preferred input. Moving onto the Input Action System
-- later only changes this module. Never guesses the device from TouchEnabled.
local UserInputService = game:GetService("UserInputService")

export type Preferred = "Touch" | "KeyboardAndMouse" | "Gamepad"

local InputActions = {}

local bindings: { [string]: RBXScriptConnection } = {}

local function map(p: Enum.PreferredInput): Preferred
	if p == Enum.PreferredInput.Touch then
		return "Touch"
	elseif p == Enum.PreferredInput.Gamepad then
		return "Gamepad"
	end
	return "KeyboardAndMouse"
end

function InputActions.preferred(): Preferred
	return map(UserInputService.PreferredInput)
end

-- Returns a function that disconnects the listener.
function InputActions.onPreferredChanged(fn: (Preferred) -> ()): () -> ()
	local conn = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		fn(InputActions.preferred())
	end)
	return function()
		conn:Disconnect()
	end
end

-- Fires fn when any of `keys` goes down while every key in `modifiers` is held. Ignored when a
-- TextBox (or other GUI) already handled the input. Rebinding an action replaces the old binding.
function InputActions.bindKey(action: string, keys: { Enum.KeyCode }, fn: () -> (), modifiers: { Enum.KeyCode }?)
	InputActions.unbind(action)
	local keySet: { [Enum.KeyCode]: boolean } = {}
	for _, k in keys do
		keySet[k] = true
	end
	local mods = if modifiers then table.clone(modifiers) else {}
	bindings[action] = UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or not keySet[input.KeyCode] then
			return
		end
		for _, m in mods do
			if not UserInputService:IsKeyDown(m) then
				return
			end
		end
		fn()
	end)
end

function InputActions.unbind(action: string)
	local conn = bindings[action]
	if conn then
		conn:Disconnect()
		bindings[action] = nil
	end
end

return InputActions
