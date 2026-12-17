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
		local mx, mz = (w.a.x + w.b.x) / 2, (w.a.z + w.b.z) / 2
		table.insert(list, {
			id = w.id,
			midX = mx,
			midZ = mz,
			borders = CutawayMath.borders(zone.rooms, mx, mz),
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

	t.test("no focused room keeps F12: interior walls always cut, from any eye", function()
		local z = infos(TestZone)
		t.eq(names(CutawayMath.cutSet(z, 3, 2)), "KD_1,KD_2", "eye west")
		t.eq(names(CutawayMath.cutSet(z, 12, 2)), "D_E,KD_1,KD_2", "eye east")
		t.eq(names(CutawayMath.cutSet(z, NAN, NAN)), "KD_1,KD_2", "eye NaN")
		local bad: CutawayMath.Focus = { id = "kitchen", cx = NAN, cz = 0 }
		t.eq(names(CutawayMath.cutSet(z, 3, 2, bad)), "KD_1,KD_2", "non-finite focus")
	end)

	t.test("walls know the rooms they border", function()
		local z = infos(TestZone)
		local byId: { [string]: { string } } = {}
		for _, w in z do
			local b = table.clone(w.borders :: { string })
			table.sort(b)
			byId[w.id] = b
		end
		t.eq(byId.KD_1, { "dining", "kitchen" })
		t.eq(byId.KD_2, { "dining", "kitchen" })
		t.eq(byId.K_S, { "kitchen" })
		t.eq(byId.D_E, { "dining" })
	end)

	t.test("kitchen focus: the shared wall stands behind the kitchen, is cut in front of it", function()
		local z = infos(TestZone)
		local kitchen = CutawayMath.focusOf(TestZone.rooms, "kitchen")
		-- camera on the kitchen side, looking over the kitchen at the shared wall
		-- (the eye is south of the house, so both south faces are cut too)
		t.eq(names(CutawayMath.cutSet(z, 1, -3, kitchen)), "D_S,K_S", "behind")
		-- camera on the dining side: the wall is between the eye and the kitchen
		t.eq(names(CutawayMath.cutSet(z, 9, -3, kitchen)), "D_S,KD_1,KD_2,K_S", "in front")
	end)

	t.test("dining focus cuts the same shared wall from the same eye", function()
		local z = infos(TestZone)
		local dining = CutawayMath.focusOf(TestZone.rooms, "dining")
		t.eq(names(CutawayMath.cutSet(z, 1, -3, dining)), "D_S,KD_1,KD_2,K_S", "kitchen side eye")
		t.eq(names(CutawayMath.cutSet(z, 9, -3, dining)), "D_S,K_S", "dining side eye")
	end)

	t.test("a non-bordering interior wall is oriented away from the focused room", function()
		local far: { CutawayMath.WallInfo } = {
			{ id = "X", midX = 20, midZ = 2, normalX = -1, normalZ = 0, interior = true, borders = {} },
		}
		local focus: CutawayMath.Focus = { id = "kitchen", cx = 2.7, cz = 2.1 }
		-- stored normal points at the focused room; flipped it points away, eye at 30 is in front
		t.eq(names(CutawayMath.cutSet(far, 30, 2, focus)), "X")
		t.eq(names(CutawayMath.cutSet(far, 10, 2, focus)), "")
	end)

	t.test("focus with a non-finite eye cuts no wall", function()
		local z = infos(TestZone)
		local kitchen = CutawayMath.focusOf(TestZone.rooms, "kitchen")
		t.eq(names(CutawayMath.cutSet(z, NAN, 0, kitchen)), "")
	end)

	t.test("exterior walls ignore the focus", function()
		local z = infos(TestZone)
		local dining = CutawayMath.focusOf(TestZone.rooms, "dining")
		local kitchen = CutawayMath.focusOf(TestZone.rooms, "kitchen")
		for _, f in { dining, kitchen } do
			local with = CutawayMath.cutSet(z, 3, -2, f)
			local without = CutawayMath.cutSet(z, 3, -2)
			for _, id in { "K_S", "K_N", "K_W", "D_S", "D_N", "D_E" } do
				t.eq(with[id], without[id], id)
			end
		end
	end)

	t.test("focusedRoom picks the room the focus is well inside", function()
		local r = TestZone.rooms
		t.eq(CutawayMath.focusedRoom(r, 2.7, 2.1, nil), "kitchen")
		t.eq(CutawayMath.focusedRoom(r, 7.6, 2.1, nil), "dining")
		t.eq(CutawayMath.focusedRoom(r, 7.6, 2.1, "kitchen"), "dining")
	end)

	t.test("focusedRoom hysteresis: switch only 0.75 m inside the new room", function()
		local r = TestZone.rooms
		-- dining starts at x 5.55: 0.5 m in is not enough, 0.8 m is
		t.eq(CutawayMath.focusedRoom(r, 6.05, 2.1, "kitchen"), "kitchen", "0.5 in")
		t.eq(CutawayMath.focusedRoom(r, 6.35, 2.1, "kitchen"), "dining", "0.8 in")
		-- and back the other way
		t.eq(CutawayMath.focusedRoom(r, 5.0, 2.1, "dining"), "dining", "0.4 in kitchen")
		t.eq(CutawayMath.focusedRoom(r, 4.5, 2.1, "dining"), "kitchen", "0.9 in kitchen")
		-- the 0.15 m gap at the doorway keeps the previous room
		t.eq(CutawayMath.focusedRoom(r, 5.48, 2.1, "kitchen"), "kitchen", "gap")
		t.eq(CutawayMath.focusedRoom(r, 5.48, 2.1, "dining"), "dining", "gap")
	end)

	t.test("focusedRoom is nil outside every room and survives bad input", function()
		local r = TestZone.rooms
		t.eq(CutawayMath.focusedRoom(r, 30, 30, "kitchen"), nil)
		t.eq(CutawayMath.focusedRoom(r, 30, 30, nil), nil)
		t.eq(CutawayMath.focusedRoom(r, NAN, 1, "dining"), "dining")
		t.eq(CutawayMath.focusedRoom(r, 1, math.huge, nil), nil)
		t.eq(CutawayMath.focusOf(r, "nope"), nil)
	end)

	t.test("TestZone default view with the kitchen focused", function()
		local z = infos(TestZone)
		local s = CameraMath.default(TestZone)
		local e = CameraMath.pose(s)
		local id = CutawayMath.focusedRoom(TestZone.rooms, s.focus.x, s.focus.z, nil)
		local out = names(CutawayMath.cutSet(z, e.x, e.z, CutawayMath.focusOf(TestZone.rooms, id)))
		t.eq(id, "kitchen")
		-- the shared wall is the kitchen's far wall from the default view, so it stands
		t.eq(out, "D_S,K_S,K_W")
	end)
end
