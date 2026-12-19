--!strict
local T = require("../T")
local Grid = require("../../src/shared/placement/Grid")
local PlaceMath = require("../../src/shared/placement/PlaceMath")
local Types = require("../../src/shared/Types")
local Recipe = require("../../src/shared/furniture/Recipe")
local Catalog = require("../../src/shared/furniture/Catalog")

-- Exterior wall S along x (8.1 m). Window centres sit on grid points (k * 0.15), where a wall item's centre can stand.
local WIN_A: Types.Opening = { kind = "window", along = 3.9, width = 1.2, sill = 0.9, height = 1.2 } -- cell 26
local WIN_B: Types.Opening = { kind = "window", along = 1.2, width = 1.8, sill = 0.9, height = 1.2 } -- cell 8
local DOOR: Types.Opening = { kind = "door", along = 5.1, width = 0.9, sill = 0, height = 2.0 }
local SIDE: Types.Opening = { kind = "window", along = 4.5, width = 0.6, sill = 0.9, height = 1.2 }

local function zoneWith(list: { Types.Opening }): Types.ZoneDef
	return {
		id = "c",
		zoneId = "kitchen",
		reference = 1,
		icon = "",
		size = { x = 8.1, z = 4.2 },
		rooms = { { id = "r", name = "R", category = "kitchen", min = { x = 0, z = 0 }, size = { x = 8.1, z = 4.2 } } },
		wallHeight = 2.4,
		wallThickness = 0.12,
		interiorThickness = 0.15,
		stubHeight = 0.45,
		walls = {
			{
				id = "S",
				a = { x = 0, z = 0 },
				b = { x = 8.1, z = 0 },
				normal = { x = 0, z = -1 },
				room = "r",
				openings = list,
			},
		},
	}
end

local sizes: { [string]: Types.Vec2 } = {
	c160 = { x = 1.6, z = 0.08 },
	c130 = { x = 1.3, z = 0.08 },
	hang = { x = 0.6, z = 0.2 },
}
local infos: { [string]: Types.MountInfo } = {
	c160 = { mount = "wall", mountHeight = 0.02, height = 2.3, window = true },
	c130 = { mount = "wall", mountHeight = 0.02, height = 2.3, window = true },
	hang = { mount = "wall", mountHeight = 1.0, height = 0.5 },
}

local function fp(id: string): Types.Vec2?
	return sizes[id]
end
local function mountOf(id: string): Types.MountInfo?
	return infos[id]
end

local function at(item: string, cellX: number): Types.Placement
	return { id = "p", itemId = item, swatch = 1, cellX = cellX, cellZ = 0, rot = 12, wall = "S" }
end

local function chk(zone: Types.ZoneDef, p: Types.Placement): (string, string?)
	return Grid.check(zone, fp, {}, p, nil, mountOf)
end

return function(t: T.Api)
	t.test("curtains centred on a window are allowed", function()
		t.eq((chk(zoneWith({ WIN_A }), at("c160", 26))), "ok")
		t.eq((chk(zoneWith({ WIN_A, WIN_B }), at("c160", 26))), "ok")
	end)

	t.test("curtains off the window are refused", function()
		local zone = zoneWith({ WIN_A, WIN_B })
		t.eq((chk(zone, at("c160", 25))), "bad_args") -- one cell (0.15 m) off
		t.eq((chk(zone, at("c160", 40))), "bad_args") -- plain wall
		t.eq((chk(zoneWith({}), at("c160", 26))), "bad_args") -- no window at all
	end)

	t.test("curtains must be 0.2 m wider than the window", function()
		t.eq((chk(zoneWith({ WIN_A }), at("c130", 26))), "bad_args") -- 1.3 < 1.2 + 0.2
		t.eq((chk(zoneWith({ WIN_B }), at("c160", 8))), "bad_args") -- 1.6 < 1.8 + 0.2
	end)

	t.test("a door is not a window and other openings still block", function()
		local doorAt: Types.Opening = { kind = "door", along = 3.9, width = 0.9, sill = 0, height = 2.0 }
		t.eq((chk(zoneWith({ doorAt }), at("c160", 26))), "bad_args")
		-- centred on WIN_A with the door inside the span (3.1 to 4.7): the door blocks
		local reason, other = chk(zoneWith({ WIN_A, DOOR }), at("c160", 26))
		t.eq(reason, "overlap")
		t.eq(other, "opening")
		-- a second window that is not the one it hangs on blocks too
		reason, other = chk(zoneWith({ WIN_A, SIDE }), at("c160", 26))
		t.eq(reason, "overlap")
		t.eq(other, "opening")
	end)

	t.test("an ordinary wall item over the window is still blocked", function()
		local reason, other = chk(zoneWith({ WIN_A }), at("hang", 26))
		t.eq(reason, "overlap")
		t.eq(other, "opening")
	end)

	t.test("Grid.blockingOpenings exempts only the window item's own window", function()
		local zone = zoneWith({ WIN_A, SIDE })
		local cand = at("c160", 26)
		local size = sizes.c160
		local c = Grid.center(cand, size, zone)
		t.ok(c ~= nil)
		if c then
			local corners = Grid.corners(c, size, cand.rot)
			t.eq(#Grid.blockingOpenings(zone, cand, "wall", c, size, corners, 2.3, 0.02, true), 1)
			t.eq(#Grid.blockingOpenings(zone, cand, "wall", c, size, corners, 2.3, 0.02, nil), 1)
			local lone = zoneWith({ WIN_A })
			t.eq(#Grid.blockingOpenings(lone, cand, "wall", c, size, corners, 2.3, 0.02, true), 0)
			t.eq(#Grid.blockingOpenings(lone, cand, "wall", c, size, corners, 2.3, 0.02, nil), 1)
		end
	end)

	t.test("the client snap puts a curtain on the nearest wide enough window", function()
		local zone = zoneWith({ WIN_A, WIN_B })
		-- near window A, 0.5 m off its centre: snaps to cell 26, and the placement is then legal
		local cx, cz, r, w = PlaceMath.wallTarget(zone, { x = 3.5, z = 0.4 }, sizes.c160, nil, true)
		t.eq(cx, 26)
		t.eq(w, "S")
		if cx and cz and r and w then
			t.eq(
				(chk(zone, { id = "g", itemId = "c160", swatch = 1, cellX = cx, cellZ = cz, rot = r, wall = w })),
				"ok"
			)
		end
		-- window B is too wide for the 1.6 curtain, so it is skipped even when it is nearer
		cx = PlaceMath.wallTarget(zone, { x = 1.5, z = 0.4 }, sizes.c160, nil, true)
		t.eq(cx, 26)
		-- without the window flag the cell is the plain wall cell
		cx = PlaceMath.wallTarget(zone, { x = 3.5, z = 0.4 }, sizes.c160, nil, nil)
		t.eq(cx, 23)
	end)

	t.test("catalog curtains validate, fit the wall and fit their windows", function()
		for _, id in { "curtains_160", "curtains_240" } do
			local item = Catalog.byId[id]
			t.eq(item.window, true)
			t.eq(Recipe.validate(item), {})
			local info = Recipe.mountInfo(id)
			t.ok(info ~= nil and info.window == true and info.mount == "wall")
			t.ok(info ~= nil and info.mountHeight + info.height <= 2.4)
		end
		t.ok(Recipe.validate(Catalog.byId.sofa_track) ~= nil)
		local bad = table.clone(Catalog.byId.curtains_160) :: any
		bad.mount = "floor"
		t.ok(#Recipe.validate(bad) > 0, "window on a floor item")
		bad = table.clone(Catalog.byId.curtains_160) :: any
		bad.window = false
		t.ok(#Recipe.validate(bad) > 0, "window must be true")
	end)
end
