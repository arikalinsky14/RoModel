--!strict
local T = require("../T")
local StoreModel = require("../../src/shared/ui/StoreModel")
local CatalogTabs = require("../../src/shared/ui/CatalogTabs")

return function(t: T.Api)
	t.test("variant: Touch is cards, everything else is grid", function()
		t.eq(StoreModel.variant("Touch"), "cards")
		t.eq(StoreModel.variant("MouseKeyboard"), "grid")
		t.eq(StoreModel.variant("Gamepad"), "grid")
	end)

	t.test("heights equal the formula for Big and Small", function()
		local gb = StoreModel.gridMetrics(false, 1000)
		t.eq(gb.tile, 76)
		t.eq(StoreModel.gridHeight(gb), 2 * 8 + 2 * 76 + 6)
		local gs = StoreModel.gridMetrics(true, 1000)
		t.eq(gs.tile, 60)
		t.eq(StoreModel.gridHeight(gs), 2 * 8 + 2 * 60 + 6)
		local cb = StoreModel.cardMetrics(false, 1000)
		t.eq(cb.cardW, 140)
		t.eq(cb.selectedW, 182)
		t.eq(StoreModel.cardsHeight(cb), 2 * 8 + 44 + 8 + 112)
		local cs = StoreModel.cardMetrics(true, 1000)
		t.eq(cs.cardW, 112)
		t.eq(cs.selectedW, 145)
		t.eq(StoreModel.cardsHeight(cs), 2 * 8 + 44 + 8 + 88)
	end)

	t.test("the rail has three columns and 9 tabs fit the tile rows", function()
		for _, small in { false, true } do
			local g = StoreModel.gridMetrics(small, math.huge)
			t.eq(g.rail, 3 * g.railButton + 2 * g.railGap)
			t.ok(3 * g.railButton + 2 * g.railGap <= StoreModel.gridHeight(g) - 2 * g.pad)
		end
		t.eq(StoreModel.cardMetrics(true, math.huge).footer, 32)
	end)

	t.test("the 45% clamp shrinks tiles and cards", function()
		local maxH = 0.45 * 300
		local g = StoreModel.gridMetrics(false, maxH)
		t.eq(g.tile, 56)
		t.ok(StoreModel.gridHeight(g) <= maxH)
		t.eq(g.priceH, 18)
		local c = StoreModel.cardMetrics(false, maxH)
		t.eq(c.cardH, 67)
		t.eq(c.cardW, 83)
		t.eq(c.selectedW, math.floor(83 * 1.3))
		t.ok(StoreModel.cardsHeight(c) <= maxH)
		t.eq(c.footer, 36)
	end)

	t.test("the 44 px floor holds on a tiny screen", function()
		local maxH = 0.45 * 120
		t.eq(StoreModel.gridMetrics(false, maxH).tile, 44)
		t.eq(StoreModel.cardMetrics(true, maxH).cardH, 44)
	end)

	t.test("dockRect width is capped on a wide screen", function()
		local r = StoreModel.dockRect({ w = 1920, h = 1080, left = 66, right = 8, bottom = 12, small = false }, "grid")
		t.eq(r.w, 820)
		t.eq(r.x, 66)
		t.eq(r.bottom, 12)
		t.eq(r.h, 174)
		local c = StoreModel.dockRect({ w = 1920, h = 1080, left = 66, right = 8, bottom = 12, small = false }, "cards")
		t.eq(c.w, 900)
		t.eq(c.h, 180)
	end)

	t.test("dockRect width is the free span on a phone", function()
		local r = StoreModel.dockRect({ w = 844, h = 390, left = 66, right = 8, bottom = 6, small = true }, "cards")
		t.eq(r.w, 844 - 66 - 8)
		t.ok(r.h <= 0.45 * 390)
	end)

	t.test("tap selects, then picks, and another id selects", function()
		t.eq(StoreModel.tap(nil, "a"), "select")
		t.eq(StoreModel.tap("a", "a"), "pick")
		t.eq(StoreModel.tap("a", "b"), "select")
	end)

	t.test("openCards opens on the default tab or the picker", function()
		t.eq(StoreModel.openCards({ "kitchen", "decor" }, "decor"), { screen = "items", tab = "decor" })
		t.eq(StoreModel.openCards({ "kitchen" }, nil), { screen = "picker" })
		t.eq(StoreModel.openCards({}, nil), { screen = "picker" })
	end)

	t.test("back keeps the tab and clears the selection", function()
		local s = { screen = "items" :: "items", tab = "decor", selected = "lamp" }
		t.eq(StoreModel.back(s), { screen = "picker", tab = "decor" })
	end)

	t.test("chooseTab shows the items and clears the selection", function()
		local s = { screen = "picker" :: "picker", tab = "decor", selected = nil }
		t.eq(StoreModel.chooseTab(s, "bath"), { screen = "items", tab = "bath" })
		local s2 = { screen = "items" :: "items", tab = "decor", selected = "lamp" }
		t.eq(StoreModel.chooseTab(s2, "bath").selected, nil)
	end)

	t.test("tapCard twice picks", function()
		local s = StoreModel.openCards({ "decor" }, "decor")
		local s1, r1 = StoreModel.tapCard(s, "lamp")
		t.eq(r1, "select")
		t.eq(s1.selected, "lamp")
		local s2, r2 = StoreModel.tapCard(s1, "lamp")
		t.eq(r2, "pick")
		t.eq(s2.selected, "lamp")
		local s3, r3 = StoreModel.tapCard(s2, "plant")
		t.eq(r3, "select")
		t.eq(s3.selected, "plant")
	end)

	t.test("tapCard on the picker changes nothing", function()
		local s = StoreModel.openCards({}, nil)
		local s1, r = StoreModel.tapCard(s, "lamp")
		t.eq(r, "select")
		t.eq(s1, s)
	end)

	t.test("CATEGORY_NAME has every tab", function()
		for _, tab in CatalogTabs.ORDER do
			t.ok(StoreModel.CATEGORY_NAME[tab] ~= nil, tab)
		end
		t.eq(StoreModel.CATEGORY_NAME.structure, "Structure")
	end)

	t.test("orderTab puts ceiling items last and reports the divider position", function()
		local items = {
			{ id = "a" },
			{ id = "c1", mount = "ceiling" },
			{ id = "b", mount = "floor" },
			{ id = "c2", mount = "ceiling" },
		}
		local ordered, after = StoreModel.orderTab(items)
		local ids = {}
		for _, item in ordered do
			table.insert(ids, item.id)
		end
		t.eq(table.concat(ids, ","), "a,b,c1,c2")
		t.eq(after, 2)
	end)

	t.test("orderTab has no divider without ceiling items", function()
		local ordered, after = StoreModel.orderTab({ { id = "a" }, { id = "b" } })
		t.eq(#ordered, 2)
		t.eq(after, nil)
		local none, noneAfter = StoreModel.orderTab({})
		t.eq(#none, 0)
		t.eq(noneAfter, nil)
	end)
end
