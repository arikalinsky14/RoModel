--!strict
-- Wall tool maths (phase 5 task 9). Pure: no Roblox globals. The client turns a drag into a cell
-- snapped straight run, a tap along a run into a legal doorway spot, and a selected wall into the
-- actions WallEdit would allow. Every legality and cost answer comes from WallEdit itself (the same
-- rules the server runs), so the ghost never disagrees with the server except on a stale snapshot.

local Types = require("../Types")
local Units = require("../Units")
local Budget = require("../reno/Budget")
local CellMap = require("./CellMap")
local HouseGeo = require("./HouseGeo")
local WallEdit = require("./WallEdit")
local ZoneView = require("../zones/ZoneView")

local GRID = Units.GRID

local WallDraw = {}

-- Inclusive cells, a <= b on the varying axis (the shape the server stores).
export type Run = { ax: number, az: number, bx: number, bz: number }

export type ActionState = {
	show: boolean, -- the button exists for this run
	refused: boolean, -- shown, but the rules say no right now (occupied or sealed): pressing pulses why
	reason: Types.Reason,
	blocking: string?, -- the item in the way (occupied)
	cost: number?,
}
export type Actions = {
	remove: ActionState,
	move: ActionState,
	door: ActionState,
	close: ActionState,
}

local hidden: ActionState = { show = false, refused = false, reason = "bad_args" }

-- Reasons that mean "not this wall", as opposed to "not right now". The first group hides the
-- button; occupied and sealed keep it, so the player can see what stops the edit.
local function stateOf(out: WallEdit.Outcome): ActionState
	if out.ok then
		return { show = true, refused = false, reason = "ok", cost = out.cost }
	end
	if out.reason == "occupied" or out.reason == "sealed" then
		return { show = true, refused = true, reason = out.reason, blocking = out.blocking }
	end
	return { show = false, refused = false, reason = out.reason }
end

-- The dominant axis of the drag decides the run: it keeps the start cell's row (or column) and
-- runs to the current cell along that axis, no longer than the longest legal run and inside the
-- grid. Cells are integers from the house origin. A drag that has not left its start cell gives a
-- one cell run (WallEdit refuses it, the ghost shows it red).
function WallDraw.snapRun(sx: number, sz: number, cx: number, cz: number, gridW: number, gridH: number): Run
	sx = math.clamp(sx, 0, gridW - 1)
	sz = math.clamp(sz, 0, gridH - 1)
	local dx, dz = cx - sx, cz - sz
	local reach = WallEdit.MAX_LENGTH - 1
	if math.abs(dx) >= math.abs(dz) then
		local ex = math.clamp(sx + math.clamp(dx, -reach, reach), 0, gridW - 1)
		return { ax = math.min(sx, ex), az = sz, bx = math.max(sx, ex), bz = sz }
	end
	local ez = math.clamp(sz + math.clamp(dz, -reach, reach), 0, gridH - 1)
	return { ax = sx, az = math.min(sz, ez), bx = sx, bz = math.max(sz, ez) }
end

function WallDraw.runLength(r: Run): number
	return (r.bx - r.ax) + (r.bz - r.az) + 1
end

-- Cell of a point in room metres, kept inside the grid.
function WallDraw.cellOf(mx: number, mz: number, gridW: number, gridH: number): (number, number)
	local x, z = Units.cellAt(mx, mz)
	return math.clamp(x, 0, gridW - 1), math.clamp(z, 0, gridH - 1)
end

-- The WallEdit context for a snapshot: the geometry is cached per (house, edits), since building
-- it costs about 10 ms at this house size. Nil for an unknown scope or malformed edits.
local cacheHouse: Types.HouseDef? = nil
local cacheKey = ""
local cacheGeo: HouseGeo.Geo? = nil

function WallDraw.context(
	house: Types.HouseDef,
	scopeId: Types.ZoneId,
	edits: Types.WallEdits,
	placements: { Types.Placement }
): WallEdit.Context?
	local scope = house.scopes[scopeId]
	if scope == nil or type(edits) ~= "table" then
		return nil
	end
	local okKey, key = pcall(ZoneView.key, edits)
	if not okKey then
		return nil
	end
	if cacheGeo == nil or cacheHouse ~= house or cacheKey ~= key then
		local ok, geo = pcall(HouseGeo.shared, house, edits)
		if not ok then
			return nil
		end
		cacheHouse, cacheKey, cacheGeo = house, key, geo :: HouseGeo.Geo
	end
	return {
		house = house,
		edits = edits,
		geo = cacheGeo :: HouseGeo.Geo,
		seeds = scope.seeds,
		placements = placements,
	}
end

function WallDraw.effRun(ctx: WallEdit.Context, runId: string): CellMap.EffRun?
	for _, r in ctx.geo.graph.map.runs do
		if r.id == runId then
			return r
		end
	end
	return nil
end

-- The cells a doorway def covers (inclusive), on its run.
function WallDraw.doorCells(run: CellMap.EffRun, def: Types.DoorDef): Run
	if run.horizontal then
		return { ax = run.x0 + def.at, az = run.z0, bx = run.x0 + def.at + def.width - 1, bz = run.z0 }
	end
	return { ax = run.x0, az = run.z0 + def.at, bx = run.x0, bz = run.z0 + def.at + def.width - 1 }
end

-- The doorway def (start or cut) with this id.
function WallDraw.doorDef(ctx: WallEdit.Context, id: string): Types.DoorDef?
	for _, d in ctx.house.doors do
		if d.id == id then
			return d
		end
	end
	for _, d in ctx.edits.doors do
		if d.id == id then
			return d
		end
	end
	return nil
end

-- The open doorway under a cell, nil when the cell is not a doorway cell.
function WallDraw.doorAtCell(ctx: WallEdit.Context, x: number, z: number): Types.DoorDef?
	local map = ctx.geo.graph.map
	local idx = CellMap.index(map, x, z)
	if idx == nil then
		return nil
	end
	local id = map.doorOf[idx]
	if id == nil then
		return nil
	end
	return WallDraw.doorDef(ctx, id)
end

-- Cell offsets `at` where a 6 cell doorway fits this run by the cell rules of WallEdit (inside the
-- run with one cell to spare at both ends, plain wall of this run, floor on both sides, no doorway
-- in the buffer cells). Items and sealing are checked by WallEdit.apply on the spot picked.
function WallDraw.doorSpots(ctx: WallEdit.Context, runId: string): { number }
	local out: { number } = {}
	local run = WallDraw.effRun(ctx, runId)
	if run == nil then
		return out
	end
	local map = ctx.geo.graph.map
	local width = WallEdit.DOOR_WIDTH
	local len = CellMap.runLength(run)
	local function cellAt(i: number): (number, number)
		if run.horizontal then
			return run.x0 + i, run.z0
		end
		return run.x0, run.z0 + i
	end
	local dx, dz = if run.horizontal then 0 else 1, if run.horizontal then 1 else 0
	for at = 1, len - 1 - width do
		local ok = true
		for _, i in { at - 1, at + width } do
			local x, z = cellAt(i)
			if CellMap.kindAt(map, x, z) == "door" then
				ok = false
			end
		end
		if ok then
			for i = at, at + width - 1 do
				local x, z = cellAt(i)
				if CellMap.kindAt(map, x, z) ~= "wall" then
					ok = false
					break
				end
				if CellMap.kindAt(map, x - dx, z - dz) ~= "floor" or CellMap.kindAt(map, x + dx, z + dz) ~= "floor" then
					ok = false
					break
				end
				for _, other in map.runs do
					if other.id ~= runId and x >= other.x0 and x <= other.x1 and z >= other.z0 and z <= other.z1 then
						ok = false
					end
				end
				if not ok then
					break
				end
			end
		end
		if ok then
			table.insert(out, at)
		end
	end
	return out
end

-- Where along a run (in cells from its a end, fractional) a point in room metres lies.
function WallDraw.along(run: CellMap.EffRun, mx: number, mz: number): number
	if run.horizontal then
		return mx / GRID - run.x0
	end
	return mz / GRID - run.z0
end

-- The `at` that centres a doorway on a point `t` cells along the run (before snapping).
function WallDraw.desiredAt(t: number): number
	return math.floor(t - WallEdit.DOOR_WIDTH / 2 + 0.5)
end

-- The legal spot nearest the wanted one (the lower one on a tie); nil without spots.
function WallDraw.snapDoor(spots: { number }, desired: number): number?
	local best: number? = nil
	local bestDist = math.huge
	for _, at in spots do
		local d = math.abs(at - desired)
		if d < bestDist then
			best, bestDist = at, d
		end
	end
	return best
end

-- Spots ordered nearest first, so a caller can fall through to the next when WallEdit refuses one
-- (an item at the spot).
function WallDraw.doorSpotsNear(spots: { number }, desired: number): { number }
	local out: { number } = table.clone(spots)
	table.sort(out, function(a: number, b: number): boolean
		local da, db = math.abs(a - desired), math.abs(b - desired)
		if da ~= db then
			return da < db
		end
		return a < b
	end)
	return out
end

-- The edits with one more doorway on a run, for pricing it without building geometry.
local function withDoor(edits: Types.WallEdits, runId: string): Types.WallEdits
	local copy = WallEdit.copyEdits(edits)
	table.insert(copy.doors, { id = "d_preview", run = runId, at = 1, width = WallEdit.DOOR_WIDTH })
	return copy
end

-- Which buttons the wall tool shows for a selected wall, with what each costs. `doorId` is the
-- doorway that is selected (close needs one). Hidden: the rules say this wall is not editable at
-- all (exterior, out of scope, no doorway spot). Shown but refused: an item stands in the way
-- (occupied) or the edit would shut a room in (sealed).
function WallDraw.actions(ctx: WallEdit.Context, runId: string, doorId: string?): Actions
	local out: Actions = { remove = hidden, move = hidden, door = hidden, close = hidden }
	local removal = WallEdit.apply(ctx, { kind = "remove", runId = runId })
	out.remove = stateOf(removal)
	-- a move starts as a removal, so it is legal exactly when the removal is (the new run is
	-- checked as the player draws it)
	out.move = table.clone(out.remove)
	out.move.cost = nil
	if removal.ok or removal.reason == "occupied" or removal.reason == "sealed" then
		local spots = WallDraw.doorSpots(ctx, runId)
		if #spots > 0 then
			local price = Budget.wallCost(ctx.house.runs, withDoor(ctx.edits, runId))
				- Budget.wallCost(ctx.house.runs, ctx.edits)
			out.door = { show = true, refused = false, reason = "ok", cost = price }
		end
	end
	if doorId ~= nil then
		out.close = stateOf(WallEdit.apply(ctx, { kind = "close", doorId = doorId }))
	end
	return out
end

return WallDraw
