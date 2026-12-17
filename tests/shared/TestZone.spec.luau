--!strict
local T = require("../T")
local TestZone = require("../../src/shared/zones/TestZone")
local Grid = require("../../src/shared/placement/Grid")
local Recipe = require("../../src/shared/furniture/Recipe")
local Units = require("../../src/shared/Units")

local function roomById(id: string)
	for _, r in TestZone.rooms do
		if r.id == id then
			return r
		end
	end
	error("no room " .. id)
end

return function(t: T.Api)
	t.test("size, heights and rooms", function()
		t.eq(TestZone.id, "test2")
		t.near(TestZone.size.x, 9.75)
		t.eq(TestZone.size.z, 4.2)
		t.eq(TestZone.wallHeight, 2.4)
		t.eq(TestZone.wallThickness, 0.12)
		t.eq(TestZone.interiorThickness, 0.15)
		t.eq(TestZone.stubHeight, 0.45)
		t.eq(#TestZone.rooms, 2)
		local k, d = roomById("kitchen"), roomById("dining")
		t.eq(k.name, "Kitchen")
		t.eq(k.size, { x = 5.4, z = 4.2 })
		t.eq(d.name, "Dining")
		t.eq(d.min, { x = 5.55, z = 0 })
		t.eq(d.size, { x = 4.2, z = 4.2 })
		t.near(d.min.x + d.size.x, TestZone.size.x, 1e-9)
	end)

	t.test("eight walls with owners", function()
		local ids: { [string]: boolean } = {}
		for _, w in TestZone.walls do
			ids[w.id] = true
			t.ok(w.room == "kitchen" or w.room == "dining", w.id)
		end
		t.eq(#TestZone.walls, 8)
		t.eq(ids, {
			K_S = true,
			K_N = true,
			K_W = true,
			D_S = true,
			D_N = true,
			D_E = true,
			KD_1 = true,
			KD_2 = true,
		})
	end)

	t.test("normals point away from the owning room centre", function()
		for _, w in TestZone.walls do
			local r = roomById(w.room)
			local cx, cz = r.min.x + r.size.x / 2, r.min.z + r.size.z / 2
			local mx, mz = (w.a.x + w.b.x) / 2, (w.a.z + w.b.z) / 2
			t.ok(w.normal.x * (mx - cx) + w.normal.z * (mz - cz) > 0, w.id)
		end
	end)

	t.test("walls lie on their room's edges", function()
		for _, w in TestZone.walls do
			local r = roomById(w.room)
			local x0, x1 = r.min.x, r.min.x + r.size.x
			local z0, z1 = r.min.z, r.min.z + r.size.z
			for _, p in { w.a, w.b } do
				t.ok(p.x >= x0 - 1e-9 and p.x <= x1 + 1e-9 and p.z >= z0 - 1e-9 and p.z <= z1 + 1e-9, w.id)
				t.ok(p.x == x0 or p.x == x1 or p.z == z0 or p.z == z1, w.id)
			end
		end
	end)

	t.test("interior walls leave a 0.9 m doorway", function()
		local interior = 0
		local covered = 0
		for _, w in TestZone.walls do
			if w.interior then
				interior += 1
				t.eq(w.a.x, 5.4, w.id)
				t.eq(w.b.x, 5.4, w.id)
				covered += math.abs(w.b.z - w.a.z)
			end
		end
		t.eq(interior, 2)
		t.near(covered, 4.2 - 0.9, 1e-9)
	end)

	t.test("table is frozen", function()
		t.ok(table.isfrozen(TestZone))
		t.ok(table.isfrozen(TestZone.walls))
		t.ok(table.isfrozen(TestZone.walls[1]))
		t.ok(table.isfrozen(TestZone.walls[1].normal))
		t.ok(table.isfrozen(TestZone.rooms[1].min))
		t.fails(function()
			(TestZone :: any).id = "x"
		end)
	end)

	t.test("content: budget, items, surfaces, fixes", function()
		t.eq(TestZone.budget, 9000)
		local items = TestZone.startItems or {}
		t.eq(#items, 16)
		for i, p in items do
			t.eq(p.start, true)
			t.eq(p.swatch, 1)
			if i <= 5 then
				t.eq(p.wall, "K_N")
			end
		end
		t.eq((items[3].damage or {})[2], { part = 2, cond = "broken", flaw = "sag" })
		t.eq(items[4].damage, nil)
		t.eq(#(TestZone.startSurfaces or {}), 10)
		local fixes = TestZone.fixes or {}
		t.eq(#fixes, 4)
		t.eq(fixes[1], { id = "door", target = "s3", part = 2, icon = "door" })
		t.eq(fixes[4], { id = "stain", target = "wall_K_W", icon = "stain" })
	end)

	t.test("start items pass Grid.check against the others and cellZ is nearest", function()
		local items = TestZone.startItems or {}
		local function fp(id: string)
			return Recipe.footprintOf(id)
		end
		for _, p in items do
			local others = {}
			for _, o in items do
				if o.id ~= p.id then
					table.insert(others, o)
				end
			end
			local reason, other = Grid.check(TestZone, fp, others, p, nil, Recipe.mountInfo)
			t.eq(reason, "ok", p.id .. " vs " .. tostring(other))
			local f = fp(p.itemId)
			local c = Grid.center(p, f :: any, TestZone)
			t.ok(c ~= nil)
			local _, cz = Grid.snap(c :: any)
			t.eq(cz, p.cellZ, p.id)
			-- the cell is exact along the wall (or on both axes for a free item)
			local wall = p.wall
			if wall == nil or wall == "K_N" or wall == "K_S" or wall == "D_N" or wall == "D_S" then
				t.near(c.x, p.cellX * Units.GRID, 1e-6, p.id)
			end
			if wall == nil or wall == "K_W" then
				t.near(c.z, p.cellZ * Units.GRID, 1e-6, p.id)
			end
		end
	end)
end
