--!strict
local T = require("../T")
local ArgCheck = require("../../src/shared/house/ArgCheck")
local Catalog = require("../../src/shared/furniture/Catalog")
local HouseState = require("../../src/shared/house/HouseState")
local Look = require("../../src/shared/reno/Look")
local Palette = require("../../src/shared/reno/Palette")
local Types = require("../../src/shared/Types")

local room: Types.ZoneDef = {
	id = "r",
	zoneId = "kitchen",
	reference = 0,
	icon = "",
	size = { x = 5.4, z = 4.2 },
	rooms = { { id = "r", name = "R", min = { x = 0, z = 0 }, size = { x = 5.4, z = 4.2 } } },
	wallHeight = 2.4,
	wallThickness = 0.12,
	interiorThickness = 0.15,
	stubHeight = 0.45,
	walls = {},
	scopeRooms = { "r" },
}

local TOPPED = "cab_base60_shaker"
local PLAIN = "cab_wall60_shaker"

return function(t: T.Api)
	local nan, inf = 0 / 0, math.huge

	t.test("catalog: 3 or 4 stone finishes on counter items, none on wall cabinets", function()
		local n = 0
		for _, item in Catalog.items do
			if item.topSwatches ~= nil then
				n += 1
				t.ok(#item.topSwatches >= 3 and #item.topSwatches <= 4, item.id)
				for _, s in item.topSwatches do
					t.ok(s.finishes.stone ~= nil, item.id .. " stone")
				end
			end
		end
		t.ok(n >= 5, "several topped items")
		t.eq(Catalog.byId[PLAIN].topSwatches, nil)
	end)

	t.test("ArgCheck.topSwatch: nil or an integer index", function()
		t.eq(ArgCheck.topSwatch(nil), true)
		t.eq(ArgCheck.topSwatch(1), true)
		t.eq(ArgCheck.topSwatch(4), true)
		for _, v in { 0, -1, 1.5, nan, inf, -inf, "1", true, {}, 1001 } do
			t.eq(ArgCheck.topSwatch(v), false)
		end
		t.eq(ArgCheck.place("a", 1, 1, 1, 0, nil, nil, nil, 2), true)
		t.eq(ArgCheck.place("a", 1, 1, 1, 0, nil, nil, nil, nan), false)
		t.eq(ArgCheck.replace("o", "a", 1, 1, 1, 0, nil, nil, nil, 2), true)
		t.eq(ArgCheck.replace("o", "a", 1, 1, 1, 0, nil, nil, nil, inf), false)
	end)

	t.test("HouseState.place stores the top index and keeps it through undo and redo", function()
		local s = HouseState.new(room)
		local r = s:place(TOPPED, 1, 10, 10, 0, nil, nil, nil, 3)
		t.eq(r.ok, true)
		local p = s:get(r.id :: string)
		t.eq(p and p.topSwatch, 3)
		s:undo()
		s:redo()
		local again = s:get(r.id :: string)
		t.eq(again and again.topSwatch, 3)
		-- omitted stays out of the saved data
		local r2 = s:place(TOPPED, 1, 20, 20, 0)
		t.eq(r2.ok, true)
		local p2 = s:get(r2.id :: string)
		t.eq(p2 and p2.topSwatch, nil)
	end)

	t.test("HouseState.place rejects bad top indexes", function()
		local s = HouseState.new(room)
		local topCount = #(Catalog.byId[TOPPED].topSwatches :: { Types.Swatch })
		for _, v in { 0, -1, topCount + 1, 1.5, nan, inf, -inf, "1", true, {} } do
			local r = s:place(TOPPED, 1, 10, 10, 0, nil, nil, nil, v)
			t.eq(r.ok, false)
			t.eq(r.reason, "bad_args")
		end
		-- an item without topSwatches takes none
		local r = s:place(PLAIN, 1, 10, 10, 0, nil, nil, nil, 1)
		t.eq(r.reason, "bad_args")
		t.eq(#s:snapshot().placements, 0)
		t.eq(s:place(TOPPED, 1, 10, 10, 0, nil, nil, nil, topCount).ok, true)
	end)

	t.test("HouseState.replace takes a top index and checks it against the new item", function()
		local s = HouseState.new(room)
		local old = s:place(TOPPED, 1, 10, 10, 0, nil, nil, nil, 2)
		local bad = s:replace(old.id, "cab_base60_slab", 1, 10, 10, 0, nil, nil, nil, 99)
		t.eq(bad.reason, "bad_args")
		local noTop = s:replace(old.id, PLAIN, 1, 10, 10, 0, nil, nil, nil, 1)
		t.eq(noTop.reason, "bad_args")
		local ok = s:replace(old.id, "cab_base60_slab", 1, 10, 10, 0, nil, nil, nil, 4)
		t.eq(ok.ok, true)
		local p = s:get(ok.id :: string)
		t.eq(p and p.topSwatch, 4)
	end)

	t.test("Look colours only the top piece by the top swatch", function()
		local item = Catalog.byId[TOPPED]
		local tops = item.topSwatches :: { Types.Swatch }
		local base = Look.item(TOPPED, item.swatches[1], nil, nil)
		local black = Look.item(TOPPED, item.swatches[1], nil, nil, tops[3])
		assert(base and black, "look")
		local changed = 0
		for i, part in black.parts do
			if part.color ~= base.parts[i].color then
				changed += 1
				t.eq(part.color, tops[3].finishes.stone.color)
				t.eq(part.material, tops[3].finishes.stone.material)
				t.eq(part.piece, "top_quartz_60")
			end
		end
		t.eq(changed, 1)
	end)

	t.test("Look.topSwatch defaults to the first and ignores items without tops", function()
		local tops = Catalog.byId[TOPPED].topSwatches :: { Types.Swatch }
		t.eq(Look.topSwatch(TOPPED, nil), tops[1])
		t.eq(Look.topSwatch(TOPPED, 2), tops[2])
		t.eq(Look.topSwatch(TOPPED, 99), tops[1])
		t.eq(Look.topSwatch(PLAIN, 1), nil)
		t.eq(Look.topSwatch("nope", 1), nil)
	end)

	t.test("refinish still overrides the top swatch", function()
		local item = Catalog.byId[TOPPED]
		local tops = item.topSwatches :: { Types.Swatch }
		local l = Look.item(TOPPED, item.swatches[1], nil, { finish = "graphite" }, tops[4])
		assert(l, "look")
		local stone = Palette.itemFinishes.byId.graphite.stone
		t.eq(l.parts[#l.parts].color, stone.color)
	end)
end
