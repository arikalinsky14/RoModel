--!strict
local T = require("../T")
local SafeEdges = require("../../src/shared/ui/SafeEdges")

local function iphone(): SafeEdges.Input
	return {
		w = 874,
		h = 402,
		safe = { left = 59, right = 59, top = 0, bottom = 21 },
		topbar = { minX = 172, minY = 9, maxX = 874, maxY = 53 },
		small = true,
	}
end

local HudLayout = require("../../src/shared/ui/HudLayout")

local function overlaps(a: SafeEdges.Rect, b: SafeEdges.Rect): boolean
	return a.minX < b.maxX and b.minX < a.maxX and a.minY < b.maxY and b.minY < a.maxY
end

local PILL_W, PILL_H = 84, 44

return function(t: T.Api)
	t.test("More rect does not intersect timer rect or undo/redo rects at 667x375 and 1920x1080", function()
		local cases: { SafeEdges.Input } = {
			{
				w = 667,
				h = 375,
				safe = { left = 0, right = 0, top = 0, bottom = 0 },
				topbar = { minX = 208, minY = 4, maxX = 667, maxY = 48 },
				small = true,
			},
			{
				w = 667,
				h = 375,
				safe = { left = 0, right = 0, top = 0, bottom = 0 },
				topbar = { minX = 0, minY = 0, maxX = 0, maxY = 0 },
				small = true,
			},
			{
				w = 1920,
				h = 1080,
				safe = { left = 0, right = 0, top = 0, bottom = 0 },
				topbar = { minX = 160, minY = 6, maxX = 1920, maxY = 60 },
				small = false,
			},
			{
				w = 1920,
				h = 1080,
				safe = { left = 0, right = 0, top = 0, bottom = 0 },
				topbar = { minX = 0, minY = 0, maxX = 0, maxY = 0 },
				small = false,
			},
		}
		for i, input in cases do
			local e = SafeEdges.compute(input)
			local b = HudLayout.button(e.small)
			local g = HudLayout.gap(e.small)
			local x0, y0 = e.topLeftRow.x, e.topLeftRow.y
			local undo = { minX = x0, minY = y0, maxX = x0 + b, maxY = y0 + b }
			local redo = { minX = x0 + b + g, minY = y0, maxX = x0 + 2 * b + g, maxY = y0 + b }
			local gx = SafeEdges.gearLeft(e)
			local more = { minX = gx, minY = y0, maxX = gx + b, maxY = y0 + b }
			local cx = SafeEdges.timerCenterX(e, PILL_W)
			local timer =
				{ minX = cx - PILL_W / 2, minY = e.topCenterY, maxX = cx + PILL_W / 2, maxY = e.topCenterY + PILL_H }
			t.eq(overlaps(more, timer), false, "case " .. i .. " timer")
			t.eq(overlaps(more, undo), false, "case " .. i .. " undo")
			t.eq(overlaps(more, redo), false, "case " .. i .. " redo")
			t.eq(overlaps(redo, timer), false, "case " .. i .. " redo/timer")
			t.eq(overlaps(undo, timer), false, "case " .. i .. " undo/timer")
			t.eq(more.minX >= redo.maxX, true, "case " .. i .. " More right of redo")
		end
	end)
	t.test("contentTop sits under the top row", function()
		local e = SafeEdges.compute(iphone())
		t.eq(SafeEdges.contentTop(e), 9 + 44 + 6)
	end)
	t.test("drawerTop: clears the key labels only with keyboard and mouse", function()
		local e = SafeEdges.compute(iphone()) -- small: button 44, gap 6, row y 9
		t.eq(SafeEdges.drawerTop(e, false), 9 + 44 + 6)
		t.eq(SafeEdges.drawerTop(e, true), 9 + 44 + 6 + 22)
		t.eq(SafeEdges.drawerTop(e, true) < e.h / 2, true)
	end)
	t.test("notched phone: corner pad 16, top row after the Roblox buttons", function()
		local e = SafeEdges.compute(iphone())
		t.eq(e.cornerPad, 16)
		t.eq(e.topLeftRow.x, 172 + 6)
		t.eq(e.topLeftRow.y, 9) -- button 44 in a 44 high bar
		t.eq(e.topRight.y, 9)
		t.eq(e.topCenterY, 9)
		t.eq(e.bottomLeft.x, 16)
		t.eq(e.bottomLeft.y, 21)
		t.eq(e.bottomRight.x, 16)
		t.eq(e.bottomRight.y, 21)
	end)
	t.test("plain screen: margin pad and no bottom inset", function()
		local i = iphone()
		i.safe = { left = 0, right = 0, top = 0, bottom = 0 }
		local e = SafeEdges.compute(i)
		t.eq(e.cornerPad, 8)
		t.eq(e.bottomLeft.y, 8)
		i.small = false
		i.h = 900
		t.eq(SafeEdges.compute(i).cornerPad, 12)
	end)
	t.test("sideFor: island band gets safe minus 8, the rest the corner pad", function()
		local i = iphone()
		t.eq(SafeEdges.sideFor(i, 9, 60), 16) -- 60 < 0.3 * 402
		t.eq(SafeEdges.sideFor(i, 9, 200), 51)
		t.eq(SafeEdges.sideFor(i, 300, 380), 16) -- below 0.7 * 402
		t.eq(SafeEdges.sideFor(i, 150, 250), 51)
	end)
	t.test("sideFor never drops below the corner pad", function()
		local i = iphone()
		i.safe.left, i.safe.right = 20, 20
		t.eq(SafeEdges.sideFor(i, 0, 402), 16)
	end)
	t.test("top bar that stops short pushes the right and centre groups below it", function()
		local i = iphone()
		i.topbar = { minX = 172, minY = 9, maxX = 500, maxY = 53 }
		local e = SafeEdges.compute(i)
		t.eq(e.topRight.y, 53 + 6)
		t.eq(e.topCenterY, 9) -- 500 >= 437 + 60 is false
		i.topbar.maxX = 480
		t.eq(SafeEdges.compute(i).topCenterY, 53 + 6)
	end)
	t.test("empty top bar falls back to the corner pad", function()
		local i = iphone()
		i.topbar = { minX = 0, minY = 0, maxX = 0, maxY = 0 }
		local e = SafeEdges.compute(i)
		t.eq(e.topLeftRow.x, 16)
		t.eq(e.topLeftRow.y, 16)
		t.eq(e.topRight.y, 16)
		t.eq(e.topCenterY, 16)
	end)
	t.test("top row y never goes negative for a button taller than the bar", function()
		local i = iphone()
		i.small = false
		i.topbar = { minX = 100, minY = 0, maxX = 874, maxY = 44 }
		t.eq(SafeEdges.compute(i).topLeftRow.y, 0)
	end)
	t.test("derived anchors follow the edges", function()
		local e = SafeEdges.compute(iphone())
		t.eq(SafeEdges.gearLeft(e), 178 + 2 * (44 + 6))
		t.eq(SafeEdges.beltLeft(e), 16 + 44 + 6)
		t.eq(SafeEdges.beltBottom(e), 21)
		t.eq(SafeEdges.sideForEdges(e, 9, 200), 51)
	end)
end
