--!strict
-- The living zone (phase 4 task 4): a living room and an entry joined by a 1.2 m cased opening.
-- Zone-local meters, (0, 0) at the living room's inner minimum corner. Design: docs/design/house-1990s.md.
-- Windows on L_S and L_W and the front door on E_S are wall openings. Not yet here: the entry
-- bench (no catalog item). The brass print (s7) hangs over the sofa.

local Types = require("../Types")
local Freeze = require("../furniture/Freeze")
local Kit = require("./ZoneKit")

local LIVING_W = 5.7
local DEPTH = 4.5
local ENTRY_X = 5.85
local ENTRY_W = 2.4
local OPEN_LO = 1.65
local OPEN_HI = 2.85

local rooms: { Types.RoomRect } = {
	{ id = "living", name = "Living", category = "living", min = { x = 0, z = 0 }, size = { x = LIVING_W, z = DEPTH } },
	{
		id = "entry",
		name = "Entry",
		category = "decor",
		min = { x = ENTRY_X, z = 0 },
		size = { x = ENTRY_W, z = DEPTH },
	},
}

local EAST = ENTRY_X + ENTRY_W

local walls: { Types.Wall } = {
	{
		id = "L_S",
		a = { x = 0, z = 0 },
		b = { x = LIVING_W, z = 0 },
		normal = { x = 0, z = -1 },
		room = "living",
		openings = { { kind = "window", along = 2.85, width = 2.1, sill = 0.6, height = 1.2 } },
	},
	{
		id = "L_N",
		a = { x = 0, z = DEPTH },
		b = { x = LIVING_W, z = DEPTH },
		normal = { x = 0, z = 1 },
		room = "living",
	},
	{
		id = "L_W",
		a = { x = 0, z = 0 },
		b = { x = 0, z = DEPTH },
		normal = { x = -1, z = 0 },
		room = "living",
		openings = { { kind = "window", along = 2.25, width = 1.2, sill = 0.9, height = 1.1 } },
	},
	{
		id = "E_S",
		a = { x = ENTRY_X, z = 0 },
		b = { x = EAST, z = 0 },
		normal = { x = 0, z = -1 },
		room = "entry",
		openings = { { kind = "door", along = 1.2, width = 0.9, sill = 0, height = 2.0 } },
	},
	{
		id = "E_N",
		a = { x = ENTRY_X, z = DEPTH },
		b = { x = EAST, z = DEPTH },
		normal = { x = 0, z = 1 },
		room = "entry",
	},
	{ id = "E_E", a = { x = EAST, z = 0 }, b = { x = EAST, z = DEPTH }, normal = { x = 1, z = 0 }, room = "entry" },
	{
		id = "LE_1",
		a = { x = LIVING_W, z = 0 },
		b = { x = LIVING_W, z = OPEN_LO },
		normal = { x = 1, z = 0 },
		room = "living",
		interior = true,
	},
	{
		id = "LE_2",
		a = { x = LIVING_W, z = OPEN_HI },
		b = { x = LIVING_W, z = DEPTH },
		normal = { x = 1, z = 0 },
		room = "living",
		interior = true,
	},
}

local geo = { rooms = rooms, walls = walls, interiorThickness = 0.15 }
local dmg = Kit.dmg

local BEIGE = "#D9C9A3"
local OATMEAL = "#B9A98A"
local VINYL = "#D8CDB4"

local zone: Types.ZoneDef = {
	id = "living1",
	zoneId = "living",
	reference = 8000,
	icon = "",
	size = { x = EAST, z = DEPTH },
	rooms = rooms,
	wallHeight = 2.4,
	wallThickness = 0.12,
	interiorThickness = 0.15,
	stubHeight = 0.45,
	budget = 8000,
	startItems = {
		-- cushion torn: required fix (only a replacement mends a cushion)
		Kit.onWall(geo, "s1", "sofa_floral", "L_N", 2.85, { dmg(2, "broken", "crack") }),
		Kit.onWall(geo, "s2", "recliner_oak", "L_S", 0.6, { dmg(1, "worn", "grime"), dmg(2, "worn", "grime") }),
		Kit.free("s3", "coffee_oak", 2.85, 2.25, 0, nil),
		Kit.onWall(geo, "s4", "armoire_oak", "LE_2", 3.6, { dmg(1, "worn", "grime") }),
		Kit.onWall(geo, "s5", "floor_lamp_brass", "L_N", 4.2, { dmg(1, "worn", "scuff") }),
		Kit.onWall(geo, "s6", "plant_silk", "E_N", 7.5, { dmg(1, "worn", "grime") }),
		Kit.onWall(geo, "s7", "print_brass", "L_N", 2.85, { dmg(1, "worn", "grime") }),
	},
	startSurfaces = {
		Kit.wallSurface("L_S", BEIGE, "damaged", "crack"),
		Kit.wallSurface("L_N", BEIGE, "worn", "scuff"),
		Kit.wallSurface("L_W", BEIGE, "good", nil),
		Kit.wallSurface("LE_1", BEIGE, "good", nil),
		Kit.wallSurface("LE_2", BEIGE, "good", nil),
		Kit.wallSurface("E_S", BEIGE, "good", nil),
		Kit.wallSurface("E_N", BEIGE, "good", nil),
		Kit.wallSurface("E_E", BEIGE, "good", nil),
		Kit.floorSurface("living", OATMEAL, "Carpet", "damaged", "stain"),
		Kit.floorSurface("entry", VINYL, "SmoothPlastic", "damaged", "crack"),
	},
	fixes = {
		{ id = "sofa", target = "s1", part = 2, icon = "frame" },
		{ id = "crack", target = "wall_L_S", icon = "wall" },
		{ id = "carpet", target = "floor_living", icon = "stain" },
		{ id = "entry", target = "floor_entry", icon = "floor" },
	},
	walls = walls,
}

return Freeze(zone)
