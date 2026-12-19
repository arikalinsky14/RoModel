--!strict
-- Which theme colour a belt tier tile wears (icons plan decision 3). Pure, so Lune can test it.
local Types = require("../Types")

export type ColorKey = "tierCare" | "tierRefresh" | "tierCostly"

local KEYS: { [Types.Tier]: ColorKey } = {
	keep = "tierCare",
	clean = "tierCare",
	repaint = "tierRefresh",
	refinish = "tierRefresh",
	reface = "tierRefresh",
	replace = "tierCostly",
	remove = "tierCostly",
}

local TierStyle = {}

function TierStyle.colorKey(tier: Types.Tier): ColorKey
	return KEYS[tier]
end

return TierStyle
