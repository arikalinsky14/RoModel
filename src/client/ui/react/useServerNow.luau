--!strict
-- React hook: workspace:GetServerTimeNow(), refreshed a few times a second.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)

local useState: any = React.useState
local useEffect: any = React.useEffect

local function useServerNow(interval: number): number
	local now, setNow = useState(function()
		return workspace:GetServerTimeNow()
	end)
	useEffect(function()
		local alive = true
		task.spawn(function()
			while alive do
				task.wait(interval)
				if alive then
					setNow(workspace:GetServerTimeNow())
				end
			end
		end)
		return function()
			alive = false
		end
	end, { interval } :: { any })
	return now :: number
end

return useServerNow
