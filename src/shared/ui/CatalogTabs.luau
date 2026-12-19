--!strict
-- Pure model for the catalog drawer tabs: which categories get a tab, in what order, and which
-- tab the drawer opens on.
local Types = require("../Types")

type Category = Types.Category

local CatalogTabs = {}

-- The structure tab holds the Wall card and the door items (category "door"). It is the only tab
-- that is not a category, and it always exists.
CatalogTabs.STRUCTURE = "structure"

-- Fixed tab order, left to right.
CatalogTabs.ORDER = { "kitchen", "dining", "living", "bedroom", "bath", "light", "decor", "deck", "structure" }

-- The tab an item of this category sits on.
function CatalogTabs.tabOf(category: Category): string
	if category == "door" then
		return CatalogTabs.STRUCTURE
	end
	return category
end

type Item = { category: Category, dated: boolean? }
type Room = { id: string, category: Category?, outdoor: boolean? }

-- The Patio tab (category deck) shows only when the round's scope has an outdoor room.
CatalogTabs.OUTDOOR_TAB = "deck"

-- True when any of the scope's rooms is outdoors (the deck).
function CatalogTabs.hasOutdoor(rooms: { read Room }): boolean
	for _, r in rooms do
		if r.outdoor == true then
			return true
		end
	end
	return false
end

-- One tab per category with at least one sold (not dated) item, in ORDER, and the structure tab
-- (the Wall card needs no item). The Patio tab needs `outdoor` (an outdoor room in scope).
function CatalogTabs.tabs(items: { read Item }, outdoor: boolean?): { string }
	local has: { [string]: boolean } = { [CatalogTabs.STRUCTURE] = true }
	for _, item in items do
		if item.dated ~= true then
			has[CatalogTabs.tabOf(item.category)] = true
		end
	end
	local out: { string } = {}
	for _, c in CatalogTabs.ORDER do
		if has[c] and (c ~= CatalogTabs.OUTDOOR_TAB or outdoor == true) then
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
function CatalogTabs.defaultTab(tabs: { string }, roomCategory: Category?, last: string?): string?
	if roomCategory ~= nil and table.find(tabs, roomCategory) then
		return roomCategory
	end
	if last ~= nil and table.find(tabs, last) then
		return last
	end
	return tabs[1]
end

return CatalogTabs
