--!strict
-- View model for the showcase vote bar (phase 3 decisions 11 and 13), pure. Given the tour order,
-- the player's own slot, a server time and the stars the player has picked so far, says which
-- house is on show, whether voting is open, which stars are lit and where each dot stands.

local TourSchedule = require("../round/TourSchedule")
local Types = require("../Types")

export type DotState = "past" | "current" | "ahead"
export type Dot = { slot: number, state: DotState }
export type Model = {
	slot: number, -- the house on show
	index: number,
	own: boolean, -- the player's own house: no stars
	unlocked: boolean, -- the server accepts a vote for this house now
	active: boolean, -- unlocked and not own: the stars take presses
	lit: number, -- stars filled, 0 to 5
	dots: { Dot },
}

local VoteBarModel = {}

VoteBarModel.STARS = 5

-- picks: stars by house slot. gone: optional, true for a slot whose plot left the server. Returns nil for an empty tour.
function VoteBarModel.build(
	show: { Types.ShowSlot },
	ownSlot: number?,
	now: number,
	picks: { [number]: number },
	gone: ((slot: number) -> boolean)? -- the house's plot is gone (owner left): no voting
): Model?
	local frame = TourSchedule.at(show, now)
	if frame == nil then
		return nil
	end
	local entry = show[frame.index]
	local own = ownSlot ~= nil and frame.slot == ownSlot
	local unlocked = now >= entry.unlockAt
	local lit = 0
	if not own then
		lit = math.clamp(math.floor(picks[frame.slot] or 0), 0, VoteBarModel.STARS)
	end
	local dots: { Dot } = {}
	for i, s in show do
		local state: DotState = if i < frame.index then "past" elseif i == frame.index then "current" else "ahead"
		table.insert(dots, { slot = s.slot, state = state })
	end
	return {
		slot = frame.slot,
		index = frame.index,
		own = own,
		unlocked = unlocked,
		active = unlocked and not own and not (gone ~= nil and gone(frame.slot)),
		lit = lit,
		dots = dots,
	}
end

-- True for star number n (1 to 5) when it is filled.
function VoteBarModel.isLit(model: Model, n: number): boolean
	return n <= model.lit
end

return VoteBarModel
