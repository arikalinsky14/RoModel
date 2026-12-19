--!strict
-- The start looks a snapshot carries for surfaces the wall edits created (phase 5 task 16a). Kept
-- apart from StartLooks so HouseState can use it without requiring the zone registry. Pure.

local Types = require("../Types")

local StartExtra = {}

-- The looks in `live` whose id the start house does not have: what the snapshot carries.
function StartExtra.extra(startSurfaces: { Types.StartSurface }, live: { Types.StartSurface }): { Types.StartSurface }
	local known: { [string]: boolean } = {}
	for _, s in startSurfaces do
		known[s.id] = true
	end
	local out: { Types.StartSurface } = {}
	for _, s in live do
		if not known[s.id] then
			table.insert(out, table.clone(s))
		end
	end
	return out
end

return StartExtra
