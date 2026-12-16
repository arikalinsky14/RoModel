--!strict
-- React hook: the camera viewport size, live.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)

local useState: any = React.useState
local useEffect: any = React.useEffect

local function useViewport(): Vector2
	local size, setSize = useState(function()
		local cam = workspace.CurrentCamera
		return if cam then cam.ViewportSize else Vector2.new(1280, 720)
	end)
	useEffect(function()
		local cam = workspace.CurrentCamera
		if not cam then
			return function() end
		end
		local conn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			setSize(cam.ViewportSize)
		end)
		return function()
			conn:Disconnect()
		end
	end, {})
	return size
end

return useViewport
