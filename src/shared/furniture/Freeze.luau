--!strict
-- Deep table.freeze for shared data so callers cannot corrupt it.

local function deepFreeze<T>(value: T): T
	if type(value) == "table" and not table.isfrozen(value) then
		table.freeze(value :: any)
		for _, child in value :: any do
			deepFreeze(child)
		end
	end
	return value
end

return deepFreeze
