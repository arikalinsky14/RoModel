--!strict
local T = require("../T")
local Recipe = require("../../src/shared/furniture/Recipe")
local Catalog = require("../../src/shared/furniture/Catalog")
local Pieces = require("../../src/shared/furniture/Pieces")
local Palette = require("../../src/shared/reno/Palette")

-- cab_base90_oak parts: 1 frame, 2 door, 3 door, 4 knob, 5 knob, 6 top
local ITEM = "cab_base90_oak"

local function swatch(): any
	return {
		name = "x",
		finishes = {
			paint = { color = "#FFFFFF", material = "Wood" },
			wood = { color = "#FFFFFF", material = "Wood" },
			metal = { color = "#FFFFFF", material = "Metal" },
			stone = { color = "#FFFFFF", material = "Marble" },
		},
	}
end

local function joinedOr(p: { string }): string
	return table.concat(p, " | ")
end

local function hasProblem(problems: { string }, needle: string): boolean
	for _, p in problems do
		if string.find(p, needle, 1, true) then
			return true
		end
	end
	return false
end

return function(t: T.Api)
	t.test("cab_base90_oak right knob lands on the inner edge", function()
		local r = Recipe.resolve(Catalog.byId["cab_base90_oak"])
		t.eq(#r.parts, 6)
		local knob = r.parts[5]
		t.eq(knob.piece, "knob_brass")
		t.near(knob.offset.x, 0.05)
		t.near(knob.offset.y, 0.62)
		t.near(knob.offset.z, -0.31)
		t.near(r.parts[4].offset.x, -0.05)
		t.near(r.parts[3].offset.x, 0.225)
		t.near(r.parts[6].offset.y, 0.87)
	end)

	t.test("footprint, height and price", function()
		local r = Recipe.resolve(Catalog.byId["cab_base90_oak"])
		t.near(r.footprint.x, 0.90)
		t.near(r.footprint.z, 0.58)
		t.near(r.height, 0.90)
		t.eq(r.price, 1200 + 280 + 280 + 25 + 25 + 260)
		t.eq(Recipe.resolve(Catalog.byId["cab_base60_shaker"]).price, 900 + 420 + 40 + 520)
		t.eq(Recipe.footprintOf("cab_base60_oak"), { x = 0.60, z = 0.58 })
		t.eq(Recipe.footprintOf("nope"), nil)
		t.ok(Recipe.get("cab_base60_oak") ~= nil)
		t.eq(Recipe.get("nope"), nil)
	end)

	t.test("every catalog item validates", function()
		t.eq(#Catalog.items, 125)
		for _, item in Catalog.items do
			t.eq(Recipe.validate(item), {}, item.id)
		end
		t.eq(#Catalog.byId["cab_base60_oak"].swatches, 2)
		t.eq(#Catalog.byId["cab_base90_shaker"].swatches, 3)
	end)

	t.test("broken item reports each problem", function()
		local item = {
			id = "bad",
			parts = {
				{ piece = "frame_base60" },
				{ piece = "ghost", to = 1, socket = "DoorSocket" },
				{ piece = "door_raised_60", to = 5, socket = "DoorSocket" },
				{ piece = "door_raised_60", to = 1, socket = "Nope" },
				{ piece = "knob_brass", to = 5, socket = "HandleSocketR" },
			},
			swatches = {
				{
					name = "s",
					finishes = {
						paint = { color = "#FFFFFF", material = "Lava" },
						wood = { color = "red", material = "Wood" },
					},
				},
			},
		}
		local p = Recipe.validate(item)
		t.ok(hasProblem(p, "unknown piece ghost"), joinedOr(p))
		t.ok(hasProblem(p, "part 3: to 5"), joinedOr(p))
		t.ok(hasProblem(p, "socket Nope missing"), joinedOr(p))
		t.ok(hasProblem(p, "part 5: to 5"), joinedOr(p))
		t.ok(hasProblem(p, "material not allowed"), joinedOr(p))
		t.ok(hasProblem(p, "color is not"), joinedOr(p))
		t.ok(hasProblem(p, "missing slot metal"), joinedOr(p))
		t.fails(function()
			Recipe.resolve(item :: any)
		end)
	end)

	t.test("finish transparency must be a number in 0..1", function()
		local function withAlpha(a: any): { string }
			local sw = swatch()
			sw.finishes.paint.transparency = a
			local item: any =
				{ id = "x", category = "decor", name = "x", parts = { { piece = "frame_base60" } }, swatches = { sw } }
			return Recipe.validate(item)
		end
		t.ok(not hasProblem(withAlpha(0.5), "transparency"), "0.5 ok")
		t.ok(not hasProblem(withAlpha(nil), "transparency"), "nil ok")
		t.ok(hasProblem(withAlpha(1.5), "transparency"), "above 1")
		t.ok(hasProblem(withAlpha(-0.1), "transparency"), "below 0")
		t.ok(hasProblem(withAlpha("0.5"), "transparency"), "string")
	end)

	t.test("validate fails closed", function()
		t.ok(#Recipe.validate(nil) > 0)
		t.ok(#Recipe.validate("x") > 0)
		t.ok(#Recipe.validate({}) > 0)
		local function with(parts: any): any
			return { id = "i", parts = parts, swatches = { swatch() } }
		end
		t.eq(Recipe.validate(with({ { piece = "frame_base60" } })), {})
		-- to pointing at itself or forward
		local selfRef =
			with({ { piece = "frame_base60" }, { piece = "top_laminate_60", to = 2, socket = "TopSocket" } })
		t.ok(hasProblem(Recipe.validate(selfRef), "earlier part"))
		local fwd = with({ { piece = "frame_base60" }, { piece = "top_laminate_60", to = 3, socket = "TopSocket" } })
		t.ok(hasProblem(Recipe.validate(fwd), "earlier part"))
		-- wrong types
		t.ok(#Recipe.validate(with({ { piece = 5 } })) > 0)
		t.ok(#Recipe.validate(with({ "frame" })) > 0)
		t.ok(
			#Recipe.validate(
					with({ { piece = "frame_base60" }, { piece = "top_laminate_60", to = "1", socket = "TopSocket" } })
				) > 0
		)
		t.ok(
			#Recipe.validate(
					with({ { piece = "frame_base60" }, { piece = "top_laminate_60", to = 1.5, socket = "TopSocket" } })
				) > 0
		)
		t.ok(
			#Recipe.validate(
					with({ { piece = "frame_base60" }, { piece = "top_laminate_60", to = 1, socket = 3 } })
				) > 0
		)
		t.ok(#Recipe.validate(with({ { piece = "frame_base60", to = 1 } })) > 0)
		t.ok(#Recipe.validate({ id = "i", parts = { { piece = "frame_base60" } }, swatches = {} }) > 0)
		t.ok(#Recipe.validate({ id = "i", parts = { { piece = "frame_base60" } }, swatches = { "x" } }) > 0)
		t.ok(#Recipe.validate({ id = 3, parts = { { piece = "frame_base60" } }, swatches = { swatch() } }) > 0)
	end)

	t.test("NaN and non-positive sizes are problems", function()
		local nan = 0 / 0
		local custom: any = table.clone(Pieces.byId)
		custom.frame_base60 = {
			id = "frame_base60",
			family = "cabinet",
			kind = "frame",
			size = { x = nan, y = 0.87, z = 0.58 },
			sockets = { TopSocket = { x = 0, y = nan, z = 0 } },
			slot = "paint",
			price = 1,
		}
		local item = Catalog.byId["cab_base60_oak"]
		local p = Recipe.validate(item, custom)
		t.ok(hasProblem(p, "size is not"), joinedOr(p))
		t.ok(hasProblem(p, "socket TopSocket"), joinedOr(p))
		custom.frame_base60.size = { x = 0, y = 0.87, z = 0.58 }
		t.ok(hasProblem(Recipe.validate(item, custom), "size is not"))
		t.fails(function()
			Recipe.resolve(item, custom)
		end)
	end)

	t.test("pieces match the plan table", function()
		t.eq(#Pieces.list, 293)
		t.eq(Pieces.byId["door_shaker_45"].price, 330)
		t.eq(Pieces.byId["frame_base90"].sockets.DoorSocketR, { x = 0.225, y = 0.10, z = -0.30 })
	end)

	t.test("parts and swatches must be pure arrays", function()
		local function item(parts: any, swatches: any): any
			return { id = "i", parts = parts, swatches = swatches }
		end
		local f = { piece = "frame_base60" }
		t.eq(Recipe.validate(item({ f }, { swatch() })), {})
		local mixed: any = { f }
		mixed.extra = f
		t.ok(#Recipe.validate(item(mixed, { swatch() })) > 0)
		t.ok(#Recipe.validate(item({ [1] = f, [3] = f }, { swatch() })) > 0)
		t.ok(#Recipe.validate(item({ f }, { [1] = swatch(), [4] = swatch() })) > 0)
		t.ok(#Recipe.validate(item({ f }, { a = swatch() })) > 0)
		t.ok(#Recipe.validate(item({ [1.5] = f }, { swatch() })) > 0)
	end)

	t.test("shared data is frozen", function()
		local r = Recipe.resolved("cab_base60_oak")
		t.ok(r ~= nil)
		local res = r :: any
		t.fails(function()
			res.price = 1
		end)
		t.fails(function()
			res.parts[1].offset.x = 5
		end)
		t.fails(function()
			Pieces.byId["frame_base60"].size.x = 5
		end)
		t.fails(function()
			Pieces.byId["frame_base60"].sockets.TopSocket.y = 5
		end)
		t.fails(function()
			Catalog.byId["cab_base60_oak"].swatches[1].finishes.paint.color = "#000000"
		end)
		t.ok(Recipe.resolved("cab_base60_oak") == r)
	end)

	t.test("applyFront on cab_base90_oak", function()
		local item = Catalog.byId[ITEM]
		local out = Recipe.applyFront(item, "shaker_bar")
		t.ok(out ~= nil)
		local o = out :: any
		local doors, bars, other = 0, 0, 0
		for _, p in o.parts do
			if p.piece == "door_shaker_45" then
				doors += 1
			elseif p.piece == "pull_bar_black" then
				bars += 1
			elseif p.piece == "knob_brass" or string.find(p.piece, "door_raised", 1, true) then
				other += 1
			end
		end
		t.eq(doors, 2)
		t.eq(bars, 2)
		t.eq(other, 0)
		t.eq(#Recipe.validate(out), 0)
		local sixty = Recipe.applyFront(Catalog.byId["cab_base60_oak"], "shaker_knob") :: any
		t.eq(sixty.parts[2].piece, "door_shaker_60")
		t.eq(sixty.parts[3].piece, "knob_brass")
		t.eq(Recipe.applyFront(item, "nope"), nil)
		t.eq(Recipe.applyFront(item, 5 :: any), nil)
		t.ok(Recipe.hasFronts(item))
		t.eq(item.parts[2].piece, "door_raised_45", "original untouched")
	end)

	t.test("hasFronts is false for items whose doors applyFront cannot map", function()
		for _, id in { "fridge_steel", "range_glass", "dishwasher_steel", "cab_pantry60_shaker" } do
			t.ok(not Recipe.hasFronts(Catalog.byId[id]), id)
		end
		for _, id in { "cab_wall60_oak", "cab_wall60_shaker", "cab_base60_slab", "cab_sink90_oak", "cab_sink90_shaker" } do
			local item = Catalog.byId[id]
			t.ok(Recipe.hasFronts(item), id)
			t.ok(Recipe.applyFront(item, "shaker_bar") ~= nil, id .. " applyFront")
		end
	end)

	t.test("every palette material is allowed by Recipe", function()
		local function allowed(material: string): boolean
			local base = Catalog.byId[ITEM]
			local probe: any = {
				id = "probe",
				parts = base.parts,
				swatches = {
					{
						name = "p",
						finishes = {
							paint = { color = "#FFFFFF", material = material },
							wood = { color = "#FFFFFF", material = material },
							metal = { color = "#FFFFFF", material = material },
							stone = { color = "#FFFFFF", material = material },
						},
					},
				},
			}
			return #Recipe.validate(probe) == 0
		end
		local seen: { [string]: boolean } = {}
		local function note(m: string?)
			if m ~= nil then
				seen[m] = true
			end
		end
		for _, f in Palette.itemFinishes.list do
			note(f.wood.material)
			note(f.paint.material)
			note(f.stone.material)
		end
		for _, f in Palette.wallFinishes.list do
			note(f.material)
		end
		for _, f in Palette.floorFinishes.list do
			note(f.material)
		end
		for _, o in Palette.surfaceReplace.wall.list do
			note(o.material)
		end
		for _, o in Palette.surfaceReplace.floor.list do
			note(o.material)
		end
		for m in seen do
			t.ok(allowed(m), m)
		end
		t.ok(seen.Plaster and seen.CeramicTiles and seen.Carpet)
		t.fails(function()
			(Palette.paints.byId.sage :: any).color = "#000000"
		end)
	end)
end
