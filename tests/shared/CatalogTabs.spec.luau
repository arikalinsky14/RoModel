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
		t.eq(CatalogTabs.tabs(items), { "kitchen", "bath", "decor" })
		t.eq(CatalogTabs.tabs({}), {})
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
	end)
end
