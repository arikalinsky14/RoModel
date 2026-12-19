--!strict
-- Pure helpers for the placement controller. Meters, room-local.

local Types = require("../Types")
local Units = require("../Units")
local Grid = require("./Grid")
local Recipe = require("../furniture/Recipe")
local Scope = require("../zones/Scope")

type Vec2 = Types.Vec2
type ZoneDef = Types.ZoneDef

local PlaceMath = {}

local function segmentDistance(p: Vec2, a: Vec2, b: Vec2): number
	local abx, abz = b.x - a.x, b.z - a.z
	local len2 = abx * abx + abz * abz
	local t = 0
	if len2 > 0 then
		t = math.clamp(((p.x - a.x) * abx + (p.z - a.z) * abz) / len2, 0, 1)
	end
	local dx, dz = p.x - (a.x + abx * t), p.z - (a.z + abz * t)
	return math.sqrt(dx * dx + dz * dz)
end

-- True when p is inside the convex polygon or within `margin` meters of its outline.
function PlaceMath.insideGrown(p: Vec2, poly: { Vec2 }, margin: number): boolean
	local n = #poly
	if n < 3 then
		return false
	end
	local pos, neg = false, false
	for i = 1, n do
		local a, b = poly[i], poly[i % n + 1]
		local cross = (b.x - a.x) * (p.z - a.z) - (b.z - a.z) * (p.x - a.x)
		if cross > 0 then
			pos = true
		elseif cross < 0 then
			neg = true
		end
	end
	if not (pos and neg) then
		return true
	end
	for i = 1, n do
		if segmentDistance(p, poly[i], poly[i % n + 1]) <= margin then
			return true
		end
	end
	return false
end

-- Maps a screen direction (dx right, dz down the screen, each -1, 0 or 1) to a room axis.
-- (fx, fz) is the camera's horizontal forward direction in room axes (yaw 0 looks along +Z).
-- The yaw snaps to the nearest 90 degrees with a fixed 1 degree bias, so diagonal views always
-- give the same, perpendicular answers for Up and Right. Returns a unit step on one axis.
function PlaceMath.nudgeAxis(dx: number, dz: number, fx: number, fz: number): (number, number)
	if math.sqrt(fx * fx + fz * fz) < 1e-6 then
		return dx, dz
	end
	local yaw = math.deg(math.atan2(fx, fz)) + 1
	local q = math.floor(yaw / 90 + 0.5) % 4
	-- Snapped forward (sin, cos) of q * 90 degrees, exact integers.
	local sx = if q == 1 then 1 elseif q == 3 then -1 else 0
	local sz = if q == 0 then 1 elseif q == 2 then -1 else 0
	-- Camera right is (-sz, sx); screen down is minus forward.
	local vx = dx * -sz + dz * -sx
	local vz = dx * sx + dz * -sz
	return vx, vz
end

function PlaceMath.stepRot(rot: number, delta: number): number
	return (rot + delta) % Units.ROT_STEPS
end

local SNAP_REACH = 0.35
local CELL_EPS = 1e-6

type RoomRect = Types.RoomRect

local function rectDistance(p: Vec2, r: RoomRect): number
	local dx = math.max(r.min.x - p.x, 0, p.x - (r.min.x + r.size.x))
	local dz = math.max(r.min.z - p.z, 0, p.z - (r.min.z + r.size.z))
	return math.sqrt(dx * dx + dz * dz)
end

-- The room under p, or the nearest room rect when p is in a wall, the gap or outside. Outdoor rooms
-- (the deck) count only for items with `outdoor`; items with "only" pick only outdoor rooms.
function PlaceMath.pickRoom(zone: ZoneDef, p: Vec2, outdoor: ("only" | "also")?): RoomRect?
	local best: RoomRect? = nil
	local bestDist = math.huge
	for _, r in zone.rooms do
		local isOut = r.outdoor == true
		if (isOut and outdoor == nil) or (not isOut and outdoor == "only") then
			continue
		end
		local d = rectDistance(p, r)
		if d < bestDist then
			best, bestDist = r, d
		end
	end
	return best
end

-- The grid cell nearest `v` whose centre lies in [lo, hi] (rounded inward). When no cell fits,
-- returns nil.
local function cellIn(v: number, lo: number, hi: number): number?
	local cLo = math.ceil(lo / Units.GRID - CELL_EPS)
	local cHi = math.floor(hi / Units.GRID + CELL_EPS)
	if cLo > cHi then
		return nil
	end
	return math.clamp(math.floor(v / Units.GRID + 0.5), cLo, cHi)
end

local OUT_OF_SPAN = 0.1

local function fixedFootprint(fp: Vec2): (string) -> Vec2?
	return function(_: string): Vec2?
		return fp
	end
end

-- Returns cellX, cellZ, rot and a score (the perpendicular distance, lower wins), or nils.
local function wallCandidate(
	zone: ZoneDef,
	room: RoomRect,
	wallId: string,
	p: Vec2,
	fp: Vec2,
	reach: number
): (number?, number?, number?, number)
	local a, b, n = Grid.wallFace(zone, wallId, room.id)
	if not (a and b and n) then
		return nil, nil, nil, math.huge
	end
	local dist = math.max(0, a.x * n.x + a.z * n.z - (p.x * n.x + p.z * n.z))
	if dist > fp.z / 2 + reach then
		return nil, nil, nil, math.huge
	end
	local rot = Grid.facingRot(n)
	local flush: Vec2
	local lo: number, hi: number, along: number
	if n.x ~= 0 then
		lo, hi, along = math.min(a.z, b.z), math.max(a.z, b.z), p.z
		flush = { x = a.x - n.x * fp.z / 2, z = 0 }
	else
		lo, hi, along = math.min(a.x, b.x), math.max(a.x, b.x), p.x
		flush = { x = 0, z = a.z - n.z * fp.z / 2 }
	end
	if math.max(lo - along, 0, along - hi) > OUT_OF_SPAN then
		return nil, nil, nil, math.huge
	end
	local alongCell = cellIn(along, lo + fp.x / 2, hi - fp.x / 2)
	if not alongCell then
		return nil, nil, nil, math.huge
	end
	local fx, fz = Grid.snap(flush)
	local cx: number, cz: number
	if n.x ~= 0 then
		cx, cz = fx, alongCell
	else
		cx, cz = alongCell, fz
	end
	return cx, cz, rot, dist
end

local FRONT_NEAR = 0.1

-- True when the box at cell centre `ctr` turned to `rot` has its front edge (local -Z) parallel
-- to, facing and within FRONT_NEAR of a wall face of `room`. Returns the face origin and normal.
local function frontAgainstWall(zone: ZoneDef, room: RoomRect, ctr: Vec2, footprint: Vec2, rot: number): (Vec2?, Vec2?)
	local f = Grid.rotate({ x = 0, z = -1 }, rot)
	for _, w in zone.walls do
		local a, _, n = Grid.wallFace(zone, w.id, room.id)
		if a and n and f.x * n.x + f.z * n.z > 0.999 then
			local gap = a.x * n.x + a.z * n.z - (ctr.x * n.x + ctr.z * n.z) - footprint.z / 2
			if gap < FRONT_NEAR then
				return a, n
			end
		end
	end
	return nil, nil
end

-- The cell nearest p whose rotated footprint stays inside the rect, rounded inward.
local function rectCell(zone: ZoneDef, room: RoomRect, p: Vec2, footprint: Vec2, rot: number): (number, number)
	local ang = Grid.angle(rot)
	local c, s = math.abs(math.cos(ang)), math.abs(math.sin(ang))
	local hx = c * footprint.x / 2 + s * footprint.z / 2
	local hz = s * footprint.x / 2 + c * footprint.z / 2
	-- the deck clamps to its inset rect (house wall and rail kept clear), as Grid.inBounds tests it
	room = Grid.placeRect(room, zone)
	local x0, x1 = room.min.x + hx, room.min.x + room.size.x - hx
	local z0, z1 = room.min.z + hz, room.min.z + room.size.z - hz
	-- The middle fallback cannot occur with the current rooms (all fit any catalog footprint).
	local midX, midZ = room.min.x + room.size.x / 2, room.min.z + room.size.z / 2
	local cellX: number = cellIn(p.x, x0, x1) or math.floor(midX / Units.GRID + 0.5)
	local cellZ: number = cellIn(p.z, z0, z1) or math.floor(midZ / Units.GRID + 0.5)
	return cellX, cellZ
end

-- A free drag clamps to the whole room (the union of its rects, so a merged or L shaped room
-- takes a drag across its old wall line): the cell nearest p when the footprint fits the room
-- there, else the nearest of the per-rect clamped cells (each fits inside its own rect).
local function freeCell(
	zone: ZoneDef,
	room: RoomRect,
	p: Vec2,
	footprint: Vec2,
	rot: number
): (number, number, number, string?)
	local sx, sz = Grid.snap(p)
	local at = Grid.cellCenter(sx, sz)
	local inRoom = Grid.roomAt(zone, at)
	if
		inRoom ~= nil
		and inRoom.id == room.id
		and Grid.inBounds(Grid.corners(at, footprint, rot), zone, room.outdoor)
	then
		return sx, sz, rot, nil
	end
	local bx, bz = rectCell(zone, room, p, footprint, rot)
	local bestD = math.huge
	for _, r in zone.rooms do
		if r.id == room.id then
			local cx, cz = rectCell(zone, r, p, footprint, rot)
			local cc = Grid.cellCenter(cx, cz)
			local d = (cc.x - p.x) ^ 2 + (cc.z - p.z) ^ 2
			if d < bestD then
				bestD, bx, bz = d, cx, cz
			end
		end
	end
	return bx, bz, rot, nil
end

-- Where a dragged ghost goes for the drag point p. Picks the room under p (or the nearest one),
-- and when p is within footprint.z / 2 + 0.35 m of a face of it snaps flush to the nearest face
-- and turns to its facing rot. Otherwise the centre is clamped so the rotated footprint stays
-- inside the room, snapped inward to the grid. Returns cellX, cellZ, rot and the wall id.
local function dragCore(
	zone: ZoneDef,
	p: Vec2,
	footprint: Vec2,
	rot: number,
	allowSnap: boolean,
	currentWall: string?,
	reach: number?,
	outdoor: ("only" | "also")?,
	mountOf: Grid.MountOf?
): (number, number, number, string?)
	local room = PlaceMath.pickRoom(zone, p, outdoor)
	if not room then
		local cx, cz = Grid.snap(p)
		return cx, cz, rot, nil
	end
	if allowSnap then
		local bestId: string? = nil
		local bx, bz, br = 0, 0, rot
		local bestScore = math.huge
		local curFound, cx0, cz0, cr0, curScore = false, 0, 0, rot, math.huge
		for _, w in zone.walls do
			local cx, cz, r, score = wallCandidate(zone, room, w.id, p, footprint, reach or SNAP_REACH)
			if cx and cz and r then
				local cand: Types.Placement =
					{ id = "drag", itemId = "drag", swatch = 1, cellX = cx, cellZ = cz, rot = r, wall = w.id }
				local reason = Grid.check(zone, fixedFootprint(footprint), {}, cand, nil, mountOf)
				if reason == "ok" and w.id == currentWall then
					curFound, cx0, cz0, cr0, curScore = true, cx, cz, r, score
				end
				if reason == "ok" and score < bestScore then
					bestId, bx, bz, br, bestScore = w.id, cx, cz, r, score
				end
			end
		end
		-- hysteresis: keep the current wall unless another face is closer by more than 0.1 m
		if curFound and bestId ~= currentWall and curScore <= bestScore + 0.1 then
			bestId, bx, bz, br = currentWall, cx0, cz0, cr0
		end
		if bestId then
			return bx, bz, br, bestId
		end
	end
	return freeCell(zone, room, p, footprint, rot)
end

function PlaceMath.dragTarget(
	zone: ZoneDef,
	p: Vec2,
	footprint: Vec2,
	rot: number,
	allowSnap: boolean,
	currentWall: string?,
	outdoor: ("only" | "also")?,
	mountOf: Grid.MountOf?
): (number, number, number, string?)
	local cx, cz, r, w = dragCore(zone, p, footprint, rot, allowSnap, currentWall, nil, outdoor, mountOf)
	if not allowSnap and w == nil then
		-- a free result may not stand with its front against a wall face: snap as if allowed
		local room = Grid.roomAt(zone, Grid.cellCenter(cx, cz))
		if room and frontAgainstWall(zone, room, Grid.cellCenter(cx, cz), footprint, r) then
			local sx, sz, sr, sw = dragCore(zone, p, footprint, rot, true, currentWall, nil, outdoor, mountOf)
			if sw ~= nil then
				return sx, sz, sr, sw
			end
		end
	end
	return cx, cz, r, w
end

-- Where a ceiling item goes for the point p (the ray's hit on the ceiling plane, or its floor
-- projection): the room PlaceMath.pickRoom gives for p (the room under p, else the nearest one),
-- then the cell nearest p where the footprint grown by `clearance` on every side stays inside
-- that room (Grid.check's wall distance). Returns cellX and cellZ, or nil for a NaN or infinite
-- p, no room, or a room too small for the grown footprint.
function PlaceMath.ceilingTarget(
	zone: ZoneDef,
	p: Vec2,
	footprint: Vec2,
	rot: number,
	clearance: number,
	outdoor: ("only" | "also")?
): (number?, number?)
	if p.x ~= p.x or p.z ~= p.z or math.abs(p.x) == math.huge or math.abs(p.z) == math.huge then
		return nil, nil
	end
	local room = PlaceMath.pickRoom(zone, p, outdoor)
	if not room then
		return nil, nil
	end
	local grown = { x = footprint.x + clearance * 2, z = footprint.z + clearance * 2 }
	local cx, cz = freeCell(zone, room, p, grown, rot)
	local cand = Grid.cellCenter(cx, cz)
	if not Grid.inBounds(Grid.corners(cand, grown, rot), zone, room.outdoor) then
		return nil, nil
	end
	return cx, cz
end

local WALL_ITEM_REACH = 3

-- A window item (curtains) on an exterior wall: the grid point along the wall nearest the
-- centre of the closest window the item is wide enough for (Grid.WINDOW_MARGIN wider). The cell
-- across the wall and the room stay as they were; a wall without such a window leaves the cell alone.
local function snapToWindow(zone: ZoneDef, cx: number, cz: number, wallId: string, footprint: Vec2): (number, number)
	local wall: Types.Wall? = nil
	for _, w in zone.walls do
		if w.id == wallId and w.interior ~= true then
			wall = w
			break
		end
	end
	if wall == nil then
		return cx, cz
	end
	local dx, dz = wall.b.x - wall.a.x, wall.b.z - wall.a.z
	local len = math.sqrt(dx * dx + dz * dz)
	local here = Grid.cellCenter(cx, cz)
	local along = Grid.alongOf(wall, here)
	local best: Types.Opening? = nil
	for _, o in wall.openings or {} do
		if
			o.kind == "window"
			and footprint.x >= o.width + Grid.WINDOW_MARGIN - Grid.EPS
			and (best == nil or math.abs(o.along - along) < math.abs(best.along - along))
		then
			best = o
		end
	end
	if best == nil then
		return cx, cz
	end
	local px, pz = wall.a.x + dx / len * best.along, wall.a.z + dz / len * best.along
	local nx, nz = cx, cz
	if math.abs(dx) > math.abs(dz) then
		nx = math.floor(px / Units.GRID + 0.5)
	else
		nz = math.floor(pz / Units.GRID + 0.5)
	end
	local was, now = Grid.roomAt(zone, here), Grid.roomAt(zone, Grid.cellCenter(nx, nz))
	if was == nil or now == nil or was.id ~= now.id then
		return cx, cz
	end
	return nx, nz
end

-- Where a wall-mounted item goes for the point p (the ray's hit on the wall, or its floor
-- projection): flush to the nearest wall face (within 3 m) of the room under p. Returns cellX,
-- cellZ, rot and the wall id, or nil when no face takes the item.
function PlaceMath.wallTarget(
	zone: ZoneDef,
	p: Vec2,
	footprint: Vec2,
	currentWall: string?,
	window: boolean?
): (number?, number?, number?, string?)
	local cx, cz, r, w = dragCore(zone, p, footprint, 0, true, currentWall, WALL_ITEM_REACH)
	if w == nil then
		return nil, nil, nil, nil
	end
	if window == true and cx ~= nil and cz ~= nil then
		cx, cz = snapToWindow(zone, cx, cz, w, footprint)
	end
	return cx, cz, r, w
end

local DOORWAY_REACH = 1.5

-- The open doorway a door item goes in for the point p: the nearest one (within 1.5 m) whose width
-- fits the slab (Grid.DOOR_CASING each side). Returns cellX, cellZ, rot and the door id, or nil.
-- rot keeps its hinge side and swing when it is legal for the doorway's run (0 or 12 along x, 6 or
-- 18 along z) and otherwise takes the run's first legal value.
function PlaceMath.doorwayTarget(
	zone: ZoneDef,
	p: Vec2,
	footprint: Vec2,
	rot: number
): (number?, number?, number?, string?)
	local best: Types.Doorway? = nil
	local bestD = DOORWAY_REACH
	for _, d in zone.doorways or {} do
		if math.abs(d.width - 2 * Grid.DOOR_CASING - footprint.x) < 1e-4 then
			local dist = math.sqrt((d.center.x - p.x) ^ 2 + (d.center.z - p.z) ^ 2)
			if dist < bestD or (dist == bestD and best ~= nil and d.id < best.id) then
				best, bestD = d, dist
			end
		end
	end
	if best == nil then
		return nil, nil, nil, nil
	end
	local base = if best.horizontal then 0 else 6
	local r = if rot == base or rot == base + 12 then rot else base
	local cx, cz = Grid.snap(best.center)
	return cx, cz, r, best.id
end

-- Where a door picked from the drawer starts: the doorway nearest to p that is in scope (it
-- borders a scope room), holds no door yet and takes the slab's width, however far away it is.
-- Same return as doorwayTarget; nil when no doorway is free. `ignoreId` is a door being moved.
function PlaceMath.freeDoorwayTarget(
	zone: ZoneDef,
	placements: { Types.Placement },
	p: Vec2,
	footprint: Vec2,
	rot: number,
	ignoreId: string?
): (number?, number?, number?, string?)
	local taken: { [string]: boolean } = {}
	for _, o in placements do
		if o.wall ~= nil and o.id ~= ignoreId then
			taken[o.wall] = true
		end
	end
	local best: Types.Doorway? = nil
	local bestD = math.huge
	for _, d in zone.doorways or {} do
		if math.abs(d.width - 2 * Grid.DOOR_CASING - footprint.x) < 1e-4 and not taken[d.id] then
			local inScope = false
			for _, roomId in d.rooms do
				inScope = inScope or Scope.hasRoom(zone, roomId)
			end
			if inScope then
				local dist = math.sqrt((d.center.x - p.x) ^ 2 + (d.center.z - p.z) ^ 2)
				if dist < bestD or (dist == bestD and best ~= nil and d.id < best.id) then
					best, bestD = d, dist
				end
			end
		end
	end
	if best == nil then
		return nil, nil, nil, nil
	end
	local base = if best.horizontal then 0 else 6
	local r = if rot == base or rot == base + 12 then rot else base
	local cx, cz = Grid.snap(best.center)
	return cx, cz, r, best.id
end

local SURFACE_REACH = 0.3

-- The surface a decor piece goes on for the point p: the placed floor or wall item with a top
-- nearest to p (within 0.3 m of its top rect), with the decor's centre clamped so the piece fits
-- inside the top and snapped to the nearest free cell around that spot. Returns cellX, cellZ and
-- the host id, or nil when no top is near. `decor` carries the item id and rot; ignoreId is the
-- piece being moved. The cell may still be blocked (decor on decor); the caller checks it.
function PlaceMath.surfaceTarget(
	zone: ZoneDef,
	footprintOf: (itemId: string) -> Vec2?,
	mountOf: Grid.MountOf,
	placements: { Types.Placement },
	decor: Types.Placement,
	p: Vec2
): (number?, number?, string?)
	local dfp = footprintOf(decor.itemId)
	if not dfp then
		return nil, nil, nil
	end
	local host: Types.Placement? = nil
	local hostCentre: Vec2? = nil
	local hostTop: Types.TopRect? = nil
	local bestDist = SURFACE_REACH
	for _, h in placements do
		local info = mountOf(h.itemId)
		local fp = footprintOf(h.itemId)
		local hostMount: Types.Mount? = if info then info.mount else nil
		if h.id ~= decor.id and info and fp and info.top and (hostMount == "floor" or hostMount == "wall") then
			local centre, top = Grid.topOf(zone, h, fp, info)
			if centre and top then
				local l = Grid.rotate({ x = p.x - centre.x, z = p.z - centre.z }, -h.rot)
				local dx, dz = math.max(math.abs(l.x) - top.sx / 2, 0), math.max(math.abs(l.z) - top.sz / 2, 0)
				local d = math.sqrt(dx * dx + dz * dz)
				if d <= bestDist then
					host, hostCentre, hostTop, bestDist = h, centre, top, d
				end
			end
		end
	end
	local hc, ht = hostCentre, hostTop
	if not (host and hc and ht) then
		return nil, nil, nil
	end
	local ang = Grid.angle(decor.rot - host.rot)
	local c, s = math.abs(math.cos(ang)), math.abs(math.sin(ang))
	local ex = c * dfp.x / 2 + s * dfp.z / 2
	local ez = s * dfp.x / 2 + c * dfp.z / 2
	local l = Grid.rotate({ x = p.x - hc.x, z = p.z - hc.z }, -host.rot)
	local lx = math.clamp(l.x, -math.max(ht.sx / 2 - ex, 0), math.max(ht.sx / 2 - ex, 0))
	local lz = math.clamp(l.z, -math.max(ht.sz / 2 - ez, 0), math.max(ht.sz / 2 - ez, 0))
	local o = Grid.rotate({ x = lx, z = lz }, host.rot)
	local ideal = { x = hc.x + o.x, z = hc.z + o.z }
	local bx, bz = Grid.snap(ideal)
	local best: { x: number, z: number }? = nil
	local bestScore = math.huge
	for dx = -1, 1 do
		for dz = -1, 1 do
			local cc = Grid.cellCenter(bx + dx, bz + dz)
			local score = (cc.x - ideal.x) ^ 2 + (cc.z - ideal.z) ^ 2
			if score < bestScore then
				local cand: Types.Placement = {
					id = decor.id,
					itemId = decor.itemId,
					swatch = decor.swatch,
					cellX = bx + dx,
					cellZ = bz + dz,
					rot = decor.rot,
					surface = host.id,
				}
				if (Grid.check(zone, footprintOf, placements, cand, decor.id, mountOf)) == "ok" then
					best, bestScore = { x = bx + dx, z = bz + dz }, score
				end
			end
		end
	end
	if best then
		return best.x, best.z, host.id
	end
	return bx, bz, host.id
end

local MAX_STEP_CELLS = 3

-- Rotates a placement by `delta` rot steps (default 6, 90 degrees). A wall-snapped one clears `wall`, turns about its derived
-- centre, and if the turned box fails Grid.check steps the cell away from the old wall (opposite
-- the face normal) up to 3 cells. Returns the new placement, or nil when nothing passes.
function PlaceMath.rotateOffWall(
	zone: ZoneDef,
	footprintOf: (itemId: string) -> Vec2?,
	placements: { Types.Placement },
	p: Types.Placement,
	delta: number?
): Types.Placement?
	local fp = footprintOf(p.itemId)
	if not fp then
		return nil
	end
	local cx, cz = p.cellX, p.cellZ
	local sx, sz = 0, 0
	if p.wall ~= nil then
		local ctr = Grid.center(p, fp, zone)
		if not ctr then
			return nil
		end
		cx, cz = Grid.snap(ctr)
		local room = Grid.roomAt(zone, ctr)
		local w = Grid.wallFor(zone, p)
		local _, _, n = Grid.wallFace(zone, if w then w.id else p.wall, if room then room.id else "")
		if n then
			sx, sz = -n.x, -n.z
		end
	end
	local rot = PlaceMath.stepRot(p.rot, delta or 6)
	for k = 0, if p.wall ~= nil then MAX_STEP_CELLS else 0 do
		local cand: Types.Placement = {
			id = p.id,
			itemId = p.itemId,
			swatch = p.swatch,
			cellX = cx + sx * k,
			cellZ = cz + sz * k,
			rot = rot,
			wall = nil,
			surface = p.surface,
		}
		-- the same mount rules the server applies, so the button allows what the server allows
		if (Grid.check(zone, footprintOf, placements, cand, p.id, Recipe.mountInfo)) == "ok" then
			return cand
		end
	end
	return nil
end

local FRONT_CLEAR = 0.45
local MAX_FREE_STEPS = 6

-- Rotates an unsnapped placement about its cell centre by `delta`. When the turned item's front
-- edge (local -Z) is parallel to, facing and within 0.1 m of a wall face of its room, the cell
-- steps away from that face (opposite its normal) until the front gap is at least 0.45 m, up to 6
-- cells, keeping the box inside the room. If no step fits, returns the plain in-place rotation.
function PlaceMath.rotateFree(
	zone: ZoneDef,
	p: Types.Placement,
	footprint: Vec2,
	delta: number,
	mountOf: Grid.MountOf?
): Types.Placement
	local rot = PlaceMath.stepRot(p.rot, delta)
	local plain: Types.Placement = {
		id = p.id,
		itemId = p.itemId,
		swatch = p.swatch,
		cellX = p.cellX,
		cellZ = p.cellZ,
		rot = rot,
		wall = nil,
	}
	local ctr = Grid.cellCenter(p.cellX, p.cellZ)
	local room = Grid.roomAt(zone, ctr)
	if not room then
		return plain
	end
	local fpOf = fixedFootprint(footprint)
	local a, n = frontAgainstWall(zone, room, ctr, footprint, rot)
	if a and n then
		local gap = a.x * n.x + a.z * n.z - (ctr.x * n.x + ctr.z * n.z) - footprint.z / 2
		for k = 1, MAX_FREE_STEPS do
			if gap + k * Units.GRID >= FRONT_CLEAR then
				local cand: Types.Placement = {
					id = p.id,
					itemId = p.itemId,
					swatch = p.swatch,
					cellX = p.cellX - math.floor(n.x * k + 0.5),
					cellZ = p.cellZ - math.floor(n.z * k + 0.5),
					rot = rot,
					wall = nil,
				}
				if (Grid.check(zone, fpOf, {}, cand, nil, mountOf)) == "ok" then
					return cand
				end
			end
		end
	end
	return plain
end

return PlaceMath
