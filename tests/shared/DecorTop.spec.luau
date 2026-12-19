--!strict
local T = require("../T")
local Catalog = require("../../src/shared/furniture/Catalog")
local Recipe = require("../../src/shared/furniture/Recipe")
local Grid = require("../../src/shared/placement/Grid")
local Types = require("../../src/shared/Types")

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

	t.test("every decorTop sits inside the item", function()
		for _, id in HOSTS do
			local item = Catalog.byId[id]
			local fp = Recipe.footprintOf(id)
			local d = item.decorTop
			if d and fp then
				t.ok(math.abs(d.cx) + d.sx / 2 <= fp.x / 2 + 1e-6, id .. " x inside the footprint")
				t.ok(math.abs(d.cz) + d.sz / 2 <= fp.z / 2 + 1e-6, id .. " z inside the footprint")
				t.ok(d.y < (Recipe.resolved(id) :: any).height, id .. " below the top of the item")
			end
		end
	end)

	-- Which hosts are meant to hold which decor. The pillow pair needs a wide seat or a bed.
	local THROW_HOSTS = HOSTS
	local PAIR_HOSTS = {
		"sofa_floral",
		"sofa_track",
		"loveseat_track",
		"sectional_corner",
		"daybed",
		"bed_queen_oak",
		"bed_twin_oak",
		"bed_platform_queen",
		"bed_upholstered_queen",
		"bed_canopy_queen",
		"bed_kids_twin",
	}

	local function zoneFor(backed: boolean): Types.ZoneDef
		return {
			id = "z",
			zoneId = "living",
			reference = 1,
			icon = "",
			size = { x = 9, z = 9 },
			rooms = { { id = "r", name = "R", category = "living", min = { x = 0, z = 0 }, size = { x = 9, z = 9 } } },
			wallHeight = 2.4,
			wallThickness = 0.12,
			interiorThickness = 0.15,
			stubHeight = 0.45,
			walls = if backed
				then { { id = "S", a = { x = 0, z = 0 }, b = { x = 9, z = 0 }, normal = { x = 0, z = -1 }, room = "r" } }
				else {},
		}
	end

	-- Cells (and decor turns) around the host where the decor passes Grid.check on it.
	local function cellsThatFit(host: string, decor: string, rot: number, backed: boolean): (string, number)
		local zone = zoneFor(backed)
		local h: Types.Placement = { id = "h", itemId = host, swatch = 1, cellX = 30, cellZ = 30, rot = rot }
		if backed then
			h.cellZ = 3
			h.rot = Grid.facingRot({ x = 0, z = -1 })
			h.wall = "S"
		end
		local hostReason = Grid.check(zone, Recipe.footprintOf, {}, h, nil, Recipe.mountInfo)
		local n = 0
		for cx = h.cellX - 15, h.cellX + 15 do
			for cz = h.cellZ - 15, h.cellZ + 15 do
				for _, turn in { 0, 6, 12, 18 } do
					local d: Types.Placement = {
						id = "d",
						itemId = decor,
						swatch = 1,
						cellX = cx,
						cellZ = cz,
						rot = (h.rot + turn) % 24,
						surface = "h",
					}
					if Grid.check(zone, Recipe.footprintOf, { h }, d, nil, Recipe.mountInfo) == "ok" then
						n += 1
					end
				end
			end
		end
		return hostReason, n
	end

	local function holds(decor: string, hosts: { string })
		for _, id in hosts do
			for _, rot in { 0, 6, 12, 18 } do
				local reason, n = cellsThatFit(id, decor, rot, false)
				t.eq(reason, "ok", id .. " stands free at " .. rot)
				t.ok(n > 0, decor .. " placeable on " .. id .. " free, rot " .. rot)
			end
			local reason, n = cellsThatFit(id, decor, 0, true)
			t.eq(reason, "ok", id .. " backs to a wall")
			t.ok(n > 0, decor .. " placeable on " .. id .. " backed to a wall")
		end
	end

	t.test("every host takes the throw blanket at every rotation, free and backed to a wall", function()
		holds("throw_blanket", THROW_HOSTS)
	end)

	t.test("hosts meant for the pillow pair take it at every rotation, free and backed to a wall", function()
		holds("throw_pillow_pair", PAIR_HOSTS)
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
