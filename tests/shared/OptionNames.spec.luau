--!strict
local T = require("../T")
local OptionNames = require("../../src/shared/ui/OptionNames")
local Palette = require("../../src/shared/reno/Palette")
local Ladder = require("../../src/shared/reno/Ladder")

return function(t: T.Api)
	t.test("humanize turns ids into one short line", function()
		t.eq(OptionNames.humanize("warm_white"), "Warm white")
		t.eq(OptionNames.humanize("popcorn"), "Popcorn")
	end)

	t.test("a swatch index reads the swatch name", function()
		local sw = { { name = "sage", finishes = {} }, { name = "deep_blue", finishes = {} } }
		t.eq(OptionNames.name("2", sw), "Deep blue")
		t.eq(OptionNames.name("7", sw), "7")
	end)

	t.test("every picker option has a non-empty single-line name", function()
		for _, kind in { "wall", "floor", "ceiling" } do
			for _, tier in { "repaint", "refinish", "replace" } do
				for _, id in Ladder.options(kind :: any, tier :: any, nil, nil, false) do
					local n = OptionNames.name(id, nil)
					t.ok(#n > 0 and string.find(n, "\n", 1, true) == nil, kind .. tier .. id)
				end
			end
		end
	end)

	t.test("popcorn is the last ceiling refinish offered", function()
		local list = Ladder.options("ceiling", "refinish", nil, nil, false)
		t.eq(list[#list], "popcorn")
		t.eq(Palette.ceilingFinishes.list[#Palette.ceilingFinishes.list].id, "popcorn")
	end)
end
