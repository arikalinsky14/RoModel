--!strict
local T = require("../T")
local Catalog = require("../../src/shared/furniture/Catalog")

-- CLAUDE.md load speed rule 2: at most 6 MeshParts per catalog item (one per recipe part).
local MAX_PARTS = 6

return function(t: T.Api)
	t.test("every catalog item stays within the part cap", function()
		for _, item in Catalog.items do
			t.ok(#item.parts <= MAX_PARTS, string.format("%s has %d parts, cap is %d", item.id, #item.parts, MAX_PARTS))
		end
	end)
end
