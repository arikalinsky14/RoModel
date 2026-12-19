--!strict
local T = require("../T")
local PreviewMarks = require("../../src/shared/reno/PreviewMarks")

return function(t: T.Api)
	t.test("clean removes the mark of a worn surface", function()
		t.eq(PreviewMarks.removes("worn", "stain", nil, "clean", nil), true)
		t.eq(PreviewMarks.removes("worn", "grime", nil, "clean", nil), true)
	end)

	t.test("clean leaves a damaged surface's mark", function()
		t.eq(PreviewMarks.removes("damaged", "water", nil, "clean", nil), false)
	end)

	t.test("no flaw, nothing to remove", function()
		t.eq(PreviewMarks.removes("worn", nil, nil, "clean", nil), false)
	end)

	t.test("already cleaned surface has no mark left to remove", function()
		t.eq(PreviewMarks.removes("worn", "stain", { cleaned = true }, "clean", nil), false)
	end)
end
