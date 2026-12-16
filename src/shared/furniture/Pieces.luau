--!strict
-- Phase 1 cabinet pieces. Meters, origin at base centre, front faces -Z.
-- Blender reads these numbers through art/tools/dump_pieces, so this is the one source.

local Types = require("../Types")
local deepFreeze = require("./Freeze")

type PieceDef = Types.PieceDef
type Vec3 = Types.Vec3

local function v(x: number, y: number, z: number): Vec3
	return { x = x, y = y, z = z }
end

local function piece(
	id: string,
	kind: Types.PieceKind,
	size: Vec3,
	sockets: { [string]: Vec3 },
	slot: string,
	price: number
): PieceDef
	return { id = id, family = "cabinet", kind = kind, size = size, sockets = sockets, slot = slot, price = price }
end

local function doorSockets(offset: number): { [string]: Vec3 }
	return {
		HandleSocketL = v(-offset, 0.60, -0.01),
		HandleSocketR = v(offset, 0.60, -0.01),
	}
end

local list: { PieceDef } = {
	piece("frame_base60", "frame", v(0.60, 0.87, 0.58), {
		TopSocket = v(0, 0.87, -0.02),
		DoorSocket = v(0, 0.10, -0.30),
	}, "paint", 900),
	piece("frame_base90", "frame", v(0.90, 0.87, 0.58), {
		TopSocket = v(0, 0.87, -0.02),
		DoorSocketL = v(-0.225, 0.10, -0.30),
		DoorSocketR = v(0.225, 0.10, -0.30),
	}, "paint", 1200),
	piece("door_raised_60", "door", v(0.596, 0.72, 0.02), doorSockets(0.25), "wood", 350),
	piece("door_raised_45", "door", v(0.446, 0.72, 0.02), doorSockets(0.175), "wood", 280),
	piece("door_shaker_60", "door", v(0.596, 0.72, 0.02), doorSockets(0.25), "paint", 420),
	piece("door_shaker_45", "door", v(0.446, 0.72, 0.02), doorSockets(0.175), "paint", 330),
	piece("knob_brass", "handle", v(0.03, 0.03, 0.03), {}, "metal", 25),
	piece("pull_bar_black", "handle", v(0.012, 0.16, 0.035), {}, "metal", 40),
	piece("top_laminate_60", "top", v(0.60, 0.03, 0.62), {}, "stone", 180),
	piece("top_laminate_90", "top", v(0.90, 0.03, 0.62), {}, "stone", 260),
	piece("top_quartz_60", "top", v(0.60, 0.03, 0.62), {}, "stone", 520),
	piece("top_quartz_90", "top", v(0.90, 0.03, 0.62), {}, "stone", 760),
}

local byId: { [string]: PieceDef } = {}
for _, p in list do
	byId[p.id] = p
end

return deepFreeze({
	list = list,
	byId = byId,
})
