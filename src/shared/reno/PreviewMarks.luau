--!strict
-- Pure decisions for the renovation preview: which flaw marks a tier takes off a surface, so the
-- preview hides the server's mark exactly when the confirmed result would not show it.

local Types = require("../Types")
local Ladder = require("./Ladder")

type Condition = Types.Condition

local PreviewMarks = {}

-- True when the surface shows its start flaw mark before the tier (a flaw and a condition under
-- good) but not after it. A painted-over flaw is not a mark of the flaw itself.
function PreviewMarks.removes(
	start: Condition,
	flaw: Types.Flaw?,
	reno: Types.Reno?,
	tier: Types.Tier,
	option: string?
): boolean
	if flaw == nil then
		return false
	end
	local before, beforeOver = Ladder.surfaceEffective(start, reno)
	local after, afterOver = Ladder.surfaceEffective(start, Ladder.apply(reno, tier, option))
	local shownBefore = before ~= "good" and not beforeOver
	local shownAfter = after ~= "good" and not afterOver
	return shownBefore and not shownAfter
end

return PreviewMarks
