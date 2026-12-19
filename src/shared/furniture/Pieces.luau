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

-- Phase 4 task 10: living room pieces (family "living": seat kit, armoire, tables, console, shelf).
-- Upholstery has its own slot "fabric" (frame, cushion and arm of a seat), so repaint never acts on it.
local function living(
	id: string,
	kind: Types.PieceKind,
	size: Vec3,
	sockets: { [string]: Vec3 },
	slot: string,
	price: number
): PieceDef
	return familyPiece("living", id, kind, size, sockets, slot, price)
end

-- Phase 4 task 9: dining pieces (family "dining": three table bases and tops, spindle and upholstered chair parts).
-- The spindle chair seat is living's top_side and the upholstered chair stands on living's base_side.
local function dining(
	id: string,
	kind: Types.PieceKind,
	size: Vec3,
	sockets: { [string]: Vec3 },
	slot: string,
	price: number
): PieceDef
	return familyPiece("dining", id, kind, size, sockets, slot, price)
end

-- Phase 4 task 12: lights and decor (family "decor": lamps and shades, plants, rugs, prints, books and vase).
-- Sockets come from the Blender geometry (art/decor/pieces.py emit), so every piece sits where it was drawn.
local function decor(
	id: string,
	kind: Types.PieceKind,
	size: Vec3,
	sockets: { [string]: Vec3 },
	slot: string,
	price: number
): PieceDef
	return familyPiece("decor", id, kind, size, sockets, slot, price)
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

	-- Toilet: porcelain body (bowl, pedestal, tank; slot "porcelain", so it is cleaned or replaced,
	-- never repainted), seat with lid, flush lever. Round front is the dated one, elongated the
	-- sold one.
	bath("toilet_body_round", "fixture", v(0.39, 0.78, 0.69), {
		SeatSocket = v(0, 0.41, -0.095),
		LeverSocket = v(-0.11, 0.70, 0.13),
	}, "porcelain", 420),
	bath("toilet_body_elong", "fixture", v(0.37, 0.78, 0.72), {
		SeatSocket = v(0, 0.41, -0.09),
		LeverSocket = v(-0.10, 0.70, 0.155),
	}, "porcelain", 520),
	bath("toilet_seat_round", "fixture", v(0.375, 0.045, 0.48), {}, "wood", 70),
	bath("toilet_seat_elong", "fixture", v(0.355, 0.04, 0.52), {}, "wood", 90),
	bath("toilet_lever", "fixture", v(0.075, 0.03, 0.05), {}, "metal", 40),

	-- Alcove tub 150 x 76 with the tap on the back wall at the drain end.
	bath("tub_alcove", "fixture", v(1.52, 0.42, 0.76), { TapSocket = v(-0.45, 0.52, 0.32) }, "porcelain", 1000),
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

	-- Seat kit, track arm sofa 210 and loveseat 150: frame (back, deck and a set-back plinth), one
	-- cushion mesh (seat and back cushions), a track arm used twice and a foot pair used twice.
	living("frame_sofa3", "frame", v(2.10, 0.82, 0.92), {
		ArmSocketL = v(-0.955, 0.12, -0.10),
		ArmSocketR = v(0.955, 0.12, -0.10),
		LegSocketL = v(-0.95, 0, 0),
		LegSocketR = v(0.95, 0, 0),
		CushionSocket = v(0, 0.30, -0.107),
	}, "fabric", 700),
	living("frame_sofa2", "frame", v(1.50, 0.82, 0.92), {
		ArmSocketL = v(-0.655, 0.12, -0.10),
		ArmSocketR = v(0.655, 0.12, -0.10),
		LegSocketL = v(-0.65, 0, 0),
		LegSocketR = v(0.65, 0, 0),
		CushionSocket = v(0, 0.30, -0.107),
	}, "fabric", 500),
	living("cushion_sofa3", "cushion", v(1.71, 0.50, 0.726), {}, "fabric", 600),
	living("cushion_sofa2", "cushion", v(1.11, 0.50, 0.726), {}, "fabric", 400),
	living("arm_track", "arm", v(0.19, 0.51, 0.72), {}, "fabric", 150),
	living("leg_pair_track", "leg", v(0.07, 0.12, 0.83), {}, "wood", 60),

	-- Floral overstuffed sofa 220: skirted frame to the floor, three big cushions, rolled arms.
	living("frame_overstuffed", "frame", v(2.20, 0.92, 1.00), {
		ArmSocketL = v(-0.97, 0.20, -0.10),
		ArmSocketR = v(0.97, 0.20, -0.10),
		CushionSocket = v(0, 0.34, -0.10),
	}, "fabric", 800),
	living("cushion_overstuffed", "cushion", v(1.67, 0.56, 0.80), {}, "fabric", 700),
	living("arm_rolled", "arm", v(0.26, 0.46, 0.80), {}, "fabric", 200),

	-- Lounge armchair 76: the legs are the root (they set the footprint), frame and cushion sit on
	-- them, two slim wood arms.
	living("leg_lounge", "leg", v(0.76, 0.22, 0.78), {
		FrameSocket = v(0, 0.22, 0),
		CushionSocket = v(0, 0.36, -0.087),
		ArmSocketL = v(-0.355, 0.22, -0.12),
		ArmSocketR = v(0.355, 0.22, -0.12),
	}, "wood", 110),
	living("frame_lounge", "frame", v(0.66, 0.64, 0.774), {}, "fabric", 300),
	living("cushion_lounge", "cushion", v(0.62, 0.44, 0.586), {}, "fabric", 200),
	living("arm_slim", "arm", v(0.05, 0.40, 0.50), {}, "wood", 80),

	-- Oak recliner 92: wood base and back frame, one cushion mesh (seat, back, head, footrest pad),
	-- padded arms.
	living("frame_recliner", "frame", v(0.92, 1.05, 0.95), {
		CushionSocket = v(0, 0.22, -0.078),
		ArmSocketL = v(-0.36, 0.22, -0.04),
		ArmSocketR = v(0.36, 0.22, -0.04),
	}, "wood", 330),
	living("cushion_recliner", "cushion", v(0.72, 0.80, 0.784), {}, "fabric", 340),
	living("arm_recliner", "arm", v(0.20, 0.44, 0.52), {}, "fabric", 120),

	-- Oak TV armoire 110 x 180: carcass, upper door pair, lower drawer pair, crown, two knobs.
	living("frame_armoire", "frame", v(1.10, 1.72, 0.58), {
		DrawerSocket = v(0, 0.11, -0.30),
		DoorSocket = v(0, 0.80, -0.30),
		CrownSocket = v(0, 1.72, 0),
	}, "wood", 380),
	living("doors_armoire", "door", v(1.096, 0.92, 0.02), {
		HandleSocketL = v(-0.05, 0.42, -0.01),
		HandleSocketR = v(0.05, 0.42, -0.01),
	}, "wood", 160),
	living("drawers_armoire", "door", v(1.096, 0.66, 0.02), {}, "wood", 120),
	living("crown_armoire", "top", v(1.18, 0.08, 0.64), {}, "wood", 70),

	-- Tables: the base (legs) is the root so the footprint is the tabletop outline.
	living("base_coffee_oak", "leg", v(1.10, 0.40, 0.60), { TopSocket = v(0, 0.40, 0) }, "wood", 120),
	living("top_coffee_oak", "top", v(1.10, 0.04, 0.60), {}, "wood", 130),
	living("base_coffee_frame", "leg", v(1.10, 0.395, 0.60), { TopSocket = v(0, 0.367, 0) }, "metal", 150),
	living("top_coffee_rect", "top", v(1.06, 0.03, 0.56), {}, "wood", 280),
	living("base_coffee_drum", "leg", v(0.80, 0.36, 0.80), { TopSocket = v(0, 0.36, 0) }, "stone", 300),
	living("top_coffee_round", "top", v(0.80, 0.04, 0.80), {}, "stone", 250),
	living("base_side", "leg", v(0.46, 0.47, 0.46), {
		TopSocket = v(0, 0.47, 0),
		PadSocket = v(0, 0.41, 0),
		PostSocket = v(0, 0.455, 0.21),
		BackPadSocket = v(0, 0.57, 0.205),
	}, "wood", 90),
	living("top_side", "top", v(0.46, 0.03, 0.46), {}, "wood", 110),

	-- Low media console 160: splayed legs (root), carcass with an open centre bay, two slab doors.
	living("leg_console", "leg", v(1.60, 0.16, 0.42), { FrameSocket = v(0, 0.16, 0) }, "wood", 80),
	living("frame_console", "frame", v(1.60, 0.46, 0.42), { DoorSocket = v(0, 0.03, -0.22) }, "paint", 330),
	living("doors_console", "door", v(1.56, 0.42, 0.02), {}, "paint", 200),

	-- Open bookshelf 80 x 180: carcass with back, and the loose shelf boards as one mesh.
	living("frame_bookshelf", "frame", v(0.80, 1.80, 0.32), { ShelfSocket = v(0, 0.42, -0.01) }, "paint", 280),
	living("shelves_bookshelf", "shelf", v(0.76, 1.105, 0.30), {}, "wood", 160),

	-- Oak trestle table 180 x 90: slab trestle ends with a stretcher (root), chunky top.
	dining("base_trestle", "leg", v(1.80, 0.72, 0.90), { TopSocket = v(0, 0.72, 0) }, "wood", 280),
	dining("top_trestle", "top", v(1.80, 0.04, 0.90), {}, "wood", 260),

	-- Rectangular table for six, 180 x 90: tapered legs and aprons, thin top.
	dining("base_dtable", "leg", v(1.80, 0.72, 0.90), { TopSocket = v(0, 0.72, 0) }, "wood", 380),
	dining("top_dtable", "top", v(1.80, 0.03, 0.90), {}, "wood", 520),

	-- Round pedestal table 120: lathe pedestal with a skirt (paint), round top (wood).
	dining("base_pedestal", "leg", v(1.20, 0.72, 1.20), { TopSocket = v(0, 0.72, 0) }, "paint", 300),
	dining("top_pedestal", "top", v(1.20, 0.03, 1.20), {}, "wood", 420),

	-- Oak spindle chair: turned legs with rails (root), living's top_side as the seat, spindle back.
	dining("leg_spindle", "leg", v(0.46, 0.44, 0.46), {
		SeatSocket = v(0, 0.44, 0),
		BackSocket = v(0, 0.47, 0.205),
	}, "wood", 45),
	dining("back_spindle", "frame", v(0.45, 0.46, 0.035), {}, "wood", 65),

	-- Upholstered dining chair: living's base_side legs (root), drop-in seat pad, back posts, back pad.
	dining("pad_dchair", "cushion", v(0.38, 0.06, 0.38), {}, "fabric", 70),
	dining("posts_dchair", "frame", v(0.454, 0.475, 0.034), {}, "wood", 50),
	dining("back_dchair", "cushion", v(0.37, 0.26, 0.04), {}, "fabric", 60),

	-- Lights and decor (task 12).
	decor("stem_floor_brass", "lamp", v(0.34, 1.55, 0.34), {
		ShadeSocket = v(0, 1.4, 0),
	}, "metal", 70),
	decor("shade_floor_drum", "lamp", v(0.44, 0.28, 0.44), {}, "shade", 40),
	decor("base_arc", "lamp", v(0.34, 0.05, 0.3), {
		ArcSocket = v(0.408, 0.05, 0),
	}, "stone", 60),
	decor("stem_arc", "lamp", v(0.84, 1.912, 0.024), {
		ShadeSocket = v(0.417, 1.666, 0),
	}, "metal", 110),
	decor("shade_arc_dome", "lamp", v(0.36, 0.205, 0.36), {}, "shade", 50),
	decor("base_lamp_ceramic", "lamp", v(0.2, 0.4, 0.2), {
		ShadeSocket = v(0, 0.27, 0),
	}, "paint", 75),
	decor("shade_table", "lamp", v(0.34, 0.24, 0.34), {}, "shade", 35),
	decor("sconce_bracket", "lamp", v(0.15, 0.24, 0.215), {
		ShadeSocket = v(0, 0.11, -0.032),
	}, "metal", 70),
	decor("sconce_shade", "lamp", v(0.14, 0.17, 0.14), {}, "shade", 40),
	decor("bar_hollywood", "lamp", v(0.7, 0.1, 0.089), {
		BulbSocket = v(0, 0.016, -0.001),
	}, "metal", 90),
	decor("bar_bulbs", "lamp", v(0.568, 0.068, 0.068), {}, "bulb", 60),
	decor("pot_floor_round", "decor", v(0.354, 0.3, 0.354), {
		TrunkSocket = v(0, 0.259, 0),
		LeafSocket = v(0.014, 0.826, -0.001),
		BladeSocket = v(0.034, 0.258, 0.042),
	}, "paint", 40),
	decor("trunk_fiddle", "decor", v(0.29, 1.042, 0.29), {}, "wood", 30),
	decor("leaves_fiddle", "decor", v(0.721, 0.522, 0.766), {}, "leaf", 110),
	decor("blades_snake", "decor", v(0.597, 0.749, 0.582), {}, "leaf", 80),
	decor("pot_basket", "decor", v(0.45, 0.32, 0.45), {
		TrunkSocket = v(-0.044, 0.278, 0.046),
		LeafSocket = v(-0.051, 0.472, 0.053),
	}, "paint", 30),
	decor("trunk_silk", "decor", v(0.504, 0.923, 0.606), {}, "wood", 20),
	decor("leaves_silk", "decor", v(0.707, 0.781, 0.816), {}, "leaf", 50),
	decor("pot_small", "decor", v(0.142, 0.11, 0.142), {
		LeafSocket = v(0.007, 0.011, -0.021),
		SucculentSocket = v(0.003, 0.065, 0),
	}, "paint", 15),
	decor("leaves_pothos", "decor", v(0.23, 0.207, 0.237), {}, "leaf", 35),
	decor("leaves_succulent", "decor", v(0.137, 0.071, 0.141), {}, "leaf", 30),
	decor("rug_border_rect", "decor", v(2.4, 0.015, 1.7), {
		FieldSocket = v(0, 0, 0),
	}, "trim", 80),
	decor("rug_field_rect", "decor", v(2.392, 0.01, 1.692), {}, "fabric", 220),
	decor("rug_border_round", "decor", v(1.8, 0.015, 1.8), {
		FieldSocket = v(0, 0, 0),
	}, "trim", 70),
	decor("rug_field_round", "decor", v(1.792, 0.01, 1.792), {}, "fabric", 180),
	decor("frame_print_brass", "decor", v(0.62, 0.82, 0.035), {
		MatSocket = v(0, 0.055, 0.003),
	}, "metal", 90),
	decor("frame_print_thin", "decor", v(0.53, 0.73, 0.025), {
		MatSocket = v(0, 0.01, 0.003),
	}, "metal", 50),
	decor("mat_print", "decor", v(0.51, 0.71, 0.014), {
		Ink1Socket = v(0.1, 0.425, -0.009),
		Ink2Socket = v(-0.07, 0.09, -0.009),
		Ink3Socket = v(0.13, 0.09, -0.009),
	}, "paint", 30),
	decor("ink_print_1", "decor", v(0.15, 0.15, 0.004), {}, "ink1", 15),
	decor("ink_print_2", "decor", v(0.22, 0.34, 0.004), {}, "ink2", 15),
	decor("ink_print_3", "decor", v(0.115, 0.23, 0.004), {}, "ink3", 15),
	decor("books_main", "decor", v(0.3, 0.1, 0.22), {
		AccentSocket = v(0.01, 0.04, 0),
		PagesSocket = v(0, 0.003, -0.001),
		VaseSocket = v(0.045, 0.1, 0),
	}, "paint", 25),
	decor("book_accent", "decor", v(0.26, 0.032, 0.208), {}, "accent", 10),
	decor("books_pages", "decor", v(0.29, 0.094, 0.206), {}, "pages", 10),
	decor("vase_neutral", "decor", v(0.136, 0.29, 0.136), {}, "vase", 30),

	-- Phase 5 task 11b: bedroom family (art/bedroom/pieces.py). Recipes place parts by `at`, so no sockets.
	familyPiece("bedroom", "bed_head_queen", "frame", v(1.754, 1.317, 0.084), {}, "wood", 180),
	familyPiece("bedroom", "bed_foot_queen", "frame", v(1.754, 0.717, 0.084), {}, "wood", 90),
	familyPiece("bedroom", "bed_rails_queen", "frame", v(1.71, 0.16, 2.05), {}, "wood", 120),
	familyPiece("bedroom", "bed_bedding_queen", "cushion", v(1.6, 0.388, 2.035), {}, "fabric", 260),
	familyPiece("bedroom", "bed_head_twin", "frame", v(1.224, 1.317, 0.084), {}, "wood", 130),
	familyPiece("bedroom", "bed_foot_twin", "frame", v(1.224, 0.717, 0.084), {}, "wood", 70),
	familyPiece("bedroom", "bed_rails_twin", "frame", v(1.18, 0.16, 2.05), {}, "wood", 90),
	familyPiece("bedroom", "bed_bedding_twin", "cushion", v(1.07, 0.388, 2.035), {}, "fabric", 190),
	familyPiece("bedroom", "bed_pillow", "cushion", v(0.68, 0.13, 0.4814), {}, "linen", 35),
	familyPiece("bedroom", "dresser_case", "frame", v(1.53, 0.85, 0.51), {}, "wood", 260),
	familyPiece("bedroom", "dresser_drawers", "frame", v(1.44, 0.689, 0.032), {}, "wood", 140),
	familyPiece("bedroom", "dresser_pulls", "fixture", v(0.848, 0.501, 0.028), {}, "metal", 60),
	familyPiece("bedroom", "night_case", "frame", v(0.52, 0.62, 0.42), {}, "wood", 120),
	familyPiece("bedroom", "night_drawer", "frame", v(0.45, 0.145, 0.031), {}, "wood", 50),
	familyPiece("bedroom", "night_pull", "fixture", v(0.122, 0.032, 0.028), {}, "metal", 15),

	-- Phase 5 task 11b: laundry family (art/laundry/pieces.py). Recipes place parts by `at`, so no sockets.
	familyPiece("laundry", "laundry_cabinet", "body", v(0.686, 0.92, 0.7), {}, "paint", 420),
	familyPiece("laundry", "washer_lid", "body", v(0.596, 0.03, 0.5), {}, "paint", 60),
	familyPiece("laundry", "washer_console", "body", v(0.686, 0.14, 0.1), {}, "paint", 50),
	familyPiece("laundry", "washer_dials", "fixture", v(0.59, 0.06, 0.03), {}, "metal", 20),
	familyPiece("laundry", "dryer_console", "body", v(0.686, 0.14, 0.1), {}, "paint", 50),
	familyPiece("laundry", "dryer_dials", "fixture", v(0.51, 0.084, 0.03), {}, "metal", 20),
	familyPiece("laundry", "dryer_door", "body", v(0.54, 0.54, 0.059), {}, "paint", 70),
	familyPiece("laundry", "dryer_window", "fixture", v(0.37, 0.37, 0.012), {}, "glass", 10),

	-- Phase 5 task 11b: closet family (art/closet/pieces.py). Recipes place parts by `at`, so no sockets.
	familyPiece("closet", "closet_wire_shelf", "frame", v(1.2, 0.2495, 0.305), {}, "paint", 45),
	familyPiece("closet", "closet_rod", "fixture", v(1.172, 0.025, 0.025), {}, "steel", 15),

	-- Phase 5 task 11b: doors family (art/doors/pieces.py). Recipes place parts by `at`, so no sockets.
	familyPiece("doors", "door_hinges_brass", "fixture", v(0.04, 1.53, 0.014), {}, "metal", 30),
	familyPiece("doors", "door_knob_brass", "fixture", v(0.064, 0.064, 0.1847), {}, "metal", 40),
	familyPiece("doors", "door_hollow_w075", "frame", v(0.65, 1.94, 0.04), {}, "wood", 60),
	familyPiece("doors", "door_sixpanel_w075", "frame", v(0.65, 1.94, 0.04), {}, "wood", 220),
	familyPiece("doors", "door_hollow_w09", "frame", v(0.8, 1.94, 0.04), {}, "wood", 70),
	familyPiece("doors", "door_sixpanel_w09", "frame", v(0.8, 1.94, 0.04), {}, "wood", 250),

	-- Phase 6 task 11b: ceiling family (art/ceiling). Recipes place parts by `at`, so no sockets. Origin at the base.
	familyPiece("ceiling", "flush_canopy_brass", "fixture", v(0.33, 0.15, 0.33), {}, "metal", 30),
	familyPiece("ceiling", "flush_bowl_frost", "fixture", v(0.28, 0.094, 0.28), {}, "glass", 15),
	familyPiece("ceiling", "fan_motor_brass", "fixture", v(0.4953, 0.3, 0.4711), {}, "metal", 30),
	familyPiece("ceiling", "fan_blades_oak", "fixture", v(1.3153, 0.0421, 1.251), {}, "wood", 40),
	familyPiece("ceiling", "fan_light_frost", "fixture", v(0.21, 0.112, 0.21), {}, "glass", 15),
	familyPiece("ceiling", "drum_shade_fabric", "body", v(0.392, 0.126, 0.392), {}, "linen", 15),
	familyPiece("ceiling", "drum_trim", "fixture", v(0.4, 0.14, 0.4), {}, "metal", 30),
	familyPiece("ceiling", "pendant_rod", "fixture", v(0.11, 0.13, 0.11), {}, "metal", 30),
	familyPiece("ceiling", "pendant_globe_glass", "fixture", v(0.26, 0.245, 0.26), {}, "glass", 15),
	familyPiece("ceiling", "can_trim_ring", "body", v(0.18, 0.02, 0.18), {}, "paint", 10),
	familyPiece("ceiling", "can_trim_lens", "fixture", v(0.112, 0.006, 0.112), {}, "glass", 15),
	familyPiece("ceiling", "chandelier_frame_brass", "fixture", v(0.6249, 0.52, 0.5943), {}, "metal", 30),
	familyPiece("ceiling", "chandelier_candles", "body", v(0.5929, 0.08, 0.5653), {}, "paint", 10),
	familyPiece("ceiling", "chandelier_tulips", "fixture", v(0.6569, 0.122, 0.6248), {}, "glass", 15),
}

table.move(require("./PiecesB1"), 1, #require("./PiecesB1"), #list + 1, list) -- furniture batch 1
local b2 = require("./PiecesB2")
table.move(b2, 1, #b2, #list + 1, list) -- furniture batch 2
local b3 = require("./PiecesB3")
table.move(b3, 1, #b3, #list + 1, list) -- furniture batch 3
local b4 = require("./PiecesB4")
table.move(b4, 1, #b4, #list + 1, list) -- furniture batch 4

local byId: { [string]: PieceDef } = {}
for _, p in list do
	byId[p.id] = p
end

return deepFreeze({
	list = list,
	byId = byId,
})
