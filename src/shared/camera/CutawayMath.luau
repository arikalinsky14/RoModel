--!strict
-- Pure wall cutaway math. A wall is cut when its outward normal faces the eye:
-- dot(normal, eye - wallMidpoint) > 0. Exterior walls use their stored normal. Interior walls
-- follow decision F13: with a focused room (the room holding the camera focus) the normal is
-- oriented away from that room's centre first, so a wall behind the focused room stands and one in
-- front of it is cut. With no focused room every interior wall is cut (F12). Mid points, normals
-- and the eye must share one space (world or room-local, the caller picks). No Roblox globals, so
-- Lune tests cover it.

export type RoomRect = { id: string, min: { x: number, z: number }, size: { x: number, z: number } }

export type WallInfo = {
	id: string,
	midX: number,
	midZ: number,
	normalX: number,
	normalZ: number,
	interior: boolean?,
	borders: { string }?, -- ids of the rooms this wall borders, from CutawayMath.borders at scan
	rooms: { string }?, -- ids of the rooms its faces look into (a free standing wall has one)
}

export type Range = { lo: number, hi: number }

export type Focus = { id: string, cx: number, cz: number }

local CutawayMath = {}

-- A wall borders a room when its midpoint is within this of the room's rect edge.
CutawayMath.BORDER_TOLERANCE = 0.3
-- The focus must be this far inside a room (from its nearest edge) to switch to it.
CutawayMath.SWITCH_DEPTH = 0.75

local function finite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

-- Ids of the rooms whose rect edge the point lies on (within BORDER_TOLERANCE, inside the edge's
-- span). Compute once per wall at scan.
function CutawayMath.borders(rooms: { RoomRect }, midX: number, midZ: number): { string }
	local out: { string } = {}
	if not (finite(midX) and finite(midZ)) then
		return out
	end
	local tol = CutawayMath.BORDER_TOLERANCE
	for _, r in rooms do
		local x0, z0 = r.min.x, r.min.z
		local x1, z1 = x0 + r.size.x, z0 + r.size.z
		local inX = midX >= x0 - tol and midX <= x1 + tol
		local inZ = midZ >= z0 - tol and midZ <= z1 + tol
		local onVertical = (math.abs(midX - x0) <= tol or math.abs(midX - x1) <= tol) and midZ >= z0 and midZ <= z1
		local onHorizontal = (math.abs(midZ - z0) <= tol or math.abs(midZ - z1) <= tol) and midX >= x0 and midX <= x1
		if inX and inZ and (onVertical or onHorizontal) then
			table.insert(out, r.id)
		end
	end
	return out
end

-- Depth of a point inside a rect: distance to the nearest edge, negative outside.
local function depth(r: RoomRect, x: number, z: number): number
	return math.min(x - r.min.x, r.min.x + r.size.x - x, z - r.min.z, r.min.z + r.size.z - z)
end

-- The focused room id, or nil when the focus is outside every room. The room holding the focus wins
-- when it is the previous room or the focus is at least SWITCH_DEPTH inside it. Otherwise the
-- previous room is kept while the focus is within SWITCH_DEPTH plus BORDER_TOLERANCE of it (the
-- doorway gap and the first stretch of the next room). A non-finite focus keeps the previous room.
function CutawayMath.focusedRoom(rooms: { RoomRect }, fx: number, fz: number, previousId: string?): string?
	if not (finite(fx) and finite(fz)) then
		return previousId
	end
	local holding: RoomRect? = nil
	local previous: RoomRect? = nil
	for _, r in rooms do
		if holding == nil and depth(r, fx, fz) >= 0 then
			holding = r
		end
		-- a merged or L shaped room is several rects with one id: the nearest one counts
		if r.id == previousId and (previous == nil or depth(r, fx, fz) > depth(previous, fx, fz)) then
			previous = r
		end
	end
	if holding ~= nil and (holding.id == previousId or depth(holding, fx, fz) >= CutawayMath.SWITCH_DEPTH) then
		return holding.id
	end
	if previous ~= nil and depth(previous, fx, fz) >= -(CutawayMath.SWITCH_DEPTH + CutawayMath.BORDER_TOLERANCE) then
		return previous.id
	end
	return if holding ~= nil then holding.id else nil
end

-- The Focus (id and centre) for a room id, or nil when the id is nil or unknown. A room made of
-- several rects (a merged or L shaped room) has the area weighted centre of its rects.
function CutawayMath.focusOf(rooms: { RoomRect }, id: string?): Focus?
	if id == nil then
		return nil
	end
	local sumA, sumX, sumZ = 0, 0, 0
	for _, r in rooms do
		if r.id == id then
			local a = r.size.x * r.size.z
			sumA += a
			sumX += (r.min.x + r.size.x / 2) * a
			sumZ += (r.min.z + r.size.z / 2) * a
		end
	end
	if sumA <= 0 then
		return nil
	end
	return { id = id, cx = sumX / sumA, cz = sumZ / sumA }
end

-- True when the list holds the room id and nothing else.
function CutawayMath.onlyRoom(rooms: { string }?, id: string): boolean
	if rooms == nil or #rooms == 0 then
		return false
	end
	for _, r in rooms do
		if r ~= id then
			return false
		end
	end
	return true
end

-- Returns an entry for every wall id: true when the wall is cut. A wall with non-finite numbers is
-- never cut; a non-finite eye cuts no exterior wall. Interior walls: always cut without a focus (or
-- with a non-finite one); with a focus they use the eye test on the normal oriented away from the
-- focused room's centre (a bordering wall is that room's own wall, any other wall is behind or in
-- front of it by the same rule). An interior wall that only the focused room looks into (a free
-- standing wall inside it, or one with a gap at its end) is never cut: it is part of the room being
-- worked on, not a wall in front of it.
function CutawayMath.cutSet(walls: { WallInfo }, eyeX: number, eyeZ: number, focus: Focus?): { [string]: boolean }
	local out: { [string]: boolean } = {}
	local eyeOk = finite(eyeX) and finite(eyeZ)
	local f = focus
	if f ~= nil and not (finite(f.cx) and finite(f.cz)) then
		f = nil
	end
	for _, w in walls do
		local cut = false
		if finite(w.midX) and finite(w.midZ) and finite(w.normalX) and finite(w.normalZ) then
			local nx, nz = w.normalX, w.normalZ
			if w.interior and f == nil then
				cut = true
			elseif w.interior and f ~= nil and CutawayMath.onlyRoom(w.rooms, f.id) then
				cut = false
			elseif eyeOk then
				if w.interior and f ~= nil then
					if nx * (w.midX - f.cx) + nz * (w.midZ - f.cz) < 0 then
						nx, nz = -nx, -nz
					end
				end
				cut = nx * (eyeX - w.midX) + nz * (eyeZ - w.midZ) > 0
			end
		end
		out[w.id] = cut
	end
	return out
end

-- The stretches along one axis (x when alongX, else z) that the rects of room `id` cover, for
-- cutting only the part of a long run that lies in front of that room. Nil when id is nil or no
-- rect carries it, which means "the whole run". A merged or L shaped room gives one range per rect.
function CutawayMath.rangesOf(rooms: { RoomRect }, id: string?, alongX: boolean): { Range }?
	if id == nil then
		return nil
	end
	local out: { Range } = {}
	for _, r in rooms do
		if r.id == id then
			local lo = if alongX then r.min.x else r.min.z
			local size = if alongX then r.size.x else r.size.z
			table.insert(out, { lo = lo, hi = lo + size })
		end
	end
	if #out == 0 then
		return nil
	end
	return out
end

-- True when position u along the run lies in one of the ranges (nil ranges: everywhere).
function CutawayMath.inRanges(u: number, ranges: { Range }?): boolean
	if ranges == nil then
		return true
	end
	if not finite(u) then
		return false
	end
	for _, r in ranges do
		if u >= r.lo - 1e-6 and u <= r.hi + 1e-6 then
			return true
		end
	end
	return false
end

-- Which spans of a run are cut: each span (a piece of the run between openings or room boundaries,
-- by its centre) is cut when the run itself is cut and the span lies in front of the focused room.
function CutawayMath.cutSpans(spans: { Range }, runCut: boolean, ranges: { Range }?): { boolean }
	local out: { boolean } = {}
	for i, sp in spans do
		out[i] = runCut and CutawayMath.inRanges((sp.lo + sp.hi) / 2, ranges)
	end
	return out
end

return CutawayMath
