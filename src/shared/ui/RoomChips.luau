--!strict
-- Pure rules for the room chips: which room holds the camera focus, and when the chips hide.
local Types = require("../Types")

local RoomChips = {}

local SMALL_HEIGHT = 700 -- a viewport shorter than this is the Small layout

function RoomChips.isSmall(viewportY: number): boolean
	return viewportY < SMALL_HEIGHT
end

-- Id of the room holding the focus point. A focus outside every room (a pan past the walls)
-- belongs to the nearest room by distance to its rectangle. Ties go to the earlier room.
function RoomChips.focusedRoom(rooms: { Types.RoomRect }, focus: Types.Vec2): string?
	local best: string? = nil
	local bestDist = math.huge
	for _, r in rooms do
		local dx = math.max(r.min.x - focus.x, 0, focus.x - (r.min.x + r.size.x))
		local dz = math.max(r.min.z - focus.z, 0, focus.z - (r.min.z + r.size.z))
		local d = dx * dx + dz * dz
		if d < bestDist then
			bestDist = d
			best = r.id
		end
	end
	return best
end

-- Chips hide while placing or previewing on Small, to keep the view clear.
function RoomChips.visible(mode: string, viewportY: number): boolean
	if RoomChips.isSmall(viewportY) and (mode == "placing" or mode == "previewing") then
		return false
	end
	return true
end

return RoomChips
