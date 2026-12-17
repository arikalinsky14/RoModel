--!strict
local T = require("../T")
local CameraMath = require("../../src/shared/camera/CameraMath")
local TestZone = require("../../src/shared/zones/TestZone")

local room = TestZone

local function base(): CameraMath.State
	return { yaw = 45, pitch = 50, distance = 8, focus = { x = 2.7, z = 2.1 } }
end

return function(t: T.Api)
	t.test("default fits the room", function()
		local s = CameraMath.default(room)
		t.eq(s.yaw, 45)
		t.eq(s.pitch, 50)
		t.near(s.focus.x, room.size.x / 2)
		t.near(s.focus.z, room.size.z / 2)
		t.ok(s.distance >= 3 and s.distance <= 14)
	end)

	t.test("fitRoom centres on each room and keeps yaw and pitch", function()
		local s = { yaw = 100, pitch = 33, distance = 9, focus = { x = 1, z = 1 } }
		local k = CameraMath.fitRoom(s, room.rooms[1])
		t.near(k.focus.x, 2.7)
		t.near(k.focus.z, 2.1)
		t.eq(k.yaw, 100)
		t.eq(k.pitch, 33)
		t.near(k.distance, math.sqrt(5.4 * 5.4 + 4.2 * 4.2) * 1.25, 1e-9)
		local d = CameraMath.fitRoom(s, room.rooms[2])
		t.near(d.focus.x, 5.55 + 2.1)
		t.near(d.focus.z, 2.1)
		t.near(d.distance, math.sqrt(2 * 4.2 * 4.2) * 1.25, 1e-9)
		t.ok(d.distance < k.distance)
		t.eq(CameraMath.fitRoom(s, { id = "x", name = "x", min = { x = 0 / 0, z = 0 }, size = { x = 1, z = 1 } }), s)
	end)

	t.test("orbit wraps yaw and clamps pitch", function()
		local s = CameraMath.orbit(base(), 350, 100)
		t.near(s.yaw, 35)
		t.eq(s.pitch, 75)
		s = CameraMath.orbit(base(), -100, -100)
		t.near(s.yaw, 305)
		t.eq(s.pitch, 25)
	end)

	t.test("zoom clamps", function()
		t.eq(CameraMath.zoom(base(), 0.01).distance, 3)
		t.eq(CameraMath.zoom(base(), 100).distance, 14)
		t.near(CameraMath.zoom(base(), 0.5).distance, 4)
	end)

	t.test("pan is camera relative", function()
		local s = base()
		s.yaw = 0
		local p = CameraMath.pan(s, room, 0, 1)
		t.near(p.focus.x, 2.7)
		t.near(p.focus.z, 3.1)
		p = CameraMath.pan(s, room, 1, 0)
		t.near(p.focus.x, 1.7, 1e-9, "right at yaw 0 is -X")
		t.near(p.focus.z, 2.1)
		s.yaw = 90
		p = CameraMath.pan(s, room, 0, 1)
		t.near(p.focus.x, 3.7, 1e-9, "forward at yaw 90 is +X")
		t.near(p.focus.z, 2.1, 1e-9)
		p = CameraMath.pan(s, room, 1, 0)
		t.near(p.focus.z, 3.1, 1e-9, "right at yaw 90 is +Z")
	end)

	t.test("pan clamps to room plus one meter", function()
		local s = base()
		s.yaw = 0
		local p = CameraMath.pan(s, room, 0, 100)
		t.near(p.focus.z, room.size.z + 1)
		p = CameraMath.pan(s, room, -100, -100)
		t.near(p.focus.x, room.size.x + 1)
		t.near(p.focus.z, -1)
	end)

	t.test("continuous yaw wraps and keeps pitch", function()
		local s = base()
		s.yaw = 350
		local a = CameraMath.orbit(s, 20, 0)
		t.near(a.yaw, 10)
		t.near(a.pitch, s.pitch)
		local b = CameraMath.orbit(s, -400, 0)
		t.near(b.yaw, 310)
		local frame = 90 / 60
		local c = s
		for _ = 1, 60 do
			c = CameraMath.orbit(c, frame, 0)
		end
		t.near(c.yaw, 80)
	end)

	t.test("pose looks at the focus and agrees with yaw", function()
		local s = { yaw = 0, pitch = 45, distance = 10, focus = { x = 3, z = 2 } }
		local eye, target = CameraMath.pose(s)
		t.near(target.x, 3)
		t.near(target.y, 0)
		t.near(target.z, 2)
		t.near(eye.x, 3)
		t.near(eye.z, 2 - 10 * math.cos(math.rad(45)))
		t.near(eye.y, 10 * math.sin(math.rad(45)))
		-- view direction horizontal part equals forward (sin yaw, cos yaw)
		s.yaw = 90
		eye, target = CameraMath.pose(s)
		t.ok(target.x - eye.x > 0)
		t.near(target.z - eye.z, 0)
	end)

	t.test("NaN and infinity keep the old state", function()
		local s = base()
		local nan = 0 / 0
		t.eq(CameraMath.orbit(s, nan, 1), s)
		t.eq(CameraMath.orbit(s, 1, math.huge), s)
		t.eq(CameraMath.zoom(s, nan), s)
		t.eq(CameraMath.zoom(s, -1), s)
		t.eq(CameraMath.pan(s, room, nan, 0), s)
		t.eq(CameraMath.pan(s, room, 0, -math.huge), s)
		local bad = { yaw = nan, pitch = 50, distance = 8, focus = { x = 0, z = 0 } }
		t.ok(CameraMath.orbit(bad, 1, 1) == bad)
		local r, f = CameraMath.dragToPan(s, 70, 800, nan, 1)
		t.eq(r, 0)
		t.eq(f, 0)
		t.eq(CameraMath.rayToFloor({ x = nan, y = 1, z = 0 }, { x = 0, y = -1, z = 0 }), nil)
		t.eq(CameraMath.ease(s, s, nan), s)
	end)

	t.test("ease takes the short way round and settles", function()
		local a = base()
		a.yaw = 350
		local b = base()
		b.yaw = 10
		t.near(CameraMath.ease(a, b, 0.5).yaw, 0)
		t.near(CameraMath.ease(a, b, 1).yaw, 10)
		t.ok(CameraMath.settled(b, b))
		t.ok(not CameraMath.settled(a, b))
	end)

	t.test("drag maps pixels to meters", function()
		local s = base()
		s.distance = 10
		local mpp = CameraMath.metersPerPixel(10, 70, 1000)
		t.near(mpp, 2 * 10 * math.tan(math.rad(35)) / 1000)
		local right, fwd = CameraMath.dragToPan(s, 70, 1000, 100, 0)
		t.near(right, -100 * mpp)
		t.near(fwd, 0)
		right, fwd = CameraMath.dragToPan(s, 70, 1000, 0, 50)
		t.near(fwd, 50 * mpp / math.sin(math.rad(50)))
		t.eq(CameraMath.metersPerPixel(10, 70, 0), 0)
	end)

	t.test("rayToFloor", function()
		local hit = CameraMath.rayToFloor({ x = 1, y = 4, z = 1 }, { x = 1, y = -1, z = 0 })
		assert(hit, "expected a hit")
		t.near(hit.x, 5)
		t.near(hit.z, 1)
		t.eq(CameraMath.rayToFloor({ x = 0, y = 4, z = 0 }, { x = 1, y = 0, z = 0 }), nil)
		t.eq(CameraMath.rayToFloor({ x = 0, y = 4, z = 0 }, { x = 0, y = 1, z = 0 }), nil)
	end)
end
