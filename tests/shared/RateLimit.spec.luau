--!strict
local T = require("../T")
local RateLimit = require("../../src/shared/net/RateLimit")

return function(t: T.Api)
	local function setup(): (RateLimit.Limiter, (n: number) -> ())
		local clock = 0
		local limiter = RateLimit.new(20, 10, function()
			return clock
		end)
		return limiter, function(n)
			clock += n
		end
	end

	t.test("burst of capacity passes then blocks", function()
		local rl = setup()
		for i = 1, 20 do
			t.ok(rl:take("a"), "take " .. i)
		end
		t.eq(rl:take("a"), false)
	end)
	t.test("refills at the given rate", function()
		local rl, advance = setup()
		for _ = 1, 20 do
			rl:take("a")
		end
		advance(0.1)
		t.eq(rl:take("a"), true)
		t.eq(rl:take("a"), false)
		advance(0.5)
		for i = 1, 5 do
			t.ok(rl:take("a"), "refill " .. i)
		end
		t.eq(rl:take("a"), false)
	end)
	t.test("refill is capped at capacity", function()
		local rl, advance = setup()
		rl:take("a")
		advance(100)
		for i = 1, 20 do
			t.ok(rl:take("a"), "take " .. i)
		end
		t.eq(rl:take("a"), false)
	end)
	t.test("keys are isolated", function()
		local rl = setup()
		for _ = 1, 20 do
			rl:take("a")
		end
		t.eq(rl:take("a"), false)
		t.eq(rl:take("b"), true)
	end)
	t.test("forget resets a key", function()
		local rl = setup()
		for _ = 1, 20 do
			rl:take("a")
		end
		rl:forget("a")
		t.eq(rl:take("a"), true)
	end)
	t.test("a clock that goes backwards does not add tokens", function()
		local clock = 10
		local rl = RateLimit.new(2, 1, function()
			return clock
		end)
		rl:take("a")
		rl:take("a")
		clock = 5
		t.eq(rl:take("a"), false)
	end)
end
