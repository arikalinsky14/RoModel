--!strict
-- Client-only before view (phase 3 decision 14, phase 5 task 16a). A local copy of the unedited
-- start house stands on the toured plot and the zone's start items are built at their start poses.
-- While shown, the real Room and Furniture parts are hidden with LocalTransparencyModifier. One clone
-- at a time, built once per house; hide() keeps it (unparented), destroy() frees it.
-- Phase 6 task 15c: the heavy work never lands in one frame. prepare() builds the clone in slices
-- of about SLICE seconds a frame (the caller calls it every frame until it returns true), the list
-- of real parts that show() hides is collected in the same slices, and a clone that is let go is
-- taken apart a few pieces a frame.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Assembler = require(ReplicatedStorage.Shared.furniture.Assembler)
local CounterJoin = require(ReplicatedStorage.Shared.furniture.CounterJoin)
local Recipe = require(ReplicatedStorage.Shared.furniture.Recipe)
local Grid = require(ReplicatedStorage.Shared.placement.Grid)
local World = require(ReplicatedStorage.Shared.placement.World)
local Zones = require(ReplicatedStorage.Shared.zones.Zones)
local ZoneClient = require("./ZoneClient")

-- Tells whether the real plot gained parts after `parts` was collected (child counts alone miss
-- parts added deeper down, such as a piece swapped inside a furniture model).
type Watch = { dirty: boolean, conns: { RBXScriptConnection } }

type Built = {
	plot: Model,
	container: Model,
	room: Model,
	parts: { BasePart }, -- the real plot's parts show() hides, collected while the clone was built
	roomKids: number, -- child counts of the real Room and Furniture when `parts` was collected
	furnitureKids: number,
	watch: Watch,
}

local BeforeView = {}

-- Name of the server built start house in ReplicatedStorage (PlotService).
BeforeView.TEMPLATE = "StartHouse"

local built: Built? = nil
local staged: Built? = nil -- the next house's clone, built ahead of its turn and not yet in the world
local hidden: { BasePart } = {} -- real parts currently hidden
local SLICE = 0.004 -- seconds of work per frame while building ahead
local sliceEnd: number? = nil -- set while a slice runs: pause() yields once it has passed
local job: { plot: Model, co: thread }? = nil -- the clone being built ahead, a slice at a time
local retiring: { Instance } = {} -- pieces of let go clones, destroyed a few a frame
local retiringAt = 1
local retireConn: RBXScriptConnection? = nil

-- Yields the building coroutine when the frame's slice is spent. Outside a slice (a build the caller
-- needs now) it does nothing.
local function pause()
	local limit = sliceEnd
	if limit ~= nil and os.clock() >= limit and coroutine.isyieldable() then
		coroutine.yield()
	end
end

local function unwatch(b: Built)
	for _, c in b.watch.conns do
		c:Disconnect()
	end
	table.clear(b.watch.conns)
end

-- Takes a clone out of the world at once and destroys its pieces a few a frame.
local function retire(container: Model)
	container.Parent = nil
	for _, top in container:GetChildren() do
		for _, piece in top:GetChildren() do
			table.insert(retiring, piece)
		end
		table.insert(retiring, top)
	end
	table.insert(retiring, container)
	if retireConn == nil then
		retireConn = RunService.Heartbeat:Connect(function()
			local stop = os.clock() + SLICE
			while retiringAt <= #retiring and os.clock() < stop do
				retiring[retiringAt]:Destroy()
				retiringAt += 1
			end
			if retiringAt > #retiring then
				table.clear(retiring)
				retiringAt = 1
				if retireConn then
					retireConn:Disconnect()
					retireConn = nil
				end
			end
		end)
	end
end

-- The parts of the real plot that the before view hides. Roof parts belong to RoofGuard and
-- ceilings to CeilingGuard (each hides them on the toured plot on its own); touching their
-- transparency here would show them again.
local function realParts(plot: Model): ({ BasePart }, number, number)
	local out: { BasePart } = {}
	local counts = { 0, 0 }
	for n, name in { "Room", "Furniture" } do
		local root = plot:FindFirstChild(name)
		if root then
			counts[n] = #root:GetChildren()
			for _, child in root:GetChildren() do
				local list = child:GetDescendants()
				table.insert(list, child)
				for _, d in list do
					if
						d:IsA("BasePart")
						and d:FindFirstAncestor("Roof") == nil
						and not CollectionService:HasTag(d, "Ceiling")
					then
						table.insert(out, d)
					end
				end
				pause()
			end
		end
	end
	return out, counts[1], counts[2]
end

-- The room comes from the server's unedited start house (ReplicatedStorage.StartHouse, painted with
-- the start looks, built once, no plot identity), moved to this plot's origin. It has no roof: the
-- tour looks from above. Items come from the scope's start zone, never the live (edited) one, so
-- removed walls stand, added walls are gone and new ids keep no renovated paint.
local function build(plot: Model, origin: CFrame): Built?
	local template = ReplicatedStorage:FindFirstChild(BeforeView.TEMPLATE)
	if template == nil or not template:IsA("Model") then
		warn("BeforeView: the start house is missing")
		return nil
	end
	local zone = Zones.get(ZoneClient.id())
	local container = Instance.new("Model")
	container.Name = "BeforeView"
	local room = template:Clone()
	room.Name = "Room"
	local roof = room:FindFirstChild("Roof")
	if roof ~= nil then
		roof:Destroy()
	end
	-- built at the world origin: wall attributes are room-local, only the parts move
	for _, d in room:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = origin * d.CFrame
		end
		pause()
	end
	room.Parent = container
	local furniture = Instance.new("Folder")
	furniture.Name = "Furniture"
	furniture.Parent = container
	local starts = zone.startItems or {}
	local joins = CounterJoin.compute(zone, starts)
	for _, p in starts do
		pause()
		local fp = Recipe.footprintOf(p.itemId) or { x = 0, z = 0 }
		local opts: Assembler.Options = { damage = p.damage, topExtend = joins[p.id] }
		local ok, model = pcall(Assembler.build, p.itemId, p.swatch, opts)
		if ok then
			local m = model :: Model
			m.Name = p.id
			m:SetAttribute("ItemId", p.itemId) -- LightController finds light items by this
			m:PivotTo(World.placementCFrame(origin, p, fp, zone, Grid.elevation(p, Recipe.mountInfo, starts)))
			m.Parent = furniture
		else
			warn(string.format("BeforeView: could not build %s: %s", p.itemId, tostring(model)))
		end
	end
	for _, d in container:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanQuery = false
			d.CanTouch = false
		end
		pause()
	end
	local watch: Watch = { dirty = false, conns = {} }
	for _, name in { "Room", "Furniture" } do
		local root = plot:FindFirstChild(name)
		if root then
			table.insert(
				watch.conns,
				root.DescendantAdded:Connect(function()
					watch.dirty = true
				end)
			)
		end
	end
	local parts, roomKids, furnitureKids = realParts(plot)
	return {
		watch = watch,
		plot = plot,
		container = container,
		room = room :: Model,
		parts = parts,
		roomKids = roomKids,
		furnitureKids = furnitureKids,
	}
end

-- on: hide the real plot's parts (the list collected while the clone was built, unless the plot's
-- Room or Furniture changed since); off: show them again.
local function setReal(plot: Model, on: boolean, ready: Built?)
	if on then
		table.clear(hidden)
		local list: { BasePart }
		local room, furniture = plot:FindFirstChild("Room"), plot:FindFirstChild("Furniture")
		if
			ready ~= nil
			and ready.plot == plot
			and not ready.watch.dirty
			and (if room then #room:GetChildren() else 0) == ready.roomKids
			and (if furniture then #furniture:GetChildren() else 0) == ready.furnitureKids
		then
			list = ready.parts
		else
			sliceEnd = nil
			list = realParts(plot)
		end
		for _, p in list do
			if p.Parent ~= nil then
				table.insert(hidden, p)
			end
		end
		for _, p in hidden do
			p.LocalTransparencyModifier = 1
		end
	else
		for _, p in hidden do
			-- wall stubs rest hidden while no cutaway runs (Cutaway.stop leaves them so)
			local isStub = string.sub(p.Name, 1, 4) == "Stub"
			p.LocalTransparencyModifier = if isStub then 1 else 0
		end
		table.clear(hidden)
	end
end

local function release()
	local b = built
	if b then
		setReal(b.plot, false)
		unwatch(b)
		retire(b.container)
		built = nil
	end
end

-- Runs the clone being built ahead for `plot` to its end now (show() needs it).
local function finishJob(plot: Model)
	local j = job
	if j == nil or j.plot ~= plot then
		return
	end
	sliceEnd = nil
	while coroutine.status(j.co) ~= "dead" do
		local ok, res = coroutine.resume(j.co)
		if not ok then
			warn("BeforeView: the clone could not be built ahead: " .. tostring(res))
			job = nil
			return
		end
		if coroutine.status(j.co) == "dead" then
			staged = res :: Built?
		end
	end
	job = nil
end

-- Shows the before view of plot (origin is its PlotOrigin CFrame) and hides the real house.
-- Returns the clone's Room model so the caller can run the cutaway on it. Stop any cutaway on
-- the real room first: it owns that room's LocalTransparencyModifier.
function BeforeView.show(plot: Model, origin: CFrame): Model?
	local b = built
	if b ~= nil and b.plot ~= plot then
		release()
		b = nil
	end
	if b == nil then
		finishJob(plot)
		local s = staged
		if s ~= nil and s.plot == plot then
			b, staged = s, nil
		else
			sliceEnd = nil
			b = build(plot, origin)
		end
		built = b
	end
	if b == nil then
		return nil
	end
	if b.container.Parent == nil then
		b.container.Parent = workspace
	end
	setReal(b.plot, true, b)
	return b.room
end

-- Builds the clone of `plot` ahead of its turn (the tour does this while the house before it
-- ends), so show() only has to put it in the world. One clone is staged at a time. Call it every
-- frame until it returns true (staged, or nothing to build): each call works until `deadline`
-- (an os.clock() time, default about SLICE seconds on).
function BeforeView.prepare(plot: Model, origin: CFrame, deadline: number?): boolean
	if (built ~= nil and built.plot == plot) or (staged ~= nil and staged.plot == plot) then
		return true
	end
	if job ~= nil and job.plot ~= plot then
		job = nil -- the tour moved on: the half built clone is left to the garbage collector
	end
	if job == nil then
		BeforeView.discard()
		job = {
			plot = plot,
			co = coroutine.create(function(): Built?
				return build(plot, origin)
			end),
		}
	end
	local j = job :: { plot: Model, co: thread }
	sliceEnd = deadline or (os.clock() + SLICE)
	local ok, res = coroutine.resume(j.co)
	sliceEnd = nil
	if not ok then
		warn("BeforeView: the clone could not be built ahead: " .. tostring(res))
		job = nil
		return true
	end
	if coroutine.status(j.co) == "dead" then
		staged = res :: Built?
		job = nil
		return true
	end
	return false
end

-- The container of the clone for `plot` (shown or staged), nil when none exists.
function BeforeView.containerOf(plot: Model): Model?
	local b = built
	if b ~= nil and b.plot == plot then
		return b.container
	end
	local s = staged
	if s ~= nil and s.plot == plot then
		return s.container
	end
	return nil
end

-- Frees a staged clone nobody used.
function BeforeView.discard()
	job = nil
	if staged ~= nil then
		unwatch(staged)
		retire(staged.container)
		staged = nil
	end
end

-- Back to the real house. Keeps the clone for the next show of the same house.
function BeforeView.hide()
	local b = built
	if b then
		setReal(b.plot, false)
		b.container.Parent = nil
	end
end

function BeforeView.destroy()
	release()
end

return BeforeView
