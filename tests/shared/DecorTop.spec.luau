--!strict
local T = require("../T")
local Catalog = require("../../src/shared/furniture/Catalog")
local Recipe = require("../../src/shared/furniture/Recipe")

local HOSTS = {
	"sofa_floral",
	"sofa_track",
	"loveseat_track",
	"sectional_corner",
	"sofa_curved",
	"daybed",
	"bed_queen_oak",
	"bed_twin_oak",
	"bed_platform_queen",
	"bed_upholstered_queen",
	"bed_canopy_queen",
	"bed_kids_twin",
}

return function(t: T.Api)
	t.test("decorTop becomes the item's top without hostsDecor", function()
		for _, id in HOSTS do
			local item = Catalog.byId[id]
			t.ok(item ~= nil and item.decorTop ~= nil, id)
			local info = Recipe.mountInfo(id)
			t.ok(info ~= nil and info.top ~= nil, id .. " top")
			if info and info.top and item.decorTop then
				t.eq(info.top.cx, item.decorTop.cx)
				t.near(info.top.y, item.decorTop.y + info.mountHeight)
				t.eq(Recipe.validate(item), {}, id)
			end
		end
	end)

	t.test("every decorTop sits inside the item and holds the throw blanket", function()
		local throw = Recipe.footprintOf("throw_blanket")
		t.ok(throw ~= nil)
		for _, id in HOSTS do
			local item = Catalog.byId[id]
			local fp = Recipe.footprintOf(id)
			local d = item.decorTop
			if d and fp and throw then
				t.ok(math.abs(d.cx) + d.sx / 2 <= fp.x / 2 + 1e-6, id .. " x inside the footprint")
				t.ok(math.abs(d.cz) + d.sz / 2 <= fp.z / 2 + 1e-6, id .. " z inside the footprint")
				t.ok(d.sx >= throw.x and d.sz >= throw.z, id .. " holds a throw")
				t.ok(d.y < (Recipe.resolved(id) :: any).height, id .. " below the top of the item")
			end
		end
	end)

	t.test("beds, the daybed and the sectional hold the pillow pair too", function()
		local pair = Recipe.footprintOf("throw_pillow_pair")
		t.ok(pair ~= nil)
		for _, id in { "bed_queen_oak", "bed_twin_oak", "bed_platform_queen", "bed_upholstered_queen" } do
			local d = Catalog.byId[id].decorTop
			t.ok(pair ~= nil and d ~= nil and d.sx >= pair.x and d.sz >= pair.z, id)
		end
		for _, id in { "bed_canopy_queen", "bed_kids_twin", "daybed", "sectional_corner" } do
			local d = Catalog.byId[id].decorTop
			t.ok(pair ~= nil and d ~= nil and d.sx >= pair.x and d.sz >= pair.z, id)
		end
	end)

	t.test("decorTop overrides the top piece rule and is validated", function()
		local item = table.clone(Catalog.byId.coffee_oak) :: any
		item.hostsDecor = nil
		t.eq(Recipe.validate(item), {})
		for _, bad in
			{
				{ cx = 0, cz = 0, sx = 0, sz = 1, y = 0.5 },
				{ cx = 0, cz = 0, sx = 1, sz = -1, y = 0.5 },
				{ cx = 0, cz = 0, sx = 1, sz = 1, y = 0 },
				{ cx = 0 / 0, cz = 0, sx = 1, sz = 1, y = 0.5 },
				{ cx = 0, cz = 0, sx = 1, sz = 1 },
			}
		do
			item.decorTop = bad
			t.ok(#Recipe.validate(item) > 0, "bad decorTop")
		end
	end)
end
