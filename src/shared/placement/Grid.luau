--!strict
-- Pure grid, rotation and footprint math. Meters, room-local, Y up.
-- Rotation is rot * 15 degrees about +Y, matching CFrame.Angles(0, rad, 0).

local Types = require("../Types")
local Units = require("../Units")
local Openings = require("../zones/Openings")

type Vec2 = Types.Vec2
type Placement = Types.Placement
type ZoneDef = Types.ZoneDef
type RoomRect = Types.RoomRect
type Reason = Types.Reason

-- The part of a zone wall-flush maths reads, so zone data can use it while still being built.
export type WallGeo = {
	rooms: { RoomRect },
	walls: { Types.Wall },
	interiorThickness: number,
	doorways: { [string]: Types.Doorway }?,
	read wallThickness: number?, -- exterior; outdoor rooms inset their house-side edge by it
	read size: Vec2?, -- zone bounding box; an outdoor rect that starts at its far edge touches the house
}

-- Wall lookups per walls array (a house has about a hundred virtual walls, and every check reads
-- them): by id, and by run and face for placements that name `wall = <runId>` plus `face`.
type WallIndex = { byId: { [string]: Types.Wall }, byRunFace: { [string]: { Types.Wall } } }
local wallIndexes: { [any]: WallIndex } = setmetatable({}, { __mode = "k" }) :: any

local function wallIndex(walls: { Types.Wall }): WallIndex
	local idx = wallIndexes[walls]
	if idx ~= nil then
		return idx
	end
	local byId: { [string]: Types.Wall } = {}
	local byRunFace: { [string]: { Types.Wall } } = {}
	for _, w in walls do
		if byId[w.id] == nil then
			byId[w.id] = w
		end
		if w.run ~= nil and w.face ~= nil then
			local key = w.run .. "/" .. w.face
			local list = byRunFace[key] or {}
			table.insert(list, w)
			byRunFace[key] = list
		end
	end
	idx = { byId = byId, byRunFace = byRunFace }
	wallIndexes[walls] = idx
	return idx :: WallIndex
end

-- Room rects per room id, only for rooms made of several rects (merged or L shaped rooms).
local splitRooms: { [any]: { [string]: { RoomRect } } } = setmetatable({}, { __mode = "k" }) :: any

local function splitGroups(rooms: { RoomRect }): { [string]: { RoomRect } }
	local cached = splitRooms[rooms]
	if cached ~= nil then
		return cached
	end
	local all: { [string]: { RoomRect } } = {}
	for _, r in rooms do
		if r.outdoor ~= true then
			local list = all[r.id] or {}
			table.insert(list, r)
			all[r.id] = list
		end
	end
	local out: { [string]: { RoomRect } } = {}
	for id, list in all do
		if #list > 1 then
			out[id] = list
		end
	end
	splitRooms[rooms] = out
	return out
end

local EPS = 1e-4

local Grid = {}
Grid.EPS = EPS

-- Ceiling items (phase 6): the footprint grown by this much on every side must stay inside the
-- room (so the fixture keeps this far from every wall); fans need more room for the blades.
Grid.CEILING_CLEAR = 0.3
Grid.FAN_CLEAR = 0.45

-- The wall clearance of a ceiling item described by info, metres.
function Grid.ceilingClearance(info: Types.MountInfo): number
	return if info.fan == true then Grid.FAN_CLEAR else Grid.CEILING_CLEAR
end

function Grid.cellCenter(cellX: number, cellZ: number): Vec2
	return { x = cellX * Units.GRID, z = cellZ * Units.GRID }
end

function Grid.snap(p: Vec2): (number, number)
	return math.floor(p.x / Units.GRID + 0.5), math.floor(p.z / Units.GRID + 0.5)
end

function Grid.angle(rot: number): number
	return math.rad(rot * Units.ROT_STEP_DEG)
end

function Grid.rotate(v: Vec2, rot: number): Vec2
	local a = Grid.angle(rot)
	local c, s = math.cos(a), math.sin(a)
	return { x = v.x * c + v.z * s, z = -v.x * s + v.z * c }
end

function Grid.corners(center: Vec2, footprint: Vec2, rot: number): { Vec2 }
	local hx, hz = footprint.x / 2, footprint.z / 2
	local out: { Vec2 } = {}
	for _, o in { { -hx, -hz }, { hx, -hz }, { hx, hz }, { -hx, hz } } do
		local r = Grid.rotate({ x = o[1], z = o[2] }, rot)
		table.insert(out, { x = center.x + r.x, z = center.z + r.z })
	end
	return out
end

local function project(poly: { Vec2 }, ax: number, az: number): (number, number)
	local lo, hi = math.huge, -math.huge
	for _, p in poly do
		local d = p.x * ax + p.z * az
		lo = math.min(lo, d)
		hi = math.max(hi, d)
	end
	return lo, hi
end

-- True when some edge normal of `poly` separates the two convex polygons.
local function separatedBy(poly: { Vec2 }, a: { Vec2 }, b: { Vec2 }): boolean
	for i = 1, #poly do
		local p, q = poly[i], poly[i % #poly + 1]
		local ax, az = q.z - p.z, p.x - q.x
		local len = math.sqrt(ax * ax + az * az)
		if len > 0 then
			ax, az = ax / len, az / len
			local aLo, aHi = project(a, ax, az)
			local bLo, bHi = project(b, ax, az)
			if aHi <= bLo + EPS or bHi <= aLo + EPS then
				return true
			end
		end
	end
	return false
end

function Grid.overlaps(a: { Vec2 }, b: { Vec2 }): boolean
	return not (separatedBy(a, a, b) or separatedBy(b, a, b))
end

local function inRect(p: Vec2, r: RoomRect): boolean
	return p.x >= r.min.x - EPS
		and p.x <= r.min.x + r.size.x + EPS
		and p.z >= r.min.z - EPS
		and p.z <= r.min.z + r.size.z + EPS
end

-- The room containing p (1e-4 tolerance), or nil for the gap, a wall or outside the zone.
function Grid.roomAt(zone: WallGeo, p: Vec2): RoomRect?
	for _, r in zone.rooms do
		if inRect(p, r) then
			return r
		end
	end
	return nil
end

local function inAny(p: Vec2, rects: { RoomRect }): boolean
	for _, r in rects do
		if inRect(p, r) then
			return true
		end
	end
	return false
end

-- True when p is inside the convex polygon (the outline counts as outside).
local function strictlyInside(p: Vec2, poly: { Vec2 }): boolean
	local pos, neg = false, false
	for i = 1, #poly do
		local a, b = poly[i], poly[i % #poly + 1]
		local cross = (b.x - a.x) * (p.z - a.z) - (b.z - a.z) * (p.x - a.x)
		if cross > EPS then
			pos = true
		elseif cross < -EPS then
			neg = true
		else
			return false
		end
	end
	return not (pos and neg)
end

local SAMPLE = Units.GRID / 4
local MAX_SAMPLES = 64

-- True when the footprint polygon lies inside the union of one room's rects (merged or L shaped
-- rooms): every corner inside some rect, and a lattice of interior sample points (a quarter cell
-- apart, offset half a step so they never sit on a rect edge) all inside some rect.
local function coveredBy(corners: { Vec2 }, rects: { RoomRect }): boolean
	local x0: number = math.huge
	local x1: number = -math.huge
	local z0: number = math.huge
	local z1: number = -math.huge
	for _, p in corners do
		if not inAny(p, rects) then
			return false
		end
		x0 = math.min(x0, p.x)
		x1 = math.max(x1, p.x)
		z0 = math.min(z0, p.z)
		z1 = math.max(z1, p.z)
	end
	local sx = math.max(SAMPLE, (x1 - x0) / MAX_SAMPLES)
	local sz = math.max(SAMPLE, (z1 - z0) / MAX_SAMPLES)
	local x = x0 + sx / 2
	while x < x1 do
		local z = z0 + sz / 2
		while z < z1 do
			local p = { x = x, z = z }
			if strictlyInside(p, corners) and not inAny(p, rects) then
				return false
			end
			z += sz
		end
		x += sx
	end
	return true
end

-- An outdoor room's rect for placement: the house-side edge (the edge on the grid's north line,
-- where the exterior wall stands) moves in by the wall thickness so nothing sits inside the wall,
-- and the three railing sides move in by the rail and post thickness (Units.DECK_RAIL) so nothing
-- clips the rail.
function Grid.placeRect(r: RoomRect, zone: WallGeo): RoomRect
	if r.outdoor ~= true then
		return r
	end
	local t = zone.wallThickness or 0
	local gridDepth = if zone.size then zone.size.z else r.min.z
	local rail = Units.DECK_RAIL
	local x0, x1 = r.min.x + rail, r.min.x + r.size.x - rail
	local z0, z1 = r.min.z, r.min.z + r.size.z - rail
	if t > 0 and math.abs(r.min.z - gridDepth) <= EPS and r.size.z > t then
		z0 += t
	end
	if x1 <= x0 or z1 <= z0 then
		return r
	end
	local inset = table.clone(r)
	inset.min = { x = x0, z = z0 }
	inset.size = { x = x1 - x0, z = z1 - z0 }
	return inset
end

-- True only when the whole footprint lies inside one and the same room. A room may be several
-- rects (greedy cover of a merged or L shaped room), so a footprint may span rects of one room.
-- Indoor rooms by default; with `outdoor` true only the outdoor rooms (the deck, inset) count.
function Grid.inBounds(corners: { Vec2 }, zone: WallGeo, outdoor: boolean?): boolean
	if #corners == 0 then
		return false
	end
	for _, r in zone.rooms do
		if (r.outdoor == true) ~= (outdoor == true) then
			continue
		end
		local rect = if outdoor == true then Grid.placeRect(r, zone) else r
		local all = true
		for _, p in corners do
			if not inRect(p, rect) then
				all = false
				break
			end
		end
		if all then
			return true
		end
	end
	if outdoor == true then
		return false
	end
	for _, rects in splitGroups(zone.rooms) do
		if coveredBy(corners, rects) then
			return true
		end
	end
	return false
end

-- The rot whose front (local -Z rotated per Grid.rotate) equals -normal.
function Grid.facingRot(normal: Vec2): number
	if normal.z == 1 and normal.x == 0 then
		return 0
	elseif normal.x == 1 and normal.z == 0 then
		return 6
	elseif normal.z == -1 and normal.x == 0 then
		return 12
	elseif normal.x == -1 and normal.z == 0 then
		return 18
	end
	error("wall normal is not axis aligned")
end

local function findWall(zone: WallGeo, wallId: string): Types.Wall?
	return wallIndex(zone.walls).byId[wallId]
end

-- The virtual wall a house wall mount stands on. A placement names `wall = <runId>` plus `face`
-- (decision 7) and the stretch holding its along cell (cellX on horizontal faces, cellZ on
-- vertical ones); a placement naming a wall id directly (virtual or exterior) resolves by id.
-- Nil when it names no wall.
function Grid.wallFor(zone: WallGeo, p: Placement): Types.Wall?
	local wallId: any = p.wall
	if type(wallId) ~= "string" then
		return nil
	end
	local idx = wallIndex(zone.walls)
	local face: any = p.face
	if face ~= "a" and face ~= "b" then
		return idx.byId[wallId]
	end
	local list = idx.byRunFace[wallId .. "/" .. face]
	if list == nil then
		return nil -- a face names a run face; exterior walls and virtual ids take no face
	end
	for _, w in list do
		local horizontal = w.normal.x == 0
		local along = (if horizontal then p.cellX else p.cellZ) * Units.GRID
		local lo = if horizontal then math.min(w.a.x, w.b.x) else math.min(w.a.z, w.b.z)
		local hi = if horizontal then math.max(w.a.x, w.b.x) else math.max(w.a.z, w.b.z)
		if along >= lo - EPS and along <= hi + EPS then
			return w
		end
	end
	return nil
end

-- The `wall` and `face` a placement on virtual wall `wallId` carries (what remotes send and the
-- state stores): the run id and face of a house run face, or the id itself and nil for an
-- exterior wall or an unknown id.
function Grid.wallRef(zone: WallGeo, wallId: string): (string, ("a" | "b")?)
	local w = findWall(zone, wallId)
	if w ~= nil and w.run ~= nil and w.face ~= nil then
		return w.run, w.face
	end
	return wallId, nil
end

-- A copy of the placement with `wall` set to the id of the virtual wall it stands on and `face`
-- cleared; placements that name no run face pass through unchanged. Nil when a run face mount
-- resolves to nothing.
function Grid.localise(zone: WallGeo, p: Placement): Placement?
	if p.face == nil then
		return p
	end
	local w = Grid.wallFor(zone, p)
	if w == nil then
		return nil
	end
	local out = table.clone(p)
	out.wall = w.id
	out.face = nil
	return out
end

-- The face segment (a, b) and normal (pointing away from the room, into the wall) of a wall as
-- seen from a room. An interior wall's other face is offset by interiorThickness, normal reversed.
function Grid.wallFace(zone: WallGeo, wallId: string, roomId: string): (Vec2?, Vec2?, Vec2?)
	local w = findWall(zone, wallId)
	if not w then
		return nil, nil, nil
	end
	if w.room == roomId then
		return w.a, w.b, w.normal
	end
	if not w.interior then
		return nil, nil, nil
	end
	local t = zone.interiorThickness
	local a = { x = w.a.x + w.normal.x * t, z = w.a.z + w.normal.z * t }
	local b = { x = w.b.x + w.normal.x * t, z = w.b.z + w.normal.z * t }
	local mid = { x = (a.x + b.x) / 2, z = (a.z + b.z) / 2 }
	for _, r in zone.rooms do
		if r.id == roomId and inRect(mid, r) then
			return a, b, { x = -w.normal.x, z = -w.normal.z }
		end
	end
	return nil, nil, nil
end

-- True when the item's width (footprint.x, along the wall) lies inside the face segment (a, b)
-- of a wall with normal n. center is the item's centre in room meters.
function Grid.spanInFace(center: Vec2, footprint: Vec2, a: Vec2, b: Vec2, n: Vec2): boolean
	local along: number = center.x
	local lo: number = math.min(a.x, b.x)
	local hi: number = math.max(a.x, b.x)
	if n.x ~= 0 then
		along = center.z
		lo = math.min(a.z, b.z)
		hi = math.max(a.z, b.z)
	end
	return along - footprint.x / 2 >= lo - EPS and along + footprint.x / 2 <= hi + EPS
end

-- The open doorway a door item names with `wall = <doorId>`, nil when the zone has none by that id.
function Grid.doorwayOf(zone: WallGeo, p: Placement): Types.Doorway?
	local doorways = zone.doorways
	local id: any = p.wall
	if doorways == nil or type(id) ~= "string" then
		return nil
	end
	return doorways[id]
end

-- Slab width (the doorway minus its casing on both sides) a door item has to match, metres.
Grid.DOOR_CASING = 0.05

-- Resolves a wall-flush placement: centre, face segment and normal; or the failing reason.
local function resolveWall(p: Placement, fp: Vec2, zone: WallGeo): (Reason, Vec2?, Vec2?, Vec2?, Vec2?)
	local wall = Grid.wallFor(zone, p)
	if wall == nil then
		return "bad_args", nil, nil, nil, nil
	end
	local wallId = wall.id
	local cell = Grid.cellCenter(p.cellX, p.cellZ)
	local room = Grid.roomAt(zone, cell)
	if not room then
		return "out_of_bounds", nil, nil, nil, nil
	end
	local a, b, n = Grid.wallFace(zone, wallId, room.id)
	if not a or not b or not n then
		return "out_of_bounds", nil, nil, nil, nil
	end
	local c: Vec2
	if n.x ~= 0 then
		c = { x = a.x - n.x * fp.z / 2, z = cell.z }
	else
		c = { x = cell.x, z = a.z - n.z * fp.z / 2 }
	end
	return "ok", c, a, b, n
end

-- Centre of a placement: the cell centre, or the wall-flush centre when p.wall is set.
function Grid.center(p: Placement, footprint: Vec2, zone: WallGeo): Vec2?
	if p.wall == nil then
		return Grid.cellCenter(p.cellX, p.cellZ)
	end
	local doorway = Grid.doorwayOf(zone, p)
	if doorway ~= nil then
		return doorway.center
	end
	local reason, c = resolveWall(p, footprint, zone)
	if reason ~= "ok" then
		return nil
	end
	return c
end

local function cornersOf(p: Placement, fp: Vec2, zone: ZoneDef): { Vec2 }
	local c = Grid.center(p, fp, zone) or Grid.cellCenter(p.cellX, p.cellZ)
	return Grid.corners(c, fp, p.rot)
end

type MountInfo = Types.MountInfo
export type MountOf = (itemId: string) -> MountInfo?

-- The host's top rectangle: its centre in room metres and the item-local rect (turned by the
-- host's rot). Nil when the item has no top.
function Grid.topOf(zone: ZoneDef, host: Placement, fp: Vec2, info: MountInfo): (Vec2?, Types.TopRect?)
	local t = info.top
	if not t then
		return nil, nil
	end
	local c = Grid.center(host, fp, zone) or Grid.cellCenter(host.cellX, host.cellZ)
	local o = Grid.rotate({ x = t.cx, z = t.cz }, host.rot)
	return { x = c.x + o.x, z = c.z + o.z }, t
end

-- True when every corner lies inside the top (touching the edge counts as inside).
local function insideTop(corners: { Vec2 }, host: Placement, centre: Vec2, t: Types.TopRect): boolean
	for _, p in corners do
		local l = Grid.rotate({ x = p.x - centre.x, z = p.z - centre.z }, -host.rot)
		if math.abs(l.x) > t.sx / 2 + EPS or math.abs(l.z) > t.sz / 2 + EPS then
			return false
		end
	end
	return true
end

-- Height of the placement's bottom above the floor: the mount height of a wall item, the host's
-- top height for surface decor, else 0.
function Grid.elevation(p: Placement, mountOf: MountOf?, placements: { Placement }): number
	if not mountOf then
		return 0
	end
	local info = mountOf(p.itemId)
	if not info then
		return 0
	end
	if info.mount == "wall" or info.mount == "ceiling" then
		return info.mountHeight
	end
	if info.mount == "surface" and p.surface ~= nil then
		for _, h in placements do
			if h.id == p.surface then
				local hi = mountOf(h.itemId)
				return if hi and hi.top then hi.top.y else 0
			end
		end
	end
	return 0
end

Grid.WINDOW_TOL = 0.08 -- a curtain's centre may be this far from its window's centre (half a grid step), metres
Grid.WINDOW_MARGIN = 0.2 -- a curtain is at least this much wider than its window, metres

-- Distance along wall w (from its a end) of the point c, metres.
function Grid.alongOf(w: Types.Wall, c: Vec2): number
	local dx, dz = w.b.x - w.a.x, w.b.z - w.a.z
	return ((c.x - w.a.x) * dx + (c.z - w.a.z) * dz) / math.sqrt(dx * dx + dz * dz)
end

-- The window a curtain centred at c on wall w hangs on: the exterior wall's "window" opening whose
-- centre is within WINDOW_TOL of c along the wall. Nil on an interior wall or off every window.
function Grid.windowAt(w: Types.Wall, c: Vec2): Types.Opening?
	if w.interior == true then
		return nil
	end
	local along = Grid.alongOf(w, c)
	for _, o in w.openings or {} do
		if o.kind == "window" and math.abs(along - o.along) <= Grid.WINDOW_TOL + EPS then
			return o
		end
	end
	return nil
end

-- The walls whose opening the placement blocks (empty when none). A wall item must stay out of an
-- opening's rectangle on its own wall (along and height). A floor item must stay out of the swing
-- in front of a door (0.8 m) and, when taller than the sill, out of the strip against a window;
-- items below the sill may stand there. Rugs and surface decor never block an opening. This is
-- the rule Grid.check applies; the client reads it to show which wall is in the way. A window item
-- (curtains) is exempt from the window it is centred on and from no other opening.
function Grid.blockingOpenings(
	zone: ZoneDef,
	candidate: Placement,
	mount: Types.Mount,
	center: Vec2,
	fp: Vec2,
	corners: { Vec2 },
	height: number,
	lo: number,
	window: boolean?
): { string }
	local out: { string } = {}
	if mount == "wall" then
		local w = Grid.wallFor(zone, candidate)
		if not w or w.interior == true then
			return out
		end
		local along = Grid.alongOf(w, center)
		local own = if window == true then Grid.windowAt(w, center) else nil
		for _, o in w.openings or {} do
			if o == own then
				continue
			end
			local across = math.abs(along - o.along) < (o.width + fp.x) / 2 - EPS
			if across and lo < Openings.head(o) - EPS and o.sill < lo + height - EPS then
				table.insert(out, w.id)
				break
			end
		end
		return out
	end
	if mount ~= "floor" then
		return out
	end
	for _, w in zone.walls do
		if w.openings and w.interior ~= true then
			for _, o in w.openings do
				if o.kind == "door" or height > o.sill + EPS then
					local region = Openings.region(w.a, w.b, w.normal, o, Openings.depthOf(o))
					if Grid.overlaps(corners, region) then
						table.insert(out, w.id)
						break
					end
				end
			end
		end
	end
	-- the deck side of a door (the sliding door): the same swing depth outside, past the wall
	for _, w in zone.walls do
		if w.openings and w.interior ~= true then
			for _, o in w.openings do
				if o.kind == "door" then
					local depth = Openings.depthOf(o) + (zone.wallThickness or 0)
					local region = Openings.region(w.a, w.b, w.normal, o, -depth)
					if Grid.overlaps(corners, region) then
						table.insert(out, w.id)
						break
					end
				end
			end
		end
	end
	-- the strip in front of an interior doorway stays clear like an exterior door's swing
	for _, c in zone.clearances or {} do
		if Grid.overlaps(corners, c.poly) then
			table.insert(out, c.id)
		end
	end
	return out
end

-- A door item (mount "doorway"): `wall` names an open doorway of the zone, the slab is the doorway
-- minus its casing wide, rot turns it along the run (hinge side and swing come with the facing:
-- 0 or 12 on a run along x, 6 or 18 on a run along z), and a doorway holds one door. The cell is
-- not read (HouseState normalises it to the doorway centre). Items never overlap a door: it
-- stands in the wall plane, clear of floor and wall items by the keep-clear strips.
local function checkDoorway(
	zone: ZoneDef,
	placements: { Placement },
	candidate: Placement,
	ignoreId: string?,
	fp: Vec2,
	mountOf: MountOf?
): (Reason, string?)
	if candidate.face ~= nil or candidate.wall == nil or candidate.surface ~= nil then
		return "bad_args", nil
	end
	local doorway = Grid.doorwayOf(zone, candidate)
	if doorway == nil then
		return "bad_args", nil
	end
	if math.abs(doorway.width - Grid.DOOR_CASING * 2 - fp.x) > EPS then
		return "bad_args", nil
	end
	local rot = candidate.rot
	if doorway.horizontal then
		if rot ~= 0 and rot ~= 12 then
			return "bad_args", nil
		end
	elseif rot ~= 6 and rot ~= 18 then
		return "bad_args", nil
	end
	for _, other in placements do
		if other.id ~= ignoreId and other.wall == candidate.wall then
			local oi: MountInfo? = if mountOf then mountOf(other.itemId) else nil
			if oi ~= nil and oi.mount == "doorway" then
				return "overlap", other.id
			end
		end
	end
	return "ok", nil
end

-- Checks a placement against the zone and what is placed. Rules by mount (mountOf nil means every
-- item is a floor item):
--   floor: overlaps only other floor items.
--   rug: floor level, overlaps only other rugs.
--   wall: needs `wall`, flush as before (so it cannot cross a wall end or a doorway gap, which
--     are wall ends), fits under the wall height, overlaps only wall items whose height range
--     also overlaps, and floor items and decor whose height range overlaps (a wall cabinet hangs
--     over a base cabinet, never into a fridge). The check is symmetric.
--   ceiling: no wall, face or surface; footprint grown by the clearance (CEILING_CLEAR, or
--     FAN_CLEAR for a fan) inside one room; overlaps only other ceiling items, never wall,
--     floor, rug, surface or doorway items.
--   every item: must not block an opening (see Grid.blockingOpenings); reported as "overlap" with "opening".
--   surface: needs `surface`, the id of a placed floor or wall item with a top; every corner
--     inside that top; overlaps only decor on the same surface.
-- A move must pass its own placement id as ignoreId, or it overlaps itself.
function Grid.check(
	zone: ZoneDef,
	footprintOf: (itemId: string) -> Vec2?,
	placements: { Placement },
	candidate: Placement,
	ignoreId: string?,
	mountOf: MountOf?
): (Reason, string?)
	if type(candidate.itemId) ~= "string" or not Grid.validArgs(candidate.cellX, candidate.cellZ, candidate.rot) then
		return "bad_args", nil
	end
	local fp = footprintOf(candidate.itemId)
	if not fp then
		return "unknown_item", nil
	end
	local info: MountInfo? = if mountOf then mountOf(candidate.itemId) else nil
	local mount: Types.Mount = if info then info.mount else "floor"
	local surfaceId: any = candidate.surface
	if surfaceId ~= nil and (mount ~= "surface" or type(surfaceId) ~= "string") then
		return "bad_args", nil
	end
	if mount == "doorway" then
		return checkDoorway(zone, placements, candidate, ignoreId, fp, mountOf)
	end
	if mount == "surface" and (type(surfaceId) ~= "string" or candidate.wall ~= nil) then
		return "bad_args", nil
	end
	if mount == "wall" and candidate.wall == nil then
		return "bad_args", nil
	end
	if mount == "ceiling" and (candidate.wall ~= nil or candidate.face ~= nil) then
		return "bad_args", nil -- a ceiling item stands on its cell, never on a wall
	end
	local center = Grid.cellCenter(candidate.cellX, candidate.cellZ)
	if candidate.wall ~= nil then
		local reason, c, a, b, n = resolveWall(candidate, fp, zone)
		if reason ~= "ok" then
			return reason, nil
		end
		-- Never true after "ok"; this only narrows the optional types for the checker.
		if not (c and a and b and n) then
			return "bad_args", nil
		end
		if candidate.rot ~= Grid.facingRot(n) then
			return "bad_args", nil
		end
		if not Grid.spanInFace(c, fp, a, b, n) then
			return "bad_args", nil
		end
		center = c
	end
	if mount == "wall" and info and info.mountHeight + info.height > zone.wallHeight + EPS then
		return "out_of_bounds", nil
	end
	local mine = Grid.corners(center, fp, candidate.rot)
	local outdoor = if info then info.outdoor else nil
	if not Grid.inBounds(mine, zone) then
		-- phase 7: an outdoor room takes only items flagged outdoor, standing on the floor (or on
		-- a surface); never wall or ceiling mounts, rugs or doors
		local onDeck = outdoor ~= nil
			and (mount == "floor" or mount == "surface")
			and candidate.wall == nil
			and Grid.inBounds(mine, zone, true)
		if not onDeck then
			return "out_of_bounds", nil
		end
	elseif outdoor == "only" then
		return "out_of_bounds", nil -- an outdoor-only item never stands indoors
	end
	if info ~= nil and info.window == true then
		-- curtains: an exterior wall, centred on one of its windows, at least 0.2 m wider than it
		local w = if mount == "wall" then Grid.wallFor(zone, candidate) else nil
		local win = if w then Grid.windowAt(w, center) else nil
		if win == nil or fp.x < win.width + Grid.WINDOW_MARGIN - EPS then
			return "bad_args", nil
		end
	end
	if mount == "ceiling" and info then
		-- hangs from the ceiling of the room under it, and keeps its distance from every wall
		if info.height > zone.wallHeight + EPS then
			return "out_of_bounds", nil
		end
		local clear = Grid.ceilingClearance(info)
		local grown = { x = fp.x + clear * 2, z = fp.z + clear * 2 }
		if not Grid.inBounds(Grid.corners(center, grown, candidate.rot), zone) then
			return "out_of_bounds", nil
		end
	end
	if
		#Grid.blockingOpenings(
			zone,
			candidate,
			mount,
			center,
			fp,
			mine,
			if info then info.height else 0,
			Grid.elevation(candidate, mountOf, placements),
			info ~= nil and info.window == true
		) > 0
	then
		return "overlap", "opening"
	end
	if mount == "surface" then
		local host: Placement? = nil
		for _, h in placements do
			if h.id == surfaceId and h.id ~= ignoreId then
				host = h
			end
		end
		local hfp = if host then footprintOf(host.itemId) else nil
		local hinfo: MountInfo? = if host and mountOf then mountOf(host.itemId) else nil
		if not (host and hfp and hinfo) or hinfo.mount == "surface" or hinfo.mount == "rug" then
			return "bad_args", nil
		end
		local centre, t = Grid.topOf(zone, host, hfp, hinfo)
		if not (centre and t) then
			return "bad_args", nil
		end
		if not insideTop(mine, host, centre, t) then
			return "out_of_bounds", host.id
		end
	end
	local myLo = Grid.elevation(candidate, mountOf, placements)
	local myHi = myLo + (if info then info.height else 0)
	for _, other in placements do
		if other.id ~= ignoreId then
			local oi: MountInfo? = if mountOf then mountOf(other.itemId) else nil
			local ok = if oi then oi.mount else "floor"
			-- Rugs only meet rugs. Otherwise same kinds meet as before (wall items also by height),
			-- and a wall item meets floor items and decor by height too, whichever came first.
			local check = false
			local byHeight = false
			-- Decor and its own host never conflict by height.
			local own = other.id == surfaceId or other.surface == candidate.id
			-- A ceiling item overlaps only other ceiling items.
			local ceilingMix = (ok == "ceiling" or mount == "ceiling") and ok ~= mount
			-- Curtains hang behind furniture: a window item never conflicts with floor items or decor.
			local curtain = (info ~= nil and info.window == true) or (oi ~= nil and oi.window == true)
			if own or ceilingMix or (curtain and (ok == "wall") ~= (mount == "wall")) then
				check = false
			elseif ok == "rug" or mount == "rug" then
				check = ok == mount
			elseif ok == mount then
				check = if mount == "surface" then other.surface == surfaceId else true
				byHeight = mount == "wall"
			elseif ok == "wall" or mount == "wall" then
				check = true
				byHeight = true
			end
			if check and byHeight then
				-- A wall item with no info cannot be told apart by height, so it stays a plain overlap.
				local oLo = Grid.elevation(other, mountOf, placements)
				local oHi = oLo + (if oi then oi.height else 0)
				check = myLo < oHi - EPS and oLo < myHi - EPS
			end
			-- Server state only holds validated items, so an unresolvable one is skipped.
			local ofp = if check then footprintOf(other.itemId) else nil
			if ofp and Grid.overlaps(mine, cornersOf(other, ofp, zone)) then
				return "overlap", other.id
			end
		end
	end
	return "ok", nil
end

function Grid.isInt(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge and n == math.floor(n)
end

function Grid.validArgs(cellX: any, cellZ: any, rot: any): boolean
	return Grid.isInt(cellX)
		and Grid.isInt(cellZ)
		and Grid.isInt(rot)
		and math.abs(cellX) <= 1000
		and math.abs(cellZ) <= 1000
		and rot >= 0
		and rot <= Units.ROT_STEPS - 1
end

return Grid
