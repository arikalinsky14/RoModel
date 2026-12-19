--!strict
-- Start looks of surfaces by id (phase 5 task 16a). The start house's looks come from the scope's
-- zone; surfaces a wall edit creates (floor_strip_*, `@room` pieces, new wall faces) have no entry
-- there, so the server sends their start looks with the snapshot (`Snapshot.startExtra`) and the
-- client keeps them next to the start ones. Pure.

local Types = require("../Types")
local Zones = require("./Zones")

local StartLooks = {}

-- id -> start look, for the scope's start house plus the extra looks of edited surfaces.
function StartLooks.byId(scopeId: Types.ZoneId, extra: { Types.StartSurface }?): { [string]: Types.StartSurface }
	local out: { [string]: Types.StartSurface } = {}
	for _, s in Zones.get(scopeId).startSurfaces or {} do
		out[s.id] = s
	end
	for _, s in extra or {} do
		if out[s.id] == nil then
			out[s.id] = s
		end
	end
	return out
end

-- A snapshot's extra looks, or an empty list when the field is missing or malformed.
function StartLooks.clean(raw: any): { Types.StartSurface }
	local out: { Types.StartSurface } = {}
	if type(raw) ~= "table" then
		return out
	end
	for _, s in raw do
		if
			type(s) == "table"
			and type(s.id) == "string"
			and type(s.color) == "string"
			and type(s.material) == "string"
		then
			if
				(s.kind == "wall" or s.kind == "floor" or s.kind == "ceiling")
				and type(s.ref) == "string"
				and type(s.cond) == "string"
			then
				table.insert(out, s :: Types.StartSurface)
			end
		end
	end
	return out
end

return StartLooks
