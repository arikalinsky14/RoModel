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
		-- Follow the current camera itself: the camera can be swapped after mount, and the plain
		-- Hud already rewatches it, so both must agree on the size class.
		local sizeConn: RBXScriptConnection? = nil
		local function watch()
			if sizeConn then
				sizeConn:Disconnect()
				sizeConn = nil
			end
			local cam = workspace.CurrentCamera
			if cam then
				setSize(cam.ViewportSize)
				sizeConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
					setSize(cam.ViewportSize)
				end)
			end
		end
		local swapConn = workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
		watch()
		return function()
			swapConn:Disconnect()
			if sizeConn then
				sizeConn:Disconnect()
			end
		end
	end, {})
	return size
end

return useViewport
