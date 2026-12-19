--!strict
-- The eye level walk through one house for the showcase (phase 6 decisions 7 and 8). Pure: no
-- Roblox globals, no randomness beyond the seed.
--
-- build(geo, scopeRooms, seed, opts) plans a route over the cell map of the (edited) house: it
-- enters through a doorway into the scope, visits every scope room in a seeded order and passes
-- each doorway through its centre. Every room is walked to its deep side (far from the doorway
-- used), the first one from there, and the walk ends at the last one looking back across it (at the
-- focus point when that lies in the room). The route keeps at least
-- CLEARANCE metres from walls and from item footprints where the room allows (it takes the
-- clearest line when it does not), is smoothed with centripetal Catmull-Rom and never leaves
-- floor or doorway cells. The same (geo, rooms, seed, opts) always gives the same path, so every
-- viewer sees one walk. The path is a plain polyline of samples with arc length; `at` plays it in
-- any duration (time scaling). Camera height is the caller's business (1.6 m).

local Types = require("../Types")
local Units = require("../Units")
local CellMap = require("../house/CellMap")
local RoomGraph = require("../house/RoomGraph")

local GRID = Units.GRID
local FLOOR, DOOR = CellMap.FLOOR, CellMap.DOOR

local TourPath = {}

TourPath.CLEARANCE = 0.35
TourPath.STEP = 0.1 -- metres between samples
TourPath.APPROACH = 0.3 -- extra metres past a doorway before turning
TourPath.CRUISE = 0.7 -- metres per second the walk aims for
TourPath.MAX_SPEED = 1.2 -- the fastest cruise a long route may get
TourPath.MIN_SPEED = 0.35 -- the slowest a short route is stretched to fill its slot
TourPath.LOOK_RATE = math.rad(20) -- radians per second of the look-around after a short route ends
local LOOK_AHEAD = 0.8
local FACE_BLEND = 1.5 -- metres before the end where the view turns back across the room
local DEEP = 0.85 -- a deep point lies at least this share of the room's farthest reach from the doorway
local NEAR_SHARE = 0.4 -- a one room walk starts within this share of that reach from its doorway
local RADIUS = 6 -- cells searched for the nearest wall
local SOFT_COST = 30 -- cost factor for cells inside an item footprint
local STAND_CAP = 0.9 -- clearance beyond this does not make a stand point better
local EASE = 0.08 -- fraction of the walk time spent speeding up, and again slowing down
local TURN_IN = 1.6 -- metres over which the view turns from the seeded start facing to the route heading
local GLANCE_WIDTH = 1.4 -- metres over which a mid-route glance (a turn of the head, maybe up) swells and fades
local GLANCE_UP = math.rad(32) -- how far a glance up at the ceiling tilts the view

export type Rect = { x0: number, z0: number, x1: number, z1: number } -- metres, item footprints
export type Options = {
	focus: Types.Vec2?, -- metres: the spot the walk ends facing when it is in the last room
	obstacles: { Rect }?,
	eagerClear: boolean?, -- tests: compute every cell's clearance up front (same paths, slower)
	maxLength: number?, -- metres: a longer route is rebuilt with fewer rooms (the focus room stays)
	minLength: number?, -- metres: a shorter route lingers, walking back through its rooms by other lines
	viewIndex: number?, -- the slot's place in the tour (same on every client): spreads the start facings; default from the seed
	required: { string }?, -- rooms the length cap never drops (the deck after it changed): others go first
	hardMax: number?, -- metres: rooms are only dropped past this (the camera walks faster before it walks less deep)
	tick: (() -> ())?, -- called often while building (never changes the result): a caller may yield here to spread the work over frames
}
-- x, z metres; dx, dz the unit look direction; s metres walked; pitch radians up (0 level)
export type Sample = { x: number, z: number, dx: number, dz: number, s: number, pitch: number }
export type Path = {
	samples: { Sample },
	waypoints: { Types.Vec2 },
	length: number,
	rooms: { string }, -- scope rooms in visiting order
	doors: { string }, -- doorway ids passed, in order
	gates: { Types.Doorway }, -- the doorways onto an outdoor room the walk passes (the sliding door)
	skipped: { string }, -- scope rooms no route reaches
	turn: number, -- 1 or -1 (seeded): which way the look-around at the route's end turns
}

type Grid = {
	w: number,
	h: number,
	pass: { boolean },
	soft: { boolean },
	clear: { number },
	tick: () -> (),
	map: CellMap.Map,
	graph: RoomGraph.Graph,
}

local function hashSeed(seed: number | string): number
	if type(seed) == "number" then
		if seed ~= seed or math.abs(seed) == math.huge then
			return 0 -- NaN or infinite seeds fall back to 0
		end
		return math.floor(math.abs(seed)) % 2147483647
	end
	local h = 5381
	for i = 1, #seed do
		h = (h * 33 + string.byte(seed, i)) % 2147483647
	end
	return h
end

local function rng(seed: number | string): () -> number
	local state = hashSeed(seed) % 2147483647
	if state == 0 then
		state = 1
	end
	return function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

local function idxOf(g: Grid, cx: number, cz: number): number
	return cz * g.w + cx + 1
end

local function cellAt(x: number, z: number): (number, number)
	return math.floor(x / GRID), math.floor(z / GRID)
end

local function passableAt(g: Grid, x: number, z: number): boolean
	local cx, cz = cellAt(x, z)
	if cx < 0 or cz < 0 or cx >= g.w or cz >= g.h then
		return false
	end
	return g.pass[idxOf(g, cx, cz)]
end

-- Clearance of passable cell (cx, cz) in metres, worked out on first use and kept: only cells
-- near the walk are ever asked, so a big house costs no more than the rooms the route touches.
local function clearOfCell(g: Grid, cx: number, cz: number): number
	local i = cz * g.w + cx + 1
	local known = g.clear[i]
	if known >= 0 then
		return known
	end
	local w, h = g.w, g.h
	local value = 0
	if g.pass[i] then
		local best = 0.8
		for dz = -RADIUS, RADIUS do
			for dx = -RADIUS, RADIUS do
				local nx, nz = cx + dx, cz + dz
				local blocked
				if nx < 0 or nz < 0 or nx >= w or nz >= h then
					blocked = true
				else
					local j = nz * w + nx + 1
					blocked = not g.pass[j] or g.soft[j]
				end
				if blocked then
					local d = math.sqrt(dx * dx + dz * dz) * GRID - GRID * 0.5
					if d < best then
						best = d
					end
				end
			end
		end
		value = if g.soft[i] then 0 else math.max(best, 0)
	end
	g.clear[i] = value
	return value
end

local function clearIdx(g: Grid, i: number): number
	return clearOfCell(g, (i - 1) % g.w, (i - 1) // g.w)
end

local function clearAt(g: Grid, x: number, z: number): number
	local cx, cz = cellAt(x, z)
	if cx < 0 or cz < 0 or cx >= g.w or cz >= g.h then
		return 0
	end
	return clearOfCell(g, cx, cz)
end

local function softAt(g: Grid, x: number, z: number): boolean
	local cx, cz = cellAt(x, z)
	if cx < 0 or cz < 0 or cx >= g.w or cz >= g.h then
		return false
	end
	return g.soft[idxOf(g, cx, cz)]
end

local function noTick() end

-- The sliding door (and any exterior door) that opens onto an outdoor room, as a doorway between the
-- indoor room it leaves and the outdoor room (phase 7). Pure geometry from the exterior walls.
local function outdoorDoors(
	geo: { zone: Types.ZoneDef, graph: RoomGraph.Graph, exterior: { [string]: Types.Wall } }
): { Types.Doorway }
	local out: { Types.Doorway } = {}
	for _, w in geo.exterior do
		for i, o in w.openings or {} do
			if o.kind == "door" then
				local dx, dz = w.b.x - w.a.x, w.b.z - w.a.z
				local len = math.sqrt(dx * dx + dz * dz)
				if len > 1e-6 then
					local cx, cz = w.a.x + dx / len * o.along, w.a.z + dz / len * o.along
					local outX, outZ = cellAt(cx + w.normal.x * 0.2, cz + w.normal.z * 0.2)
					local inX, inZ = cellAt(cx - w.normal.x * 0.2, cz - w.normal.z * 0.2)
					local outRoom = RoomGraph.roomAt(geo.graph, outX, outZ)
					local inRoom = RoomGraph.roomAt(geo.graph, inX, inZ)
					local info: Types.RoomInfo? = nil
					for _, room in geo.graph.rooms do
						if room.id == outRoom then
							info = room
						end
					end
					if info ~= nil and info.outdoor == true and inRoom ~= nil then
						table.insert(out, {
							id = w.id .. "#" .. i,
							center = { x = cx, z = cz },
							horizontal = w.normal.x == 0,
							width = o.width,
							rooms = { inRoom, outRoom :: string },
							run = w.id,
						})
					end
				end
			end
		end
	end
	return out
end

-- The grid covers the cell map and, below it, the outdoor rooms (the deck). The first outdoor row
-- along the house is the wall line: it is passable only across a doorway onto the room.
local function makeGrid(
	graph: RoomGraph.Graph,
	obstacles: { Rect }?,
	eager: boolean?,
	tick: () -> (),
	gates: { Types.Doorway }
): Grid
	local map = graph.map
	local w, mapH = map.w, map.h
	local h = mapH
	for _, room in graph.rooms do
		if room.outdoor == true and #gates > 0 then
			for _, r in room.rects do
				h = math.max(h, r.z1 + 1)
			end
		end
	end
	local pass: { boolean } = table.create(w * h, false)
	local soft: { boolean } = table.create(w * h, false)
	for i = 1, w * mapH do
		local k = map.kinds[i]
		pass[i] = k == FLOOR or k == DOOR
		if i % 4096 == 0 then
			tick()
		end
	end
	for _, room in graph.rooms do
		if room.outdoor == true then
			for _, r in room.rects do
				for cz = r.z0, r.z1 do
					for cx = r.x0, r.x1 do
						local open = cz > mapH
						if cz == mapH then
							local x, z = (cx + 0.5) * GRID, (cz + 0.5) * GRID
							for _, dw in gates do
								local across = if dw.horizontal
									then math.abs(x - dw.center.x)
									else math.abs(z - dw.center.z)
								local along = if dw.horizontal
									then math.abs(z - dw.center.z)
									else math.abs(x - dw.center.x)
								if across <= dw.width / 2 and along <= GRID then
									open = true
								end
							end
						end
						if open and cz < h and cx >= 0 and cx < w then
							pass[cz * w + cx + 1] = true
						end
					end
				end
			end
		end
	end
	if obstacles ~= nil then
		for _, r in obstacles do
			local x0, z0 = cellAt(math.min(r.x0, r.x1), math.min(r.z0, r.z1))
			local x1, z1 = cellAt(math.max(r.x0, r.x1), math.max(r.z0, r.z1))
			for cz = math.max(z0, 0), math.min(z1, h - 1) do
				for cx = math.max(x0, 0), math.min(x1, w - 1) do
					soft[cz * w + cx + 1] = true
				end
			end
		end
	end
	local clear: { number } = table.create(w * h, -1) -- -1: not worked out yet
	local g: Grid = { w = w, h = h, pass = pass, soft = soft, clear = clear, tick = tick, map = map, graph = graph }
	if eager then
		for cz = 0, h - 1 do
			for cx = 0, w - 1 do
				clearOfCell(g, cx, cz)
			end
		end
	end
	return g
end

-- Binary min heap of { key, idx }.
local function heapPush(heap: { { number } }, key: number, idx: number)
	table.insert(heap, { key, idx })
	local i = #heap
	while i > 1 do
		local p = i // 2
		local a, b = heap[i], heap[p]
		if a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]) then
			heap[i], heap[p] = b, a
			i = p
		else
			break
		end
	end
end

local function heapPop(heap: { { number } }): { number }
	local top = heap[1]
	local last = table.remove(heap) :: { number }
	local n = #heap
	if n > 0 then
		heap[1] = last
		local i = 1
		while true do
			local l, r = i * 2, i * 2 + 1
			local m = i
			if l <= n and (heap[l][1] < heap[m][1] or (heap[l][1] == heap[m][1] and heap[l][2] < heap[m][2])) then
				m = l
			end
			if r <= n and (heap[r][1] < heap[m][1] or (heap[r][1] == heap[m][1] and heap[r][2] < heap[m][2])) then
				m = r
			end
			if m == i then
				break
			end
			heap[i], heap[m] = heap[m], heap[i]
			i = m
		end
	end
	return top
end

local function stepCost(g: Grid, i: number, len: number): number
	local c = clearIdx(g, i)
	local factor = 1
	if c < TourPath.CLEARANCE then
		factor += 12 * (TourPath.CLEARANCE - c) / TourPath.CLEARANCE
	end
	if g.soft[i] then
		factor *= SOFT_COST
	end
	return len * factor
end

-- Cheapest 8 connected cell route between two cells, as cell centres in metres. nil when none.
local function route(g: Grid, ax: number, az: number, bx: number, bz: number): { Types.Vec2 }?
	local start, goal = idxOf(g, ax, az), idxOf(g, bx, bz)
	if not g.pass[start] or not g.pass[goal] then
		return nil
	end
	local dist: { [number]: number } = { [start] = 0 }
	local from: { [number]: number } = {}
	local done: { [number]: boolean } = {}
	local heap: { { number } } = {}
	heapPush(heap, 0, start)
	local pops = 0
	while #heap > 0 do
		pops += 1
		if pops % 256 == 0 then
			g.tick()
		end
		local top = heapPop(heap)
		local cur = top[2]
		if not done[cur] then
			done[cur] = true
			if cur == goal then
				break
			end
			local cx = (cur - 1) % g.w
			local cz = (cur - 1) // g.w
			for dz = -1, 1 do
				for dx = -1, 1 do
					if dx ~= 0 or dz ~= 0 then
						local nx, nz = cx + dx, cz + dz
						if nx >= 0 and nz >= 0 and nx < g.w and nz < g.h then
							local j = idxOf(g, nx, nz)
							local ok = g.pass[j]
							if ok and dx ~= 0 and dz ~= 0 then
								ok = g.pass[idxOf(g, cx + dx, cz)] and g.pass[idxOf(g, cx, cz + dz)]
							end
							if ok and not done[j] then
								local len = if dx ~= 0 and dz ~= 0 then 1.4142 else 1
								local nd = (dist[cur] :: number) + stepCost(g, j, len)
								local old = dist[j]
								if old == nil or nd < old - 1e-9 then
									dist[j] = nd
									from[j] = cur
									heapPush(heap, nd, j)
								end
							end
						end
					end
				end
			end
		end
	end
	if not done[goal] then
		return nil
	end
	local cells: { Types.Vec2 } = {}
	local cur: number? = goal
	while cur ~= nil do
		local cx = (cur - 1) % g.w
		local cz = (cur - 1) // g.w
		table.insert(cells, 1, { x = (cx + 0.5) * GRID, z = (cz + 0.5) * GRID })
		cur = from[cur]
	end
	return cells
end

-- Whether the straight chord a to b stays on passable cells with at least `need` clearance.
local function chordOk(g: Grid, a: Types.Vec2, b: Types.Vec2, need: number): boolean
	local dx, dz = b.x - a.x, b.z - a.z
	local len = math.sqrt(dx * dx + dz * dz)
	local n = math.max(1, math.ceil(len / (GRID * 0.5)))
	-- an item cell on the chord only passes when the chord starts or ends on one
	local softOk = softAt(g, a.x, a.z) or softAt(g, b.x, b.z)
	for k = 0, n do
		local t = k / n
		local x, z = a.x + dx * t, a.z + dz * t
		if not passableAt(g, x, z) or clearAt(g, x, z) < need then
			return false
		end
		if not softOk and softAt(g, x, z) then
			return false
		end
	end
	return true
end

-- Drops cell centres a straight chord can replace without losing clearance the route had.
local function simplify(g: Grid, cells: { Types.Vec2 }): { Types.Vec2 }
	if #cells <= 2 then
		return cells
	end
	local out: { Types.Vec2 } = { cells[1] }
	local i = 1
	while i < #cells do
		local j = #cells
		while j > i + 1 do
			local need = TourPath.CLEARANCE
			for k = i, j do
				need = math.min(need, clearAt(g, cells[k].x, cells[k].z))
			end
			if chordOk(g, cells[i], cells[j], math.max(need - 1e-6, 0)) then
				break
			end
			j -= 1
		end
		table.insert(out, cells[j])
		i = j
	end
	return out
end

local function dist2(a: Types.Vec2, b: Types.Vec2): number
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

-- Appends the route from `from` to `to` (both snapped to the nearest passable cell centre when
-- needed) onto waypoints. Returns false when no route exists.
local function legTo(g: Grid, wp: { Types.Vec2 }, to: Types.Vec2): boolean
	local from = wp[#wp]
	local ax, az = cellAt(from.x, from.z)
	local bx, bz = cellAt(to.x, to.z)
	local cells = route(g, ax, az, bx, bz)
	if cells == nil then
		return false
	end
	local simple = simplify(g, cells)
	for k = 2, #simple do
		table.insert(wp, simple[k])
	end
	if dist2(wp[#wp], to) > 1e-6 and passableAt(g, to.x, to.z) then
		table.insert(wp, to)
	end
	return true
end

-- The room's best standing spot: roomy, near its middle. Cells are scanned in a fixed order.
local function standPoint(g: Grid, room: Types.RoomInfo, near: Types.Vec2?, spread: Types.Vec2?): Types.Vec2
	local sx, sz, n = 0, 0, 0
	for _, r in room.rects do
		for cz = r.z0, r.z1 do
			for cx = r.x0, r.x1 do
				sx += cx + 0.5
				sz += cz + 0.5
				n += 1
			end
		end
	end
	local mx, mz = sx / math.max(n, 1) * GRID, sz / math.max(n, 1) * GRID
	if spread ~= nil then
		mx += spread.x
		mz += spread.z
	end
	local best: Types.Vec2 = { x = mx, z = mz }
	local bestScore = -math.huge
	for _, r in room.rects do
		for cz = r.z0, r.z1 do
			g.tick()
			for cx = r.x0, r.x1 do
				local i = idxOf(g, cx, cz)
				if g.pass[i] then
					local x, z = (cx + 0.5) * GRID, (cz + 0.5) * GRID
					local score = (if g.soft[i] then -1000 else 0)
						+ math.min(clearIdx(g, i), STAND_CAP) * 100
						- dist2({ x = x, z = z }, { x = mx, z = mz })
					if near ~= nil then
						score -= dist2({ x = x, z = z }, near) * 0.05
					end
					if score > bestScore + 1e-9 then
						bestScore = score
						best = { x = x, z = z }
					end
				end
			end
		end
	end
	return best
end

-- A seeded floor cell of the room picked by distance from `from` (the doorway used): on the deep
-- side (at least DEEP of the farthest reach), or with `near` close to the doorway, where a one room
-- walk starts. Cells keep CLEARANCE and stay off items where the room has such cells.
local function deepPoint(
	g: Grid,
	room: Types.RoomInfo,
	from: Types.Vec2,
	random: () -> number,
	near: boolean?
): Types.Vec2
	local cells: { Types.Vec2 } = {}
	local clears: { number } = {}
	local best = 0
	for _, r in room.rects do
		for cz = r.z0, r.z1 do
			g.tick()
			for cx = r.x0, r.x1 do
				local i = idxOf(g, cx, cz)
				if g.pass[i] and not g.soft[i] then
					local c = clearIdx(g, i)
					table.insert(cells, { x = (cx + 0.5) * GRID, z = (cz + 0.5) * GRID })
					table.insert(clears, c)
					best = math.max(best, c)
				end
			end
		end
	end
	if #cells == 0 then
		return standPoint(g, room, nil, nil)
	end
	local need = math.min(TourPath.CLEARANCE, best)
	local reach = 0
	for k, c in cells do
		if clears[k] >= need - 1e-9 then
			reach = math.max(reach, dist2(c, from))
		end
	end
	local ok: { Types.Vec2 } = {}
	for k, c in cells do
		if clears[k] >= need - 1e-9 then
			local d = dist2(c, from)
			if (near == true and d <= reach * NEAR_SHARE) or (near ~= true and d >= reach * DEEP - 1e-9) then
				table.insert(ok, c)
			end
		end
	end
	if #ok == 0 then
		return standPoint(g, room, nil, nil)
	end
	-- the generator's first output is linear in the seed: scramble it so neighbouring seeds spread out
	local r = (random() * 9973) % 1
	return ok[math.floor(r * #ok) + 1]
end

local function roomCentre(room: Types.RoomInfo): Types.Vec2
	local sx, sz, n = 0, 0, 0
	for _, r in room.rects do
		local cells = (r.x1 - r.x0 + 1) * (r.z1 - r.z0 + 1)
		sx += (r.x0 + r.x1 + 1) / 2 * cells
		sz += (r.z0 + r.z1 + 1) / 2 * cells
		n += cells
	end
	return { x = sx / math.max(n, 1) * GRID, z = sz / math.max(n, 1) * GRID }
end

-- Where a doorway meets room `roomId` on one side: a point past the door cells, in that room.
local function approachPoint(g: Grid, dw: Types.Doorway, roomId: string): Types.Vec2?
	for _, sign in { -1, 1 } do
		local nx, nz = if dw.horizontal then 0 else 1, if dw.horizontal then 1 else 0
		local found: Types.Vec2? = nil
		local d = 0.05
		while d <= 1.5 do
			local x, z = dw.center.x + nx * sign * d, dw.center.z + nz * sign * d
			local cx, cz = cellAt(x, z)
			if RoomGraph.roomAt(g.graph, cx, cz) == roomId then
				local e = d + TourPath.APPROACH
				local px, pz = dw.center.x + nx * sign * e, dw.center.z + nz * sign * e
				local pcx, pcz = cellAt(px, pz)
				if RoomGraph.roomAt(g.graph, pcx, pcz) == roomId then
					found = { x = px, z = pz }
				else
					found = { x = x, z = z }
				end
				break
			end
			d += 0.05
		end
		if found ~= nil then
			return found
		end
	end
	return nil
end

-- Where the walk starts: a seeded floor cell of room `room` (the first room of the route), with at
-- least CLEARANCE from walls and items where the room has such cells. The walk begins there, so
-- there is no jump from a doorway to the first stand point, and a small zone (one bathroom) starts
-- in a different spot per seed. Cells are scanned in a fixed order, so the pick is deterministic.
local function startPoint(g: Grid, room: Types.RoomInfo, random: () -> number): Types.Vec2
	local cells: { Types.Vec2 } = {}
	local clears: { number } = {}
	local best = 0
	for _, r in room.rects do
		for cz = r.z0, r.z1 do
			g.tick()
			for cx = r.x0, r.x1 do
				local i = idxOf(g, cx, cz)
				if g.pass[i] and not g.soft[i] then
					local c = clearIdx(g, i)
					table.insert(cells, { x = (cx + 0.5) * GRID, z = (cz + 0.5) * GRID })
					table.insert(clears, c)
					best = math.max(best, c)
				end
			end
		end
	end
	if #cells == 0 then
		return standPoint(g, room, nil, nil)
	end
	local need = math.min(TourPath.CLEARANCE, best)
	local ok: { Types.Vec2 } = {}
	for k, c in cells do
		if clears[k] >= need - 1e-9 then
			table.insert(ok, c)
		end
	end
	-- the generator's first output is linear in the seed: scramble it so neighbouring seeds spread out
	local r = (random() * 9973) % 1
	return ok[math.floor(r * #ok) + 1]
end

local function doorList(geo: { zone: Types.ZoneDef }, extra: { Types.Doorway }): { Types.Doorway }
	local out: { Types.Doorway } = {}
	for _, dw in extra do
		table.insert(out, dw)
	end
	local doorways = geo.zone.doorways
	if doorways ~= nil then
		for _, dw in doorways do
			if #dw.rooms == 2 then
				table.insert(out, dw)
			end
		end
	end
	table.sort(out, function(a: Types.Doorway, b: Types.Doorway): boolean
		return a.id < b.id
	end)
	return out
end

-- Shortest room to room hop sequence over doorways: { doorway, fromRoom, toRoom }. nil if cut off.
type Hop = { door: Types.Doorway, from: string, to: string }
local function hops(doors: { Types.Doorway }, a: string, b: string): { Hop }?
	if a == b then
		return {}
	end
	local prev: { [string]: Hop } = {}
	local seen: { [string]: boolean } = { [a] = true }
	local queue: { string } = { a }
	local head = 1
	while head <= #queue do
		local cur = queue[head]
		head += 1
		for _, dw in doors do
			local other: string? = nil
			if dw.rooms[1] == cur then
				other = dw.rooms[2]
			elseif dw.rooms[2] == cur then
				other = dw.rooms[1]
			end
			if other ~= nil and not seen[other] then
				seen[other] = true
				prev[other] = { door = dw, from = cur, to = other }
				if other == b then
					local seq: { Hop } = {}
					local at: string = b
					while at ~= a do
						table.insert(seq, 1, prev[at])
						at = prev[at].from
					end
					return seq
				end
				table.insert(queue, other)
			end
		end
	end
	return nil
end

-- Centripetal Catmull-Rom point between p1 and p2 (Barry and Goldman form).
local function catmull(p0: Types.Vec2, p1: Types.Vec2, p2: Types.Vec2, p3: Types.Vec2, t: number): Types.Vec2
	local function knot(a: Types.Vec2, b: Types.Vec2, prev: number): number
		return prev + math.max(dist2(a, b), 1e-6) ^ 0.5
	end
	local t0 = 0
	local t1 = knot(p0, p1, t0)
	local t2 = knot(p1, p2, t1)
	local t3 = knot(p2, p3, t2)
	local u = t1 + (t2 - t1) * t
	local function lerp(a: Types.Vec2, b: Types.Vec2, ta: number, tb: number): Types.Vec2
		local k = (u - ta) / (tb - ta)
		return { x = a.x + (b.x - a.x) * k, z = a.z + (b.z - a.z) * k }
	end
	local a1 = lerp(p0, p1, t0, t1)
	local a2 = lerp(p1, p2, t1, t2)
	local a3 = lerp(p2, p3, t2, t3)
	local b1 = lerp(a1, a2, t0, t2)
	local b2 = lerp(a2, a3, t1, t3)
	return lerp(b1, b2, t1, t2)
end

-- Dense points along the waypoints: smooth where the curve stays on floor with the chord's
-- clearance, straight where it would not.
local function densify(g: Grid, wp: { Types.Vec2 }): { Types.Vec2 }
	local pts: { Types.Vec2 } = { wp[1] }
	for i = 1, #wp - 1 do
		g.tick()
		local p1, p2 = wp[i], wp[i + 1]
		local p0 = wp[i - 1] or p1
		local p3 = wp[i + 2] or p2
		local n = math.max(1, math.ceil(dist2(p1, p2) / TourPath.STEP))
		local need = math.min(TourPath.CLEARANCE, clearAt(g, p1.x, p1.z), clearAt(g, p2.x, p2.z)) - 0.02
		local seg: { Types.Vec2 } = {}
		local ok = true
		for k = 1, n do
			local q = if k == n then p2 else catmull(p0, p1, p2, p3, k / n)
			if not passableAt(g, q.x, q.z) or clearAt(g, q.x, q.z) < need then
				ok = false
				break
			end
			table.insert(seg, q)
		end
		if not ok then
			seg = {}
			for k = 1, n do
				local t = k / n
				table.insert(seg, { x = p1.x + (p2.x - p1.x) * t, z = p1.z + (p2.z - p1.z) * t })
			end
		end
		for _, q in seg do
			table.insert(pts, q)
		end
	end
	return pts
end

local function normalise(dx: number, dz: number, fx: number, fz: number): (number, number)
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-6 then
		return fx, fz
	end
	return dx / len, dz / len
end

-- Seeded look plan of one walk (a small room cannot vary its position much, so its view varies).
type View = {
	startYaw: number, -- radians, the heading the walk starts facing
	glanceAt: number, -- 0 to 1 of the route length
	glanceYaw: number, -- radians added to the heading at the middle of the glance
	glancePitch: number, -- radians up at the middle of the glance (0 for a level glance)
}

local function wrapAngle(a: number): number
	return math.atan2(math.sin(a), math.cos(a))
end

-- Start facings are spread over four quadrants by the place in the tour (`index`, consecutive houses
-- land in different quadrants whatever their slot numbers; without one, the seed) with a seeded nudge
-- of at most 20 degrees inside the quadrant, so two houses of four differ by 50 degrees or more.
local function viewFor(seed: number | string, index: number?): View
	local h = hashSeed(seed)
	local r = rng(h * 7 + 13)
	local quad = (if index ~= nil then math.floor(index) else h) % 4
	local nudge = (math.floor(((r() * 9973) % 1) * 3) - 1) * math.rad(20)
	local startYaw = wrapAngle(quad * math.pi / 2 + math.pi / 4 + nudge)
	local at = 0.3 + r() * 0.35
	local side = if r() < 0.5 then -1 else 1
	local yaw = side * math.rad(25 + r() * 25)
	local pitch = if r() < 0.4 then GLANCE_UP else 0
	return { startYaw = startYaw, glanceAt = at, glanceYaw = yaw, glancePitch = pitch }
end

local function smooth01(x: number): number
	local k = math.clamp(x, 0, 1)
	return k * k * (3 - 2 * k)
end

local function makeSamples(pts: { Types.Vec2 }, focus: Types.Vec2?, view: View): ({ Sample }, number)
	local s: { number } = { 0 }
	for i = 2, #pts do
		s[i] = s[i - 1] + dist2(pts[i - 1], pts[i])
	end
	local total = s[#pts]
	local out: { Sample } = {}
	local j = 1
	-- default heading when the path has no length: toward the focus, else +z
	local defX, defZ = 0, 1
	if focus ~= nil then
		defX, defZ = normalise(focus.x - pts[1].x, focus.z - pts[1].z, 0, 1)
	end
	local glanceS = view.glanceAt * total
	local heads: { number } = {} -- raw route heading per sample, before the view
	local blend = math.min(FACE_BLEND, total / 2)
	local turned: number? = nil -- the last turn back angle, so an about face keeps to one side
	for i = 1, #pts do
		while j < #pts and s[j] < s[i] + LOOK_AHEAD do
			j += 1
		end
		local ahead = pts[math.max(j, i + 1 <= #pts and i + 1 or i)]
		local dx, dz = normalise(ahead.x - pts[i].x, ahead.z - pts[i].z, defX, defZ)
		local stationary = i > 1 and dist2(ahead, pts[i]) < 1e-6
		if stationary then
			-- standing still: the route heading of the sample before, without its glance (not added twice)
			local prevHead = heads[i - 1] :: number
			dx, dz = math.cos(prevHead), math.sin(prevHead)
		end
		-- the seeded start facing turns into the route heading, then a glance to one side (maybe up)
		local heading = math.atan2(dz, dx)
		heads[i] = heading
		local turnIn = smooth01(s[i] / TURN_IN)
		local ang = view.startYaw + wrapAngle(heading - view.startYaw) * turnIn
		local glance = 0
		local gd = math.abs(s[i] - glanceS)
		if gd < GLANCE_WIDTH / 2 then
			glance = smooth01(1 - gd / (GLANCE_WIDTH / 2))
		end
		ang += view.glanceYaw * glance
		local pitch = view.glancePitch * glance
		dx = math.cos(ang)
		dz = math.sin(ang)
		if focus ~= nil then
			local fx, fz = normalise(focus.x - pts[i].x, focus.z - pts[i].z, dx, dz)
			local left = total - s[i]
			local k = if total <= 0 then 1 else smooth01(1 - left / blend)
			if k > 0 then
				local delta = wrapAngle(math.atan2(fz, fx) - ang)
				local last = turned
				if last ~= nil and math.abs(delta - last) > math.pi then
					delta += if last > 0 then 2 * math.pi else -2 * math.pi
				end
				turned = delta
				local back: number = ang + delta * k
				dx = math.cos(back)
				dz = math.sin(back)
				pitch *= 1 - k
			end
		end
		out[i] = { x = pts[i].x, z = pts[i].z, dx = dx, dz = dz, s = s[i], pitch = pitch }
	end
	return out, total
end

-- Builds the walk. `geo` is a HouseGeo.Geo (the edited house); scopeRooms are room ids. nil when
-- no scope room has floor. seed is the round id plus slot (number or string).
local function buildOnce(
	geo: { zone: Types.ZoneDef, graph: RoomGraph.Graph, exterior: { [string]: Types.Wall } },
	scopeRooms: { string },
	seed: number | string,
	opts: Options?
): Path?
	local options: Options = opts or { focus = nil, obstacles = nil, eagerClear = nil }
	local tick = options.tick or noTick
	-- doorways onto outdoor rooms exist for a scope that holds the outdoor room
	local gates: { Types.Doorway } = {}
	for _, dw in outdoorDoors(geo) do
		if table.find(scopeRooms, dw.rooms[2]) ~= nil then
			table.insert(gates, dw)
		end
	end
	local g = makeGrid(geo.graph, options.obstacles, options.eagerClear, tick, gates)
	local random = rng(seed)
	local doors = doorList(geo, gates)

	local infoOf: { [string]: Types.RoomInfo } = {}
	for _, room in geo.graph.rooms do
		infoOf[room.id] = room
	end
	local pending: { string } = {}
	for _, id in scopeRooms do
		if infoOf[id] ~= nil and not table.find(pending, id) then
			table.insert(pending, id)
		end
	end
	table.sort(pending)
	if #pending == 0 then
		return nil
	end

	local focus = options.focus
	local focusRoom: string? = nil
	if focus ~= nil then
		local fx, fz = cellAt(focus.x, focus.z)
		local r = RoomGraph.roomAt(geo.graph, fx, fz)
		if r ~= nil and table.find(pending, r) then
			focusRoom = r
		end
	end

	-- entry: a doorway between a scope room and the rest of the house, picked by seed
	local entries: { Hop } = {}
	for _, dw in doors do
		local a, b = dw.rooms[1], dw.rooms[2]
		local aIn, bIn = table.find(pending, a) ~= nil, table.find(pending, b) ~= nil
		if aIn and not bIn then
			table.insert(entries, { door = dw, from = b, to = a })
		elseif bIn and not aIn then
			table.insert(entries, { door = dw, from = a, to = b })
		end
	end

	if focusRoom ~= nil and #pending > 1 then
		local others: { Hop } = {}
		for _, e in entries do
			if e.to ~= focusRoom then
				table.insert(others, e)
			end
		end
		if #others > 0 then
			entries = others
		end
	end

	local wp: { Types.Vec2 } = {}
	local passed: { string } = {}
	local visited: { string } = {}
	local skipped: { string } = {}
	local cur: string
	local pos: Types.Vec2
	local lastDoor: Types.Vec2? = nil -- centre of the doorway the walk last came through
	local tailStart = 1 -- waypoints before the last leg to a deep point (lingering goes in between)

	local function crossDoor(hop: Hop): boolean
		local a = approachPoint(g, hop.door, hop.from)
		local b = approachPoint(g, hop.door, hop.to)
		if a == nil or b == nil then
			return false
		end
		if #wp == 0 then
			wp[1] = a
		elseif not legTo(g, wp, a) then
			return false
		end
		table.insert(wp, { x = hop.door.center.x, z = hop.door.center.z })
		table.insert(wp, b)
		table.insert(passed, hop.door.id)
		lastDoor = { x = hop.door.center.x, z = hop.door.center.z }
		return true
	end

	local entry: Hop? = nil
	if #entries > 0 then
		entry = entries[math.floor(random() * #entries) + 1]
		cur = (entry :: Hop).to
	else
		-- no doorway into the scope: start in the first room (by seed)
		cur = pending[math.floor(random() * #pending) + 1]
	end
	-- with another room to go to, the walk starts on the far side of this one, looking across it
	local exit: Types.Vec2? = nil
	local exitHops = math.huge
	for _, id in pending do
		if id ~= cur then
			local seq = hops(doors, cur, id)
			if seq ~= nil and #seq > 0 and #seq < exitHops then
				exitHops, exit = #seq, seq[1].door.center
			end
		end
	end
	if exit ~= nil then
		pos = deepPoint(g, infoOf[cur], exit, random)
		wp = { pos }
	elseif entry ~= nil then
		-- one room: from beside its doorway to its deep side
		local door = entry.door.center
		pos = deepPoint(g, infoOf[cur], door, random, true)
		wp = { pos }
		legTo(g, wp, deepPoint(g, infoOf[cur], door, random))
	else
		pos = startPoint(g, infoOf[cur], random)
		wp = { pos }
		legTo(g, wp, deepPoint(g, infoOf[cur], pos, random))
	end
	pos = wp[#wp]
	table.insert(visited, cur)
	table.remove(pending, table.find(pending, cur) :: number)

	local function enterRoom(id: string)
		table.insert(visited, id)
		tailStart = #wp
		legTo(g, wp, deepPoint(g, infoOf[id], lastDoor or pos, random))
		pos = wp[#wp]
	end

	while #pending > 0 do
		g.tick()
		-- next: nearest by doorway hops among the rest, the focus room kept for last
		local bestSeq: { Hop }? = nil
		local bestRoom: string? = nil
		local bestLen = math.huge
		for _, id in pending do
			if id ~= focusRoom or #pending == 1 then
				local seq = hops(doors, cur, id)
				if seq ~= nil then
					local len = #seq + random() * 0.9 -- same hop count: any order, by seed
					if len < bestLen then
						bestLen, bestSeq, bestRoom = len, seq, id
					end
				end
			end
		end
		if bestSeq == nil or bestRoom == nil then
			-- cut off: try the cell grid, else give the room up
			local id = if pending[1] == focusRoom and #pending > 1 then pending[2] else pending[1]
			local at = deepPoint(g, infoOf[id], pos, random)
			local trial = table.clone(wp)
			if legTo(g, trial, at) then
				tailStart = #wp
				wp = trial
				pos = wp[#wp]
				table.insert(visited, id)
				cur = id
			else
				table.insert(skipped, id)
			end
			table.remove(pending, table.find(pending, id) :: number)
		else
			local trial = table.clone(wp)
			local trialPassed = table.clone(passed)
			local okAll = true
			for _, hop in bestSeq do
				if not crossDoor(hop) then
					okAll = false
					break
				end
			end
			if not okAll then
				wp, passed = trial, trialPassed
				table.insert(skipped, bestRoom)
			else
				-- scope rooms the hops passed through count as visited (the focus room keeps its place last)
				for k = 1, #bestSeq - 1 do
					local mid = bestSeq[k].to
					local at = table.find(pending, mid)
					if at ~= nil and mid ~= focusRoom then
						table.insert(visited, mid)
						table.remove(pending, at)
					end
				end
				pos = wp[#wp]
				cur = bestRoom
				enterRoom(bestRoom)
			end
			table.remove(pending, table.find(pending, bestRoom) :: number)
		end
	end

	-- direction reversals in a polyline: corners where the heading turns over 150 degrees (segments
	-- under 5 cm are ignored). A lingering leg that would add a second reversal (pacing back and
	-- forth) is dropped: the walk ends early and the camera does its slow look-around for the rest
	-- of the slot instead.
	local function reversals(list: { Types.Vec2 }): number
		local n = 0
		local px, pz = 0, 0
		local have = false
		for i = 2, #list do
			local a, b = list[i - 1], list[i]
			local d = dist2(a, b)
			if d >= 0.05 then
				local cx, cz = (b.x - a.x) / d, (b.z - a.z) / d
				if have and cx * px + cz * pz < -0.8660254 then
					n += 1
				end
				px, pz, have = cx, cz, true
			end
		end
		return n
	end
	-- a short route lingers: on the way to its last deep point it swings by other spots of the last
	-- room, until it is long enough for the slot at cruise speed. It still ends on the deep side.
	local minLength = options.minLength
	local maxLen = options.maxLength
	if minLength ~= nil and #visited > 0 and #wp > 1 then
		local function lenOf(list: { Types.Vec2 }): number
			local len = 0
			for i = 2, #list do
				len += dist2(list[i - 1], list[i])
			end
			return len
		end
		local deep = wp[#wp]
		local head = table.move(wp, 1, math.clamp(tailStart, 1, #wp - 1), 1, {})
		for _ = 1, 12 do
			if lenOf(wp) >= minLength then
				break
			end
			g.tick()
			local spread = { x = (random() - 0.5) * 3.6, z = (random() - 0.5) * 3.6 }
			local at = standPoint(g, infoOf[cur], head[#head], spread)
			local trial = table.clone(head)
			if dist2(at, head[#head]) > 0.5 and legTo(g, trial, at) and legTo(g, trial, deep) then
				local len = lenOf(trial)
				if len > lenOf(wp) and reversals(trial) <= 1 and (maxLen == nil or len <= maxLen) then
					wp = trial
				end
			end
		end
	end

	-- the focus room comes last: walk back to it when the entry put it first
	if focusRoom ~= nil and cur ~= focusRoom and table.find(skipped, focusRoom) == nil then
		local seq = hops(doors, cur, focusRoom)
		if seq ~= nil then
			local trial = table.clone(wp)
			local trialPassed = table.clone(passed)
			local ok = true
			for _, hop in seq do
				if not crossDoor(hop) then
					ok = false
					break
				end
			end
			if ok and reversals(wp) <= 1 then
				cur = focusRoom
				legTo(g, wp, deepPoint(g, infoOf[cur], lastDoor or pos, random))
			else
				wp, passed = trial, trialPassed
			end
		end
	end

	-- still over maxLength with no doorway crossed (a one room walk): drop stand points. Keep the
	-- start and the end, and between them the one waypoint that gives the longest walk that fits,
	-- else walk straight from start to end (the camera slows down, it never rushes)
	if maxLen ~= nil and #passed == 0 and #wp > 2 then
		local function lenOf(list: { Types.Vec2 }): number
			local len = 0
			for i = 2, #list do
				len += dist2(list[i - 1], list[i])
			end
			return len
		end
		if lenOf(wp) > maxLen then
			local first, last = wp[1], wp[#wp]
			local bestList: { Types.Vec2 } = {}
			local found = false
			local bestLen = -1
			local stepBy = math.max(1, (#wp - 2) // 8)
			for k = 2, #wp - 1, stepBy do
				g.tick()
				local trial: { Types.Vec2 } = { first }
				if legTo(g, trial, wp[k]) and legTo(g, trial, last) then
					local len = lenOf(trial)
					if len <= maxLen and len > bestLen then
						bestList, bestLen, found = trial, len, true
					end
				end
			end
			if not found then
				local direct: { Types.Vec2 } = { first }
				if legTo(g, direct, last) then
					bestList, found = direct, true
				end
			end
			if found then
				wp = bestList
			end
		end
	end

	-- drop repeated waypoints
	local clean: { Types.Vec2 } = {}
	for _, p in wp do
		if #clean == 0 or dist2(clean[#clean], p) > 1e-6 then
			table.insert(clean, p)
		end
	end
	local pts = if #clean >= 2 then densify(g, clean) else clean
	local passedGates: { Types.Doorway } = {}
	for _, dw in gates do
		if table.find(passed, dw.id) ~= nil then
			table.insert(passedGates, dw)
		end
	end
	-- the walk ends looking back across its last room: at the focus when it is there
	local face = focus
	if #visited > 0 and (face == nil or (focusRoom ~= nil and focusRoom ~= cur)) then
		face = roomCentre(infoOf[cur])
	end
	local samples, total = makeSamples(pts, face, viewFor(seed, if opts then opts.viewIndex else nil))
	return {
		samples = samples,
		waypoints = clean,
		length = total,
		rooms = visited,
		doors = passed,
		gates = passedGates,
		skipped = skipped,
		turn = if random() < 0.5 then -1 else 1,
	}
end

function TourPath.build(
	geo: { zone: Types.ZoneDef, graph: RoomGraph.Graph, exterior: { [string]: Types.Wall } },
	scopeRooms: { string },
	seed: number | string,
	opts: Options?
): Path?
	local path = buildOnce(geo, scopeRooms, seed, opts)
	local maxLength = if opts ~= nil then opts.maxLength else nil
	if path == nil or maxLength == nil then
		return path
	end
	-- too long for the slot: leave out the room visited last (never the focus room) and plan again
	local rooms = table.clone(scopeRooms)
	local focusRoom: string? = nil
	local focus = if opts ~= nil then opts.focus else nil
	if focus ~= nil then
		local r = RoomGraph.roomAt(geo.graph, cellAt(focus.x, focus.z))
		if r ~= nil and table.find(rooms, r) then
			focusRoom = r
		end
	end
	local required = if opts ~= nil and opts.required ~= nil then opts.required else {}
	-- depth over pace: up to hardMax the camera walks faster rather than leaving a room out
	local hardMax = if opts ~= nil then opts.hardMax else nil
	local limit = if hardMax ~= nil then math.max(hardMax, maxLength) else maxLength
	while path.length > limit and #rooms > 1 do
		local drop: string? = nil
		for i = #path.rooms, 1, -1 do
			local id = path.rooms[i]
			if id ~= focusRoom and table.find(rooms, id) and not table.find(required, id) then
				drop = id
				break
			end
		end
		if drop == nil then
			break
		end
		table.remove(rooms, table.find(rooms, drop) :: number)
		local shorter = buildOnce(geo, rooms, seed, opts)
		if shorter == nil then
			break
		end
		path = shorter
	end
	return path
end

-- The sample at progress `t` seconds of a walk that lasts `duration` seconds. The slot is always
-- filled: a route that cruises (0.7 m/s) in less than `duration` is slowed down to MIN_SPEED, and
-- when it still ends early the camera stays at the end and sweeps its look direction at LOOK_RATE
-- (turn decided by the seed) instead of holding still. A long route is sped up to fit. Ease in and
-- out over the first and last 8 percent of the walking time.
function TourPath.at(path: Path, t: number, duration: number): Sample
	local eff = math.min(duration, TourPath.slowTime(path))
	local u = if eff <= 0 then 1 else math.clamp(t / eff, 0, 1)
	-- speed ramps up over EASE, flat, ramps down: distance fraction is the integral
	local ease = EASE
	local frac: number
	local norm = 1 - ease
	if u < ease then
		frac = u * u / (2 * ease) / norm
	elseif u > 1 - ease then
		local r = 1 - u
		frac = 1 - r * r / (2 * ease) / norm
	else
		frac = (u - ease / 2) / norm
	end
	frac = math.clamp(frac, 0, 1)
	local target = frac * path.length
	local samples = path.samples
	local lo, hi = 1, #samples
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if samples[mid].s <= target then
			lo = mid
		else
			hi = mid
		end
	end
	local a, b = samples[lo], samples[hi]
	local out: Sample
	if a == b or b.s - a.s < 1e-9 then
		out = { x = a.x, z = a.z, dx = a.dx, dz = a.dz, s = a.s, pitch = a.pitch }
	else
		local k = math.clamp((target - a.s) / (b.s - a.s), 0, 1)
		local dx, dz = normalise(a.dx + (b.dx - a.dx) * k, a.dz + (b.dz - a.dz) * k, a.dx, a.dz)
		out = {
			x = a.x + (b.x - a.x) * k,
			z = a.z + (b.z - a.z) * k,
			dx = dx,
			dz = dz,
			s = target,
			pitch = a.pitch + (b.pitch - a.pitch) * k,
		}
	end
	if t > eff and duration > eff then
		-- look-around: yaw sweep from the final heading
		local ang = path.turn * TourPath.LOOK_RATE * (math.min(t, duration) - eff)
		local c, sn = math.cos(ang), math.sin(ang)
		out.dx, out.dz = out.dx * c - out.dz * sn, out.dx * sn + out.dz * c
	end
	return out
end

-- Seconds the route takes at the slowest speed (MIN_SPEED): longer than that, the camera looks around.
function TourPath.slowTime(path: Path): number
	return path.length / (TourPath.MIN_SPEED * (1 - EASE))
end

-- Seconds the route takes at CRUISE.
function TourPath.walkTime(path: Path): number
	return path.length / (TourPath.CRUISE * (1 - EASE))
end

-- Metres per second at cruise for a walk fitted to `duration` seconds: CRUISE for a route that
-- fills it, slower down to MIN_SPEED for a short one, faster for a long one.
function TourPath.cruiseSpeed(path: Path, duration: number): number
	if duration <= 0 then
		return 0
	end
	return path.length / (math.min(duration, TourPath.slowTime(path)) * (1 - EASE))
end

-- The route length a walk of `duration` seconds covers at CRUISE.
function TourPath.lengthFor(duration: number): number
	return TourPath.CRUISE * duration * (1 - EASE)
end

-- The longest route that fits a walk of `duration` seconds at MAX_SPEED.
function TourPath.maxLengthFor(duration: number): number
	return TourPath.MAX_SPEED * duration * (1 - EASE)
end

return TourPath
