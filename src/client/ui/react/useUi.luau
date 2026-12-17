--!strict
-- React hook: reads a slice of UiStore and re-renders only when the slice changes (shallow compare).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Store = require(ReplicatedStorage.Shared.ui.Store)
local UiStore = require("../UiStore")

local function useUi<T>(selector: (UiStore.UiState) -> T): T
	local selectorRef = React.useRef(selector)
	selectorRef.current = selector
	local value, setValue = React.useState(function()
		return selector(UiStore.get())
	end)
	React.useEffect(function()
		-- catch a change that landed between the first render and this effect
		setValue(function(prev: any)
			local nextValue = selectorRef.current(UiStore.get())
			return if Store.shallowEqual(prev, nextValue) then prev else nextValue
		end)
		return UiStore.subscribe(function(state: UiStore.UiState)
			setValue(function(prev: any)
				local nextValue = selectorRef.current(state)
				return if Store.shallowEqual(prev, nextValue) then prev else nextValue
			end)
		end)
	end, {})
	return value :: T
end

return useUi
