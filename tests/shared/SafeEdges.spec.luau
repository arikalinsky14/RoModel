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

return function(t: T.Api)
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
