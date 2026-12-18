--!strict
-- Chooses which light items of the viewed house are lit (phase 6 decision 6): at most `cap`,
-- nearest to the focus first. Ties break on id, so the same house always lights the same set.
local LightPick = {}

export type Candidate = { id: string, x: number, y: number, z: number, room: string? }
export type Focus = { x: number, y: number, z: number, room: string? }

local CAP = 8

local function finite(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end

local function dist2(c: Candidate, f: Focus): number
	local dx, dy, dz = c.x - f.x, c.y - f.y, c.z - f.z
	return dx * dx + dy * dy + dz * dz
end

-- Ids to light. Candidates in the focus room (when both name a room) come before all others.
-- Candidates with a non finite position are never lit.
-- `lit` and `margin` add hysteresis: a light already lit counts `margin` closer, so a candidate
-- must beat it by more than that to take its slot (no flicker when two lights are equally near).
function LightPick.pick(
	candidates: { Candidate },
	focus: Focus,
	cap: number?,
	lit: { string }?,
	margin: number?
): { string }
	local limit = math.max(0, math.floor(cap or CAP))
	local pool: { Candidate } = {}
	for _, c in candidates do
		if finite(c.x) and finite(c.y) and finite(c.z) then
			table.insert(pool, c)
		end
	end
	local fx = if finite(focus.x)
			and finite(focus.y)
			and finite(focus.z)
		then focus
		else { x = 0, y = 0, z = 0, room = focus.room }
	local sticky: { [string]: boolean } = {}
	for _, id in lit or {} do
		sticky[id] = true
	end
	local m = if margin ~= nil and finite(margin) then math.max(0, margin) else 0
	local function eff(c: Candidate): number
		local d2 = dist2(c, fx)
		if m > 0 and sticky[c.id] then
			local d = math.max(0, math.sqrt(d2) - m)
			return d * d
		end
		return d2
	end
	local function inRoom(c: Candidate): boolean
		return fx.room ~= nil and c.room == fx.room
	end
	table.sort(pool, function(a: Candidate, b: Candidate): boolean
		local ra, rb = inRoom(a), inRoom(b)
		if ra ~= rb then
			return ra
		end
		local da, db = eff(a), eff(b)
		if da ~= db then
			return da < db
		end
		return a.id < b.id
	end)
	local out: { string } = {}
	for i = 1, math.min(limit, #pool) do
		table.insert(out, pool[i].id)
	end
	return out
end

-- Where the camera looks at floor level: the ray from the camera along its look direction meets
-- the plane y = planeY. Looking level or up (or a non finite input) gives the camera position.
function LightPick.focusPoint(
	camX: number,
	camY: number,
	camZ: number,
	lookX: number,
	lookY: number,
	lookZ: number,
	planeY: number
): Focus
	local ok = finite(camX) and finite(camY) and finite(camZ) and finite(lookX) and finite(lookY) and finite(lookZ)
	if not ok then
		return { x = 0, y = 0, z = 0 }
	end
	if lookY >= -0.05 or camY <= planeY then
		return { x = camX, y = camY, z = camZ }
	end
	local t = (planeY - camY) / lookY
	return { x = camX + lookX * t, y = planeY, z = camZ + lookZ * t }
end

LightPick.CAP = CAP
LightPick.MARGIN = 0.5

return LightPick
