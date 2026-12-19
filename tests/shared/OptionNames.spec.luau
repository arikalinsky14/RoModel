--!strict
local T = require("../T")
local Catalog = require("../../src/shared/furniture/Catalog")
local Ladder = require("../../src/shared/reno/Ladder")
local OptionNames = require("../../src/shared/ui/OptionNames")

return function(t: T.Api)
	t.test("every picker option has a short name", function()
		local function check(kind: any, tier: any, itemId: string?, deck: boolean?)
			for _, id in Ladder.options(kind, tier, itemId, nil, deck) do
				local name = OptionNames.get(kind, tier, id, itemId)
				t.ok(name ~= nil and #name <= 18, kind .. " " .. tier .. " " .. id)
			end
		end
		for _, tier in { "repaint", "refinish", "replace" } do
			check("wall", tier)
			check("floor", tier)
			check("floor", tier, nil, true)
			check("ceiling", tier)
		end
		check("item", "repaint")
		check("item", "refinish")
		for _, item in Catalog.items do
			check("item", "reface", item.id)
		end
	end)
end
