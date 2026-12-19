--!strict
-- Round brief list and budget draw (phase 3 decision 4).
-- Pure data and math: no Roblox globals, safe to require from Lune specs.
local Types = require("../Types")

export type Rng = { NextNumber: (self: any) -> number }
export type Entry = { id: string, text: string }

local CLIENTS: { Entry } = {
	{ id = "first_buyers", text = "First-time buyers" },
	{ id = "retired_couple", text = "Retired couple" },
	{ id = "young_family", text = "Young family" },
	{ id = "investor_flip", text = "Investor flip" },
	{ id = "busy_couple", text = "Busy couple" },
	{ id = "student_share", text = "Student share" },
}

local STYLES: { Entry } = {
	{ id = "warm", text = "Warm" },
	{ id = "modern", text = "Modern" },
	{ id = "cozy", text = "Cozy" },
	{ id = "bright", text = "Bright" },
	{ id = "classic", text = "Classic" },
	{ id = "calm", text = "Calm" },
	{ id = "bold", text = "Bold" },
	{ id = "natural", text = "Natural" },
}

local TIER_WORD: { [string]: string } = {
	tight = "Tight",
	standard = "Standard",
	generous = "Generous",
}

local TIER_MULT: { [string]: number } = { tight = 0.8, standard = 1.0, generous = 1.25 }

local function pick(n: number, r: number): number
	return math.clamp(math.floor(r * n) + 1, 1, n)
end

-- Picks one id from `available` with one rng value. Needs at least one id.
local function drawZone(rng: Rng, available: { Types.ZoneId }): Types.ZoneId
	assert(#available >= 1, "RoundBrief.drawZone: no zones available")
	return available[pick(#available, rng:NextNumber())]
end

-- The scope of a round is a zone id (phase 5 decision 2): the same draw under its new name.
local drawScope = drawZone

local function draw(reference: number, rng: Rng, zone: Types.ZoneId?): Types.Brief
	local r = rng:NextNumber()
	local tier: Types.BudgetTier = "standard"
	if r < 0.30 then
		tier = "tight"
	elseif r >= 0.80 then
		tier = "generous"
	end
	local jitter = -0.05 + 0.10 * rng:NextNumber()
	local raw = reference * TIER_MULT[tier] * (1 + jitter)
	local budget = math.max(500, math.floor(raw / 500 + 0.5) * 500)

	local client = CLIENTS[pick(#CLIENTS, rng:NextNumber())].id
	local first = pick(#STYLES, rng:NextNumber())
	local second = pick(#STYLES - 1, rng:NextNumber())
	if second >= first then
		second += 1
	end
	return {
		client = client,
		style = { STYLES[first].id, STYLES[second].id },
		tier = tier,
		budget = budget,
		zone = zone or "kitchen",
	}
end

-- The zone first (one rng value), then the rest of the brief with that zone's reference cost.
local function drawRound(rng: Rng, available: { Types.ZoneId }, referenceOf: (Types.ZoneId) -> number): Types.Brief
	local zone = drawZone(rng, available)
	return draw(referenceOf(zone), rng, zone)
end

return {
	CLIENTS = CLIENTS,
	STYLES = STYLES,
	TIER_WORD = TIER_WORD,
	draw = draw,
	drawZone = drawZone,
	drawScope = drawScope,
	drawRound = drawRound,
}
