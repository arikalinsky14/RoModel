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
		t.eq(ev[1].x, 102)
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
		t.eq(s[1].dx, 12)
		t.eq(s[1].dy, 5)
		local d = g:feed(1, "move", 20, 9, 0.1)
		t.eq(types(d), { "drag" })
		t.eq(d[1].dx, 8)
		t.eq(d[1].dy, 4)
		t.eq(types(g:feed(1, "end", 20, 9, 0.2)), { "dragEnd" })
	end)

	t.test("hold fires on move and on tick, once, and suppresses tap", function()
		local g = Gestures.new()
		g:feed(1, "begin", 5, 5, 0)
		t.eq(types(g:tick(0.39)), {})
		local h = g:tick(0.4)
		t.eq(types(h), { "hold" })
		t.eq(h[1].x, 5)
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

	t.test("second finger cancels drag and emits pinch and orbit", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		g:feed(1, "move", 20, 0, 0.05)
		t.eq(types(g:feed(2, "begin", 120, 0, 0.1)), { "dragEnd" })
		-- spread the second finger and shift the midpoint
		local ev = g:feed(2, "move", 220, 0, 0.15)
		t.eq(types(ev), { "pinch", "orbit" })
		t.near(ev[1].scale :: number, 2)
		t.near(ev[1].cx :: number, 120)
		t.near(ev[2].dx :: number, 50)
		t.near(ev[2].dy :: number, 0)
	end)

	t.test("dead zones suppress pinch and orbit", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		g:feed(2, "begin", 100, 0, 0)
		t.eq(types(g:feed(2, "move", 100.01, 0, 0.1)), {})
		-- pure rotation of one finger around the other: distance stays, midpoint moves
		local ev = g:feed(1, "move", 0, 40, 0.2)
		t.eq(types(ev), { "pinch", "orbit" })
		t.eq(types(g:feed(1, "move", 0, 40, 0.3)), {})
	end)

	t.test("both fingers moving together net to orbit without net pinch", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		g:feed(2, "begin", 100, 0, 0)
		local product, ox, oy = 1, 0, 0
		for _, e in g:feed(1, "move", 10, 10, 0.1) do
			product *= e.scale or 1
			ox += e.dx or 0
			oy += e.dy or 0
		end
		for _, e in g:feed(2, "move", 110, 10, 0.1) do
			product *= e.scale or 1
			ox += e.dx or 0
			oy += e.dy or 0
		end
		t.near(product, 1, 1e-9)
		t.near(ox, 10)
		t.near(oy, 10)
	end)

	t.test("remaining finger after a pair does nothing until it lifts and touches again", function()
		local g = Gestures.new()
		g:feed(1, "begin", 0, 0, 0)
		g:feed(2, "begin", 100, 0, 0)
		g:feed(2, "end", 100, 0, 0.1)
		t.eq(types(g:feed(1, "move", 80, 0, 0.2)), {}, "no drag")
		t.eq(types(g:tick(5)), {}, "no hold")
		t.eq(types(g:feed(1, "end", 80, 0, 0.3)), {}, "no tap")
		g:feed(1, "begin", 0, 0, 1)
		t.eq(types(g:feed(1, "end", 0, 0, 1.1)), { "tap" })
	end)

	t.test("unknown phases, NaN and stray ends never error", function()
		local g = Gestures.new()
		t.eq(types(g:feed(1, "wiggle", 0, 0, 0)), {})
		t.eq(types(g:feed(1, "begin", 0 / 0, 0, 0)), {})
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
