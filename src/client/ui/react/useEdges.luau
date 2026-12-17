--!strict
-- React hook: the live screen-edge anchors (see ui/Edges), the way useViewport gives the size.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local SafeEdges = require(ReplicatedStorage.Shared.ui.SafeEdges)
local Edges = require("../Edges")

local useState: any = React.useState
local useEffect: any = React.useEffect

local function useEdges(): SafeEdges.Edges
	local edges, setEdges = useState(function()
		return Edges.get()
	end)
	useEffect(function()
		local off = Edges.onChanged(function(next)
			setEdges(next)
		end)
		setEdges(Edges.get())
		return off
	end, {})
	return edges :: SafeEdges.Edges
end

return useEdges
