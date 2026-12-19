--!strict
local T = require("../T")
local ChipLook = require("../../src/shared/ui/ChipLook")

return function(t: T.Api)
	t.test("ceiling chips show the texture larger than other surfaces", function()
		for _, size in { 40, 60, 90 } do
			t.ok(ChipLook.tilePixels("ceiling", size) > ChipLook.tilePixels("wall", size), "size " .. size)
			t.eq(ChipLook.tilePixels("wall", size), ChipLook.tilePixels("floor", size))
		end
		t.eq(ChipLook.tilePixels("ceiling", 1), 8, "never below 8 px")
		t.eq(ChipLook.tilePixels("ceiling", 60), 39)
	end)

	t.test("ceiling chips sit on a darker backdrop, others keep their own colour", function()
		t.eq(ChipLook.backdrop("ceiling", nil), ChipLook.CEILING_BACKDROP)
		t.eq(ChipLook.backdrop("ceiling", "#FFFFFF"), ChipLook.CEILING_BACKDROP)
		t.eq(ChipLook.backdrop("wall", "#C8A27A"), "#C8A27A")
		t.eq(ChipLook.backdrop("floor", nil), nil)
		t.ok(ChipLook.imageTransparency("ceiling") > 0 and ChipLook.imageTransparency("ceiling") < 0.5)
		t.eq(ChipLook.imageTransparency("wall"), 0)
	end)
end
