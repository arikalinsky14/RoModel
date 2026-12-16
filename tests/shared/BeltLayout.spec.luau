--!strict
local T = require("../T")
local BeltLayout = require("../../src/shared/ui/BeltLayout")

local PAD = 8

-- Widest belt: Move, Rotate, six ladder buttons, then Remove behind its spacer.
local function fullRow(l: BeltLayout.Layout): number
	return 9 * l.cell + 8 * l.gap + l.spacer + l.gap
end

return function(t: T.Api)
	-- 667x375 phone: safe area 667 wide, Small Hud buttons 44, gap 6, confirm 60.
	local w = 667
	local right = w * 0.985
	local historyLeft = right - (44 + 6 + 44)
	local commitLeft = right - (44 + 6 + 44 + 6 + 60)
	local toggleRight = w * 0.015 + 44

	t.test("phone belt stays left of undo and redo and right of the catalog toggle", function()
		local l = BeltLayout.belt(w, true, 44, PAD)
		local frame = math.min(fullRow(l), l.maxW) + 2 * PAD
		t.eq((w + frame) / 2 <= historyLeft, true)
		t.eq((w - frame) / 2 >= toggleRight, true)
	end)
	t.test("phone belt shows a full row without scrolling, buttons at least 44", function()
		local l = BeltLayout.belt(w, true, 44, PAD)
		t.eq(fullRow(l) <= l.maxW, true)
		t.eq(l.cell >= 44, true)
	end)
	t.test("phone picker stays left of the commit cluster", function()
		local width = BeltLayout.pickerMaxWidth(w, true)
		t.eq((w + width) / 2 < commitLeft, true)
	end)
	t.test("desktop spacing and width are unchanged", function()
		local l = BeltLayout.belt(1920, false, 56, PAD)
		t.eq(l.cell, 64)
		t.eq(l.gap, 6)
		t.eq(l.spacer, 12)
		t.eq(l.maxW, 1360)
		t.eq(BeltLayout.pickerMaxWidth(1920, false), 1360)
	end)
	t.test("belt hides while previewing, and behind the open drawer on small screens", function()
		t.eq(BeltLayout.beltVisible("selected", true, false), true)
		t.eq(BeltLayout.beltVisible("selected", true, true), false)
		t.eq(BeltLayout.beltVisible("selected", false, true), true)
		t.eq(BeltLayout.beltVisible("previewing", true, false), false)
		t.eq(BeltLayout.beltVisible("previewing", false, false), false)
	end)
	t.test("narrow areas keep a usable minimum", function()
		t.eq(BeltLayout.belt(300, true, 44, PAD).maxW, 160)
		t.eq(BeltLayout.pickerMaxWidth(300, true), 160)
	end)
end
