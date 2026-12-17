--!strict
-- Server-only surprise lists per zone id. No Roblox requires, so Lune can load it by relative
-- path. Zones missing here have no surprises. Clients never see these tables.

local TestZoneSurprises = require("./TestZoneSurprises")

export type Surprise = { id: string, target: string, cost: number }

-- A negative cost is a saving: the oak boards under the living carpet refund part of the
-- replace cost (the one good surprise in the house).
local LivingSurprises: { Surprise } = { { id = "hardwood", target = "floor_living", cost = -600 } }
local BathSurprises: { Surprise } = { { id = "subfloor", target = "floor_bath", cost = 900 } }

local byZone: { [string]: { Surprise } } = {
	kitchen = TestZoneSurprises,
	living = LivingSurprises,
	bath = BathSurprises,
}

local ZoneSurprises = {}

function ZoneSurprises.get(zoneId: string): { Surprise }
	return byZone[zoneId] or {}
end

return ZoneSurprises
