--!strict
-- One place to bind keys and read the preferred input. Moving onto the Input Action System
-- later only changes this module. Never guesses the device from TouchEnabled.
local UserInputService = game:GetService("UserInputService")

export type Preferred = "Touch" | "KeyboardAndMouse" | "Gamepad"
export type Modifier = "Control" | "Shift" | "Alt"

local MODIFIER_KEYS: { [Modifier]: { Enum.KeyCode } } = {
	Control = { Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl },
	Shift = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift },
	Alt = { Enum.KeyCode.LeftAlt, Enum.KeyCode.RightAlt },
}

local InputActions = {}

local bindings: { [string]: RBXScriptConnection } = {}
local holds: { [string]: { RBXScriptConnection } } = {}

local function modifierDown(m: Modifier): boolean
	for _, k in MODIFIER_KEYS[m] do
		if UserInputService:IsKeyDown(k) then
			return true
		end
	end
	return false
end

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

-- Fires fn when any of `keys` goes down while every logical modifier ("Control", "Shift", "Alt";
-- left or right key) in `modifiers` is held. With no modifiers it does not fire if any is held. Ignored when a
-- TextBox (or other GUI) already handled the input. Rebinding an action replaces the old binding.
function InputActions.bindKey(action: string, keys: { Enum.KeyCode }, fn: () -> (), modifiers: { Modifier }?)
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
		if #mods == 0 then
			-- A bare binding must not fire on Ctrl+Z, Shift+Z or Alt+Z.
			for m in MODIFIER_KEYS do
				if modifierDown(m) then
					return
				end
			end
		else
			for _, m in mods do
				if not modifierDown(m) then
					return
				end
			end
		end
		fn()
	end)
end

-- Hold binding: fn(true) when any of `keys` goes down, fn(false) when it comes up. Ignored when a
-- GUI already handled the press. Rebinding an action replaces the old binding.
function InputActions.bindHold(action: string, keys: { Enum.KeyCode }, fn: (held: boolean) -> ())
	InputActions.unbind(action)
	local keySet: { [Enum.KeyCode]: boolean } = {}
	for _, k in keys do
		keySet[k] = true
	end
	holds[action] = {
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if not gameProcessed and keySet[input.KeyCode] then
				fn(true)
			end
		end),
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if keySet[input.KeyCode] then
				fn(false)
			end
		end),
	}
end

function InputActions.unbind(action: string)
	local conn = bindings[action]
	if conn then
		conn:Disconnect()
		bindings[action] = nil
	end
	local hold = holds[action]
	if hold then
		for _, c in hold do
			c:Disconnect()
		end
		holds[action] = nil
	end
end

return InputActions
