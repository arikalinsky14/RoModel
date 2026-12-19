--!strict
local T = require("../T")
local Catalog = require("../../src/shared/furniture/Catalog")
local Pieces = require("../../src/shared/furniture/Pieces")

local CATEGORIES = {
	kitchen = true,
	dining = true,
	living = true,
	bath = true,
	light = true,
	decor = true,
	door = true,
	deck = true,
	bedroom = true,
	laundry = true,
	closet = true,
}
local MOUNTS = { floor = true, wall = true, surface = true, rug = true, doorway = true, ceiling = true }
-- Start-only categories: the 1994 house ships these items, nothing of them is for sale yet.
local START_ONLY = { bedroom = true, laundry = true, closet = true }

return function(t: T.Api)
	t.test("every item has a valid category", function()
		for _, item in Catalog.items do
			t.ok(CATEGORIES[item.category] == true, item.id)
		end
	end)

	t.test("every item has a one or two word name", function()
		for _, item in Catalog.items do
			local words = 0
			for _ in string.gmatch(item.name, "%S+") do
				words += 1
			end
			t.ok(words >= 1 and words <= 2, item.id .. " name: " .. item.name)
		end
	end)

	t.test("mount is valid when present", function()
		for _, item in Catalog.items do
			t.ok(item.mount == nil or MOUNTS[item.mount] == true, item.id)
		end
	end)

	t.test("item ids are unique", function()
		local seen: { [string]: boolean } = {}
		for _, item in Catalog.items do
			t.ok(not seen[item.id], "duplicate " .. item.id)
			seen[item.id] = true
		end
	end)

	t.test("topSwatches only on items with a top part", function()
		for _, item in Catalog.items do
			if item.topSwatches ~= nil then
				local hasTop = false
				for _, part in item.parts do
					local def = Pieces.byId[part.piece]
					if def ~= nil and def.kind == "top" then
						hasTop = true
					end
				end
				t.ok(hasTop, item.id)
			end
		end
	end)

	t.test("doorKind is hinged and only on doorway mounts, which all carry it", function()
		for _, item in Catalog.items do
			if item.mount == "doorway" then
				t.eq(item.doorKind, "hinged", item.id)
			else
				t.eq(item.doorKind, nil, item.id)
			end
		end
	end)

	t.test("mountHeight only on wall mounts and positive", function()
		for _, item in Catalog.items do
			if item.mountHeight ~= nil then
				t.ok(item.mount == "wall", item.id .. " mount")
				t.ok(item.mountHeight > 0, item.id .. " height")
			end
		end
	end)

	t.test("every category keeps a non-dated item", function()
		local live: { [string]: boolean } = {}
		for _, item in Catalog.items do
			if item.dated ~= true then
				live[item.category] = true
			end
		end
		for _, item in Catalog.items do
			t.ok(live[item.category] == true or START_ONLY[item.category] == true, item.id)
		end
	end)
end
