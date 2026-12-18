--!strict
local T = require("../T")
local Catalog = require("../../src/shared/furniture/Catalog")
local Pieces = require("../../src/shared/furniture/Pieces")

-- CLAUDE.md load speed rule 2: at most 6 MeshParts per catalog item (one per recipe part).
local MAX_PARTS = 6

return function(t: T.Api)
	t.test("every catalog item stays within the part cap", function()
		for _, item in Catalog.items do
			t.ok(#item.parts <= MAX_PARTS, string.format("%s has %d parts, cap is %d", item.id, #item.parts, MAX_PARTS))
		end
	end)

	t.test("the phase 5 items stay inside the caps and the queen bed uses all six parts", function()
		local ids = {
			"bed_queen_oak",
			"bed_twin_oak",
			"dresser_6_oak",
			"nightstand_oak",
			"washer_almond",
			"dryer_almond",
			"closet_shelf_rod",
			"door_hollow_075",
			"door_hollow_09",
			"door_sixpanel_075",
			"door_sixpanel_09",
		}
		for _, id in ids do
			local item = Catalog.byId[id]
			t.ok(item ~= nil, id)
			t.ok(#item.parts <= MAX_PARTS, id .. " parts")
			for _, part in item.parts do
				t.ok(Pieces.byId[part.piece] ~= nil, id .. " piece " .. part.piece)
			end
		end
		t.eq(#Catalog.byId.bed_queen_oak.parts, 6)
		t.eq(#Catalog.byId.bed_twin_oak.parts, 5)
	end)
end
