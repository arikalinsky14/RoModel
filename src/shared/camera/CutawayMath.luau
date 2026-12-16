--!strict
-- Pure wall cutaway math. A wall is cut when its outward normal faces the eye:
-- dot(normal, eye - wallMidpoint) > 0. Mid points, normals and the eye must share one space
-- (world or room-local, the caller picks). No Roblox globals, so Lune tests cover it.

export type WallInfo = { id: string, midX: number, midZ: number, normalX: number, normalZ: number }

local CutawayMath = {}

local function finite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

-- Returns an entry for every wall id: true when the wall is cut. A non-finite eye, or a wall with
-- non-finite numbers, cuts nothing.
function CutawayMath.cutSet(walls: { WallInfo }, eyeX: number, eyeZ: number): { [string]: boolean }
	local out: { [string]: boolean } = {}
	local eyeOk = finite(eyeX) and finite(eyeZ)
	for _, w in walls do
		local cut = false
		if eyeOk and finite(w.midX) and finite(w.midZ) and finite(w.normalX) and finite(w.normalZ) then
			cut = w.normalX * (eyeX - w.midX) + w.normalZ * (eyeZ - w.midZ) > 0
		end
		out[w.id] = cut
	end
	return out
end

return CutawayMath
