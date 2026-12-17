--!strict
-- Validation for the SetTheme remote. Pure, so Lune can test it. Never trust the client.

export type Theme = "dark" | "light"

local SettingsArgs = {}

-- Returns the theme when v is exactly the string "dark" or "light", otherwise nil.
function SettingsArgs.parseTheme(v: any): Theme?
	if v == "dark" then
		return "dark"
	elseif v == "light" then
		return "light"
	end
	return nil
end

-- Reads the saved settings value ({ theme = "dark" }); anything unusable gives the default.
function SettingsArgs.themeFromSaved(saved: any): Theme
	if type(saved) == "table" then
		local t = SettingsArgs.parseTheme((saved :: any).theme)
		if t ~= nil then
			return t
		end
	end
	return "dark"
end

return SettingsArgs
