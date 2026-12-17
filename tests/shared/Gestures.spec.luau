--!strict
local T = require("../T")
local Gestures = require("../../src/shared/input/Gestures")

local function types(evs: { Gestures.Event }): { string }
	local r = {}
	for _, e in evs do
		table.insert(r, e.type)
	end
	return r
end

local function all(g: any, steps: { { any } }): { Gestures.Event }
	local out = {}
	for _, s in steps do
		for _, e in g:feed(s[1], s[2], s[3], s[4], s[5]) do
			table.insert(out, e)
		end
	end
	return out
end

return function(t: T.Api)
	t.test("quick still touch is a tap", function()
		local g = Gestures.new()
		t.eq(types(g:feed(1, "begin", 100, 100, 0)), {})
		local ev = g:feed(1, "end", 102, 101, 0.1)
		t.eq(types(ev), { "tap" })
		t.eq((ev[1] :: any).x, 102)
	end)

	t.test("tap time and distance thresholds", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		t.eq(types(g:feed(1, "end", 0, 0, 0.25)), {}, "too slow")
		g:feed(1, "begin", 0, 0, 1)
		g:feed(1, "move", 9, 0, 1.05)
		t.eq(types(g:feed(1, "end", 9, 0, 1.1)), { "tap" }, "9 px is a tap")
		g:feed(1, "begin", 0, 0, 2)
		t.eq(types(g:feed(1, "move", 10, 0, 2.05)), { "dragStart" }, "10 px starts a drag")
		t.eq(types(g:feed(1, "end", 10, 0, 2.1)), { "dragEnd" })
	end)

	t.test("drag sequence reports deltas", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		local s = g:feed(1, "move", 12, 5, 0.05)
		t.eq((s[1] :: any).dx, 12)
		t.eq((s[1] :: any).dy, 5)
		local d = g:feed(1, "move", 20, 9, 0.1)
		t.eq(types(d), { "drag" })
		t.eq((d[1] :: any).dx, 8)
		t.eq((d[1] :: any).dy, 4)
		t.eq(types(g:feed(1, "end", 20, 9, 0.2)), { "dragEnd" })
	end)

	t.test("hold fires on move and on tick, once, and suppresses tap", function()
		local g = Gestures.new()
		g:feed(1, "begin", 5, 5, 0)
		t.eq(types(g:tick(0.39)), {})
		local h = g:tick(0.4)
		t.eq(types(h), { "hold" })
		t.eq((h[1] :: any).x, 5)
		t.eq(types(g:tick(0.9)), {})
		t.eq(types(g:feed(1, "end", 5, 5, 0.95)), {})
		g:feed(2, "begin", 5, 5, 2)
		t.eq(types(g:feed(2, "move", 6, 5, 2.5)), { "hold" }, "hold checked on move")
	end)

	t.test("moving past the threshold prevents hold", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		g:feed(1, "move", 30, 0, 0.1)
		t.eq(types(g:tick(1)), {})
	end)

	t.test("second finger cancels drag; pinch and tilt come from tick", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		g:feed(1, "move", 20, 0, 0.05)
		t.eq(types(g:feed(2, "begin", 120, 0, 0.1)), { "dragEnd" })
		t.eq(types(g:feed(2, "move", 220, 0, 0.15)), {}, "move only records")
		local ev = g:tick(0.16)
		t.eq(types(ev), { "pinch" })
		local p = ev[1]
		if p.type == "pinch" then
			t.near(p.scale, 2)
			t.near(p.cx, 120)
		end
		t.eq(types(g:tick(0.17)), {}, "nothing new")
	end)

	t.test("symmetric spread fed per finger gives one pinch and no tilt or twist", function()
		local g = Gestures.new()
		g:feed(1, "begin", 100, 0, 0)
		g:feed(2, "begin", 200, 0, 0)
		g:feed(1, "move", 50, 0, 0.1)
		g:feed(2, "move", 250, 0, 0.1)
		local ev = g:tick(0.11)
		t.eq(types(ev), { "pinch" })
		local p = ev[1]
		if p.type == "pinch" then
			t.near(p.scale, 2)
		end
	end)

	t.test("parallel two-finger move gives one tilt and no pinch or twist", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		g:feed(2, "begin", 100, 0, 0)
		g:feed(1, "move", 10, 10, 0.1)
		g:feed(2, "move", 110, 10, 0.1)
		local ev = g:tick(0.11)
		t.eq(types(ev), { "tilt" })
		local o = ev[1]
		if o.type == "tilt" then
			t.near(o.dy, 10)
		end
		g:feed(1, "move", 10, 4, 0.2)
		g:feed(2, "move", 110, 4, 0.2)
		local up = g:tick(0.21)[1]
		if up.type == "tilt" then
			t.near(up.dy, -6)
		end
	end)

	t.test("rotating the pair clockwise gives a positive twist and no pinch or tilt", function()
		local g = Gestures.new()
		g:feed(1, "begin", -50, 0, 0)
		g:feed(2, "begin", 50, 0, 0)
		-- a at left goes up, b at right goes down: clockwise on screen (y grows downward)
		g:feed(1, "move", 0, -50, 0.1)
		g:feed(2, "move", 0, 50, 0.1)
		local ev = g:tick(0.11)
		t.eq(types(ev), { "twist" })
		local w = ev[1]
		if w.type == "twist" then
			t.near(w.degrees, 90)
		end
	end)

	t.test("twist wraps past 180 the short way", function()
		local g = Gestures.new()
		g:feed(1, "begin", 100, 0, 0)
		g:feed(2, "begin", 0, 0, 0) -- line a to b points left: angle 180
		-- rotate 20 degrees about the midpoint: angle goes 180 to -160, through the wrap
		local c, s = math.cos(math.rad(20)), math.sin(math.rad(20))
		g:feed(1, "move", 50 + 50 * c, 50 * s, 0.1)
		g:feed(2, "move", 50 - 50 * c, -50 * s, 0.1)
		local w = g:tick(0.11)[1]
		t.eq(w.type, "twist")
		if w.type == "twist" then
			t.near(w.degrees, 20, 0.5)
			t.ok(w.degrees > 0, "continues clockwise")
		end
	end)

	local function pair(g: any)
		g:feed(1, "begin", 100, 100, 0)
		g:feed(2, "begin", 200, 100, 0)
	end

	local function moveBoth(g: any, x1: number, y1: number, x2: number, y2: number, time: number): { Gestures.Event }
		g:feed(1, "move", x1, y1, time)
		g:feed(2, "move", x2, y2, time)
		return g:tick(time)
	end

	t.test("nothing is emitted before the lock distance", function()
		local g = Gestures.new()
		pair(g)
		t.eq(types(moveBoth(g, 100, 108, 200, 108, 0.1)), {}, "8 px")
		t.eq(types(moveBoth(g, 100, 114, 200, 114, 0.2)), {}, "14 px total")
		t.eq(types(moveBoth(g, 100, 120, 200, 120, 0.3)), { "tilt" }, "20 px passes the lock")
	end)

	t.test("pure sideways slide locks slide and never emits twist or tilt", function()
		local g = Gestures.new()
		pair(g)
		local ev = moveBoth(g, 130, 100, 230, 100, 0.1)
		t.eq(types(ev), { "slide" })
		local e = ev[1]
		if e.type == "slide" then
			t.near(e.dx, 30)
		end
		t.eq(types(moveBoth(g, 140, 150, 240, 150, 0.2)), { "slide" }, "vertical drift ignored")
		t.eq(types(moveBoth(g, 140, 150, 240, 170, 0.3)), {}, "twist ignored")
	end)

	t.test("pure vertical slide locks tilt", function()
		local g = Gestures.new()
		pair(g)
		t.eq(types(moveBoth(g, 100, 130, 200, 130, 0.1)), { "tilt" })
		t.eq(types(moveBoth(g, 160, 130, 260, 130, 0.2)), {}, "sideways slide ignored")
	end)

	t.test("twist lock allows pinch alongside", function()
		local g = Gestures.new()
		g:feed(1, "begin", -50, 0, 0)
		g:feed(2, "begin", 50, 0, 0)
		t.eq(types(moveBoth(g, 0, -50, 0, 50, 0.1)), { "twist" })
		local seen = {}
		for _, e in moveBoth(g, 0, -100, 0, 100, 0.2) do
			seen[e.type] = true
		end
		t.ok(seen.pinch, "pinch allowed")
		t.ok(not seen.tilt and not seen.slide, "no tilt or slide")
	end)

	t.test("a pinch that starts the gesture allows twist", function()
		local g = Gestures.new()
		pair(g)
		t.eq(types(moveBoth(g, 50, 100, 250, 100, 0.1)), { "pinch" })
		local seen = {}
		for _, e in moveBoth(g, 50, 70, 250, 130, 0.2) do
			seen[e.type] = true
		end
		t.ok(seen.twist, "twist allowed")
		t.ok(not seen.tilt and not seen.slide, "no tilt or slide")
	end)

	t.test("lock resets when a finger lifts and a new pair forms", function()
		local g = Gestures.new()
		pair(g)
		t.eq(types(moveBoth(g, 130, 100, 230, 100, 0.1)), { "slide" })
		g:feed(2, "end", 230, 100, 0.2)
		g:feed(1, "end", 130, 100, 0.25)
		pair(g)
		t.eq(types(moveBoth(g, 100, 140, 200, 140, 0.4)), { "tilt" }, "new pair locks afresh")
	end)

	t.test("twist dead zone suppresses tiny rotation", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		g:feed(2, "begin", 1000, 0, 0)
		g:feed(1, "move", 0, -1, 0.1)
		g:feed(2, "move", 1000, 1, 0.1) -- midpoint still, about 0.11 degrees
		t.eq(types(g:tick(0.11)), {})
	end)

	t.test("pinch fires alone when the angle and midpoint barely change", function()
		local g = Gestures.new()
		g:feed(1, "begin", 100, 100, 0)
		g:feed(2, "begin", 200, 100, 0)
		g:feed(1, "move", 50, 100, 0.1)
		g:feed(2, "move", 250, 100, 0.1)
		t.eq(types(g:tick(0.11)), { "pinch" })
	end)

	t.test("dead zones suppress pinch, twist and tilt", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		g:feed(2, "begin", 100, 0, 0)
		g:feed(2, "move", 100.01, 0, 0.1)
		t.eq(types(g:tick(0.1)), {})
	end)

	t.test("near-zero finger distance skips pinch and keeps the reference", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		g:feed(2, "begin", 100, 0, 0)
		g:feed(2, "move", 0.0005, 0, 0.1)
		for _, e in g:tick(0.1) do
			t.ok(e.type ~= "pinch")
		end
		g:feed(2, "move", 200, 0, 0.2)
		local ev = g:tick(0.2)
		local p = ev[1]
		t.eq(p.type, "pinch")
		if p.type == "pinch" then
			t.near(p.scale, 2)
		end
	end)

	t.test("cancel closes a tap candidate without tap and a drag with dragEnd", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		t.eq(types(g:feed(1, "cancel", 0, 0, 0.1)), {})
		g:feed(1, "begin", 0, 0, 1)
		g:feed(1, "move", 30, 0, 1.1)
		local ev = g:feed(1, "cancel", 99, 99, 1.2)
		t.eq(types(ev), { "dragEnd" })
		local e = ev[1]
		if e.type == "dragEnd" then
			t.eq(e.x, 30)
		end
	end)

	t.test("survivor can start a new drag but never taps or holds", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		g:feed(2, "begin", 100, 0, 0)
		g:feed(2, "end", 100, 0, 0.1)
		t.eq(types(g:feed(1, "move", 5, 0, 0.2)), {}, "inside drag distance")
		t.eq(types(g:feed(1, "move", 12, 0, 0.3)), { "dragStart" })
		t.eq(types(g:feed(1, "move", 20, 0, 0.4)), { "drag" })
		t.eq(types(g:feed(1, "end", 20, 0, 0.5)), { "dragEnd" })
		g:feed(1, "begin", 0, 0, 1)
		g:feed(2, "begin", 100, 0, 1)
		g:feed(2, "end", 100, 0, 1.1)
		t.eq(types(g:tick(5)), {}, "no hold")
		t.eq(types(g:feed(1, "end", 0, 0, 5)), {}, "no tap")
	end)

	t.test("remaining finger after a pair does nothing until it lifts and touches again", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		g:feed(2, "begin", 100, 0, 0)
		g:feed(2, "end", 100, 0, 0.1)
		t.eq(types(g:feed(1, "move", 3, 0, 0.2)), {}, "no drag")
		t.eq(types(g:tick(5)), {}, "no hold")
		t.eq(types(g:feed(1, "end", 3, 0, 0.3)), {}, "no tap")
		g:feed(1, "begin", 0, 0, 1)
		t.eq(types(g:feed(1, "end", 0, 0, 1.1)), { "tap" })
	end)

	t.test("unknown phases, NaN and stray ends never error", function()
		local g = Gestures.new()
		t.eq(types(g:feed(1, "wiggle", 0, 0, 0)), {})
		t.eq(types(g:feed(1, "begin", 0 / 0, 0, 0)), {})
		t.eq(types(g:feed(0 / 0, "begin", 0, 0, 0)), {})
		t.eq(types(g:feed(1, "begin", 0, 0, 0 / 0)), {})
		t.eq(types(g:feed(9, "end", 0, 0, 0)), {})
		t.eq(types(g:feed(9, "move", 0, 0, 0)), {})
		t.eq(types(g:tick(0 / 0)), {})
		t.eq(types(g:feed(1, "begin", 0, 0, 0)), {})
		t.eq(types(g:feed(1, "end", 0, 0, 0.1)), { "tap" })
	end)

	t.test("duplicate begin closes the lost touch", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		g:feed(1, "move", 30, 0, 0.1)
		t.eq(types(g:feed(1, "begin", 50, 50, 1)), { "dragEnd" })
	end)

	t.test("third finger is ignored", function()
		local g = Gestures.new()
		all(g, { { 1, "begin", 0, 0, 0 }, { 2, "begin", 100, 0, 0 } })
		t.eq(types(g:feed(3, "begin", 50, 50, 0.1)), {})
		t.eq(types(g:feed(3, "move", 90, 90, 0.2)), {})
		t.eq(types(g:feed(3, "end", 90, 90, 0.3)), {})
	end)

	t.test("config overrides thresholds", function()
		local g = Gestures.new({ dragDistance = 3 })
		g:feed(1, "begin", 0, 0, 0)
		t.eq(types(g:feed(1, "move", 4, 0, 0.1)), { "dragStart" })
	end)
end
