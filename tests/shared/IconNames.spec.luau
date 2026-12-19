--!strict
local T = require("../T")
local IconNames = require("../../src/shared/ui/IconNames")

return function(t: T.Api)
	t.test("hud names map to hud keys", function()
		t.eq(IconNames.hud.check, "hud/confirm")
		t.eq(IconNames.hud.cross, "hud/cancel")
		t.eq(IconNames.hud.revert, "hud/keep")
		t.eq(IconNames.hud.worn, "hud/same")
		t.eq(IconNames.hud.damaged, "hud/same")
		t.eq(IconNames.hud.broken, "hud/same")
		t.eq(IconNames.hud.undo, "hud/undo")
		t.eq(IconNames.hud.redo, "hud/redo")
	end)
	t.test("every hud key starts with hud/", function()
		for _, key in IconNames.hud do
			t.eq(string.sub(key, 1, 4), "hud/")
		end
	end)
	t.test("tool keys use the tier name", function()
		t.eq(IconNames.toolKey("keep"), "tool/keep")
		t.eq(IconNames.toolKey("remove"), "tool/remove")
	end)
end
