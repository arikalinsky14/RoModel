--!strict
-- Zone registry. Only registered zones can be fetched; living and bath arrive in task 4.

local Types = require("../Types")
local TestZone = require("./TestZone")

type ZoneId = Types.ZoneId

local idList: { ZoneId } = { "kitchen", "living", "bath" }
local ids = table.freeze(idList)

local registry: { [string]: Types.ZoneDef } = {
	kitchen = TestZone, -- the phase 2 test zone is the kitchen data module
}

local Zones = {}

Zones.ids = ids

function Zones.isZoneId(x: any): boolean
	if type(x) ~= "string" then
		return false
	end
	for _, id in ids do
		if id == x then
			return true
		end
	end
	return false
end

function Zones.get(id: ZoneId): Types.ZoneDef
	local def = registry[id :: string]
	if def == nil then
		if Zones.isZoneId(id) then
			error(("zone '%s' is not registered yet"):format(id), 2)
		end
		error(("unknown zone id '%s'"):format(tostring(id)), 2)
	end
	return def
end

-- registered ids, in Zones.ids order
function Zones.available(): { ZoneId }
	local out: { ZoneId } = {}
	for _, id in ids do
		if registry[id] ~= nil then
			table.insert(out, id)
		end
	end
	return out
end

return Zones
