--!strict
-- The 1994 starter house as a full HouseDef (phase 5 task 3b): the shell from House1994Shell
-- plus start items, start surfaces and the three scopes (the phase 4 zones, now places in one
-- house). Design: docs/design/house-1990s.md, section "Phase 5 whole house". Validated by
-- HouseCheck (spec tests/shared/House1994.spec.luau).
--
-- Coordinates are metres from the house origin (x east, z north, z = 0 is the street side).
-- The phase 4 zones moved like this (the zone origin was its first room's inner corner):
--   kitchen zone  kitchen and dining are mirrored east to west: x = 14.25 - xLocal, z = 4.35 + zLocal
--   living zone   x = 4.5 + xLocal, z = zLocal (the rooms shrank 0.3 m each way, items refit)
--   bath zone     x = xLocal, z = 3.15 + zLocal (depth 2.4 became 2.1, items refit)
-- Wall mounts name a run plus a face ("a" is the -x or -z side) or an exterior wall id.
-- Item ids: k (kitchen scope), l (living), b (bath), then one prefix per room for the rest.
-- Rooms outside the three scopes only get existing catalog items; what each still needs from
-- task 11 art is listed in docs/plans/reports/phase5-3.md.

local Types = require("../Types")
local Freeze = require("../furniture/Freeze")
local Shell = require("./House1994Shell")
local HouseGeo = require("./HouseGeo")
local RoomGraph = require("./RoomGraph")

local geo = HouseGeo.build(Shell)

local BEIGE = "#D9C9A3"
local DINING_WALL = "#CDBF9A"
local ROSE = "#C9A29B"
local MAUVE = "#B79AA0"
local OATMEAL = "#B9A98A"
local VINYL = "#D8CDB4"
local KITCHEN_FLOOR = "#C8B79A"
local DINING_CARPET = "#9A8B6E"
local DECK_GREY = "#8E8A82" -- weathered boards

local function dmg(part: number, cond: Types.Condition, flaw: Types.Flaw): Types.PieceDamage
	return { part = part, cond = cond, flaw = flaw }
end

local function wall(
	id: string,
	itemId: string,
	wallId: string,
	face: ("a" | "b")?,
	along: number,
	damage: { Types.PieceDamage }?
): Types.Placement
	return HouseGeo.onWall(geo, id, itemId, wallId, face, along, damage)
end

local free = HouseGeo.free

local items: { Types.Placement } = {}
local function add(p: Types.Placement): Types.Placement
	table.insert(items, p)
	return p
end

-- Kitchen scope (phase 4 TestZone, mirrored). x = 14.25 - xLocal, z = 4.35 + zLocal.
add(
	wall(
		"k1",
		"cab_base90_oak",
		"ex_n_kitchen",
		nil,
		13.2,
		{ dmg(1, "worn", "grime"), dmg(2, "worn", "grime"), dmg(3, "worn", "grime") }
	)
)
add(wall("k2", "cab_base60_oak", "ex_n_kitchen", nil, 12.45, { dmg(2, "worn", "scuff"), dmg(3, "broken", "loose") }))
add(wall("k3", "cab_base60_oak", "ex_n_kitchen", nil, 11.85, { dmg(1, "worn", "grime"), dmg(2, "broken", "sag") }))
add(wall("k4", "cab_base90_oak", "ex_n_kitchen", nil, 11.1, nil))
add(wall("k5", "cab_base60_oak", "ex_n_kitchen", nil, 10.35, { dmg(2, "worn", "grime"), dmg(4, "damaged", "crack") }))
add(wall("k6", "cab_sink90_oak", "w_entry_kitchen", "b", 11.25, { dmg(1, "worn", "grime"), dmg(2, "damaged", "sag") }))
add(wall("k7", "range_almond", "w_east_b", "a", 6.45, { dmg(1, "worn", "grime") }))
add(wall("k8", "fridge_almond", "w_east_b", "a", 4.8, nil))
add(free("k9", "table_trestle", 6.6, 6.45, 0, { dmg(1, "worn", "scuff") }))
add(free("k10", "chair_spindle", 7.05, 7.2, 0, nil))
add(free("k11", "chair_spindle", 6.15, 7.2, 0, { dmg(3, "broken", "loose") }))
add(free("k12", "chair_spindle", 7.05, 5.7, 12, nil))
add(free("k13", "chair_spindle", 6.15, 5.7, 12, nil))
-- The dining north wall holds a window and the sliding door, so the lamp hangs on the wing wall
-- in the north west corner, clear of the window keep-clear strip.
add(wall("k14", "floor_lamp_brass", "w_wing_c", "b", 8.0, nil))
add(wall("k15", "cab_wall60_oak", "ex_n_kitchen", nil, 12.75, { dmg(1, "worn", "grime") }))
add(wall("k16", "cab_wall60_oak", "ex_n_kitchen", nil, 10.35, { dmg(1, "worn", "grime"), dmg(2, "worn", "scuff") }))

-- Living scope (phase 4 LivingZone). x = 4.5 + xLocal. The dining doorway sits at the east end of
-- the north wall, so the sofa and its print keep the wall west of it, clear of the keep-clear
-- strips of the hall doorway (west) and the dining doorway (east). The plant moved west of the
-- entry to main hall doorway strip.
add(wall("l1", "sofa_floral", "w_ridge_dl", "a", 6.45, { dmg(2, "broken", "crack") }))
add(wall("l2", "recliner_oak", "ex_s_living", nil, 5.2, { dmg(1, "worn", "grime"), dmg(2, "worn", "grime") }))
add(free("l3", "coffee_oak", 6.6, 2.1, 0, nil))
add(wall("l4", "armoire_oak", "w_living_entry", "a", 3.45, { dmg(1, "worn", "grime") }))
add(wall("l5", "floor_lamp_brass", "w_living_kitchen", "a", 9.15, { dmg(1, "worn", "scuff") }))
add(wall("l6", "plant_silk", "w_entry_kitchen", "a", 10.95, { dmg(1, "worn", "grime") }))
add(wall("l7", "print_brass", "w_ridge_dl", "a", 6.45, { dmg(1, "worn", "grime") }))

-- Bath scope (phase 4 BathZone). x = xLocal, z = 3.15 + zLocal. The hall has doorways on all
-- four sides and their keep-clear strips cover its walls, so the linen closet moved into the bath,
-- on the west wall north of the toilet.
add(wall("b1", "tub_almond", "w_baths_bed3", "a", 2.1, { dmg(1, "worn", "grime") }))
add(wall("b2", "vanity90_oak", "w_bed2_baths", "b", 1.5, { dmg(1, "worn", "grime"), dmg(6, "broken", "water") }))
add(wall("b3", "toilet_almond", "ex_w_bath", nil, 4.2, { dmg(1, "worn", "grime") }))
add(wall("b4", "linen60_oak", "ex_w_bath", nil, 4.85, { dmg(1, "worn", "grime") }))
add(wall("b5", "mirror_plate", "w_bed2_baths", "b", 1.5, { dmg(1, "worn", "grime") }))
add(wall("b6", "light_bar", "w_bed2_baths", "b", 1.5, { dmg(1, "worn", "scuff") }))
add(wall("b7", "towel_bar_brass", "w_bath_hall", "a", 4.65, { dmg(1, "broken", "loose") }))

-- Out of scope rooms: light furnishing from existing catalog items.
-- Bedroom 2: twin bed with its head on the north wall (the west and south windows rule out a tall
-- headboard there), a nightstand either side, the dresser under the south window.
add(free("bed2_1", "rug_rect", 2.1, 1.5, 0, nil))
add(wall("bed2_2", "bookshelf_open", "w_wing_a", "a", 1.3, nil))
add(free("bed2_3", "floor_lamp_arc", 0.9, 0.45, 0, nil))
add(wall("bed2_4", "bed_twin_oak", "w_bed2_baths", "a", 1.2, nil))
add(wall("bed2_5", "nightstand_oak", "w_bed2_baths", "a", 0.3, nil))
local bed2Table = add(wall("bed2_6", "nightstand_oak", "w_bed2_baths", "a", 2.1, nil))
add(HouseGeo.onTop("bed2_7", "table_lamp", bed2Table, nil))
add(wall("bed2_8", "dresser_6_oak", "ex_s_bed_2", nil, 3.3, nil))
-- Bedroom 3: the same, mirrored onto the south wall (its north window is the tall one).
add(free("bed3_1", "rug_rect", 2.1, 7.05, 0, nil))
add(wall("bed3_2", "bookshelf_open", "w_wing_c", "a", 7.5, nil))
add(free("bed3_3", "plant_fiddle", 0.45, 8.25, 0, nil))
add(wall("bed3_4", "bed_twin_oak", "w_baths_bed3", "b", 1.2, nil))
add(wall("bed3_5", "nightstand_oak", "w_baths_bed3", "b", 0.3, nil))
local bed3Table = add(wall("bed3_6", "nightstand_oak", "w_baths_bed3", "b", 2.1, nil))
add(HouseGeo.onTop("bed3_7", "table_lamp", bed3Table, nil))
add(wall("bed3_8", "dresser_6_oak", "ex_n_bed_3", nil, 3.3, nil))
-- Laundry: washer and dryer face each other across the aisle, between the garage door strip and the
-- hall doorway strip.
add(wall("lau_1", "washer_almond", "w_east_a", "a", 1.3, nil))
add(wall("lau_4", "dryer_almond", "w_entry_laundry", "b", 1.3, nil))
add(free("lau_2", "plant_snake", 12.6, 2.55, 0, nil))
add(free("lau_3", "rug_round", 13.2, 1.65, 0, nil))
-- Ensuite (the garden tub is the dated almond tub; no new art needed)
add(wall("ens_1", "tub_almond", "ex_s_ensuite", nil, 17.1, nil))
add(wall("ens_2", "vanity90_oak", "w_closet_ensuite", "b", 1.8, nil))
add(wall("ens_3", "toilet_almond", "w_hall_south", "a", 17.85, nil))
add(wall("ens_4", "mirror_plate", "w_closet_ensuite", "b", 1.8, nil))
add(wall("ens_5", "light_bar", "w_closet_ensuite", "b", 1.8, nil))
add(wall("ens_6", "towel_bar_brass", "ex_e_ensuite", nil, 0.6, nil))
-- Main hall
local hallTable = add(free("hm_1", "side_table", 17.85, 3.6, 0, nil))
add(HouseGeo.onTop("hm_2", "table_lamp", hallTable, nil))
add(wall("hm_3", "print_brass", "w_main_suite", "a", 17.4, nil))
-- Main bedroom: queen bed with its head on the west wall, a nightstand either side, the dresser on
-- the south wall east of the doorway strip.
add(free("bm_1", "rug_rect", 16.35, 6.45, 0, nil))
add(wall("bm_2", "bookshelf_open", "ex_e_bed_main", nil, 7.5, nil))
add(free("bm_3", "floor_lamp_arc", 15.15, 8.25, 0, nil))
add(free("bm_4", "plant_fiddle", 17.85, 8.1, 0, nil))
add(wall("bm_5", "bed_queen_oak", "w_east_b", "b", 6.45, nil))
add(wall("bm_6", "nightstand_oak", "w_east_b", "b", 5.25, nil))
local bmTable = add(wall("bm_7", "nightstand_oak", "w_east_b", "b", 7.65, nil))
add(HouseGeo.onTop("bm_8", "table_lamp", bmTable, nil))
add(wall("bm_9", "dresser_6_oak", "w_main_suite", "b", 16.8, nil))
-- The walk-in closet: a wire shelf with a rod on its south wall.
add(wall("clo_1", "closet_shelf_rod", "ex_s_closet", nil, 15.15, nil))
-- Dated brass flush mounts in the hall and bedrooms, the oak and brass fan in the living room
-- (phase 6 task 3). Ceiling items stand on their cell; Grid keeps them off the walls.
add(free("cl_hall", "flush_brass", 3.75, 4.2, 0, nil))
add(free("cl_hall_main", "flush_brass", 15.3, 3.6, 0, nil))
add(free("cl_bed_2", "flush_brass", 2.175, 1.5, 0, nil))
add(free("cl_bed_3", "flush_brass", 2.175, 6.975, 0, nil))
add(free("cl_bed_main", "flush_brass", 16.35, 6.525, 0, nil))
add(free("cl_living", "fan_oak_brass", 7.2, 2.1, 0, nil))
-- Hollow core doors in every start doorway except the 1.2 m cased opening between living and entry.
local WIDE_DOOR_CELLS = 6 -- a doorway this many cells wide (0.9 m) takes the wide door, others the 0.75 m one
for _, d in Shell.doors do
	if d.id ~= "d_living_entry" then
		table.insert(
			items,
			HouseGeo.onDoor(
				geo,
				"dr_" .. d.id,
				if d.width == WIDE_DOOR_CELLS then "door_hollow_09" else "door_hollow_075",
				d.id
			)
		)
	end
end

-- Floor finishes per start room. Doorway thresholds are not player surfaces: they follow the
-- floor of the larger neighbouring room (RoomGraph.thresholdPiece, decision 7a).
type Finish = {
	color: string,
	material: string,
	materialId: string?,
	cond: Types.Condition,
	flaw: Types.Flaw?,
}
local function fin(
	color: string,
	material: string,
	cond: Types.Condition,
	flaw: Types.Flaw?,
	materialId: string?
): Finish
	return { color = color, material = material, materialId = materialId, cond = cond, flaw = flaw }
end

local floors: { [string]: Finish } = {
	kitchen = fin(KITCHEN_FLOOR, "SmoothPlastic", "worn", "scuff"),
	dining = fin(DINING_CARPET, "Carpet", "damaged", "rot"),
	living = fin(OATMEAL, "Carpet", "damaged", "stain"),
	entry = fin(VINYL, "SmoothPlastic", "damaged", "crack"),
	bath = fin(MAUVE, "CeramicTiles", "damaged", "crack"),
	hall = fin(OATMEAL, "Carpet", "worn", "grime"),
	bed_2 = fin(OATMEAL, "Carpet", "good", nil),
	bed_3 = fin(OATMEAL, "Carpet", "good", nil),
	bed_main = fin(OATMEAL, "Carpet", "good", nil),
	closet_main = fin(OATMEAL, "Carpet", "good", nil),
	hall_main = fin(OATMEAL, "Carpet", "good", nil),
	ensuite = fin(MAUVE, "CeramicTiles", "good", nil),
	laundry = fin(VINYL, "SmoothPlastic", "good", nil),
	-- phase 7: the back deck (outdoor room); no ceiling surface
	deck = fin(DECK_GREY, "WoodPlanks", "worn", "grime", "deck_boards"),
}

-- Wall colours by room, then the phase 4 faces that carry wear (keyed by wall piece id).
local wallColor: { [string]: string } = {
	dining = DINING_WALL,
	bath = ROSE,
	ensuite = ROSE,
}
local wallWear: { [string]: Finish } = {
	-- kitchen
	wall_w_living_kitchen_b = fin(BEIGE, "SmoothPlastic", "worn", "grime"),
	wall_w_entry_kitchen_b = fin(BEIGE, "SmoothPlastic", "worn", "grime"),
	wall_w_laundry_kitchen_b = fin(BEIGE, "SmoothPlastic", "worn", "grime"),
	wall_ex_n_kitchen = fin(BEIGE, "SmoothPlastic", "worn", "grime"),
	wall_w_east_b_a = fin(BEIGE, "SmoothPlastic", "damaged", "stain"),
	wall_w_dining_kitchen_b = fin(BEIGE, "SmoothPlastic", "worn", "grime"),
	-- living
	wall_ex_s_living = fin(BEIGE, "SmoothPlastic", "damaged", "crack"),
	wall_w_ridge_dl_a = fin(BEIGE, "SmoothPlastic", "worn", "scuff"),
	wall_w_living_kitchen_a = fin(BEIGE, "SmoothPlastic", "worn", "scuff"),
	-- bath: the tub surround (the bath side of the tub wall)
	["wall_w_baths_bed3_a@bath"] = fin(MAUVE, "SmoothPlastic", "damaged", "water"),
	wall_w_bath_hall_b = fin(BEIGE, "SmoothPlastic", "good", nil),
	wall_w_wing_b_a = fin(BEIGE, "SmoothPlastic", "good", nil),
}

local surfaces: { Types.StartSurface } = {}
local function surface(id: string, kind: "wall" | "floor" | "ceiling", ref: string, f: Finish)
	table.insert(surfaces, {
		id = id,
		kind = kind,
		ref = ref,
		color = f.color,
		material = f.material,
		materialId = f.materialId,
		cond = f.cond,
		flaw = f.flaw,
	})
end

for _, seed in Shell.seeds do
	local f = floors[seed.id]
	assert(f ~= nil, "House1994: no floor finish for seed " .. seed.id)
	surface("floor_" .. seed.id, "floor", seed.id, f)
end

-- Ceilings (phase 6 decision 3): one per floor patch, `ceiling_<seedId>`, white aged to ivory
-- (worn). Textured rooms are popcorn (the RM_popcorn_ceiling variant, Pebble is its fallback), the wet and service
-- rooms smooth drywall. The bath ceiling carries a water stain.
local IVORY = "#EDE6D3"
local smoothCeilings: { [string]: boolean } = { kitchen = true, bath = true, ensuite = true, laundry = true }
local ceilingFlaw: { [string]: Types.Flaw } = { bath = "stain" }
for _, seed in Shell.seeds do
	if seed.outdoor == true then
		continue -- no ceiling over the deck
	end
	local smooth = smoothCeilings[seed.id] == true
	surface(
		"ceiling_" .. seed.id,
		"ceiling",
		seed.id,
		fin(
			IVORY,
			if smooth then "SmoothPlastic" else "Pebble",
			"worn",
			ceilingFlaw[seed.id],
			if smooth then nil else "popcorn_ceiling"
		)
	)
end

local function wallFinish(id: string, room: string): Finish
	local worn = wallWear[id]
	if worn ~= nil then
		return worn
	end
	return fin(wallColor[room] or BEIGE, "SmoothPlastic", "good", nil)
end

-- One surface per wall piece (decision 7a): a face with one room keeps `wall_<run>_<side>`, a face
-- that borders several rooms is split per room, `wall_<run>_<side>@<room>`, with that room's finish.
for _, run in Shell.runs do
	for _, side in { "a", "b" } do
		local face = geo.graph.faces["wall_" .. run.id .. "_" .. side]
		if face ~= nil then
			for _, piece in RoomGraph.facePieces(face) do
				surface(piece.id, "wall", string.sub(piece.id, 6), wallFinish(piece.id, piece.room))
			end
		end
	end
end
for _, ext in Shell.exterior do
	surface("wall_" .. ext.id, "wall", ext.id, wallFinish("wall_" .. ext.id, ext.room))
end

local scopes: { [Types.ScopeId]: Types.ScopeDef } = {
	kitchen = {
		scopeId = "kitchen",
		seeds = { "kitchen", "dining", "deck" },
		-- 9000 plus 1000 for the deck (phase 7): 25.2 m2 of boards, about $40 a m2 to restain or
		-- replace them, plus a few patio items
		reference = 10000,
		icon = "",
		fixes = {
			{ id = "door", target = "k3", part = 2, icon = "door" },
			{ id = "top", target = "k5", part = 4, icon = "counter" },
			{ id = "floor", target = "floor_dining", icon = "floor" },
			{ id = "stain", target = "wall_w_east_b_a", icon = "stain" },
			{ id = "deck", target = "floor_deck", icon = "floor" },
		},
	},
	living = {
		scopeId = "living",
		seeds = { "living", "entry" },
		reference = 8000,
		icon = "",
		fixes = {
			{ id = "sofa", target = "l1", part = 2, icon = "frame" },
			{ id = "crack", target = "wall_ex_s_living", icon = "wall" },
			{ id = "carpet", target = "floor_living", icon = "stain" },
			{ id = "entry", target = "floor_entry", icon = "floor" },
		},
	},
	bath = {
		scopeId = "bath",
		seeds = { "bath", "hall" },
		reference = 6500,
		icon = "",
		fixes = {
			{ id = "tap", target = "b2", part = 6, icon = "handle" },
			{ id = "mildew", target = "wall_w_baths_bed3_a@bath", icon = "stain" },
			{ id = "towel", target = "b7", part = 1, icon = "handle" },
		},
	},
}

local house: Types.HouseDef = {
	id = Shell.id,
	cells = Shell.cells,
	runs = Shell.runs,
	exterior = Shell.exterior,
	seeds = Shell.seeds,
	wallHeight = Shell.wallHeight,
	stubHeight = Shell.stubHeight,
	wallThickness = Shell.wallThickness,
	interiorThickness = Shell.interiorThickness,
	defaultScope = Shell.defaultScope,
	startItems = items,
	startSurfaces = surfaces,
	doors = Shell.doors,
	scopes = scopes,
	lot = Shell.lot,
}

return Freeze(house)
