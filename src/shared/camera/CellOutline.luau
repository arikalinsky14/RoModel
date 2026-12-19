--!strict
-- Pure outline math for the scope marks: a set of grid cells becomes the loops that bound it, with
-- collinear edges merged. Cells are integer (x, z); corners are the cell corners, so a cell (x, z)
-- spans corners (x, z) to (x + 1, z + 1). No Roblox globals, so Lune tests cover it.

local Types = require("../Types")
export type Cells = { [string]: boolean }
export type Corner = { x: number, z: number }
export type Segment = { x0: number, z0: number, x1: number, z1: number }

local CellOutline = {}

local function key(x: number, z: number): string
	return x .. "," .. z
end

local function parse(k: string): (number, number)
	local a, b = string.match(k, "^(-?%d+),(-?%d+)$")
	return tonumber(a) :: number, tonumber(b) :: number
end

function CellOutline.has(cells: Cells, x: number, z: number): boolean
	return cells[key(x, z)] == true
end

function CellOutline.add(cells: Cells, x: number, z: number)
	cells[key(x, z)] = true
end

-- Adds every cell of an inclusive cell rect.
function CellOutline.addRect(cells: Cells, x0: number, z0: number, x1: number, z1: number)
	for z = z0, z1 do
		for x = x0, x1 do
			cells[key(x, z)] = true
		end
	end
end

-- One pass of close: the cells between two cells of the set, never a blocked one.
local function closeOnce(cells: Cells, gap: number, blocked: Cells?): (Cells, boolean)
	local out: Cells = table.clone(cells)
	local grew = false
	for k in cells do
		local x, z = parse(k)
		for _, d in { { 1, 0 }, { 0, 1 } } do
			local dx, dz = d[1], d[2]
			if not cells[key(x + dx, z + dz)] then
				for n = 2, gap + 1 do
					if cells[key(x + dx * n, z + dz * n)] then
						local free = true
						for m = 1, n - 1 do
							if blocked ~= nil and blocked[key(x + dx * m, z + dz * m)] then
								free = false
							end
						end
						if free then
							for m = 1, n - 1 do
								local mk = key(x + dx * m, z + dz * m)
								if not out[mk] then
									out[mk] = true
									grew = true
								end
							end
						end
						break
					end
				end
			end
		end
	end
	return out, grew
end

-- Fills the cells that sit between two cells of the set in a row or a column (a wall, a doorway or
-- a gap of up to `gap` cells between two rooms), so the rooms of a scope read as one area. It
-- repeats until nothing more fills, so the corner or junction cell of a free standing wall, which
-- only has a filled wall cell opposite a room cell, is taken in too: every wall with scope rooms on
-- both faces ends up inside. `blocked` cells (the floor of rooms outside the scope) are never filled.
function CellOutline.close(cells: Cells, gap: number, blocked: Cells?): Cells
	local out = cells
	for _ = 1, 8 do
		local grew
		out, grew = closeOnce(out, gap, blocked)
		if not grew then
			break
		end
	end
	return out
end

-- The boundary loops of the set, each a list of corners with collinear ones merged. An outer
-- boundary and each hole is its own loop. Loop order and start corner are deterministic.
function CellOutline.loops(cells: Cells): { { Corner } }
	-- every side with no neighbour is a directed edge, clockwise around its cell (z grows down)
	type Edge = { x0: number, z0: number, x1: number, z1: number, used: boolean }
	local starts: { [string]: { Edge } } = {}
	local all: { Edge } = {}
	local function edge(x0: number, z0: number, x1: number, z1: number)
		local e: Edge = { x0 = x0, z0 = z0, x1 = x1, z1 = z1, used = false }
		table.insert(all, e)
		local k = key(x0, z0)
		local list = starts[k]
		if list == nil then
			list = {}
			starts[k] = list
		end
		table.insert(list, e)
	end
	local ordered: { string } = {}
	for k in cells do
		table.insert(ordered, k)
	end
	table.sort(ordered, function(a: string, b: string): boolean
		local ax, az = parse(a)
		local bx, bz = parse(b)
		if az ~= bz then
			return az < bz
		end
		return ax < bx
	end)
	for _, k in ordered do
		local x, z = parse(k)
		if not cells[key(x, z - 1)] then
			edge(x, z, x + 1, z)
		end
		if not cells[key(x + 1, z)] then
			edge(x + 1, z, x + 1, z + 1)
		end
		if not cells[key(x, z + 1)] then
			edge(x + 1, z + 1, x, z + 1)
		end
		if not cells[key(x - 1, z)] then
			edge(x, z + 1, x, z)
		end
	end
	local loops: { { Corner } } = {}
	for _, first in all do
		if not first.used then
			local pts: { Corner } = {}
			local e = first
			while true do
				e.used = true
				table.insert(pts, { x = e.x0, z = e.z0 })
				local nextEdge: Edge? = nil
				local list = starts[key(e.x1, e.z1)] or {}
				-- at a pinch (two cells touching at a corner) keep the loop with the cell it came from:
				-- prefer the unused edge that turns right (clockwise), else the straight one
				local dx, dz = e.x1 - e.x0, e.z1 - e.z0
				local best = -math.huge
				for _, c in list do
					if not c.used then
						local cx, cz = c.x1 - c.x0, c.z1 - c.z0
						local cross = dx * cz - dz * cx -- positive turns clockwise in this frame
						if cross > best then
							best, nextEdge = cross, c
						end
					end
				end
				if nextEdge == nil then
					break
				end
				e = nextEdge
			end
			-- merge collinear corners
			local n = #pts
			local merged: { Corner } = {}
			for i = 1, n do
				local a, b, c = pts[(i - 2) % n + 1], pts[i], pts[i % n + 1]
				local cross = (b.x - a.x) * (c.z - b.z) - (b.z - a.z) * (c.x - b.x)
				if cross ~= 0 then
					table.insert(merged, b)
				end
			end
			table.insert(loops, merged)
		end
	end
	return loops
end

export type Rect = { min: { x: number, z: number }, size: { x: number, z: number } }

-- The cells of a room rect in grid cells of `grid` metres.
local function rectCells(cells: Cells, r: Rect, grid: number)
	local x0, z0 = math.floor(r.min.x / grid + 0.5), math.floor(r.min.z / grid + 0.5)
	local x1 = math.floor((r.min.x + r.size.x) / grid + 0.5) - 1
	local z1 = math.floor((r.min.z + r.size.z) / grid + 0.5) - 1
	CellOutline.addRect(cells, x0, z0, x1, z1)
end

-- The cells a scope outline goes round: the scope rooms plus the walls and doorways between them
-- (so the scope is one area), never a room outside the scope. Returned closed, not a bounding box.
function CellOutline.scopeCells(scope: { Types.RoomRect }, all: { Types.RoomRect }, grid: number): Cells
	local cells: Cells = {}
	for _, r in scope do
		rectCells(cells, r, grid)
	end
	local blocked: Cells = {}
	for _, r in all do
		local one: Cells = {}
		rectCells(one, r, grid)
		for k in one do
			if not cells[k] then
				blocked[k] = true
			end
		end
	end
	return CellOutline.close(cells, 1, blocked)
end

-- The boundary of the set as merged segments (one per straight stretch).
function CellOutline.segments(cells: Cells): { Segment }
	local out: { Segment } = {}
	for _, loop in CellOutline.loops(cells) do
		for i, a in loop do
			local b = loop[i % #loop + 1]
			table.insert(out, { x0 = a.x, z0 = a.z, x1 = b.x, z1 = b.z })
		end
	end
	return out
end

return CellOutline
