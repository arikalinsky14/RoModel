--!strict
-- Server-only surprise lists per zone id. No Roblox requires, so Lune can load it by relative
-- path. Zones missing here have no surprises. Clients never see these tables.

local TestZoneSurprises = require("./TestZoneSurprises")

export type Surprise = { id: string, target: string, cost: number }

local byZone: { [string]: { Surprise } } = {
	kitchen = TestZoneSurprises,
}

local ZoneSurprises = {}

function ZoneSurprises.get(zoneId: string): { Surprise }
	return byZone[zoneId] or {}
end

return ZoneSurprises
