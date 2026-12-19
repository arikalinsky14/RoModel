--!strict
local T = require("../T")
local ChipLook = require("../../src/shared/ui/ChipLook")

return function(t: T.Api)
	-- Keep first: nothing has called ChipLook.backdrop yet, so this fails if ceilingStyle only exists after it.
	t.test("ceilingStyle works before any backdrop call", function()
		t.ok(ChipLook.ceilingStyle("knockdown_ceiling") ~= nil)
		t.ok(ChipLook.ceilingStyle("popcorn_ceiling") ~= nil)
	end)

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

	t.test("knockdown is a few big blobs, popcorn is many small dots, smooth is flat", function()
		local knock = ChipLook.ceilingStyle("knockdown_ceiling")
		local pop = ChipLook.ceilingStyle("popcorn_ceiling")
		t.ok(knock ~= nil and pop ~= nil)
		t.eq(ChipLook.ceilingStyle(nil), nil)
		t.eq(ChipLook.ceilingStyle("smooth"), nil)
		if knock == nil or pop == nil then
			return
		end
		t.ok(#knock.dots <= 8, "few knockdown blobs")
		t.ok(#pop.dots >= 40, "dense popcorn")
		local function meanR(dots: { ChipLook.Dot }): number
			local sum = 0
			for _, d in dots do
				sum += d.r
			end
			return sum / #dots
		end
		t.ok(meanR(knock.dots) >= 4 * meanR(pop.dots), "blobs far larger than dots")
		for _, style in { knock, pop } do
			for _, d in style.dots do
				t.ok(d.x >= 0 and d.x <= 1 and d.y >= 0 and d.y <= 1 and d.r > 0)
			end
		end
	end)

	t.test("popcorn is darker than knockdown and layouts are stable", function()
		local function lum(hex: string): number
			local r = tonumber(string.sub(hex, 2, 3), 16) :: number
			local g = tonumber(string.sub(hex, 4, 5), 16) :: number
			local b = tonumber(string.sub(hex, 6, 7), 16) :: number
			return (r + g + b) / 3
		end
		local knock = ChipLook.ceilingStyle("knockdown_ceiling") :: ChipLook.Style
		local pop = ChipLook.ceilingStyle("popcorn_ceiling") :: ChipLook.Style
		t.ok(lum(pop.backdrop) < lum(knock.backdrop))
		t.ok(lum(pop.dotColor) < lum(pop.backdrop), "popcorn dots are darker than their ground")
		t.ok(lum(knock.dotColor) > lum(knock.backdrop), "knockdown blobs are lighter than their ground")
		t.eq(ChipLook.ceilingStyle("popcorn_ceiling"), pop)
	end)
end
