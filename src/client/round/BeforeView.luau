--!strict
-- Client-only before view (phase 3 decision 14, phase 5 task 16a). A local copy of the unedited
-- start house stands on the toured plot and the zone's start items are built at their start poses.
-- While shown, the real Room and Furniture parts are hidden with LocalTransparencyModifier. One clone
-- at a time, built once per house; hide() keeps it (unparented), destroy() frees it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assembler = require(ReplicatedStorage.Shared.furniture.Assembler)
local CounterJoin = require(ReplicatedStorage.Shared.furniture.CounterJoin)
local Recipe = require(ReplicatedStorage.Shared.furniture.Recipe)
local Grid = require(ReplicatedStorage.Shared.placement.Grid)
local World = require(ReplicatedStorage.Shared.placement.World)
local Zones = require(ReplicatedStorage.Shared.zones.Zones)
local ZoneClient = require("./ZoneClient")

type Built = {
	plot: Model,
	container: Model,
	room: Model,
}

local BeforeView = {}

-- Name of the server built start house in ReplicatedStorage (PlotService).
BeforeView.TEMPLATE = "StartHouse"

local built: Built? = nil
local staged: Built? = nil -- the next house's clone, built ahead of its turn and not yet in the world
local hidden: { BasePart } = {} -- real parts currently hidden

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
	end
	room.Parent = container
	local furniture = Instance.new("Folder")
	furniture.Name = "Furniture"
	furniture.Parent = container
	local starts = zone.startItems or {}
	local joins = CounterJoin.compute(zone, starts)
	for _, p in starts do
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
	end
	return { plot = plot, container = container, room = room :: Model }
end

local function setReal(plot: Model, on: boolean)
	if on then
		table.clear(hidden)
		for _, name in { "Room", "Furniture" } do
			local root = plot:FindFirstChild(name)
			if root then
				for _, d in root:GetDescendants() do
					-- roof parts belong to RoofGuard and ceilings to CeilingGuard (each hides them on the
					-- toured plot on its own); touching their transparency here would show them again
					if
						d:IsA("BasePart")
						and d:FindFirstAncestor("Roof") == nil
						and not CollectionService:HasTag(d, "Ceiling")
					then
						table.insert(hidden, d)
					end
				end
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
		b.container:Destroy()
		built = nil
	end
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
		local s = staged
		if s ~= nil and s.plot == plot then
			b, staged = s, nil
		else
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
	setReal(b.plot, true)
	return b.room
end

-- Builds the clone of `plot` ahead of its turn (the tour does this while the house before it
-- ends), so show() only has to put it in the world. One clone is staged at a time.
function BeforeView.prepare(plot: Model, origin: CFrame)
	if (built ~= nil and built.plot == plot) or (staged ~= nil and staged.plot == plot) then
		return
	end
	BeforeView.discard()
	staged = build(plot, origin)
end

-- Frees a staged clone nobody used.
function BeforeView.discard()
	if staged ~= nil then
		staged.container:Destroy()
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
