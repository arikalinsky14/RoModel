--!strict
local T = require("../T")
local CutawayMath = require("../../src/shared/camera/CutawayMath")
local CameraMath = require("../../src/shared/camera/CameraMath")
local TestZone = require("../../src/shared/zones/TestZone")
local Types = require("../../src/shared/Types")

-- The phase 1 single room, kept to prove the exterior rule is unchanged.
local W, D = 5.4, 4.2
local oneRoom: Types.ZoneDef = {
	id = "r",
	size = { x = W, z = D },
	rooms = { { id = "r", name = "R", min = { x = 0, z = 0 }, size = { x = W, z = D } } },
	wallHeight = 2.4,
	wallThickness = 0.12,
	interiorThickness = 0.15,
	stubHeight = 0.45,
	walls = {
		{ id = "S", a = { x = 0, z = 0 }, b = { x = W, z = 0 }, normal = { x = 0, z = -1 }, room = "r" },
		{ id = "N", a = { x = 0, z = D }, b = { x = W, z = D }, normal = { x = 0, z = 1 }, room = "r" },
		{ id = "W", a = { x = 0, z = 0 }, b = { x = 0, z = D }, normal = { x = -1, z = 0 }, room = "r" },
		{ id = "E", a = { x = W, z = 0 }, b = { x = W, z = D }, normal = { x = 1, z = 0 }, room = "r" },
	},
}

local function infos(zone: Types.ZoneDef): { CutawayMath.WallInfo }
	local list = {}
	for _, w in zone.walls do
		table.insert(list, {
			id = w.id,
			midX = (w.a.x + w.b.x) / 2,
			midZ = (w.a.z + w.b.z) / 2,
			normalX = w.normal.x,
			normalZ = w.normal.z,
			interior = w.interior,
		})
	end
	return list
end

local function walls(): { CutawayMath.WallInfo }
	return infos(oneRoom)
end

local NAN = 0 / 0

-- Eye on the floor plane for a camera state (see the convention at the top of CameraMath).
local function eyeFor(yaw: number): (number, number)
	local s = CameraMath.default(oneRoom)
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
		local set = CutawayMath.cutSet(walls(), NAN, 0)
		local n = 0
		for _ in set do
			n += 1
		end
		t.eq(n, 4)
	end)

	t.test("NaN or infinite eye cuts no exterior wall", function()
		t.eq(names(CutawayMath.cutSet(walls(), NAN, 1)), "")
		t.eq(names(CutawayMath.cutSet(walls(), 1, NAN)), "")
		t.eq(names(CutawayMath.cutSet(walls(), math.huge, -math.huge)), "")
	end)

	t.test("eye inside the room cuts nothing", function()
		t.eq(names(CutawayMath.cutSet(walls(), 2.7, 2.1)), "")
	end)

	t.test("interior walls are always cut, from any eye", function()
		local z = infos(TestZone)
		t.eq(names(CutawayMath.cutSet(z, 3, 2)), "KD_1,KD_2", "eye west")
		t.eq(names(CutawayMath.cutSet(z, 12, 2)), "D_E,KD_1,KD_2", "eye east")
		t.eq(names(CutawayMath.cutSet(z, NAN, NAN)), "KD_1,KD_2", "eye NaN")
	end)

	t.test("TestZone default view cuts the south and west faces and the interior walls", function()
		local z = infos(TestZone)
		local e = CameraMath.pose(CameraMath.default(TestZone))
		t.eq(names(CutawayMath.cutSet(z, e.x, e.z)), "D_S,KD_1,KD_2,K_S,K_W", "zone view")
	end)
end
