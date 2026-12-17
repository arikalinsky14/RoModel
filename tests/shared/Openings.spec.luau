--!strict
local T = require("../T")
local Grid = require("../../src/shared/placement/Grid")
local Openings = require("../../src/shared/zones/Openings")
local Types = require("../../src/shared/Types")
local TestZone = require("../../src/shared/zones/TestZone")
local LivingZone = require("../../src/shared/zones/LivingZone")
local BathZone = require("../../src/shared/zones/BathZone")
local Recipe = require("../../src/shared/furniture/Recipe")
local ZoneCheck = require("../../src/shared/zones/ZoneCheck")
local Zones = require("../../src/shared/zones/Zones")

local door: Types.Opening = { kind = "door", along = 2.0, width = 0.9, sill = 0, height = 2.0 }
local window: Types.Opening = { kind = "window", along = 4.0, width = 1.0, sill = 1.0, height = 1.0 }

local zone: Types.ZoneDef = {
	id = "o",
	zoneId = "kitchen",
	reference = 1,
	icon = "",
	size = { x = 5.4, z = 4.2 },
	rooms = { { id = "r", name = "R", category = "kitchen", min = { x = 0, z = 0 }, size = { x = 5.4, z = 4.2 } } },
	wallHeight = 2.4,
	wallThickness = 0.12,
	interiorThickness = 0.15,
	stubHeight = 0.45,
	walls = {
		{
			id = "S",
			a = { x = 0, z = 0 },
			b = { x = 5.4, z = 0 },
			normal = { x = 0, z = -1 },
			room = "r",
			openings = { door, window },
		},
	},
}

local sizes: { [string]: Types.Vec2 } = {
	base = { x = 0.6, z = 0.6 },
	tall = { x = 0.6, z = 0.6 },
	hang = { x = 0.6, z = 0.2 },
}
local infos: { [string]: Types.MountInfo } = {
	base = { mount = "floor", mountHeight = 0, height = 0.9 },
	tall = { mount = "floor", mountHeight = 0, height = 1.8 },
	hang = { mount = "wall", mountHeight = 1.0, height = 0.5 },
	high = { mount = "wall", mountHeight = 2.0, height = 0.3 },
	low = { mount = "wall", mountHeight = 0.2, height = 0.5 },
	rug = { mount = "rug", mountHeight = 0, height = 0.02 },
}
sizes.high, sizes.low, sizes.rug = sizes.hang, sizes.hang, sizes.base

local function fp(id: string): Types.Vec2?
	return sizes[id]
end
local function mountOf(id: string): Types.MountInfo?
	return infos[id]
end

local function flush(item: string, cellX: number): Types.Placement
	return { id = "p", itemId = item, swatch = 1, cellX = cellX, cellZ = 2, rot = 12, wall = "S" }
end
local function free(item: string, cellX: number, cellZ: number): Types.Placement
	return { id = "p", itemId = item, swatch = 1, cellX = cellX, cellZ = cellZ, rot = 0 }
end
local function chk(p: Types.Placement): (string, string?)
	return Grid.check(zone, fp, {}, p, nil, mountOf)
end

local function withOpenings(base: Types.ZoneDef, wallId: string, list: { Types.Opening }): Types.ZoneDef
	local copy = table.clone(base)
	local walls: { Types.Wall } = {}
	for _, w in base.walls do
		local c = table.clone(w)
		if w.id == wallId then
			c.openings = list
		end
		table.insert(walls, c)
	end
	copy.walls = walls
	return copy
end

return function(t: T.Api)
	t.test("pieces: no openings is one whole wall", function()
		local p = Openings.pieces(5, 0.1, 0.1, 2.4, nil)
		t.eq(#p, 1)
		t.near(p[1].x0, -0.1)
		t.near(p[1].x1, 5.1)
		t.near(p[1].y1, 2.4)
	end)

	t.test("pieces: a window leaves below, above and two columns", function()
		local p = Openings.pieces(5, 0, 0, 2.4, { { kind = "window", along = 2, width = 1, sill = 1, height = 1 } })
		t.eq(#p, 4)
		local area = 0
		for _, piece in p do
			area += Openings.area(piece)
		end
		t.near(area, 5 * 2.4 - 1 * 1, 1e-9)
	end)

	t.test("pieces: a door leaves no piece below and a lintel above", function()
		local p = Openings.pieces(5, 0, 0, 2.4, { door })
		t.eq(#p, 3) -- left column, lintel, right column
		local area = 0
		for _, piece in p do
			area += Openings.area(piece)
		end
		t.near(area, 5 * 2.4 - 0.9 * 2.0, 1e-9)
	end)

	t.test("pieces: stub height clips, a high window leaves the stub whole", function()
		local stub = Openings.pieces(5.4, 0, 0, 0.45, { door, window })
		-- the door cuts the stub in two; the window (sill 1.0) never touches it
		t.eq(#stub, 2)
		t.near(stub[1].x1, 1.55)
		t.near(stub[2].x0, 2.45)
	end)

	t.test("pieces: unsorted openings and two doors", function()
		local p = Openings.pieces(6, 0, 0, 2.4, {
			{ kind = "door", along = 4, width = 1, sill = 0, height = 2 },
			{ kind = "door", along = 1, width = 1, sill = 0, height = 2 },
		})
		t.eq(#p, 5)
		for i = 2, #p do
			t.ok(p[i].x0 >= p[i - 1].x0 - 1e-9, "left to right")
		end
	end)

	t.test("wall items stay out of an opening's rectangle", function()
		-- hang spans y 1.0 to 1.5: over the window (x 3.5 to 4.5, sill 1.0 to 2.0)
		t.eq((chk(flush("hang", 27))), "overlap") -- x 4.05
		t.eq(select(2, chk(flush("hang", 27))), "opening")
		t.eq((chk(flush("hang", 22))), "overlap") -- x 3.3 + 0.3 = 3.6 > 3.5
		t.eq((chk(flush("hang", 20))), "ok") -- x 3.0, right edge 3.3
		-- touching the edge is fine: right edge exactly 3.5 (cell 22 is 3.3, edge 3.6, so use 21)
		t.eq((chk(flush("hang", 21))), "ok") -- x 3.15, right edge 3.45
		-- over the door: hang is at 1.0 to 1.5, inside the door's height
		t.eq((chk(flush("hang", 13))), "overlap")
	end)

	t.test("wall items above and below a door", function()
		t.eq((chk(flush("high", 13))), "ok") -- 2.0 to 2.3 above the head
		t.eq((chk(flush("low", 13))), "overlap")
	end)

	t.test("floor items: never in a door's swing, below the sill at a window", function()
		-- against the door
		t.eq((chk(flush("base", 13))), "overlap")
		t.eq((chk(free("base", 13, 3))), "overlap") -- z 0.15 to 0.75
		t.eq((chk(free("base", 13, 6))), "overlap") -- z 0.6 to 1.2 reaches into 0.8
		t.eq((chk(free("base", 13, 8))), "ok") -- z 0.9 to 1.5
		t.eq((chk(free("base", 4, 3))), "ok") -- beside the door
		-- window: the base cabinet (0.9) fits under the 1.0 sill, the tall item does not
		t.eq((chk(flush("base", 27))), "ok")
		t.eq((chk(flush("tall", 27))), "overlap")
		t.eq((chk(free("tall", 27, 6))), "ok") -- well in front of the glass
		t.eq((chk(flush("tall", 4))), "ok") -- on a solid stretch
	end)

	t.test("Grid.blockingOpenings names the walls Grid.check blocks on", function()
		local cases = {
			flush("hang", 27),
			flush("hang", 20),
			flush("hang", 13),
			flush("high", 13),
			flush("base", 13),
			flush("base", 27),
			flush("tall", 27),
			free("base", 13, 6),
			free("base", 13, 8),
			free("tall", 27, 6),
			free("rug", 13, 3),
		}
		for i, cand in cases do
			local info = mountOf(cand.itemId)
			local size = fp(cand.itemId)
			local c = if size then Grid.center(cand, size, zone) else nil
			if info ~= nil and size ~= nil and c ~= nil then
				local walls = Grid.blockingOpenings(
					zone,
					cand,
					info.mount,
					c,
					size,
					Grid.corners(c, size, cand.rot),
					info.height,
					Grid.elevation(cand, mountOf, {})
				)
				local reason, other = chk(cand)
				t.eq(#walls > 0, reason == "overlap" and other == "opening", "case " .. i)
			end
		end
		-- a floor item shorter than a window's sill does not block the window strip
		local low = Grid.blockingOpenings(
			zone,
			flush("base", 27),
			"floor",
			Grid.cellCenter(27, 2),
			{ x = 0.6, z = 0.6 },
			Grid.corners(Grid.cellCenter(27, 2), { x = 0.6, z = 0.6 }, 12),
			0.9,
			0
		)
		t.eq(#low, 0)
	end)

	t.test("rugs and decor do not block openings", function()
		t.eq((chk(free("rug", 13, 3))), "ok")
	end)

	t.test("a wall without openings changes nothing", function()
		local plain = withOpenings(zone, "S", {})
		t.eq((Grid.check(plain, fp, {}, flush("base", 13), nil, mountOf)), "ok")
	end)

	t.test("every zone has openings and its start items clear them", function()
		local counts: { [string]: number } = { kitchen = 2, living = 3, bath = 1 }
		for _, id in Zones.available() do
			local z = Zones.get(id)
			local n = 0
			for _, w in z.walls do
				n += #(w.openings or {})
			end
			t.eq(n, counts[id], id .. " opening count")
			for _, p in z.startItems or {} do
				local others: { Types.Placement } = {}
				for _, o in z.startItems or {} do
					if o.id ~= p.id then
						table.insert(others, o)
					end
				end
				local reason, other = Grid.check(z, Recipe.footprintOf, others, p, nil, Recipe.mountInfo)
				t.ok(not (reason == "overlap" and other == "opening"), id .. " " .. p.id .. " blocks an opening")
			end
		end
		t.eq(ZoneCheck.problems(TestZone), {})
		t.eq(ZoneCheck.problems(LivingZone), {})
		t.eq(ZoneCheck.problems(BathZone), {})
	end)

	t.test("the living zone has its front door on the entry's south wall", function()
		local found = false
		for _, w in LivingZone.walls do
			for _, o in w.openings or {} do
				if o.kind == "door" then
					found = true
					t.eq(w.id, "E_S")
					t.near(w.a.x + o.along - o.width / 2, 6.6)
					t.near(w.a.x + o.along + o.width / 2, 7.5)
				end
			end
		end
		t.ok(found)
	end)

	t.test("ZoneCheck: bad openings are reported", function()
		local function bad(list: { Types.Opening }): { string }
			local z = table.clone(withOpenings(TestZone, "K_N", list))
			z.startItems = {} -- only the openings are under test here
			local out: { string } = {}
			for _, msg in ZoneCheck.problems(z) do
				if not string.find(msg, "fix ", 1, true) then -- the fixes name the items cleared above
					table.insert(out, msg)
				end
			end
			return out
		end
		t.eq(#bad({ { kind = "window", along = 2.7, width = 1.2, sill = 1.05, height = 1.0 } }), 0)
		t.ok(#bad({ { kind = "window", along = 0.3, width = 1.2, sill = 1.05, height = 1.0 } }) > 0, "past the start")
		t.ok(#bad({ { kind = "window", along = 5.3, width = 1.2, sill = 1.05, height = 1.0 } }) > 0, "past the end")
		t.ok(#bad({ { kind = "window", along = 0.6, width = 1.2, sill = 1.05, height = 1.0 } }) > 0, "touches the end")
		t.ok(#bad({ { kind = "window", along = 2.7, width = 1.2, sill = 1.5, height = 1.0 } }) > 0, "too tall")
		t.ok(#bad({ { kind = "door", along = 2.7, width = 1.0, sill = 0.1, height = 2.0 } }) > 0, "door with sill")
		t.ok(#bad({ { kind = "window", along = 2.7, width = 0, sill = 1, height = 1 } }) > 0, "zero width")
		t.ok(#bad({
			{ kind = "window", along = 2.0, width = 1.2, sill = 1.0, height = 1.0 },
			{ kind = "window", along = 3.0, width = 1.2, sill = 1.0, height = 1.0 },
		}) > 0, "overlap")
		t.ok(#bad({
			{ kind = "window", along = 1.5, width = 1.0, sill = 1.0, height = 1.0 },
			{ kind = "window", along = 2.5, width = 1.0, sill = 1.0, height = 1.0 },
		}) > 0, "no pier between")
		t.eq(#bad({
			{ kind = "window", along = 1.5, width = 1.0, sill = 1.0, height = 1.0 },
			{ kind = "window", along = 3.5, width = 1.0, sill = 1.0, height = 1.0 },
		}), 0)
		local z = table.clone(withOpenings(TestZone, "KD_1", { window }))
		z.startItems = {}
		local found = false
		for _, msg in ZoneCheck.problems(z) do
			found = found or string.find(msg, "interior", 1, true) ~= nil
		end
		t.ok(found, "interior wall")
	end)
end
