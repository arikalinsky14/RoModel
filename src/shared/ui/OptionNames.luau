--!strict
-- The one-line name an option chip shows on hover (mouse) or press and hold (touch). Names come
-- from the option id ("warm_white" reads "Warm white"); a reupholster option is a swatch index, so
-- it reads the swatch's own name. Pure, so Lune can test it.
local Types = require("../Types")

local OptionNames = {}

-- Seconds a touch is held before the name shows.
OptionNames.HOLD_SECONDS = 0.35

-- "warm_white" to "Warm white".
function OptionNames.humanize(id: string): string
	local spaced = string.gsub(id, "_", " ")
	return string.upper(string.sub(spaced, 1, 1)) .. string.sub(spaced, 2)
end

function OptionNames.name(id: string, swatches: { Types.Swatch }?): string
	local index = tonumber(id)
	if index ~= nil and swatches ~= nil then
		local sw = swatches[index]
		if sw ~= nil and sw.name ~= "" then
			return OptionNames.humanize(sw.name)
		end
	end
	return OptionNames.humanize(id)
end

return OptionNames
