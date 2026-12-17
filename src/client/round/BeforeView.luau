--!strict
-- Client-only before view (phase 3 decision 14). A local clone of the toured plot's Room is
-- repainted with the start look and the zone's start items are built at their start poses. While
-- shown, the real Room and Furniture parts are hidden with LocalTransparencyModifier. One clone
-- at a time, built once per house; hide() keeps it (unparented), destroy() frees it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assembler = require(ReplicatedStorage.Shared.furniture.Assembler)
local CounterJoin = require(ReplicatedStorage.Shared.furniture.CounterJoin)
local Recipe = require(ReplicatedStorage.Shared.furniture.Recipe)
local Grid = require(ReplicatedStorage.Shared.placement.Grid)
local World = require(ReplicatedStorage.Shared.placement.World)
local Look = require(ReplicatedStorage.Shared.reno.Look)
local SurfacePainter = require(ReplicatedStorage.Shared.reno.SurfacePainter)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneClient = require("./ZoneClient")

type Built = {
	plot: Model,
	container: Model,
	room: Model,
}

local BeforeView = {}

local built: Built? = nil
local hidden: { BasePart } = {} -- real parts currently hidden

local function startSurfaceById(): { [string]: Types.StartSurface }
	local out: { [string]: Types.StartSurface } = {}
	for _, ss in ZoneClient.get().startSurfaces or {} do
		out[ss.id] = ss
	end
	return out
end

-- Same lookup as HouseService.collectSurfaces, on the clone.
local function repaint(room: Model)
	local starts = startSurfaceById()
	local groups: { [string]: { parts: { BasePart }, normal: Vector3? } } = {}
	for _, inst in room:GetDescendants() do
		local id = inst:GetAttribute("SurfaceId")
		if inst:IsA("BasePart") and type(id) == "string" then
			local g = groups[id]
			if g == nil then
				local normal: Vector3? = nil
				local parent = inst.Parent
				if parent ~= nil then
					local nx, nz = parent:GetAttribute("NormalX"), parent:GetAttribute("NormalZ")
					if type(nx) == "number" and type(nz) == "number" then
						normal = -Vector3.new(nx, 0, nz)
					end
				end
				g = { parts = {}, normal = normal }
				groups[id] = g
			end
			table.insert((g :: any).parts, inst)
		end
	end
	for id, g in groups do
		local start = starts[id]
		if start ~= nil then
			table.sort(g.parts, function(a: BasePart, b: BasePart): boolean
				return a.Name < b.Name
			end)
			local look = Look.surface({
				kind = start.kind,
				cond = start.cond,
				flaw = start.flaw,
				reno = {},
				color = start.color,
				material = start.material,
			})
			SurfacePainter.apply(g.parts, look, if g.normal then { normal = g.normal } else nil)
		end
	end
end

local function build(plot: Model, origin: CFrame): Built?
	local realRoom = plot:FindFirstChild("Room")
	if realRoom == nil or not realRoom:IsA("Model") then
		warn("BeforeView: plot has no Room")
		return nil
	end
	local container = Instance.new("Model")
	container.Name = "BeforeView"
	local room = realRoom:Clone()
	room.Parent = container
	local furniture = Instance.new("Folder")
	furniture.Name = "Furniture"
	furniture.Parent = container
	repaint(room)
	local starts = ZoneClient.get().startItems or {}
	local joins = CounterJoin.compute(ZoneClient.get(), starts)
	for _, p in starts do
		local fp = Recipe.footprintOf(p.itemId) or { x = 0, z = 0 }
		local opts: Assembler.Options = { damage = p.damage, topExtend = joins[p.id] }
		local ok, model = pcall(Assembler.build, p.itemId, p.swatch, opts)
		if ok then
			local m = model :: Model
			m.Name = p.id
			m:PivotTo(
				World.placementCFrame(origin, p, fp, ZoneClient.get(), Grid.elevation(p, Recipe.mountInfo, starts))
			)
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
	return { plot = plot, container = container, room = room }
end

local function setReal(plot: Model, on: boolean)
	if on then
		table.clear(hidden)
		for _, name in { "Room", "Furniture" } do
			local root = plot:FindFirstChild(name)
			if root then
				for _, d in root:GetDescendants() do
					if d:IsA("BasePart") then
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
		b = build(plot, origin)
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
