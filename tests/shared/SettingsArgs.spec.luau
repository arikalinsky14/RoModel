--!strict
local T = require("../T")
local SettingsArgs = require("../../src/shared/ui/SettingsArgs")

return function(t: T.Api)
	t.test("accepts the two themes", function()
		t.eq(SettingsArgs.parseTheme("dark"), "dark")
		t.eq(SettingsArgs.parseTheme("light"), "light")
	end)
	t.test("rejects everything else", function()
		local bad: { any } = { 1, 0, 0 / 0, math.huge, {}, true, false, "Dark", "", "blue", function() end }
		for _, v in bad do
			t.eq(SettingsArgs.parseTheme(v), nil)
		end
		t.eq(SettingsArgs.parseTheme(nil), nil)
	end)
	t.test("saved value falls back to dark", function()
		t.eq(SettingsArgs.themeFromSaved({ theme = "light" }), "light")
		t.eq(SettingsArgs.themeFromSaved({ theme = "dark" }), "dark")
		t.eq(SettingsArgs.themeFromSaved({ theme = 5 }), "dark")
		t.eq(SettingsArgs.themeFromSaved(nil), "dark")
		t.eq(SettingsArgs.themeFromSaved("light"), "dark")
		t.eq(SettingsArgs.themeFromSaved({}), "dark")
	end)
end
