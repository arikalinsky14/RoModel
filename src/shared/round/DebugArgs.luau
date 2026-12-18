--!strict
-- Argument checks for the Debug remote. Every argument comes from a client: wrong types, NaN,
-- infinity and fractions are refused.

export type Parsed =
	{ action: "skip" }
	| { action: "addTime", seconds: number }
	| { action: "setRenovate", seconds: number }
	| { action: "fast", on: boolean }
	| { action: "clear" }

local DebugArgs = {}

DebugArgs.ADD_MIN = 10
DebugArgs.ADD_MAX = 600
DebugArgs.RENOVATE_MIN = 10
DebugArgs.RENOVATE_MAX = 900

local function whole(v: any, lo: number, hi: number): boolean
	return type(v) == "number" and v == v and v >= lo and v <= hi and v == math.floor(v)
end

-- Returns the parsed action, or nil for anything not exactly one of the five.
function DebugArgs.parse(action: any, arg: any): Parsed?
	if action == "skip" then
		if arg ~= nil then
			return nil
		end
		return { action = "skip" }
	elseif action == "addTime" then
		if not whole(arg, DebugArgs.ADD_MIN, DebugArgs.ADD_MAX) then
			return nil
		end
		return { action = "addTime", seconds = arg }
	elseif action == "setRenovate" then
		if not whole(arg, DebugArgs.RENOVATE_MIN, DebugArgs.RENOVATE_MAX) then
			return nil
		end
		return { action = "setRenovate", seconds = arg }
	elseif action == "clear" then
		if arg ~= nil then
			return nil
		end
		return { action = "clear" }
	elseif action == "fast" then
		if type(arg) ~= "boolean" then
			return nil
		end
		return { action = "fast", on = arg }
	end
	return nil
end

return DebugArgs
