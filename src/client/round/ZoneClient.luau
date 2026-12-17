--!strict
-- The zone the player's plot currently shows. The server names it in the brief and in the
-- plot hand-off; anything else is ignored, so a bad payload cannot swap the room.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Zones = require(ReplicatedStorage.Shared.zones.Zones)

local ZoneClient = {}

local currentId: Types.ZoneId = "kitchen"
local listeners: { [number]: (Types.ZoneDef) -> () } = {}
local nextId = 0

function ZoneClient.get(): Types.ZoneDef
	return Zones.get(currentId)
end

function ZoneClient.id(): Types.ZoneId
	return currentId
end

-- Accepts any value; returns true when the zone changed.
function ZoneClient.apply(id: any): boolean
	if not Zones.isZoneId(id) or id == currentId or table.find(Zones.available(), id) == nil then
		return false
	end
	currentId = id :: Types.ZoneId
	local def = Zones.get(currentId)
	for _, fn in table.clone(listeners) do
		local ok, err = pcall(fn, def)
		if not ok then
			warn("ZoneClient listener failed: " .. tostring(err))
		end
	end
	return true
end

function ZoneClient.onChanged(fn: (Types.ZoneDef) -> ()): () -> ()
	nextId += 1
	local key = nextId
	listeners[key] = fn
	return function()
		listeners[key] = nil
	end
end

return ZoneClient
