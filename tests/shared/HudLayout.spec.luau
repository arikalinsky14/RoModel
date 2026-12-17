--!strict
local T = require("../T")
local HudLayout = require("../../src/shared/ui/HudLayout")
local Viewport = require("../../src/shared/ui/Viewport")

return function(t: T.Api)
	t.test("margins are 8 on Small and 12 on Big", function()
		t.eq(HudLayout.margin(true), 8)
		t.eq(HudLayout.margin(false), 12)
	end)
	t.test("nothing tappable drops below the touch floor", function()
		for _, small in { true, false } do
			t.eq(HudLayout.button(small) >= HudLayout.MIN_TOUCH, true)
			t.eq(HudLayout.confirm(small) >= HudLayout.MIN_TOUCH, true)
		end
	end)
	t.test("Small is about 80 percent of Big", function()
		local ratio = HudLayout.button(true) / HudLayout.button(false)
		t.eq(ratio >= 0.75 and ratio <= 0.85, true)
	end)
	t.test("Confirm is about 1.6 times a normal button", function()
		for _, small in { true, false } do
			t.near(HudLayout.confirm(small) / HudLayout.button(small), 1.6, 0.03)
		end
	end)
	t.test("gear follows undo and redo, belt follows the catalog button", function()
		t.eq(HudLayout.gearLeft(true), 8 + 2 * (44 + 6))
		t.eq(HudLayout.beltLeft(true), 8 + 44 + 6)
		t.eq(HudLayout.beltLeft(false), 12 + 56 + 10)
	end)
	t.test("belt clears the catalog button plus the gap at 1920x1080 and 667x375", function()
		for _, y in { 1080, 375 } do
			local small = Viewport.isSmall(y)
			t.eq(HudLayout.beltLeft(small), HudLayout.catalogRight(small) + HudLayout.gap(small))
		end
		t.eq(HudLayout.beltLeft(Viewport.isSmall(1080)), 78)
		t.eq(HudLayout.beltLeft(Viewport.isSmall(375)), 58)
	end)
	t.test("belt and catalog buttons sit on the bottom safe edge at 667x375 and 1920x1080", function()
		t.eq(HudLayout.beltBottom(Viewport.isSmall(375)), 8)
		t.eq(HudLayout.beltBottom(Viewport.isSmall(1080)), 12)
	end)
	t.test("open catalog starts under the undo and redo key labels", function()
		t.eq(HudLayout.drawerTop(Viewport.isSmall(375)), 8 + 44 + 6 + 22)
		t.eq(HudLayout.drawerTop(Viewport.isSmall(1080)), 12 + 56 + 10 + 22)
		for _, small in { true, false } do
			t.eq(HudLayout.drawerTop(small) >= HudLayout.topRowBottom(small) + HudLayout.KEYCAP_ROOM, true)
		end
		t.eq(HudLayout.drawerTop(true) < 375 / 2, true)
	end)
	t.test("cluster width covers margin, rotate, X and Confirm", function()
		t.eq(HudLayout.clusterWidth(true), 8 + 44 + 44 + 70 + 12)
	end)
	t.test("phone landscape fits the cluster and the top row", function()
		-- 667x375: the cluster and the belt start must not cross
		t.eq(HudLayout.beltLeft(true) < 667 - HudLayout.clusterWidth(true), true)
		t.eq(HudLayout.topRowBottom(true) < 375 / 2, true)
	end)
end
