--!strict
-- Keeps the roof out of the dollhouse view (phase 5 task 8). The server hides the roof while
-- renovating (PlotService: Transparency 1, CanQuery off, plot attribute RoofShown = false). This is
-- the client's belt and braces: while RoofShown is false every Roof part also gets
-- LocalTransparencyModifier 1, so a part that replicates a moment late, or any client effect that
-- touches transparency, never shows the roof over the rooms. RoofShown true (lobby, showcase) or
-- unset puts the modifier back to 0. Cutaway and selection only look at Wall_ models and parts with
-- a SurfaceId, so the roof never takes part in the cutaway or in tapping.
local RoofGuard = {}

local connections: { RBXScriptConnection } = {}
local plotRef: Instance? = nil

local function roofOf(room: Instance): Instance?
	return room:FindFirstChild("Roof")
end

local function shown(plot: Instance): boolean
	return plot:GetAttribute("RoofShown") ~= false
end

local function applyTo(plot: Instance, inst: Instance)
	if inst:IsA("BasePart") then
		inst.LocalTransparencyModifier = if shown(plot) then 0 else 1
	end
end

local function applyAll(plot: Instance, room: Instance)
	local roof = roofOf(room)
	if roof == nil then
		return
	end
	for _, d in roof:GetDescendants() do
		applyTo(plot, d)
	end
end

function RoofGuard.stop()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	plotRef = nil
end

-- plot is the player's plot Model, room its Room model.
function RoofGuard.start(plot: Instance, room: Instance)
	RoofGuard.stop()
	plotRef = plot
	-- the roof model can be replaced (a rebuild): one hook at a time, on the current roof
	local roofHook: RBXScriptConnection? = nil
	local function hookRoof(roof: Instance)
		if roofHook ~= nil then
			roofHook:Disconnect()
		end
		local hook = roof.DescendantAdded:Connect(function(d)
			applyTo(plot, d)
		end)
		roofHook = hook
		table.insert(connections, hook)
	end
	table.insert(
		connections,
		plot:GetAttributeChangedSignal("RoofShown"):Connect(function()
			applyAll(plot, room)
		end)
	)
	-- always watch for a roof arriving, also when one stands now
	table.insert(
		connections,
		room.ChildAdded:Connect(function(child)
			if child.Name == "Roof" then
				hookRoof(child)
				applyAll(plot, room)
			end
		end)
	)
	local roof = roofOf(room)
	if roof ~= nil then
		hookRoof(roof)
	end
	applyAll(plot, room)
end

-- True while the plot's roof is hidden by the server.
function RoofGuard.hidden(): boolean
	local plot = plotRef
	return plot ~= nil and plot:GetAttribute("RoofShown") == false
end

return RoofGuard
