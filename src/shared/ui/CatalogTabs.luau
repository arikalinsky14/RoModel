--!strict
-- Pure model for the catalog drawer tabs: which categories get a tab, in what order, and which
-- tab the drawer opens on.
local Types = require("../Types")

type Category = Types.Category

local CatalogTabs = {}

-- Fixed tab order, left to right.
CatalogTabs.ORDER = { "kitchen", "dining", "living", "bath", "light", "decor", "door" } :: { Category }

type Item = { category: Category, dated: boolean? }
type Room = { id: string, category: Category? }

-- One tab per category with at least one sold (not dated) item, in ORDER.
function CatalogTabs.tabs(items: { read Item }): { Category }
	local has: { [string]: boolean } = {}
	for _, item in items do
		if item.dated ~= true then
			has[item.category] = true
		end
	end
	local out: { Category } = {}
	for _, c in CatalogTabs.ORDER do
		if has[c] then
			table.insert(out, c)
		end
	end
	return out
end

-- Category of a room by id, nil when the room is unknown or has none.
function CatalogTabs.roomCategory(rooms: { read Room }, roomId: string?): Category?
	for _, r in rooms do
		if r.id == roomId then
			return r.category
		end
	end
	return nil
end

-- The tab to open on: the category of the room in view when it has a tab, else the last tab
-- (falling back to the first tab on a fresh session). nil when there are no tabs.
function CatalogTabs.defaultTab(tabs: { Category }, roomCategory: Category?, last: Category?): Category?
	if roomCategory ~= nil and table.find(tabs, roomCategory) then
		return roomCategory
	end
	if last ~= nil and table.find(tabs, last) then
		return last
	end
	return tabs[1]
end

return CatalogTabs
