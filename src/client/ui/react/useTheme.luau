--!strict
-- React hook: returns the current theme tokens and re-renders when the mode changes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Theme = require("../Theme")

local function useTheme(): Theme.Tokens
	local tokens, setTokens = React.useState(Theme.tokens())
	React.useEffect(function()
		-- catch a change that landed between the first render and this effect
		setTokens(Theme.tokens())
		return Theme.changed(function()
			setTokens(Theme.tokens())
		end)
	end, {})
	return tokens
end

return useTheme
