--!strict
local T = require("../T")
local BeltLayout = require("../../src/shared/ui/BeltLayout")
local HudLayout = require("../../src/shared/ui/HudLayout")

local PAD = 8

-- Widest belt: Move, Rotate, six ladder buttons, then Remove behind its spacer.
local function fullRow(l: BeltLayout.Layout): number
	return 9 * l.cell + 8 * l.gap + l.spacer + l.gap
end

return function(t: T.Api)
	local w = 667 -- 667x375 phone: safe area 667 wide

	t.test("phone belt starts after the catalog button and ends inside the right margin", function()
		local l = BeltLayout.belt(w, true, 44, PAD)
		local left = HudLayout.beltLeft(true)
		t.eq(left, 8 + 44 + 6)
		local frame = math.min(fullRow(l), l.maxW) + 2 * PAD
		t.eq(left - PAD + frame <= w - HudLayout.margin(true), true)
	end)
	t.test("phone belt shows a full row without scrolling, buttons at least 44", function()
		local l = BeltLayout.belt(w, true, 44, PAD)
		t.eq(fullRow(l) <= l.maxW, true)
		t.eq(l.cell >= 44, true)
	end)
	t.test("phone picker stays left of the action cluster", function()
		local width = BeltLayout.pickerMaxWidth(w, true)
		local clusterLeft = w - HudLayout.clusterWidth(true)
		t.eq(HudLayout.beltLeft(true) + width < clusterLeft, true)
	end)
	t.test("desktop picker stays left of the action cluster", function()
		local width = BeltLayout.pickerMaxWidth(1920, false)
		t.eq(HudLayout.beltLeft(false) + width < 1920 - HudLayout.clusterWidth(false), true)
	end)
	t.test("desktop spacing is unchanged, width follows the edges", function()
		local l = BeltLayout.belt(1920, false, 56, PAD)
		t.eq(l.cell, 64)
		t.eq(l.gap, 6)
		t.eq(l.spacer, 12)
		t.eq(l.maxW, 1920 - (12 + 56 + 10) - 12 - 2 * PAD)
	end)
	t.test("belt hides while previewing only", function()
		t.eq(BeltLayout.beltVisible("selected"), true)
		t.eq(BeltLayout.beltVisible("idle"), true)
		t.eq(BeltLayout.beltVisible("previewing"), false)
	end)
	t.test("narrow areas keep a usable minimum", function()
		t.eq(BeltLayout.belt(200, true, 44, PAD).maxW, 160)
		t.eq(BeltLayout.pickerMaxWidth(300, true), 160)
	end)

	t.test("the wall tool stacks above the catalog button while it shows, else drops to the belt line", function()
		local btn, gap, bottom = HudLayout.button(true), HudLayout.gap(true), HudLayout.beltBottom(true)
		t.eq(BeltLayout.wallToolBottom(bottom, btn, gap, "idle"), bottom + btn + gap)
		t.eq(BeltLayout.wallToolBottom(bottom, btn, gap, "wall"), bottom + btn + gap)
		t.eq(BeltLayout.wallToolBottom(bottom, btn, gap, "placing"), bottom)
		t.eq(BeltLayout.wallToolBottom(bottom, btn, gap, "drawing"), bottom)
	end)
	t.test("the wall tool shows in every renovate mode but a preview, and hides behind the open drawer", function()
		for _, m in { "idle", "placing", "selected", "wall", "drawing" } do
			t.eq(BeltLayout.wallToolVisible(m, false), true, m)
		end
		t.eq(BeltLayout.wallToolVisible("previewing", false), false)
		t.eq(BeltLayout.wallToolVisible("locked", false), false)
		t.eq(BeltLayout.wallToolVisible("idle", true), false)
		t.eq(BeltLayout.wallToolVisible("drawing", true), true, "no drawer while a run is drawn")
	end)
	t.test("the four wall actions fit one row on a phone", function()
		local l = BeltLayout.belt(667, true, 44, PAD)
		t.eq(BeltLayout.rowWidth(4, l) <= l.maxW, true)
		t.eq(BeltLayout.rowWidth(0, l), 0)
		t.eq(BeltLayout.rowWidth(1, l), l.cell)
	end)
end
