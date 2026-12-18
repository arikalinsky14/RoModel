--!strict
-- Keeps roofs out of the view where they would hide the rooms (phase 5 tasks 8 and 16a).
-- The server hides the roof while renovating (PlotService: Transparency 1, CanQuery off, plot
-- attribute RoofShown = false). This is the client's belt and braces: while RoofShown is false
-- every Roof part also gets LocalTransparencyModifier 1, so a part that replicates a moment late,
-- or any client effect that touches transparency, never shows the roof over the rooms.
-- The showcase tour orbits from above, so the toured plot's roof is hidden locally too
-- (setToured); every other plot keeps its roof in the showcase, and in lobby and results.
-- The rule is RoundTuning.roofVisible. Cutaway and selection only look at Wall_ models and parts
-- with a SurfaceId, so the roof never takes part in the cutaway or in tapping.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoundTuning = require(ReplicatedStorage.Shared.round.RoundTuning)

local RoofGuard = {}

local own: Instance? = nil
local toured: Instance? = nil
local watches: { [Instance]: { RBXScriptConnection } } = {}

local function roofOf(plot: Instance): Instance?
	local room = plot:FindFirstChild("Room")
	return if room then room:FindFirstChild("Roof") else nil
end

local function visible(plot: Instance): boolean
	return RoundTuning.roofVisible(plot:GetAttribute("RoofShown") ~= false, plot == toured)
end

local function applyTo(plot: Instance, inst: Instance)
	if inst:IsA("BasePart") then
		inst.LocalTransparencyModifier = if visible(plot) then 0 else 1
	end
end

local function applyAll(plot: Instance)
	local roof = roofOf(plot)
	if roof == nil then
		return
	end
	for _, d in roof:GetDescendants() do
		applyTo(plot, d)
	end
end

local function unwatch(plot: Instance)
	local list = watches[plot]
	if list ~= nil then
		for _, c in list do
			c:Disconnect()
		end
		watches[plot] = nil
	end
end

local function watch(plot: Instance)
	unwatch(plot)
	local list: { RBXScriptConnection } = {}
	watches[plot] = list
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
		table.insert(list, hook)
	end
	table.insert(
		list,
		plot:GetAttributeChangedSignal("RoofShown"):Connect(function()
			applyAll(plot)
		end)
	)
	-- the room can arrive after the plot, and the roof after the room: watch both
	local function hookRoom(room: Instance)
		table.insert(
			list,
			room.ChildAdded:Connect(function(child)
				if child.Name == "Roof" then
					hookRoof(child)
					applyAll(plot)
				end
			end)
		)
		local roof = room:FindFirstChild("Roof")
		if roof ~= nil then
			hookRoof(roof)
		end
	end
	local room = plot:FindFirstChild("Room")
	if room ~= nil then
		hookRoom(room)
	else
		local once: RBXScriptConnection? = nil
		once = plot.ChildAdded:Connect(function(child)
			if child.Name == "Room" then
				if once ~= nil then
					once:Disconnect()
				end
				hookRoom(child)
				applyAll(plot)
			end
		end)
		table.insert(list, once)
	end
	applyAll(plot)
end

function RoofGuard.stop()
	for plot in table.clone(watches) do
		unwatch(plot)
	end
	own, toured = nil, nil
end

-- plot is the player's plot Model. (The room argument is kept for the old call shape.)
function RoofGuard.start(plot: Instance, _room: Instance?)
	RoofGuard.stop()
	own = plot
	watch(plot)
end

-- The plot the showcase tour orbits (nil when none): its roof is hidden locally while it is set,
-- and comes back, by the server's RoofShown, when it is cleared or moves to another plot.
function RoofGuard.setToured(plot: Instance?)
	local prev = toured
	if prev == plot then
		return
	end
	toured = plot
	if prev ~= nil then
		if prev ~= own then
			unwatch(prev)
		end
		applyAll(prev)
	end
	if plot ~= nil then
		watch(plot)
	end
end

-- True while the player's own roof is hidden by the server.
function RoofGuard.hidden(): boolean
	local plot = own
	return plot ~= nil and plot:GetAttribute("RoofShown") == false
end

return RoofGuard
