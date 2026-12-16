--!strict
local T = require("../T")
local RenovateTimer = require("../../src/shared/house/RenovateTimer")

return function(t: T.Api)
	local function setup(duration: number): (RenovateTimer.Timer, (n: number) -> ())
		local clock = 1000
		local timer = RenovateTimer.new(duration, function()
			return clock
		end)
		return timer, function(n)
			clock += n
		end
	end

	t.test("remaining counts down from the duration", function()
		local timer, advance = setup(480)
		t.near(timer:remaining(), 480)
		advance(100)
		t.near(timer:remaining(), 380)
		t.eq(timer:expired(), false)
	end)

	t.test("endsAt is start plus duration", function()
		local timer = setup(30)
		t.near(timer:endsAt(), 1030)
	end)

	t.test("expires exactly at the deadline", function()
		local timer, advance = setup(30)
		advance(29.999)
		t.eq(timer:expired(), false)
		advance(0.001)
		t.eq(timer:expired(), true)
		t.near(timer:remaining(), 0)
	end)

	t.test("remaining never goes negative", function()
		local timer, advance = setup(30)
		advance(500)
		t.eq(timer:remaining(), 0)
		t.eq(timer:expired(), true)
	end)

	t.test("override clamps to 30 to 900", function()
		t.eq(RenovateTimer.clampOverride(5), 30)
		t.eq(RenovateTimer.clampOverride(30), 30)
		t.eq(RenovateTimer.clampOverride(600), 600)
		t.eq(RenovateTimer.clampOverride(900), 900)
		t.eq(RenovateTimer.clampOverride(5000), 900)
		t.eq(RenovateTimer.clampOverride(-10), 30)
		t.eq(RenovateTimer.clampOverride(math.huge), 900)
	end)

	t.test("bad override values fall back to the default", function()
		t.eq(RenovateTimer.clampOverride(nil), 480)
		t.eq(RenovateTimer.clampOverride("60"), 480)
		t.eq(RenovateTimer.clampOverride(0 / 0), 480)
		t.eq(RenovateTimer.clampOverride(true), 480)
	end)
end
