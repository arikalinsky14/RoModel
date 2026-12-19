--!strict
-- The shell of the 1994 starter house (phase 5 task 3a): grid, interior runs, start doorways,
-- room seeds, exterior walls and the lot. No start items, surfaces or scopes yet (task 3b).
-- Design: docs/design/house-1990s.md, section "Phase 5 whole house".
--
-- A one storey builder split bedroom ranch, front to the south (z = 0 is the street side), x east.
-- Grid 122 x 57 cells (18.3 x 8.55 m, 156.5 m2 inside the exterior walls). Cell (x, z) covers
-- metres [x, x + 1) * 0.15 by [z, z + 1) * 0.15. Rooms (inclusive cells):
--
--   bed wing (west)   bed_2 x0-28 z0-19 | bath x0-19 z21-34, hall x21-28 z21-34 | bed_3 x0-28 z36-56
--   centre front      living x30-65, entry x67-80, all z0-27
--   front east block  hall_main x82-121 z20-27 (private hall off the entry, 1.2 m wide), south of it
--                     laundry x82-94, closet_main x96-105, ensuite x107-121 (z0-18)
--   centre back       dining x30-57, kitchen x59-94, both z29-56
--   main wing (east)  bed_main x96-121 z29-56, entered from hall_main
--
-- The two car garage sits in front of the laundry and the main wing (lot.garage); the back deck
-- is behind the dining room. Walls between rooms are one cell thick (runs).

local Types = require("../Types")
local Freeze = require("../furniture/Freeze")

local GRID = 0.15
local W, H = 122, 57
local DECK_W, DECK_D = 56, 20 -- cells: 8.4 x 3.0 m

export type Shell = {
	id: string,
	cells: Types.Cell,
	runs: { Types.RunDef },
	doors: { Types.DoorDef },
	seeds: { Types.RoomSeed },
	exterior: { Types.Wall },
	wallHeight: number,
	stubHeight: number,
	wallThickness: number,
	interiorThickness: number,
	defaultScope: Types.ScopeId,
	lot: Types.LotDef,
}

local function c(x: number, z: number): Types.Cell
	return { x = x, z = z }
end

local function run(id: string, ax: number, az: number, bx: number, bz: number, loadBearing: boolean?): Types.RunDef
	return { id = id, a = c(ax, az), b = c(bx, bz), loadBearing = loadBearing }
end

local runs: { Types.RunDef } = {
	-- bed wing
	run("w_bed2_baths", 0, 20, 28, 20),
	run("w_baths_bed3", 0, 35, 28, 35),
	run("w_bath_hall", 20, 21, 20, 34),
	run("w_wing_a", 29, 0, 29, 20),
	run("w_wing_b", 29, 21, 29, 34),
	run("w_wing_c", 29, 35, 29, 56),
	-- centre
	run("w_living_entry", 66, 0, 66, 27),
	run("w_entry_laundry", 81, 0, 81, 27),
	run("w_dining_kitchen", 58, 29, 58, 56, true),
	-- the east to west bearing line under the ridge: living to dining
	run("w_ridge_dl", 30, 28, 57, 28, true),
	run("w_living_kitchen", 58, 28, 65, 28),
	run("w_entry_kitchen", 66, 28, 80, 28),
	run("w_laundry_kitchen", 81, 28, 94, 28),
	-- main hall (z20-27) along the north edge of the front east block, rooms south of it
	run("w_hall_south", 82, 19, 121, 19),
	run("w_east_a", 95, 0, 95, 18),
	run("w_east_b", 95, 29, 95, 56),
	run("w_closet_ensuite", 106, 0, 106, 18),
	run("w_main_suite", 95, 28, 121, 28),
}

local doors: { Types.DoorDef } = {
	{ id = "d_bath_hall", run = "w_bath_hall", at = 2, width = 5 }, -- 0.75 m, as phase 4
	{ id = "d_hall_living", run = "w_wing_b", at = 1, width = 5 },
	{ id = "d_bed2_hall", run = "w_bed2_baths", at = 22, width = 5 },
	{ id = "d_hall_bed3", run = "w_baths_bed3", at = 22, width = 5 },
	{ id = "d_living_entry", run = "w_living_entry", at = 10, width = 8 }, -- 1.2 m cased opening, as phase 4
	{ id = "d_entry_hall_main", run = "w_entry_laundry", at = 21, width = 5 }, -- near the north end
	{ id = "d_dining_kitchen", run = "w_dining_kitchen", at = 11, width = 6 }, -- 0.9 m, as phase 4
	{ id = "d_living_dining", run = "w_ridge_dl", at = 21, width = 5 }, -- cells 51-55, east end
	{ id = "d_hall_main_kitchen", run = "w_laundry_kitchen", at = 4, width = 5 },
	{ id = "d_hall_main_laundry", run = "w_hall_south", at = 4, width = 5 }, -- cells 86-90
	{ id = "d_hall_main_closet", run = "w_hall_south", at = 16, width = 5 }, -- cells 98-102
	{ id = "d_hall_main_ensuite", run = "w_hall_south", at = 29, width = 5 }, -- cells 111-115, east end
	{ id = "d_hall_main_bed_main", run = "w_main_suite", at = 4, width = 5 }, -- cells 99-103
}

local seeds: { Types.RoomSeed } = {
	{ id = "kitchen", name = "Kitchen", category = "kitchen", cell = c(77, 43) },
	{ id = "dining", name = "Dining", category = "dining", cell = c(44, 43) },
	{ id = "living", name = "Living", category = "living", cell = c(48, 14) },
	{ id = "entry", name = "Entry", category = "decor", cell = c(74, 14) },
	{ id = "bath", name = "Bath", category = "bath", cell = c(10, 28) },
	{ id = "hall", name = "Hall", category = "bath", cell = c(25, 28) },
	{ id = "bed_main", name = "Main bedroom", cell = c(108, 43) },
	{ id = "ensuite", name = "Ensuite", category = "bath", cell = c(114, 10) },
	{ id = "closet_main", name = "Walk-in closet", cell = c(101, 10) },
	{ id = "bed_2", name = "Bedroom 2", cell = c(14, 10) },
	{ id = "bed_3", name = "Bedroom 3", cell = c(14, 46) },
	{ id = "laundry", name = "Laundry", cell = c(88, 10) },
	{ id = "hall_main", name = "Main hall", cell = c(100, 24) },
	-- Phase 7: the back deck is an outdoor room beside the grid (no walls, no ceiling). Its cells are
	-- the lot.deck footprint (x 30..85, z 57..76, below), north of the dining room and kitchen wall.
	-- It joins no run and no door, so wall edits never reach it.
	{
		id = "deck",
		name = "Deck",
		category = "deck",
		cell = c(58, 66),
		outdoor = true,
		rect = { x0 = 30, z0 = H, x1 = 30 + DECK_W - 1, z1 = H + DECK_D - 1 },
	},
}

-- Exterior walls: inner face segments covering each side of the grid from cell boundary c0 to c1.
-- Openings are placed by their centre cell boundary (in cells) and width in metres.
local function window(
	centre: number,
	c0: number,
	width: number,
	sill: number,
	height: number,
	frosted: boolean?
): Types.Opening
	return {
		kind = "window",
		along = (centre - c0) * GRID,
		width = width,
		sill = sill,
		height = height,
		frosted = frosted,
	}
end

local function door(centre: number, c0: number, width: number, height: number): Types.Opening
	return { kind = "door", along = (centre - c0) * GRID, width = width, sill = 0, height = height }
end

local exterior: { Types.Wall } = {}

local function side(id: string, room: string, edge: string, c0: number, c1: number, openings: { Types.Opening }?)
	local a, b, n
	if edge == "s" then
		a, b, n = { x = c0 * GRID, z = 0 }, { x = c1 * GRID, z = 0 }, { x = 0, z = -1 }
	elseif edge == "n" then
		a, b, n = { x = c0 * GRID, z = H * GRID }, { x = c1 * GRID, z = H * GRID }, { x = 0, z = 1 }
	elseif edge == "e" then
		a, b, n = { x = W * GRID, z = c0 * GRID }, { x = W * GRID, z = c1 * GRID }, { x = 1, z = 0 }
	else
		a, b, n = { x = 0, z = c0 * GRID }, { x = 0, z = c1 * GRID }, { x = -1, z = 0 }
	end
	table.insert(exterior, { id = id, a = a, b = b, normal = n, room = room, openings = openings })
end

-- south (street) side, west to east
side("ex_s_bed_2", "bed_2", "s", 0, 30, { window(14.5, 0, 1.5, 0.9, 1.2) })
side("ex_s_living", "living", "s", 30, 67, { window(48, 30, 2.1, 0.6, 1.2) })
side("ex_s_entry", "entry", "s", 67, 82, { door(74, 67, 0.9, 2.0) }) -- front door
side("ex_s_laundry", "laundry", "s", 82, 96, { door(88.5, 82, 0.9, 2.0) }) -- door into the garage
side("ex_s_closet", "closet_main", "s", 96, 107, nil)
side("ex_s_ensuite", "ensuite", "s", 107, 122, nil)
-- east side, south to north
side("ex_e_ensuite", "ensuite", "e", 0, 20, { window(10, 0, 0.6, 1.35, 0.6, true) })
side("ex_e_hall_main", "hall_main", "e", 20, 29, nil)
side("ex_e_bed_main", "bed_main", "e", 29, 57, { window(43, 29, 1.2, 0.9, 1.2) })
-- north (back) side, east to west
side("ex_n_bed_main", "bed_main", "n", 96, 122, { window(108, 96, 1.8, 0.9, 1.2) })
side("ex_n_kitchen", "kitchen", "n", 59, 96, { window(77, 59, 1.2, 1.05, 0.9) })
side("ex_n_dining", "dining", "n", 30, 59, {
	window(36, 30, 1.2, 0.9, 1.2),
	door(49, 30, 1.8, 2.1), -- sliding glass door to the deck
})
side("ex_n_bed_3", "bed_3", "n", 0, 30, { window(14.5, 0, 1.5, 0.9, 1.2) })
-- west side, south to north
side("ex_w_bed_2", "bed_2", "w", 0, 21, { window(10, 0, 1.2, 0.9, 1.2) })
side("ex_w_bath", "bath", "w", 21, 36, { window(28, 21, 0.6, 1.35, 0.6, true) })
side("ex_w_bed_3", "bed_3", "w", 36, 57, { window(46.5, 36, 1.2, 0.9, 1.2) })

-- metres. The lot is wider than the house; the garage fronts the street in front of the laundry
-- and the main wing, the deck is behind the dining room.
local lot: Types.LotDef = {
	width = 30,
	depth = 34,
	frontYard = 12,
	houseX = 5.85,
	garage = { x = 82 * GRID, z = -6.0, w = 6.0, d = 6.0 },
	deck = { x = 30 * GRID, z = H * GRID, w = DECK_W * GRID, d = DECK_D * GRID },
}

local shell: Shell = {
	id = "house1994",
	cells = c(W, H),
	runs = runs,
	doors = doors,
	seeds = seeds,
	exterior = exterior,
	wallHeight = 2.4,
	stubHeight = 0.45,
	wallThickness = 0.12,
	interiorThickness = GRID,
	defaultScope = "kitchen",
	lot = lot,
}

return Freeze(shell)
