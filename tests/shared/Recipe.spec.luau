--!strict
local T = require("../T")
local Recipe = require("../../src/shared/furniture/Recipe")
local Catalog = require("../../src/shared/furniture/Catalog")
local Pieces = require("../../src/shared/furniture/Pieces")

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
		t.near(knob.offset.y, 0.70)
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
		t.eq(#Catalog.items, 4)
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
		t.eq(#Pieces.list, 12)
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
end
