--!strict
-- Display words for the lobby and the brief card. Pure, so Lune can test it. Words and numbers
-- only: no sentences (hard rule 3).
local Money = require("./Money")
local RoundBrief = require("../round/RoundBrief")
local Types = require("../Types")

export type Lines = { client: string, styles: { string }, tier: string, budget: string }

local BriefLines = {}

local function textOf(list: { RoundBrief.Entry }, id: string): string
	for _, entry in list do
		if entry.id == id then
			return entry.text
		end
	end
	return id
end

function BriefLines.lines(brief: Types.Brief): Lines
	local styles: { string } = {}
	for _, id in brief.style do
		table.insert(styles, textOf(RoundBrief.STYLES, id))
	end
	return {
		client = textOf(RoundBrief.CLIENTS, brief.client),
		styles = styles,
		tier = RoundBrief.TIER_WORD[brief.tier] or brief.tier,
		budget = Money.format(brief.budget),
	}
end

-- Whole seconds left, rounded up, never below 0. nil while waiting (endsAt 0 or missing).
function BriefLines.seconds(endsAt: number?, now: number): number?
	if endsAt == nil or endsAt <= 0 then
		return nil
	end
	return math.max(0, math.ceil(endsAt - now))
end

-- Opacity of the fading card: 1 at the start, 0 after duration.
function BriefLines.fade(elapsed: number, duration: number): number
	if duration <= 0 then
		return 0
	end
	return 1 - math.clamp(elapsed / duration, 0, 1)
end

-- Name chips: non-empty names only, in order, capped (the rest are dropped).
function BriefLines.chips(humans: { string }?, cap: number): { string }
	local out: { string } = {}
	for _, name in humans or {} do
		if name ~= "" and #out < cap then
			table.insert(out, name)
		end
	end
	return out
end

return BriefLines
