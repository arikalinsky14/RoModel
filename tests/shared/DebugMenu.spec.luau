--!strict
local T = require("../T")
local DebugAccess = require("../../src/shared/round/DebugAccess")
local DebugArgs = require("../../src/shared/round/DebugArgs")
local DebugTesters = require("../../src/shared/round/DebugTesters")
local RoundMachine = require("../../src/shared/round/RoundMachine")
local RoundTuning = require("../../src/shared/round/RoundTuning")

return function(t: T.Api)
	local nan, inf = 0 / 0, math.huge

	t.test("access: studio, listed testers, group rank 254 or more; everyone else no", function()
		local function env(studio: boolean, id: number, testers: { number }, rank: (() -> number)?)
			return { isStudio = studio, userId = id, testers = testers, rank = rank }
		end
		t.eq(DebugAccess.allowed(env(true, 1, {}, nil)), true)
		t.eq(DebugAccess.allowed(env(false, 7, { 3, 7 }, nil)), true)
		t.eq(DebugAccess.allowed(env(false, 8, { 3, 7 }, nil)), false)
		t.eq(
			DebugAccess.allowed(env(false, 8, {}, function()
				return 254
			end)),
			true
		)
		t.eq(
			DebugAccess.allowed(env(false, 8, {}, function()
				return 255
			end)),
			true
		)
		t.eq(
			DebugAccess.allowed(env(false, 8, {}, function()
				return 253
			end)),
			false
		)
		t.eq(
			DebugAccess.allowed(env(false, 8, {}, function()
				error("http")
			end)),
			false
		)
		t.eq(
			DebugAccess.allowed(env(false, 8, {}, function(): any
				return "255"
			end)),
			false
		)
		t.eq(#DebugTesters, 0)
		t.eq(DebugAccess.GROUP_ID, 558526997)
	end)

	t.test("args: exact actions, whole numbers in range, no NaN or inf", function()
		t.ok(DebugArgs.parse("skip", nil) ~= nil)
		t.eq(DebugArgs.parse("skip", 5), nil)
		t.eq(DebugArgs.parse("nope", nil), nil)
		t.eq(DebugArgs.parse(5, nil), nil)
		local add = DebugArgs.parse("addTime", 60) :: any
		t.eq(add.seconds, 60)
		for _, v in { 10, 600 } do
			t.ok(DebugArgs.parse("addTime", v) ~= nil)
		end
		for _, v in { 9, 601, 10.5, nan, inf, -inf, "60", true, {} } do
			t.eq(DebugArgs.parse("addTime", v), nil)
		end
		t.eq(DebugArgs.parse("addTime", nil), nil)
		for _, v in { 10, 120, 900 } do
			t.ok(DebugArgs.parse("setRenovate", v) ~= nil)
		end
		for _, v in { 9, 901, 0.5, nan, inf, "120" } do
			t.eq(DebugArgs.parse("setRenovate", v), nil)
		end
		t.eq((DebugArgs.parse("fast", true) :: any).on, true)
		t.eq((DebugArgs.parse("fast", false) :: any).on, false)
		t.eq(DebugArgs.parse("fast", 1), nil)
		t.eq(DebugArgs.parse("fast", nil), nil)
	end)

	t.test("args: clear takes no argument", function()
		t.eq((DebugArgs.parse("clear", nil) :: any).action, "clear")
		for _, v in { 0, nan, inf, true, "x", {} } do
			t.eq(DebugArgs.parse("clear", v), nil)
		end
	end)

	t.test("machine skip and addTime", function()
		local clock = { t = 100 }
		local m = RoundMachine.new(RoundTuning.normal, function()
			return clock.t
		end)
		t.eq(m:skip(), false) -- lobby waiting for a human
		t.eq(m:addTime(30), false)
		m:tick(1)
		t.eq(m:endsAt(), 130)
		t.eq(m:addTime(60), true)
		t.eq(m:endsAt(), 190)
		t.eq(m:addTime(nan), false)
		t.eq(m:addTime(-5), false)
		clock.t = 110
		t.eq(m:skip(), true)
		t.eq(m:endsAt(), 110)
		t.eq(m:tick(1), "brief")
		t.eq(m:phase(), "brief")
		t.eq(m:endsAt(), 122)
		t.eq(m:skip(), true)
		t.eq(m:tick(1), "renovate")
		t.eq(m:endsAt(), 110 + 480)
		t.eq(m:addTime(600), true)
		t.eq(m:endsAt(), 110 + 480 + 600)
		t.eq(m:skip(), true)
		t.eq(m:tick(1), "showcase")
	end)
end
