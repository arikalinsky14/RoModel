--!strict
local T = require("../T")
local CameraMath = require("../../src/shared/camera/CameraMath")
local PoseBlend = require("../../src/shared/camera/PoseBlend")

local state: CameraMath.State = { yaw = 30, pitch = 50, distance = 3.8, focus = { x = 5, z = 5 } }
local rect = { id = "r", name = "r", min = { x = 3, z = 3 }, size = { x = 4, z = 4 } }

return function(t: T.Api)
	local from = PoseBlend.ofState(state)
	local eye = CameraMath.enterEye(state, rect) :: CameraMath.Eye
	local to = PoseBlend.ofEye(eye)

	t.test("state and eye poses match the camera math", function()
		local e, look = CameraMath.pose(state)
		t.near(from.x, e.x)
		t.near(from.y, e.y)
		t.near(from.z, e.z)
		local l = PoseBlend.look(from)
		-- same direction as eye to focus
		t.near((l.x - e.x) * state.distance, look.x - e.x)
		t.near((l.y - e.y) * state.distance, look.y - e.y)
		t.near((l.z - e.z) * state.distance, look.z - e.z)
		t.near(to.y, CameraMath.EYE_HEIGHT)
		t.eq(to.pitch, 0)
	end)

	t.test("blend starts at the exact pose and ends at the target", function()
		t.eq(PoseBlend.blend(from, to, 0), from)
		t.eq(PoseBlend.blend(from, to, 1), to)
		t.eq(PoseBlend.blend(from, to, 0 / 0), from)
	end)

	t.test("blend has no jumps between frames", function()
		local prev = from
		for i = 1, 30 do
			local p = PoseBlend.blend(from, to, i / 30)
			t.ok(math.abs(p.y - prev.y) < 0.15, "height step")
			t.ok(math.abs(p.pitch - prev.pitch) < 6, "pitch step")
			prev = p
		end
	end)

	t.test("yaw blends the short way round", function()
		local a = { x = 0, y = 0, z = 0, yaw = 350, pitch = 0 }
		local b = { x = 0, y = 0, z = 0, yaw = 10, pitch = 0 }
		t.near(PoseBlend.blend(a, b, 0.5).yaw % 360, 0)
	end)

	t.test("low only under the ceiling and inside the room", function()
		t.eq(PoseBlend.low(from, eye.bounds, 2.4), false)
		t.eq(PoseBlend.low(to, eye.bounds, 2.4), true)
		local outside = table.clone(to)
		outside.x = 20
		t.eq(PoseBlend.low(outside, eye.bounds, 2.4), false)
	end)

	t.test("reveal latches for the length of a move", function()
		-- entering: off until low, then stays on; settled in eye mode it is on
		t.eq(PoseBlend.reveal(false, true, true, false), false)
		t.eq(PoseBlend.reveal(false, true, true, true), true)
		t.eq(PoseBlend.reveal(true, true, true, false), true)
		t.eq(PoseBlend.reveal(false, true, false, false), true)
		-- leaving: on until not low, never back on, off once settled
		t.eq(PoseBlend.reveal(true, false, true, true), true)
		t.eq(PoseBlend.reveal(true, false, true, false), false)
		t.eq(PoseBlend.reveal(false, false, true, true), false)
		t.eq(PoseBlend.reveal(true, false, false, true), false)
	end)
end
