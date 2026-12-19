--!strict
local T = require("../T")
local CatalogTabs = require("../../src/shared/ui/CatalogTabs")

return function(t: T.Api)
	local items = {
		{ category = "decor" :: any },
		{ category = "kitchen" :: any },
		{ category = "bath" :: any },
		{ category = "dining" :: any, dated = true },
		{ category = "kitchen" :: any },
	}
	local rooms = {
		{ id = "k", category = "kitchen" :: any },
		{ id = "hall", category = nil },
		{ id = "d", category = "dining" :: any },
	}

	t.test("tabs follow the fixed order and skip empty or dated categories", function()
		t.eq(CatalogTabs.tabs(items), { "kitchen", "bath", "decor", "structure" })
	end)

	t.test("the Patio tab shows only with an outdoor room in scope", function()
		local withDeck = { { category = "decor" :: any }, { category = "deck" :: any } }
		t.eq(CatalogTabs.tabs(withDeck), { "decor", "structure" })
		t.eq(CatalogTabs.tabs(withDeck, false), { "decor", "structure" })
		t.eq(CatalogTabs.tabs(withDeck, true), { "decor", "deck", "structure" })
		t.eq(CatalogTabs.hasOutdoor({ { id = "k" }, { id = "deck", outdoor = true } }), true)
		t.eq(CatalogTabs.hasOutdoor({ { id = "k" } }), false)
	end)

	t.test("the structure tab always exists and takes the door items", function()
		t.eq(CatalogTabs.tabs({}), { "structure" })
		t.eq(CatalogTabs.tabOf("door"), "structure")
		t.eq(CatalogTabs.tabOf("kitchen"), "kitchen")
		t.eq(
			CatalogTabs.tabs({ { category = "door" :: any }, { category = "decor" :: any } }),
			{ "decor", "structure" }
		)
		t.eq(
			CatalogTabs.tabs({ { category = "door" :: any, dated = true } }),
			{ "structure" },
			"dated doors add nothing"
		)
	end)

	t.test("default tab is the room category when it has a tab", function()
		local tabs = CatalogTabs.tabs(items)
		t.eq(CatalogTabs.defaultTab(tabs, CatalogTabs.roomCategory(rooms, "k"), "decor"), "kitchen")
	end)

	t.test("no room category keeps the last tab", function()
		local tabs = CatalogTabs.tabs(items)
		t.eq(CatalogTabs.defaultTab(tabs, CatalogTabs.roomCategory(rooms, "hall"), "decor"), "decor")
		t.eq(CatalogTabs.defaultTab(tabs, CatalogTabs.roomCategory(rooms, nil), "bath"), "bath")
		t.eq(
			CatalogTabs.defaultTab(tabs, CatalogTabs.roomCategory(rooms, "d"), "bath"),
			"bath",
			"category without a tab"
		)
	end)

	t.test("fresh session falls back to the first tab", function()
		local tabs = CatalogTabs.tabs(items)
		t.eq(CatalogTabs.defaultTab(tabs, CatalogTabs.roomCategory(rooms, "hall"), nil), "kitchen")
		t.eq(CatalogTabs.defaultTab({}, "kitchen", nil), nil)
		t.eq(CatalogTabs.defaultTab({ "structure" }, nil, nil), "structure")
	end)
end
