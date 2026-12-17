--!strict
-- Pure wall cutaway math. An exterior wall is cut when its outward normal faces the eye:
-- dot(normal, eye - wallMidpoint) > 0. Interior walls are always cut (decision F12), whatever the
-- eye. Mid points, normals and the eye must share one space (world or room-local, the caller
-- picks). No Roblox globals, so Lune tests cover it.

export type WallInfo = {
	id: string,
	midX: number,
	midZ: number,
	normalX: number,
	normalZ: number,
	interior: boolean?,
}

local CutawayMath = {}

local function finite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

-- Returns an entry for every wall id: true when the wall is cut. A wall with non-finite numbers is
-- never cut; a non-finite eye cuts no exterior wall.
function CutawayMath.cutSet(walls: { WallInfo }, eyeX: number, eyeZ: number): { [string]: boolean }
	local out: { [string]: boolean } = {}
	local eyeOk = finite(eyeX) and finite(eyeZ)
	for _, w in walls do
		local cut = false
		if finite(w.midX) and finite(w.midZ) and finite(w.normalX) and finite(w.normalZ) then
			if w.interior then
				cut = true
			elseif eyeOk then
				cut = w.normalX * (eyeX - w.midX) + w.normalZ * (eyeZ - w.midZ) > 0
			end
		end
		out[w.id] = cut
	end
	return out
end

return CutawayMath
