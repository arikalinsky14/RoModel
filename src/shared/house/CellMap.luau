--!strict
-- Cell map of one house (phase 5, decision 5 and 8). Pure: no Roblox globals.
-- The map is recomputed from the start runs, the start doors and the player's WallEdits;
-- it is never stored. Every cell starts as `floor`. Cells of an existing run become `wall`.
-- A door cuts its run's cells to `door`, except where another run also covers the cell
-- (then the other wall wins). A closed door, a door on a removed run and a door whose run
-- is unknown leave the wall cells alone (or floor, when the run is gone).
--
-- Storage is flat: index = z * w + x + 1 for cell (x, z). Kinds are the numbers below.
local Types = require("../Types")

export type Layout = {
	cells: Types.Cell,
	runs: { Types.RunDef },
	doors: { Types.DoorDef },
	seeds: { Types.RoomSeed },
}

-- A run with a <= b normalised. horizontal means it varies in x (x0 .. x1 at z0 == z1).
export type EffRun = {
	id: string,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	horizontal: boolean,
	start: boolean,
}

export type Map = {
	w: number,
	h: number,
	kinds: { number },
	doorOf: { [number]: string }, -- flat index -> door id, for `door` cells
	runs: { EffRun }, -- existing runs, start runs first then added, in data order
}

local CellMap = {}

CellMap.FLOOR = 1
CellMap.WALL = 2
CellMap.DOOR = 3

local FLOOR, WALL, DOOR = 1, 2, 3

function CellMap.noEdits(): Types.WallEdits
	return { removed = {}, added = {}, doors = {}, closed = {} }
end

function CellMap.normalise(run: Types.RunDef, start: boolean): EffRun
	local ax, az, bx, bz = run.a.x, run.a.z, run.b.x, run.b.z
	assert(ax == bx or az == bz, "run must be axis aligned: " .. run.id)
	assert(not start or (ax <= bx and az <= bz), "start run must have a <= b: " .. run.id)
	return {
		id = run.id,
		x0 = math.min(ax, bx),
		z0 = math.min(az, bz),
		x1 = math.max(ax, bx),
		z1 = math.max(az, bz),
		horizontal = az == bz,
		start = start,
	}
end

function CellMap.runLength(run: EffRun): number
	if run.horizontal then
		return run.x1 - run.x0 + 1
	end
	return run.z1 - run.z0 + 1
end

function CellMap.build(layout: Layout, edits: Types.WallEdits): Map
	local w, h = layout.cells.x, layout.cells.z
	local kinds: { number } = table.create(w * h, FLOOR)
	local cover: { number } = table.create(w * h, 0)
	local doorOf: { [number]: string } = {}
	local runs: { EffRun } = {}
	local byId: { [string]: EffRun } = {}

	local function add(def: Types.RunDef, start: boolean)
		if edits.removed[def.id] then
			return
		end
		local run = CellMap.normalise(def, start)
		table.insert(runs, run)
		byId[run.id] = run
		for z = math.max(run.z0, 0), math.min(run.z1, h - 1) do
			for x = math.max(run.x0, 0), math.min(run.x1, w - 1) do
				local idx = z * w + x + 1
				kinds[idx] = WALL
				cover[idx] += 1
			end
		end
	end
	for _, def in layout.runs do
		add(def, true)
	end
	for _, def in edits.added do
		add(def, false)
	end

	local function cut(door: Types.DoorDef)
		if edits.closed[door.id] then
			return
		end
		local run = byId[door.run]
		if run == nil then
			return
		end
		local len = CellMap.runLength(run)
		for i = door.at, math.min(door.at + door.width, len) - 1 do
			if i >= 0 then
				local x = if run.horizontal then run.x0 + i else run.x0
				local z = if run.horizontal then run.z0 else run.z0 + i
				if x >= 0 and x < w and z >= 0 and z < h then
					local idx = z * w + x + 1
					if cover[idx] == 1 then
						kinds[idx] = DOOR
						doorOf[idx] = door.id
					end
				end
			end
		end
	end
	for _, door in layout.doors do
		cut(door)
	end
	for _, door in edits.doors do
		cut(door)
	end

	return { w = w, h = h, kinds = kinds, doorOf = doorOf, runs = runs }
end

function CellMap.index(map: Map, x: number, z: number): number?
	if x < 0 or z < 0 or x >= map.w or z >= map.h then
		return nil
	end
	return z * map.w + x + 1
end

function CellMap.kindAt(map: Map, x: number, z: number): Types.CellKind?
	local idx = CellMap.index(map, x, z)
	if idx == nil then
		return nil
	end
	local k = map.kinds[idx]
	if k == WALL then
		return "wall"
	elseif k == DOOR then
		return "door"
	end
	return "floor"
end

return CellMap
