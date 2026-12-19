--!strict
-- Wall edit rules (phase 5 decision 9). Pure: no Roblox globals. One action is checked against
-- the house, the player's current WallEdits, the scope's seeds, the placed items and the current
-- geometry, and returns the new WallEdits, the geometry they give and what the action costs.
--
--   remove(runId)                   an interior run goes (its doorways with it)
--   add(ax, az, bx, bz)             a new straight run, length 2 to 60 cells
--   door(runId, at)                 a 6 cell doorway, `at` cells from the run's a end
--   close(doorId)                   a doorway becomes wall again
--   move(runId, ax, az, bx, bz)     remove plus add, one step
--
-- Refusals (Types.Reason): bad_args (shape, length, not axis aligned, door placement), not_found
-- (no such run or doorway), out_of_scope (an exterior wall, or a face with no room or a room out of
-- scope), out_of_bounds (off the grid), overlap (a wall, doorway or doorway keep-clear strip in the
-- way), occupied (an item in the way; `blocking` names it), sealed (a room would lose its last way
-- in). Ids of new runs and doorways are made here (`w_add_<n>`, `d_cut_<n>`), never taken from
-- the client. Added runs are stored with a <= b.

local Types = require("../Types")
local Units = require("../Units")
local Grid = require("../placement/Grid")
local Recipe = require("../furniture/Recipe")
local Scope = require("../zones/Scope")
local Budget = require("../reno/Budget")
local CellMap = require("./CellMap")
local RoomGraph = require("./RoomGraph")
local HouseGeo = require("./HouseGeo")

local GRID = Units.GRID

local WallEdit = {}

WallEdit.MIN_LENGTH = 2
WallEdit.MAX_LENGTH = 60
WallEdit.DOOR_WIDTH = 6

export type Action = {
	kind: any,
	runId: any,
	doorId: any,
	ax: any,
	az: any,
	bx: any,
	bz: any,
	at: any,
}

export type Context = {
	house: Types.HouseDef,
	edits: Types.WallEdits,
	geo: HouseGeo.Geo, -- the geometry of (house, edits)
	seeds: { string }, -- the scope's room seed ids
	placements: { Types.Placement },
}

export type Outcome = {
	ok: boolean,
	reason: Types.Reason,
	id: string?, -- the run or doorway the action made or acted on
	blocking: string?, -- the placement in the way (occupied)
	removeItems: { string }?, -- door items in doorways the action removed or closed (they go with it)
	detach: { Types.Placement }?, -- floor items that stood against a removed run, as they stand free now
	edits: Types.WallEdits?,
	geo: HouseGeo.Geo?,
	cost: number?, -- what the action adds to the spend (negative when it refunds)
}

local function refuse(reason: Types.Reason, blocking: string?): Outcome
	return { ok = false, reason = reason, blocking = blocking }
end

local function isInt(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge and n == math.floor(n)
end

function WallEdit.copyEdits(e: Types.WallEdits): Types.WallEdits
	local out = CellMap.noEdits()
	for id, v in e.removed do
		out.removed[id] = v
	end
	for _, r in e.added do
		table.insert(out.added, {
			id = r.id,
			a = { x = r.a.x, z = r.a.z },
			b = { x = r.b.x, z = r.b.z },
			loadBearing = r.loadBearing,
		})
	end
	for _, d in e.doors do
		table.insert(out.doors, { id = d.id, run = d.run, at = d.at, width = d.width })
	end
	for id, v in e.closed do
		out.closed[id] = v
	end
	return out
end

local function setOf(list: { string }): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, s in list do
		out[s] = true
	end
	return out
end

local function effRun(geo: HouseGeo.Geo, id: string): CellMap.EffRun?
	for _, r in geo.graph.map.runs do
		if r.id == id then
			return r
		end
	end
	return nil
end

local function isExterior(house: Types.HouseDef, id: string): boolean
	for _, w in house.exterior do
		if w.id == id then
			return true
		end
	end
	return false
end

-- Both faces of the run border at least one room, and every room they border is in scope.
local function facesInScope(geo: HouseGeo.Geo, runId: string, scope: { [string]: boolean }): boolean
	for _, side in { "a", "b" } do
		local face = geo.graph.faces["wall_" .. runId .. "_" .. side]
		if face == nil or #face.rooms == 0 then
			return false
		end
		for _, room in face.rooms do
			if not scope[room] then
				return false
			end
		end
	end
	return true
end

local function usedId(ctx: Context, edits: Types.WallEdits, id: string): boolean
	for _, r in ctx.house.runs do
		if r.id == id then
			return true
		end
	end
	for _, w in ctx.house.exterior do
		if w.id == id then
			return true
		end
	end
	for _, d in ctx.house.doors do
		if d.id == id then
			return true
		end
	end
	for _, r in edits.added do
		if r.id == id then
			return true
		end
	end
	for _, d in edits.doors do
		if d.id == id then
			return true
		end
	end
	return false
end

local function freshId(ctx: Context, edits: Types.WallEdits, prefix: string): string
	local n = 1
	while usedId(ctx, edits, prefix .. n) do
		n += 1
	end
	return prefix .. n
end

-- The doorway def (start or cut) with this id, and whether it is already closed.
local function doorDef(ctx: Context, edits: Types.WallEdits, id: string): Types.DoorDef?
	for _, d in ctx.house.doors do
		if d.id == id then
			return d
		end
	end
	for _, d in edits.doors do
		if d.id == id then
			return d
		end
	end
	return nil
end

local function doorsOfRun(ctx: Context, edits: Types.WallEdits, runId: string): { Types.DoorDef }
	local out: { Types.DoorDef } = {}
	for _, d in ctx.house.doors do
		if d.run == runId then
			table.insert(out, d)
		end
	end
	for _, d in edits.doors do
		if d.run == runId then
			table.insert(out, d)
		end
	end
	return out
end

-- A rectangle polygon in metres over inclusive cells.
local function cellsPoly(x0: number, z0: number, x1: number, z1: number): { Types.Vec2 }
	local a, b, c, d = x0 * GRID, z0 * GRID, (x1 + 1) * GRID, (z1 + 1) * GRID
	return { { x = a, z = b }, { x = c, z = b }, { x = c, z = d }, { x = a, z = d } }
end

local function cornersOf(zone: Types.ZoneDef, p: Types.Placement): { Types.Vec2 }?
	local fp = Recipe.footprintOf(p.itemId)
	if fp == nil then
		return nil
	end
	local c = Grid.center(p, fp, zone) or Grid.cellCenter(p.cellX, p.cellZ)
	return Grid.corners(c, fp, p.rot)
end

-- Rooms that cannot be reached from outside: flood from the rooms that hold an exterior door
-- through doorway cells (a doorway joins the rooms beside it). A closed-off pair joined only to
-- each other is sealed, though each has a doorway.
local function sealedRooms(house: Types.HouseDef, geo: HouseGeo.Geo): { [string]: boolean }
	local graph = geo.graph
	local map = graph.map
	local links: { [string]: { string } } = {}
	local function link(a: string, b: string)
		links[a] = links[a] or {}
		links[b] = links[b] or {}
		table.insert(links[a], b)
		table.insert(links[b], a)
	end
	for idx in map.doorOf do
		local f = idx - 1
		local x, z = f % map.w, f // map.w
		local beside: { string } = {}
		for _, d in { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } do
			local room = RoomGraph.roomAt(graph, x + d[1], z + d[2])
			if room ~= nil then
				table.insert(beside, room)
			end
		end
		for i = 2, #beside do
			link(beside[1], beside[i])
		end
	end
	local reached: { [string]: boolean } = {}
	local queue: { string } = {}
	local function reach(room: string)
		if not reached[room] then
			reached[room] = true
			table.insert(queue, room)
		end
	end
	for _, w in house.exterior do
		for _, o in w.openings or {} do
			if o.kind == "door" then
				local horizontal = w.a.z == w.b.z
				local lo = o.along - o.width / 2
				local hi = o.along + o.width / 2
				for i = math.floor(lo / GRID + 1e-6), math.ceil(hi / GRID - 1e-6) - 1 do
					local x, z
					if horizontal then
						x = math.floor(w.a.x / GRID + 0.5) + i
						z = if w.a.z < house.cells.z * GRID / 2 then 0 else house.cells.z - 1
					else
						z = math.floor(w.a.z / GRID + 0.5) + i
						x = if w.a.x < house.cells.x * GRID / 2 then 0 else house.cells.x - 1
					end
					local room = RoomGraph.roomAt(graph, x, z)
					if room ~= nil then
						reach(room)
					end
				end
			end
		end
	end
	local head = 1
	while head <= #queue do
		local room = queue[head]
		head += 1
		for _, other in links[room] or {} do
			reach(other)
		end
	end
	local out: { [string]: boolean } = {}
	for _, room in graph.rooms do
		if not reached[room.id] then
			out[room.id] = true
		end
	end
	return out
end

-- True when the new geometry has a room with no way in that the old one did not.
local function seals(house: Types.HouseDef, oldGeo: HouseGeo.Geo, newGeo: HouseGeo.Geo): boolean
	local before = sealedRooms(house, oldGeo)
	for room in sealedRooms(house, newGeo) do
		if not before[room] then
			return true
		end
	end
	return false
end

-- The first placement that stood legally in oldGeo and no longer does in newGeo (a wall mount that
-- lost its wall or stretch, an item the new geometry covers, or one inside a new keep-clear strip).
-- Door mounted items go with their doorway (itemsInDoorways), so they are not checked here.
local function standsKey(placements: { Types.Placement }): string
	local parts: { string } = {}
	for i, p in placements do
		parts[i] = ("%s,%s,%d,%d,%d,%s,%s,%s"):format(
			p.id,
			p.itemId,
			p.cellX,
			p.cellZ,
			p.rot,
			tostring(p.wall),
			tostring(p.face),
			tostring(p.surface)
		)
	end
	return table.concat(parts, ";")
end

-- Answers by (old geometry, new geometry, placements): bots and replays ask the same question many
-- times (HouseGeo.shared hands out the same geometry for the same edits).
local blockedMemo: { [HouseGeo.Geo]: { [HouseGeo.Geo]: { n: number, by: { [string]: string | boolean } } } } = setmetatable(
	{},
	{ __mode = "k" }
) :: any
local MEMO_CAP = 48

function WallEdit.firstBlocked(placements: { Types.Placement }, oldGeo: HouseGeo.Geo, newGeo: HouseGeo.Geo): string?
	if oldGeo == newGeo then
		return nil -- nothing changed, and a self keyed memo cell would pin the geometry
	end
	local row = blockedMemo[oldGeo]
	if row == nil then
		row = setmetatable({}, { __mode = "k" }) :: any
		blockedMemo[oldGeo] = row
	end
	local cell = row[newGeo]
	if cell == nil then
		cell = { n = 0, by = {} }
		row[newGeo] = cell
	end
	local key = standsKey(placements)
	local hit = cell.by[key]
	if hit ~= nil then
		return if hit == false then nil else hit :: string
	end
	local found: string? = nil
	for _, p in placements do
		local info = Recipe.mountInfo(p.itemId)
		-- a ceiling item never blocks a wall edit here: a wall added across its footprint is refused
		-- `occupied` by addRun, and one that only comes within the 0.3 m clearance leaves it standing
		if info == nil or (info.mount ~= "doorway" and info.mount ~= "ceiling") then
			local now = Grid.check(newGeo.zone, Recipe.footprintOf, placements, p, p.id, Recipe.mountInfo)
			if now ~= "ok" then
				local was = Grid.check(oldGeo.zone, Recipe.footprintOf, placements, p, p.id, Recipe.mountInfo)
				if was == "ok" then
					found = p.id
					break
				end
			end
		end
	end
	if cell.n >= MEMO_CAP then
		cell.by = {}
		cell.n = 0
	end
	cell.by[key] = if found == nil then false else found
	cell.n += 1
	return found
end

-- What taking these door items out changes in the spend, as Budget.spent would see it: a bought
-- door refunds its price and tiers, a start door costs its demolition fee, and a bought door that
-- replaced a start door brings that start door's fee back.
local function removedItemsCost(ctx: Context, ids: { string }): number
	if #ids == 0 then
		return 0
	end
	local gone: { [string]: boolean } = {}
	for _, id in ids do
		gone[id] = true
	end
	local startItem: { [string]: Types.Placement } = {}
	for _, s in ctx.house.startItems do
		startItem[s.id] = s
	end
	local total = 0
	for _, p in ctx.placements do
		if gone[p.id] then
			if p.start == true then
				total += Budget.demolition(p.itemId)
			else
				total -= Budget.itemPrice(p.itemId)
			end
			total -= Budget.itemCost(p.itemId, p.reno)
			local was = if p.replaces ~= nil then startItem[p.replaces] else nil
			if was ~= nil then
				total += Budget.demolition(was.itemId)
			end
		end
	end
	return total
end

local function finish(
	ctx: Context,
	edits: Types.WallEdits,
	geo: HouseGeo.Geo,
	id: string?,
	removeItems: { string }
): Outcome
	return {
		ok = true,
		reason = "ok",
		id = id,
		edits = edits,
		geo = geo,
		cost = Budget.wallCost(ctx.house.runs, edits)
			- Budget.wallCost(ctx.house.runs, ctx.edits)
			+ removedItemsCost(ctx, removeItems),
		removeItems = removeItems,
	}
end

-- The indoor room at a cell. Outdoor rooms (the deck, phase 7) lie beside the grid and have no
-- walls, so they count as no room at all.
local function indoorRoomAt(geo: HouseGeo.Geo, x: number, z: number): string?
	local id = RoomGraph.roomAt(geo.graph, x, z)
	if id == nil then
		return nil
	end
	for _, r in geo.graph.rooms do
		if r.id == id then
			return if r.outdoor == true then nil else id
		end
	end
	return id
end

local function scopeOf(ctx: Context, geo: HouseGeo.Geo): { [string]: boolean }
	return setOf(HouseGeo.scopeRooms(geo, ctx.seeds))
end

-- Door items standing in these doorways (placements whose `wall` names the doorway: mount
-- "doorway"). They go with the doorway, so their ids are added to `gone`. A door counts only when
-- Scope.hasItem says its doorway borders a scope room; one that does not (the edit's own faces are
-- in scope, so this is a second lock) refuses the edit as out_of_scope, naming the door.
local function itemsInDoorways(
	ctx: Context,
	geo: HouseGeo.Geo,
	doorIds: { [string]: boolean },
	gone: { string }
): Outcome?
	local view: Types.ZoneDef? = nil
	for _, p in ctx.placements do
		if p.wall ~= nil and doorIds[p.wall] then
			local zone: Types.ZoneDef = view or table.clone(geo.zone)
			if view == nil then
				zone.scopeRooms = HouseGeo.scopeRooms(geo, ctx.seeds)
				view = zone
			end
			if not Scope.hasItem(zone, p) then
				return refuse("out_of_scope", p.id)
			end
			table.insert(gone, p.id)
		end
	end
	return nil
end

-- Remove one run from `edits` (a copy). Returns the refusal or nil. Door items in its doorways
-- are added to `gone`.
local function removeRun(
	ctx: Context,
	edits: Types.WallEdits,
	geo: HouseGeo.Geo,
	runId: string,
	gone: { string },
	detach: { string }
): Outcome?
	if isExterior(ctx.house, runId) then
		return refuse("out_of_scope")
	end
	if effRun(geo, runId) == nil then
		return refuse("not_found")
	end
	if not facesInScope(geo, runId, scopeOf(ctx, geo)) then
		return refuse("out_of_scope")
	end
	local doors = doorsOfRun(ctx, edits, runId)
	local doorIds: { [string]: boolean } = {}
	for _, d in doors do
		doorIds[d.id] = true
	end
	-- a hung item (wall, upper cabinet, print) blocks; a floor item just becomes free standing
	for _, p in ctx.placements do
		if p.wall ~= nil and p.wall == runId then
			local info = Recipe.mountInfo(p.itemId)
			if info ~= nil and info.mount == "floor" then
				table.insert(detach, p.id)
			else
				return refuse("occupied", p.id)
			end
		end
	end
	local locked = itemsInDoorways(ctx, geo, doorIds, gone)
	if locked ~= nil then
		return locked
	end
	local added = false
	for i, r in edits.added do
		if r.id == runId then
			table.remove(edits.added, i)
			added = true
			break
		end
	end
	if not added then
		edits.removed[runId] = true
	end
	-- its doorways go with it
	for id in doorIds do
		edits.closed[id] = nil
	end
	for i = #edits.doors, 1, -1 do
		if edits.doors[i].run == runId then
			table.remove(edits.doors, i)
		end
	end
	return nil
end

-- Add one run to `edits` (a copy) over geo (the geometry of those edits before the add).
local function addRun(
	ctx: Context,
	edits: Types.WallEdits,
	geo: HouseGeo.Geo,
	a: Types.Cell,
	b: Types.Cell
): (Outcome?, string?)
	local x0, x1 = math.min(a.x, b.x), math.max(a.x, b.x)
	local z0, z1 = math.min(a.z, b.z), math.max(a.z, b.z)
	if x0 ~= x1 and z0 ~= z1 then
		return refuse("bad_args"), nil
	end
	local length = (x1 - x0) + (z1 - z0) + 1
	if length < WallEdit.MIN_LENGTH or length > WallEdit.MAX_LENGTH then
		return refuse("bad_args"), nil
	end
	local map = geo.graph.map
	if x0 < 0 or z0 < 0 or x1 >= map.w or z1 >= map.h then
		return refuse("out_of_bounds"), nil
	end
	local horizontal = z0 == z1
	local scope = scopeOf(ctx, geo)
	for z = z0, z1 do
		for x = x0, x1 do
			if CellMap.kindAt(map, x, z) ~= "floor" then
				return refuse("overlap"), nil
			end
			-- the cell and its two sides: every room they touch must be in scope, and each side must
			-- be a room (a wall hard against another wall has no face to build)
			local room = indoorRoomAt(geo, x, z)
			if room == nil or not scope[room] then
				return refuse("out_of_scope"), nil
			end
		end
	end
	for _, side in { -1, 1 } do
		local any = false
		for z = z0, z1 do
			for x = x0, x1 do
				local nx = if horizontal then x else x + side
				local nz = if horizontal then z + side else z
				local room = indoorRoomAt(geo, nx, nz)
				if room ~= nil then
					any = true
					if not scope[room] then
						return refuse("out_of_scope"), nil
					end
				end
			end
		end
		if not any then
			return refuse("out_of_scope"), nil
		end
	end
	local poly = cellsPoly(x0, z0, x1, z1)
	for _, c in geo.zone.clearances or {} do
		if Grid.overlaps(poly, c.poly) then
			return refuse("overlap"), nil
		end
	end
	for _, p in ctx.placements do
		local info = Recipe.mountInfo(p.itemId)
		if info == nil or info.mount ~= "doorway" then
			local corners = cornersOf(geo.zone, p)
			if corners ~= nil and Grid.overlaps(poly, corners) then
				return refuse("occupied", p.id), nil
			end
		end
	end
	local id = freshId(ctx, edits, "w_add_")
	table.insert(edits.added, { id = id, a = { x = x0, z = z0 }, b = { x = x1, z = z1 } })
	return nil, id
end

-- A floor item whose wall is gone, standing free: the cell nearest its old centre where it fits
-- (the 3x3 around it, nearest first; only its own cell when decor sits on it). Nil when none fits.
local function freeCell(
	ctx: Context,
	newGeo: HouseGeo.Geo,
	others: { Types.Placement },
	p: Types.Placement
): Types.Placement?
	local fp = Recipe.footprintOf(p.itemId)
	if fp == nil then
		return nil
	end
	local old = Grid.center(p, fp, ctx.geo.zone) or Grid.cellCenter(p.cellX, p.cellZ)
	local hosts = false
	for _, q in ctx.placements do
		if q.surface == p.id then
			hosts = true
		end
	end
	local tries: { { x: number, z: number, dist: number } } = {}
	for dx = -1, 1 do
		for dz = -1, 1 do
			if not hosts or (dx == 0 and dz == 0) then
				local c = Grid.cellCenter(p.cellX + dx, p.cellZ + dz)
				table.insert(
					tries,
					{ x = p.cellX + dx, z = p.cellZ + dz, dist = (c.x - old.x) ^ 2 + (c.z - old.z) ^ 2 }
				)
			end
		end
	end
	table.sort(tries, function(a: { x: number, z: number, dist: number }, b: { x: number, z: number, dist: number })
		return a.dist < b.dist
	end)
	for _, t in tries do
		local cand = table.clone(p)
		cand.wall, cand.face, cand.cellX, cand.cellZ = nil, nil, t.x, t.z
		if Grid.check(newGeo.zone, Recipe.footprintOf, others, cand, p.id, Recipe.mountInfo) == "ok" then
			-- decor riding on the freed host must still pass against the host in its new state
			local withHost = table.clone(others)
			table.insert(withHost, cand)
			local decorOk = true
			for _, q in ctx.placements do
				if q.surface == p.id then
					local rest: { Types.Placement } = {}
					for _, o in withHost do
						if o.id ~= q.id then
							table.insert(rest, o)
						end
					end
					if Grid.check(newGeo.zone, Recipe.footprintOf, rest, q, q.id, Recipe.mountInfo) ~= "ok" then
						decorOk = false
					end
				end
			end
			if decorOk then
				return cand
			end
		end
	end
	return nil
end

-- Checks one action. `kind` and the arguments come from a client: anything of the wrong type
-- is bad_args.
function WallEdit.apply(ctx: Context, action: Action): Outcome
	local kind: any = action.kind
	local edits = WallEdit.copyEdits(ctx.edits)
	local geo = ctx.geo
	local id: string? = nil
	local gone: { string } = {}
	local detach: { string } = {}
	if kind == "remove" then
		if type(action.runId) ~= "string" then
			return refuse("bad_args")
		end
		local bad = removeRun(ctx, edits, geo, action.runId, gone, detach)
		if bad then
			return bad
		end
		id = action.runId
	elseif kind == "add" or kind == "move" then
		for _, v in { action.ax, action.az, action.bx, action.bz } do
			if not isInt(v) then
				return refuse("bad_args")
			end
		end
		local a: Types.Cell = { x = action.ax, z = action.az }
		local b: Types.Cell = { x = action.bx, z = action.bz }
		if kind == "move" then
			if type(action.runId) ~= "string" then
				return refuse("bad_args")
			end
			local bad = removeRun(ctx, edits, geo, action.runId, gone, detach)
			if bad then
				return bad
			end
			geo = HouseGeo.shared(ctx.house, edits)
		end
		local bad, newId = addRun(ctx, edits, geo, a, b)
		if bad then
			return bad
		end
		id = newId
	elseif kind == "door" then
		local at = action.at
		if type(action.runId) ~= "string" or not isInt(at) then
			return refuse("bad_args")
		end
		local runId: string = action.runId
		if isExterior(ctx.house, runId) then
			return refuse("out_of_scope")
		end
		local run = effRun(geo, runId)
		if run == nil then
			return refuse("not_found")
		end
		if not facesInScope(geo, runId, scopeOf(ctx, geo)) then
			return refuse("out_of_scope")
		end
		local width = WallEdit.DOOR_WIDTH
		local len = CellMap.runLength(run)
		if at < 1 or at + width > len - 1 then
			return refuse("bad_args")
		end
		local map = geo.graph.map
		local function cellAt(i: number): (number, number)
			if run.horizontal then
				return run.x0 + i, run.z0
			end
			return run.x0, run.z0 + i
		end
		-- the buffer cell each side must not be a doorway; the cut cells must be plain wall of this run
		for _, i in { at - 1, at + width } do
			local x, z = cellAt(i)
			if CellMap.kindAt(map, x, z) == "door" then
				return refuse("bad_args")
			end
		end
		for i = at, at + width - 1 do
			local x, z = cellAt(i)
			if CellMap.kindAt(map, x, z) ~= "wall" then
				return refuse("bad_args")
			end
			for _, other in map.runs do
				if other.id ~= runId and x >= other.x0 and x <= other.x1 and z >= other.z0 and z <= other.z1 then
					return refuse("overlap")
				end
			end
			-- a doorway opens floor to floor
			local dx, dz = if run.horizontal then 0 else 1, if run.horizontal then 1 else 0
			if CellMap.kindAt(map, x - dx, z - dz) ~= "floor" or CellMap.kindAt(map, x + dx, z + dz) ~= "floor" then
				return refuse("overlap")
			end
		end
		id = freshId(ctx, edits, "d_cut_")
		table.insert(edits.doors, { id = id :: string, run = runId, at = at, width = width })
	elseif kind == "close" then
		if type(action.doorId) ~= "string" then
			return refuse("bad_args")
		end
		local doorId: string = action.doorId
		local def = doorDef(ctx, edits, doorId)
		if def == nil or edits.closed[doorId] == true then
			return refuse("not_found")
		end
		local run = effRun(geo, def.run)
		if run == nil then
			return refuse("not_found")
		end
		if not facesInScope(geo, def.run, scopeOf(ctx, geo)) then
			return refuse("out_of_scope")
		end
		local locked = itemsInDoorways(ctx, geo, { [doorId] = true }, gone)
		if locked ~= nil then
			return locked
		end
		-- a doorway cut this round just goes away again: no cut fee, no close fee
		local cutIndex: number? = nil
		for i, d in edits.doors do
			if d.id == doorId then
				cutIndex = i
			end
		end
		if cutIndex ~= nil then
			table.remove(edits.doors, cutIndex)
		else
			edits.closed[doorId] = true
		end
		id = doorId
	else
		return refuse("bad_args")
	end

	local newGeo = HouseGeo.shared(ctx.house, edits)
	local placements = ctx.placements
	local freed: { Types.Placement } = {}
	if #detach > 0 then
		-- the floor items stand free from now on: each takes the cell nearest where it stood that
		-- still fits (a flush item moves by less than half a cell), or the edit is refused
		local loose: { [string]: boolean } = {}
		for _, d in detach do
			loose[d] = true
		end
		placements = {}
		for _, p in ctx.placements do
			if not loose[p.id] then
				table.insert(placements, p)
			end
		end
		for _, d in detach do
			local p: Types.Placement? = nil
			for _, q in ctx.placements do
				if q.id == d then
					p = q
				end
			end
			local fit = if p ~= nil then freeCell(ctx, newGeo, placements, p) else nil
			if fit == nil then
				return refuse("occupied", d)
			end
			table.insert(placements, fit)
			table.insert(freed, fit)
		end
	end
	local blocked = WallEdit.firstBlocked(placements, ctx.geo, newGeo)
	if blocked ~= nil then
		return refuse("occupied", blocked)
	end
	if seals(ctx.house, ctx.geo, newGeo) then
		return refuse("sealed")
	end
	local outcome = finish(ctx, edits, newGeo, id, gone)
	outcome.detach = freed
	return outcome
end

return WallEdit
