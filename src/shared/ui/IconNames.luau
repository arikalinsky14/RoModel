--!strict
-- Maps Icons function names to image asset keys (icons plan decisions 7 and 11). Pure, so Lune can test it.
local Types = require("../Types")

local IconNames = {}

-- Icons function name to "hud/<name>" key. Worn, damaged and broken share one glyph.
IconNames.hud = {
	check = "hud/confirm",
	cross = "hud/cancel",
	catalog = "hud/catalog",
	compare = "hud/compare",
	revert = "hud/keep",
	more = "hud/more",
	redo = "hud/redo",
	rotate = "hud/rotate",
	star = "hud/star",
	undo = "hud/undo",
	worn = "hud/same",
	damaged = "hud/same",
	broken = "hud/same",
} :: { [string]: string }

function IconNames.toolKey(tier: Types.Tier): string
	return "tool/" .. tier
end

return IconNames
