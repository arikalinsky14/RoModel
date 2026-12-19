--!strict
-- Pure math for the move between the dollhouse view and eye mode: the camera blends from the exact
-- pose it has to the live pose of the mode it is going to, so nothing jumps in either direction.
-- Room-local meters; yaw as in CameraMath, pitch in degrees, positive looks up. No Roblox globals.

local CameraMath = require("./CameraMath")
local Types = require("../Types")

export type Pose = { x: number, y: number, z: number, yaw: number, pitch: number }

local PoseBlend = {}

PoseBlend.SECONDS = 0.5
-- "Under the ceiling" starts this far below it, so ceilings appear and vanish seen edge on.
PoseBlend.CEILING_CLEARANCE = 0.05

function PoseBlend.ofState(s: CameraMath.State): Pose
	local eye = CameraMath.pose(s)
	return { x = eye.x, y = eye.y, z = eye.z, yaw = s.yaw, pitch = -s.pitch }
end

function PoseBlend.ofEye(e: CameraMath.Eye): Pose
	return { x = e.pos.x, y = CameraMath.EYE_HEIGHT, z = e.pos.z, yaw = e.yaw, pitch = e.pitch }
end

-- The point one meter ahead of the pose.
function PoseBlend.look(p: Pose): Types.Vec3
	local a, b = math.rad(p.yaw), math.rad(p.pitch)
	return {
		x = p.x + math.sin(a) * math.cos(b),
		y = p.y + math.sin(b),
		z = p.z + math.cos(a) * math.cos(b),
	}
end

-- Smoothstep blend by progress t (0..1). Yaw takes the short way round.
function PoseBlend.blend(from: Pose, to: Pose, t: number): Pose
	if t ~= t or t <= 0 then
		return from
	end
	if t >= 1 then
		return to
	end
	local s = t * t * (3 - 2 * t)
	local dyaw = (to.yaw - from.yaw + 180) % 360 - 180
	return {
		x = from.x + (to.x - from.x) * s,
		y = from.y + (to.y - from.y) * s,
		z = from.z + (to.z - from.z) * s,
		yaw = (from.yaw + dyaw * s) % 360,
		pitch = from.pitch + (to.pitch - from.pitch) * s,
	}
end

-- True when the pose is under the ceiling and over the room (its eye bounds grown by the margin).
function PoseBlend.low(p: Pose, room: CameraMath.Bounds, ceilingY: number): boolean
	local m = CameraMath.EYE_MARGIN
	return p.y <= ceilingY - PoseBlend.CEILING_CLEARANCE
		and p.x >= room.x0 - m
		and p.x <= room.x1 + m
		and p.z >= room.z0 - m
		and p.z <= room.z1 + m
end

-- Whether ceilings show and the cutaway rests. `revealed` is the value so far, `eyeMode` the mode
-- the camera is in or heading to, `moving` whether a blend runs, `low` see PoseBlend.low. It changes
-- at most once per move: on when an entering camera gets under the ceiling, off when a leaving one
-- gets out. A settled camera matches its mode.
function PoseBlend.reveal(revealed: boolean, eyeMode: boolean, moving: boolean, low: boolean): boolean
	if not moving then
		return eyeMode
	end
	if eyeMode then
		return revealed or low
	end
	return revealed and low
end

return PoseBlend
