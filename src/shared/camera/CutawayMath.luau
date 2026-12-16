--!strict
-- Pure wall cutaway math. A wall is cut when its outward normal faces the eye:
-- dot(normal, eye - wallMidpoint) > 0. Mid points, normals and the eye must share one space
-- (world or room-local, the caller picks). Interior walls are cut instead when the eye and the
-- camera focus lie strictly on opposite sides of the wall's line. That line is the face line of
-- the wall's owning room (the inner face, where the wall's a and b lie), so callers pass the face
-- midpoint, not the centre of the thick part. No Roblox globals, so Lune
-- tests cover it.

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

-- Returns an entry for every wall id: true when the wall is cut. A non-finite eye, or a wall with
-- non-finite numbers, cuts nothing; a non-finite focus cuts no interior wall.
function CutawayMath.cutSet(
	walls: { WallInfo },
	eyeX: number,
	eyeZ: number,
	focusX: number,
	focusZ: number
): { [string]: boolean }
	local out: { [string]: boolean } = {}
	local eyeOk = finite(eyeX) and finite(eyeZ)
	local focusOk = finite(focusX) and finite(focusZ)
	for _, w in walls do
		local cut = false
		if eyeOk and finite(w.midX) and finite(w.midZ) and finite(w.normalX) and finite(w.normalZ) then
			local eyeSide = w.normalX * (eyeX - w.midX) + w.normalZ * (eyeZ - w.midZ)
			if w.interior then
				if focusOk then
					local focusSide = w.normalX * (focusX - w.midX) + w.normalZ * (focusZ - w.midZ)
					cut = (eyeSide > 0 and focusSide < 0) or (eyeSide < 0 and focusSide > 0)
				end
			else
				cut = eyeSide > 0
			end
		end
		out[w.id] = cut
	end
	return out
end

return CutawayMath
