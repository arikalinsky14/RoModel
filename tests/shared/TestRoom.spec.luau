--!strict
local T = require("../T")
local TestRoom = require("../../src/shared/rooms/TestRoom")

return function(t: T.Api)
	t.test("size and heights", function()
		t.eq(TestRoom.size.x, 5.4)
		t.eq(TestRoom.size.z, 4.2)
		t.eq(TestRoom.wallHeight, 2.4)
		t.eq(TestRoom.wallThickness, 0.12)
		t.eq(TestRoom.stubHeight, 0.45)
	end)
	t.test("four walls N E S W", function()
		local ids = {}
		for _, w in TestRoom.walls do
			ids[w.id] = true
		end
		t.eq(#TestRoom.walls, 4)
		t.eq(ids, { N = true, E = true, S = true, W = true })
	end)
	t.test("normals are unit and point away from the centre", function()
		local cx, cz = TestRoom.size.x / 2, TestRoom.size.z / 2
		for _, w in TestRoom.walls do
			t.near(math.sqrt(w.normal.x ^ 2 + w.normal.z ^ 2), 1, 1e-9, w.id)
			local mx, mz = (w.a.x + w.b.x) / 2, (w.a.z + w.b.z) / 2
			local dot = w.normal.x * (mx - cx) + w.normal.z * (mz - cz)
			t.ok(dot > 0, w.id .. " normal faces outward")
		end
	end)
	t.test("segments match the room size and lie on the boundary", function()
		for _, w in TestRoom.walls do
			local len = math.sqrt((w.b.x - w.a.x) ^ 2 + (w.b.z - w.a.z) ^ 2)
			local horizontal = w.normal.x == 0
			t.near(len, if horizontal then TestRoom.size.x else TestRoom.size.z, 1e-9, w.id)
			-- the segment is perpendicular to its normal
			t.near((w.b.x - w.a.x) * w.normal.x + (w.b.z - w.a.z) * w.normal.z, 0, 1e-9, w.id)
			for _, p in { w.a, w.b } do
				t.ok(p.x == 0 or p.x == TestRoom.size.x or p.z == 0 or p.z == TestRoom.size.z, w.id)
			end
		end
	end)
	t.test("table is frozen", function()
		t.ok(table.isfrozen(TestRoom))
		t.ok(table.isfrozen(TestRoom.walls))
		t.ok(table.isfrozen(TestRoom.walls[1]))
		t.ok(table.isfrozen(TestRoom.walls[1].normal))
		t.fails(function()
			(TestRoom :: any).id = "x"
		end)
	end)
end
