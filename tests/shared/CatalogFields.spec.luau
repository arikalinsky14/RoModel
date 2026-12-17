--!strict
local T = require("../T")
local Catalog = require("../../src/shared/furniture/Catalog")

local CATEGORIES = { kitchen = true, dining = true, living = true, bath = true, light = true, decor = true }
local MOUNTS = { floor = true, wall = true, surface = true }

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
end
