--!strict
local T = require("../T")
local CutawayMath = require("../../src/shared/camera/CutawayMath")
local CameraMath = require("../../src/shared/camera/CameraMath")
local TestRoom = require("../../src/shared/rooms/TestRoom")

local function walls(): { CutawayMath.WallInfo }
	local list = {}
	for _, w in TestRoom.walls do
		table.insert(list, {
			id = w.id,
			midX = (w.a.x + w.b.x) / 2,
			midZ = (w.a.z + w.b.z) / 2,
			normalX = w.normal.x,
			normalZ = w.normal.z,
		})
	end
	return list
end

-- Eye on the floor plane for a camera state (see the convention at the top of CameraMath).
local function eyeFor(yaw: number): (number, number)
	local s = CameraMath.default(TestRoom)
	local e = CameraMath.pose({ yaw = yaw, pitch = s.pitch, distance = s.distance, focus = s.focus })
	return e.x, e.z
end

local function names(set: { [string]: boolean }): string
	local out = {}
	for id, cut in set do
		if cut then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return table.concat(out, ",")
end

return function(t: T.Api)
	t.test("each default view cuts exactly two walls", function()
		local expected = { [45] = "S,W", [135] = "N,W", [225] = "E,N", [315] = "E,S" }
		for yaw, want in expected do
			local x, z = eyeFor(yaw)
			t.eq(names(CutawayMath.cutSet(walls(), x, z)), want, "yaw " .. yaw)
		end
	end)

	t.test("every wall gets an entry", function()
		local set = CutawayMath.cutSet(walls(), 0 / 0, 0)
		local n = 0
		for _ in set do
			n += 1
		end
		t.eq(n, 4)
	end)

	t.test("NaN or infinite eye cuts nothing", function()
		t.eq(names(CutawayMath.cutSet(walls(), 0 / 0, 1)), "")
		t.eq(names(CutawayMath.cutSet(walls(), 1, 0 / 0)), "")
		t.eq(names(CutawayMath.cutSet(walls(), math.huge, -math.huge)), "")
	end)

	t.test("eye inside the room cuts nothing", function()
		t.eq(names(CutawayMath.cutSet(walls(), 2.7, 2.1)), "")
	end)
end
