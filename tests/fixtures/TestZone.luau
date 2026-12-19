--!strict
-- The phase 2 test zone, kept as a spec fixture (phase 5 task 4a): a kitchen and a dining room
-- joined by a 0.9 m doorway, small enough that the placement and state specs read in plain
-- coordinates. The shipped zones are scope views of House1994 (src/shared/zones/Zones).
-- Zone-local meters, (0, 0) at the kitchen's inner minimum corner. Geometry only; content
-- plus the dated starting house (items, surfaces, damage), the budget and the required fixes.
-- Each wall is an inner-face segment with a normal pointing away from its owning room.

local Types = require("../../src/shared/Types")
local Freeze = require("../../src/shared/furniture/Freeze")
local Kit = require("./ZoneKit")

local KITCHEN_W = 5.4
local DEPTH = 4.2
local DINING_X = 5.55
local DINING_W = 4.2
local DOOR_LO = 1.65
local DOOR_HI = 2.55

local function startItem(id: string, itemId: string, cellX: number, damage: { Types.PieceDamage }?): Types.Placement
	-- every start item sits back to the kitchen's north wall; cellZ 26 is the cell nearest the
	-- derived centre (z = 4.2 - 0.29)
	return {
		id = id,
		itemId = itemId,
		swatch = 1,
		cellX = cellX,
		cellZ = 26,
		rot = 0,
		wall = "K_N",
		start = true,
		damage = damage,
	}
end

local function dmg(part: number, cond: Types.Condition, flaw: Types.Flaw): Types.PieceDamage
	return { part = part, cond = cond, flaw = flaw }
end

local function wallSurface(wallId: string, color: string, cond: Types.Condition, flaw: Types.Flaw?): Types.StartSurface
	return {
		id = "wall_" .. wallId,
		kind = "wall",
		ref = wallId,
		color = color,
		material = "SmoothPlastic",
		cond = cond,
		flaw = flaw,
	}
end

local function floorSurface(
	roomId: string,
	color: string,
	material: string,
	cond: Types.Condition,
	flaw: Types.Flaw?
): Types.StartSurface
	return {
		id = "floor_" .. roomId,
		kind = "floor",
		ref = roomId,
		color = color,
		material = material,
		cond = cond,
		flaw = flaw,
	}
end

local zone: Types.ZoneDef = {
	id = "test2",
	zoneId = "kitchen",
	reference = 9000,
	icon = "",
	size = { x = DINING_X + DINING_W, z = DEPTH },
	rooms = {
		{
			id = "kitchen",
			name = "Kitchen",
			category = "kitchen",
			min = { x = 0, z = 0 },
			size = { x = KITCHEN_W, z = DEPTH },
		},
		{
			id = "dining",
			name = "Dining",
			category = "dining",
			min = { x = DINING_X, z = 0 },
			size = { x = DINING_W, z = DEPTH },
		},
	},
	wallHeight = 2.4,
	wallThickness = 0.12,
	interiorThickness = 0.15,
	stubHeight = 0.45,
	budget = 9000,
	startItems = {
		startItem(
			"s1",
			"cab_base90_oak",
			7,
			{ dmg(1, "worn", "grime"), dmg(2, "worn", "grime"), dmg(3, "worn", "grime") }
		),
		startItem("s2", "cab_base60_oak", 12, { dmg(2, "worn", "scuff"), dmg(3, "broken", "loose") }),
		startItem("s3", "cab_base60_oak", 16, { dmg(1, "worn", "grime"), dmg(2, "broken", "sag") }),
		startItem("s4", "cab_base90_oak", 21, nil),
		startItem("s5", "cab_base60_oak", 26, { dmg(2, "worn", "grime"), dmg(4, "damaged", "crack") }),
	},
	startSurfaces = {
		wallSurface("K_S", "#D9C9A3", "worn", "grime"),
		wallSurface("K_N", "#D9C9A3", "worn", "grime"),
		wallSurface("K_W", "#D9C9A3", "damaged", "stain"),
		wallSurface("KD_1", "#D9C9A3", "worn", "grime"),
		wallSurface("KD_2", "#D9C9A3", "worn", "grime"),
		wallSurface("D_S", "#CDBF9A", "good", nil),
		wallSurface("D_N", "#CDBF9A", "good", nil),
		wallSurface("D_E", "#CDBF9A", "good", nil),
		floorSurface("kitchen", "#C8B79A", "SmoothPlastic", "worn", "scuff"),
		floorSurface("dining", "#9A8B6E", "Carpet", "damaged", "rot"),
	},
	fixes = {
		{ id = "door", target = "s3", part = 2, icon = "door" },
		{ id = "top", target = "s5", part = 4, icon = "counter" },
		{ id = "floor", target = "floor_dining", icon = "floor" },
		{ id = "stain", target = "wall_K_W", icon = "stain" },
	},
	walls = {
		{
			id = "K_S",
			a = { x = 0, z = 0 },
			b = { x = KITCHEN_W, z = 0 },
			normal = { x = 0, z = -1 },
			room = "kitchen",
		},
		{
			id = "K_N",
			a = { x = 0, z = DEPTH },
			b = { x = KITCHEN_W, z = DEPTH },
			normal = { x = 0, z = 1 },
			room = "kitchen",
			openings = { { kind = "window", along = 2.7, width = 1.2, sill = 1.05, height = 1.0 } },
		},
		{ id = "K_W", a = { x = 0, z = 0 }, b = { x = 0, z = DEPTH }, normal = { x = -1, z = 0 }, room = "kitchen" },
		{
			id = "D_S",
			a = { x = DINING_X, z = 0 },
			b = { x = DINING_X + DINING_W, z = 0 },
			normal = { x = 0, z = -1 },
			room = "dining",
		},
		{
			id = "D_N",
			a = { x = DINING_X, z = DEPTH },
			b = { x = DINING_X + DINING_W, z = DEPTH },
			normal = { x = 0, z = 1 },
			room = "dining",
		},
		{
			id = "D_E",
			a = { x = DINING_X + DINING_W, z = 0 },
			b = { x = DINING_X + DINING_W, z = DEPTH },
			normal = { x = 1, z = 0 },
			room = "dining",
			openings = { { kind = "window", along = 2.1, width = 1.5, sill = 0.9, height = 1.0 } },
		},
		{
			id = "KD_1",
			a = { x = KITCHEN_W, z = 0 },
			b = { x = KITCHEN_W, z = DOOR_LO },
			normal = { x = 1, z = 0 },
			room = "kitchen",
			interior = true,
		},
		{
			id = "KD_2",
			a = { x = KITCHEN_W, z = DOOR_HI },
			b = { x = KITCHEN_W, z = DEPTH },
			normal = { x = 1, z = 0 },
			room = "kitchen",
			interior = true,
		},
	},
}

-- Phase 4 task 4: the dated kitchen grows an L and the dining room gets its furniture. These
-- come after s1 to s5 so the phase 2 ids and fixes stay put. The two oak wall cabinets (s15, s16)
-- hang over the north run either side of the window (task 5). The dishwasher has no free run (the north run is full), so it is not a start item.
local items = zone.startItems :: { Types.Placement }
-- sink base 90 on the south wall: its pair of doors sags (not a required fix; a reface mends it)
table.insert(
	items,
	Kit.onWall(zone, "s6", "cab_sink90_oak", "K_S", 3.0, { dmg(1, "worn", "grime"), dmg(2, "damaged", "sag") })
)
table.insert(items, Kit.onWall(zone, "s7", "range_almond", "K_W", 2.1, { dmg(1, "worn", "grime") }))
table.insert(items, Kit.onWall(zone, "s8", "fridge_almond", "K_W", 0.45, nil))
table.insert(items, Kit.free("s9", "table_trestle", 7.65, 2.1, 0, { dmg(1, "worn", "scuff") }))
table.insert(items, Kit.free("s10", "chair_spindle", 7.2, 2.85, 0, nil))
table.insert(items, Kit.free("s11", "chair_spindle", 8.1, 2.85, 0, { dmg(3, "broken", "loose") }))
table.insert(items, Kit.free("s12", "chair_spindle", 7.2, 1.35, 12, nil))
table.insert(items, Kit.free("s13", "chair_spindle", 8.1, 1.35, 12, nil))
table.insert(items, Kit.onWall(zone, "s14", "floor_lamp_brass", "D_N", 9.3, nil))
table.insert(items, Kit.onWall(zone, "s15", "cab_wall60_oak", "K_N", 1.5, { dmg(1, "worn", "grime") }))
table.insert(
	items,
	Kit.onWall(zone, "s16", "cab_wall60_oak", "K_N", 3.9, { dmg(1, "worn", "grime"), dmg(2, "worn", "scuff") })
)

-- Scope: both rooms are in scope; every start surface belongs to the room of its wall or floor, with
-- the area Budget would derive (wall length times height, floor room area).
local info: { [string]: Types.SurfaceInfo } = {}
for _, sf in zone.startSurfaces :: { Types.StartSurface } do
	if sf.kind == "wall" then
		for _, w in zone.walls do
			if w.id == sf.ref then
				local len = math.sqrt((w.b.x - w.a.x) ^ 2 + (w.b.z - w.a.z) ^ 2)
				info[sf.id] = { room = w.room, area = len * zone.wallHeight }
			end
		end
	else
		for _, r in zone.rooms do
			if r.id == sf.ref then
				info[sf.id] = { room = r.id, area = r.size.x * r.size.z }
			end
		end
	end
end
zone.surfaceInfo = info
zone.scopeRooms = { "kitchen", "dining" }

return Freeze(zone)
