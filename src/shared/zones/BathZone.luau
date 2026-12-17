--!strict
-- The bath zone (phase 4 task 4): a bathroom and a hall with the linen closet, joined by a
-- 0.75 m door gap. Zone-local meters, (0, 0) at the bathroom's inner minimum corner.
-- Design: docs/design/house-1990s.md. The frosted window on B_W is a wall opening. Not yet here:
-- the small rug. The light bar, mirror and towel bar are wall mounts (task 5). The towel bar hangs
-- on the bath side of the interior wall (BH_2); the design doc says B_E.

local Types = require("../Types")
local Freeze = require("../furniture/Freeze")
local Kit = require("./ZoneKit")

local BATH_W = 3.0
local DEPTH = 2.4
local HALL_X = 3.15
local HALL_W = 1.2
local GAP_LO = 0.3
local GAP_HI = 1.05

local rooms: { Types.RoomRect } = {
	{ id = "bath", name = "Bath", category = "bath", min = { x = 0, z = 0 }, size = { x = BATH_W, z = DEPTH } },
	{ id = "hall", name = "Hall", category = "bath", min = { x = HALL_X, z = 0 }, size = { x = HALL_W, z = DEPTH } },
}

local EAST = HALL_X + HALL_W

local walls: { Types.Wall } = {
	{ id = "B_S", a = { x = 0, z = 0 }, b = { x = BATH_W, z = 0 }, normal = { x = 0, z = -1 }, room = "bath" },
	{ id = "B_N", a = { x = 0, z = DEPTH }, b = { x = BATH_W, z = DEPTH }, normal = { x = 0, z = 1 }, room = "bath" },
	{
		id = "B_W",
		a = { x = 0, z = 0 },
		b = { x = 0, z = DEPTH },
		normal = { x = -1, z = 0 },
		room = "bath",
		openings = { { kind = "window", along = 1.2, width = 0.6, sill = 1.35, height = 0.6, frosted = true } },
	},
	{ id = "H_S", a = { x = HALL_X, z = 0 }, b = { x = EAST, z = 0 }, normal = { x = 0, z = -1 }, room = "hall" },
	{
		id = "H_N",
		a = { x = HALL_X, z = DEPTH },
		b = { x = EAST, z = DEPTH },
		normal = { x = 0, z = 1 },
		room = "hall",
	},
	{ id = "H_E", a = { x = EAST, z = 0 }, b = { x = EAST, z = DEPTH }, normal = { x = 1, z = 0 }, room = "hall" },
	{
		id = "BH_1",
		a = { x = BATH_W, z = 0 },
		b = { x = BATH_W, z = GAP_LO },
		normal = { x = 1, z = 0 },
		room = "bath",
		interior = true,
	},
	{
		id = "BH_2",
		a = { x = BATH_W, z = GAP_HI },
		b = { x = BATH_W, z = DEPTH },
		normal = { x = 1, z = 0 },
		room = "bath",
		interior = true,
	},
}

local geo = { rooms = rooms, walls = walls, interiorThickness = 0.15 }
local dmg = Kit.dmg

local BEIGE = "#D9C9A3"
local ROSE = "#C9A29B"
local MAUVE = "#B79AA0"
local OATMEAL = "#B9A98A"

local zone: Types.ZoneDef = {
	id = "bath1",
	zoneId = "bath",
	reference = 6500,
	icon = "",
	size = { x = EAST, z = DEPTH },
	rooms = rooms,
	wallHeight = 2.4,
	wallThickness = 0.12,
	interiorThickness = 0.15,
	stubHeight = 0.45,
	budget = 6500,
	startItems = {
		Kit.onWall(geo, "s1", "tub_almond", "B_N", 2.1, { dmg(1, "worn", "grime") }),
		-- the tap (part 6) leaks: required fix, mended only by replacing the vanity
		Kit.onWall(geo, "s2", "vanity90_oak", "B_S", 1.5, { dmg(1, "worn", "grime"), dmg(6, "broken", "water") }),
		Kit.onWall(geo, "s3", "toilet_almond", "B_W", 1.2, { dmg(1, "worn", "grime") }),
		Kit.onWall(geo, "s4", "linen60_oak", "H_N", 3.75, { dmg(1, "worn", "grime") }),
		Kit.onWall(geo, "s5", "mirror_plate", "B_S", 1.5, { dmg(1, "worn", "grime") }),
		Kit.onWall(geo, "s6", "light_bar", "B_S", 1.5, { dmg(1, "worn", "scuff") }),
		-- the bar is loose: required fix, mended only by replacing it
		Kit.onWall(geo, "s7", "towel_bar_brass", "BH_2", 1.9, { dmg(1, "broken", "loose") }),
	},
	startSurfaces = {
		Kit.wallSurface("B_S", ROSE, "good", nil),
		Kit.wallSurface("B_N", MAUVE, "damaged", "water"), -- tub surround tile, mildew: required fix
		Kit.wallSurface("B_W", ROSE, "good", nil),
		Kit.wallSurface("BH_1", ROSE, "good", nil),
		Kit.wallSurface("BH_2", ROSE, "good", nil),
		Kit.wallSurface("H_S", BEIGE, "good", nil),
		Kit.wallSurface("H_N", BEIGE, "good", nil),
		Kit.wallSurface("H_E", BEIGE, "good", nil),
		Kit.floorSurface("bath", MAUVE, "CeramicTiles", "damaged", "crack"),
		Kit.floorSurface("hall", OATMEAL, "Carpet", "worn", "grime"),
	},
	fixes = {
		{ id = "tap", target = "s2", part = 6, icon = "handle" },
		{ id = "mildew", target = "wall_B_N", icon = "stain" },
		{ id = "towel", target = "s7", part = 1, icon = "handle" },
	},
	walls = walls,
}

return Freeze(zone)
