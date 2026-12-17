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

local function familyPiece(
	family: string,
	id: string,
	kind: Types.PieceKind,
	size: Vec3,
	sockets: { [string]: Vec3 },
	slot: string,
	price: number
): PieceDef
	return { id = id, family = family, kind = kind, size = size, sockets = sockets, slot = slot, price = price }
end

local function piece(
	id: string,
	kind: Types.PieceKind,
	size: Vec3,
	sockets: { [string]: Vec3 },
	slot: string,
	price: number
): PieceDef
	return familyPiece("cabinet", id, kind, size, sockets, slot, price)
end

-- Phase 4 task 8: kitchen cabinets (family "kitchen") and appliances (family "appliance").
local function kitchen(
	id: string,
	kind: Types.PieceKind,
	size: Vec3,
	sockets: { [string]: Vec3 },
	slot: string,
	price: number
): PieceDef
	return familyPiece("kitchen", id, kind, size, sockets, slot, price)
end

local function appliance(
	id: string,
	kind: Types.PieceKind,
	size: Vec3,
	sockets: { [string]: Vec3 },
	slot: string,
	price: number
): PieceDef
	return familyPiece("appliance", id, kind, size, sockets, slot, price)
end

-- Phase 4 task 11: bathroom pieces (family "bath": vanities, toilets, tub, linen cabinet, mirrors, towel bars).
local function bath(
	id: string,
	kind: Types.PieceKind,
	size: Vec3,
	sockets: { [string]: Vec3 },
	slot: string,
	price: number
): PieceDef
	return familyPiece("bath", id, kind, size, sockets, slot, price)
end

-- Handle spots on the inner edges of a pair of 45 cm doors built as one mesh.
local function pairSockets(): { [string]: Vec3 }
	return {
		HandleSocketL = v(-0.05, 0.52, -0.01),
		HandleSocketR = v(0.05, 0.52, -0.01),
	}
end

local function doorSockets(offset: number): { [string]: Vec3 }
	return {
		HandleSocketL = v(-offset, 0.52, -0.01),
		HandleSocketR = v(offset, 0.52, -0.01),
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

	-- Sink base 90: open-top frame, tops with a sink cut, basin plus gooseneck tap in one steel piece,
	-- one door pair (one mesh) so the item stays within the 6 part cap.
	kitchen("frame_sink90", "frame", v(0.90, 0.87, 0.58), {
		TopSocket = v(0, 0.87, -0.02),
		DoorSocket = v(0, 0.10, -0.30),
		SinkSocket = v(0, 0.668, 0.0075),
	}, "paint", 900),
	kitchen("door_raised_pair_90", "door", v(0.896, 0.72, 0.02), pairSockets(), "wood", 450),
	kitchen("door_shaker_pair_90", "door", v(0.896, 0.72, 0.02), pairSockets(), "paint", 560),
	kitchen("top_sink_laminate_90", "top", v(0.90, 0.03, 0.62), {}, "stone", 300),
	kitchen("top_sink_quartz_90", "top", v(0.90, 0.03, 0.62), {}, "stone", 520),
	kitchen("sink_undermount_tap", "fixture", v(0.54, 0.491, 0.495), {}, "steel", 400),

	-- Wall cabinet 60: handle hangs off the frame so it sits at the bottom corner of the door.
	kitchen("frame_wall60", "frame", v(0.60, 0.72, 0.34), {
		DoorSocket = v(0, 0, -0.18),
		HandleSocketR = v(0.25, 0.04, -0.19),
	}, "paint", 1100),

	-- Slab base 60.
	kitchen("door_slab_60", "door", v(0.596, 0.72, 0.02), {
		HandleSocketL = v(0, 0.69, -0.01),
		HandleSocketR = v(0, 0.69, -0.01),
	}, "paint", 380),
	kitchen("pull_slim_30", "handle", v(0.30, 0.016, 0.022), {}, "metal", 50),

	-- Tall pantry 60: two stacked doors of one piece, so no 45 or 60 suffix (no reface mapping).
	kitchen("frame_tall60", "frame", v(0.60, 2.10, 0.58), {
		DoorSocketLow = v(0, 0.10, -0.30),
		DoorSocketUp = v(0, 1.10, -0.30),
	}, "paint", 1100),
	kitchen("door_shaker_tall", "door", v(0.596, 0.96, 0.02), {
		HandleSocketHi = v(0.25, 0.74, -0.01),
		HandleSocketLo = v(0.25, 0.06, -0.01),
	}, "paint", 420),

	-- Fridge: one body, a short (freezer) and a long (fresh food) door, two handle styles.
	appliance("body_fridge", "body", v(0.76, 1.78, 0.66), {
		DoorLow = v(0, 0.06, -0.35),
		DoorMid = v(0, 0.615, -0.35),
		DoorHigh = v(0, 1.215, -0.35),
	}, "paint", 900),
	appliance("door_fridge_short", "door", v(0.75, 0.545, 0.04), {
		HandleSocketHi = v(0.31, 0.175, -0.04),
		HandleSocketLo = v(0.31, 0.05, -0.04),
	}, "paint", 250),
	appliance("door_fridge_long", "door", v(0.75, 1.145, 0.04), {
		HandleSocketHi = v(0.31, 0.775, -0.04),
		HandleSocketLo = v(0.31, 0.05, -0.04),
	}, "paint", 400),
	appliance("handle_bar_v32", "handle", v(0.026, 0.32, 0.05), {}, "metal", 60),
	appliance("handle_chunky_v32", "handle", v(0.04, 0.32, 0.045), {}, "metal", 40),

	-- Range: body with control knobs, cooktop (coil or glass) on the body top, oven door.
	appliance("body_range", "body", v(0.76, 0.88, 0.64), {
		TopSocket = v(0, 0.88, 0),
		DoorSocket = v(0, 0.07, -0.32),
	}, "paint", 1000),
	appliance("door_range", "door", v(0.72, 0.60, 0.04), {
		HandleSocket = v(0, 0.50, -0.04),
	}, "paint", 300),
	appliance("cooktop_coil", "top", v(0.54, 0.034, 0.46), {}, "stone", 80),
	appliance("cooktop_glass", "top", v(0.74, 0.013, 0.60), {}, "stone", 300),
	appliance("handle_bar_h50", "handle", v(0.50, 0.026, 0.05), {}, "metal", 60),
	appliance("handle_chunky_h45", "handle", v(0.45, 0.04, 0.045), {}, "metal", 40),

	-- Dishwasher: same outline as a base cabinet so it fits in a run, with a counter top on it.
	appliance("body_dishwasher", "body", v(0.60, 0.87, 0.58), {
		TopSocket = v(0, 0.87, -0.02),
		DoorSocket = v(0, 0.05, -0.305),
	}, "paint", 650),
	appliance("door_dishwasher", "door", v(0.596, 0.78, 0.03), {
		HandleSocket = v(0, 0.69, -0.03),
	}, "paint", 300),
	-- Vanity 90: carcass with an open middle, door pair (kitchen sink pairs), one top with the basin
	-- moulded in (origin at the basin bottom), a tap on the back of the top.
	bath("frame_vanity90", "frame", v(0.90, 0.78, 0.52), {
		DoorSocket = v(0, 0.06, -0.27),
		TopSocket = v(0, 0.66, -0.01),
	}, "paint", 800),
	bath("top_vanity_marble_90", "top", v(0.90, 0.22, 0.54), { TapSocket = v(0, 0.15, 0.15) }, "stone", 250),
	bath("top_vanity_quartz_90", "top", v(0.90, 0.15, 0.54), { TapSocket = v(0, 0.15, 0.15) }, "stone", 520),
	bath("tap_vanity_twin", "fixture", v(0.19, 0.105, 0.13), {}, "metal", 120),
	bath("tap_vanity_lever", "fixture", v(0.05, 0.152, 0.13), {}, "metal", 180),

	-- Floating vanity 60: wall hung box, two drawer fronts as one mesh, shallow basin top.
	bath("frame_float60", "frame", v(0.60, 0.40, 0.46), {
		DoorSocket = v(0, 0.015, -0.24),
		TopSocket = v(0, 0.35, -0.01),
	}, "paint", 600),
	bath("drawers_float", "door", v(0.596, 0.37, 0.02), {
		HandleSocketTop = v(0, 0.30, -0.01),
		HandleSocketLow = v(0, 0.11, -0.01),
	}, "paint", 380),
	bath("top_vanity_slab_60", "top", v(0.60, 0.08, 0.48), { TapSocket = v(0, 0.08, 0.13) }, "stone", 450),

	-- Toilet: porcelain body (bowl, pedestal, tank), seat with lid, flush lever. Round front is the
	-- dated one, elongated the sold one.
	bath("toilet_body_round", "fixture", v(0.39, 0.78, 0.69), {
		SeatSocket = v(0, 0.41, -0.095),
		LeverSocket = v(-0.11, 0.70, 0.13),
	}, "paint", 420),
	bath("toilet_body_elong", "fixture", v(0.37, 0.78, 0.72), {
		SeatSocket = v(0, 0.41, -0.09),
		LeverSocket = v(-0.10, 0.70, 0.155),
	}, "paint", 520),
	bath("toilet_seat_round", "fixture", v(0.375, 0.045, 0.48), {}, "wood", 70),
	bath("toilet_seat_elong", "fixture", v(0.355, 0.04, 0.52), {}, "wood", 90),
	bath("toilet_lever", "fixture", v(0.075, 0.03, 0.05), {}, "metal", 40),

	-- Alcove tub 150 x 76 with the tap on the back wall at the drain end.
	bath("tub_alcove", "fixture", v(1.52, 0.42, 0.76), { TapSocket = v(-0.45, 0.52, 0.32) }, "paint", 1000),
	bath("tub_tap", "fixture", v(0.22, 0.10, 0.12), {}, "metal", 220),

	-- Linen cabinet 60: shallow tall carcass, a lower and an upper door (60 doors of the cabinet kit)
	-- with an open cubby between them.
	bath("frame_linen60", "frame", v(0.60, 1.80, 0.40), {
		DoorSocketLow = v(0, 0.06, -0.21),
		DoorSocketUp = v(0, 1.08, -0.21),
	}, "paint", 700),

	-- Wall pieces: mirrors (plate, or ring plus disc) and towel bars. Mirror glass has its own slot.
	bath("mirror_plate", "decor", v(0.90, 0.75, 0.012), {}, "glass", 110),
	bath("mirror_ring_round", "decor", v(0.66, 0.66, 0.04), { GlassSocket = v(0, 0.025, 0.006) }, "metal", 120),
	bath("mirror_glass_round", "decor", v(0.61, 0.61, 0.012), {}, "glass", 80),
	bath("towel_bar_round", "decor", v(0.63, 0.05, 0.09), {}, "metal", 70),
	bath("towel_bar_slim", "decor", v(0.60, 0.05, 0.07), {}, "metal", 90),
}

local byId: { [string]: PieceDef } = {}
for _, p in list do
	byId[p.id] = p
end

return deepFreeze({
	list = list,
	byId = byId,
})
