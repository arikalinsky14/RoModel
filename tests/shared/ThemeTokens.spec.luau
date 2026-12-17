--!strict
local T = require("../T")
local ThemeTokens = require("../../src/shared/ui/ThemeTokens")

return function(t: T.Api)
	t.test("both sets have identical keys", function()
		local light: any = ThemeTokens.light
		local dark: any = ThemeTokens.dark
		for k, v in light do
			t.ok(dark[k] ~= nil, "dark missing " .. k)
			t.eq(type(dark[k]), type(v))
		end
		for k in dark do
			t.ok(light[k] ~= nil, "light missing " .. k)
		end
	end)
	t.test("accent is identical", function()
		t.eq(ThemeTokens.light.accent, "#E8833A")
		t.eq(ThemeTokens.dark.accent, ThemeTokens.light.accent)
	end)
	t.test("colours are hex and transparencies are 0..1", function()
		for _, set in { ThemeTokens.light, ThemeTokens.dark } do
			for k, v in set :: any do
				if type(v) == "string" then
					t.ok(string.match(v, "^#%x%x%x%x%x%x$") ~= nil, k)
				else
					t.ok(v >= 0 and v <= 1, k)
				end
			end
		end
	end)
end
