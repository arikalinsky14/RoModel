--!strict
local T = require("../T")
local TierStyle = require("../../src/shared/ui/TierStyle")

return function(t: T.Api)
	t.test("tiers map to three colour groups", function()
		t.eq(TierStyle.colorKey("keep"), "tierCare")
		t.eq(TierStyle.colorKey("clean"), "tierCare")
		t.eq(TierStyle.colorKey("repaint"), "tierRefresh")
		t.eq(TierStyle.colorKey("refinish"), "tierRefresh")
		t.eq(TierStyle.colorKey("reface"), "tierRefresh")
		t.eq(TierStyle.colorKey("replace"), "tierCostly")
		t.eq(TierStyle.colorKey("remove"), "tierCostly")
	end)
	t.test("tier colours are the same in both themes", function()
		local ThemeTokens = require("../../src/shared/ui/ThemeTokens")
		for _, k in { "tierCare", "tierRefresh", "tierCostly", "tileInk" } do
			t.eq((ThemeTokens.light :: any)[k], (ThemeTokens.dark :: any)[k])
		end
	end)
end
