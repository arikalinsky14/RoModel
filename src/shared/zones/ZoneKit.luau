--!strict
-- Small builders shared by zone data modules: damage rows, start surfaces and start items that
-- sit back to a wall or stand free. Pure; cells are derived from metres so the data reads in
-- metres and the grid rules (Grid.check) still see whole cells.

local Types = require("../Types")
local Units = require("../Units")
local Grid = require("../placement/Grid")
local Recipe = require("../furniture/Recipe")

local ZoneKit = {}

function ZoneKit.dmg(part: number, cond: Types.Condition, flaw: Types.Flaw): Types.PieceDamage
	return { part = part, cond = cond, flaw = flaw }
end

function ZoneKit.wallSurface(
	wallId: string,
	color: string,
	cond: Types.Condition,
	flaw: Types.Flaw?
): Types.StartSurface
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

function ZoneKit.floorSurface(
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

local function footprint(itemId: string): Types.Vec2
	local fp = Recipe.footprintOf(itemId)
	assert(fp ~= nil, "ZoneKit: unknown item " .. itemId)
	return fp
end

-- A start item with its back flush to `wallId`, centred `along` metres along the wall (x for
-- the south and north walls, z for the east and west walls). `geo` needs rooms, walls and
-- interiorThickness; the owning room's wall face is used.
function ZoneKit.onWall(
	geo: { rooms: { Types.RoomRect }, walls: { Types.Wall }, interiorThickness: number },
	id: string,
	itemId: string,
	wallId: string,
	along: number,
	damage: { Types.PieceDamage }?
): Types.Placement
	local wall: Types.Wall? = nil
	for _, w in geo.walls do
		if w.id == wallId then
			wall = w
		end
	end
	assert(wall ~= nil, "ZoneKit: no wall " .. wallId)
	local zone: Types.ZoneDef = geo :: any
	local fp = footprint(itemId)
	local n = wall.normal
	local alongCell = math.floor(along / Units.GRID + 0.5)
	-- a cell well inside the room, then the flush centre fixes the depth cell
	local p: Types.Placement = {
		id = id,
		itemId = itemId,
		swatch = 1,
		cellX = alongCell,
		cellZ = alongCell,
		rot = Grid.facingRot(n),
		wall = wallId,
		start = true,
		damage = damage,
	}
	if n.x == 0 then
		p.cellZ = math.floor((wall.a.z - n.z * 0.3) / Units.GRID + 0.5)
	else
		p.cellX = math.floor((wall.a.x - n.x * 0.3) / Units.GRID + 0.5)
		p.cellZ = alongCell
	end
	local c = Grid.center(p, fp, zone)
	assert(c ~= nil, "ZoneKit: " .. id .. " does not resolve on " .. wallId)
	local cx, cz = Grid.snap(c)
	if n.x == 0 then
		p.cellZ = cz
	else
		p.cellX = cx
	end
	return p
end

-- A free-standing start item centred near (x, z) metres.
function ZoneKit.free(
	id: string,
	itemId: string,
	x: number,
	z: number,
	rot: number,
	damage: { Types.PieceDamage }?
): Types.Placement
	return {
		id = id,
		itemId = itemId,
		swatch = 1,
		cellX = math.floor(x / Units.GRID + 0.5),
		cellZ = math.floor(z / Units.GRID + 0.5),
		rot = rot,
		start = true,
		damage = damage,
	}
end

return ZoneKit
