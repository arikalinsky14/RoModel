--!strict
local T = require("../T")
local TourSchedule = require("../../src/shared/round/TourSchedule")

local show = {
	{ slot = 3, startsAt = 100, afterAt = 103, unlockAt = 105, endsAt = 115 },
	{ slot = 0, startsAt = 115, afterAt = 118, unlockAt = 120, endsAt = 130 },
}

return function(t: T.Api)
	t.test("empty tour has no frame", function()
		t.eq(TourSchedule.at({}, 5), nil)
	end)

	t.test("before the first start waits on the first house, before view", function()
		t.eq(TourSchedule.at(show, 50), { slot = 3, index = 1, before = true })
	end)

	t.test("before view ends at afterAt", function()
		t.eq(TourSchedule.at(show, 102.9), { slot = 3, index = 1, before = true })
		t.eq(TourSchedule.at(show, 103), { slot = 3, index = 1, before = false })
	end)

	t.test("moves to the next house at its startsAt", function()
		t.eq(TourSchedule.at(show, 114.9), { slot = 3, index = 1, before = false })
		t.eq(TourSchedule.at(show, 115), { slot = 0, index = 2, before = true })
		t.eq(TourSchedule.at(show, 118), { slot = 0, index = 2, before = false })
	end)

	t.test("after the last end the last house stays on its after view", function()
		t.eq(TourSchedule.at(show, 500), { slot = 0, index = 2, before = false })
	end)
end
