--!strict
-- Showcase tour schedule (phase 3 decision 13), pure. Given the tour order and a server time,
-- says which house is on show and whether its before view is up. Times are server time.
-- Before the first house starts the first house waits in its before view; after the last house
-- ends the last house stays on its after view, so the camera never goes blank.

local Types = require("../Types")

export type Frame = { slot: number, index: number, before: boolean }

local TourSchedule = {}

-- Returns nil only for an empty tour.
function TourSchedule.at(show: { Types.ShowSlot }, now: number): Frame?
	local pick = 1
	for i, s in show do
		if s.startsAt <= now then
			pick = i
		end
	end
	local s = show[pick]
	if s == nil then
		return nil
	end
	return { slot = s.slot, index = pick, before = now < s.afterAt }
end

return TourSchedule
