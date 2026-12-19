--!strict
-- Swings door leaves open for the showcase walk (phase 6 task 15). apply() turns every door item
-- (a Furniture child whose recipe mounts in a doorway) the walk passes through about its hinge,
-- on this client only, and restore() puts the leaves back. TourDoors decides which doors open and
-- which way. Server data is never touched: the part moves are local and the models are re-posed
-- from the pivots remembered here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.furniture.Catalog)
local Recipe = require(ReplicatedStorage.Shared.furniture.Recipe)
local TourPath = require(ReplicatedStorage.Shared.round.TourPath)
local TourDoors = require(ReplicatedStorage.Shared.round.TourDoors)
local Units = require(ReplicatedStorage.Shared.Units)

local DoorSwing = {}

local HINGE_INSET = 0.02 -- metres: the hinge pin sits this far inside the leaf's edge (fallback)
local HINGE_PIECE = "door_hinges_brass"
local opened: { [Model]: CFrame } = {} -- door model -> its pivot before it was swung

-- The hinge pin of a hinged door in metres, in the door's own frame: x at the hinge piece and z at
-- its depth offset, so the leaf turns about the pin and does not drift off the casing. Falls back to
-- the leaf's edge when the recipe has no hinge piece.
local function hingeOf(itemId: string, halfW: number): (number, number)
	local item = Catalog.byId[itemId]
	if item ~= nil then
		for _, part in item.parts do
			if part.piece == HINGE_PIECE then
				local at = part.at
				if at ~= nil then
					return at.x, at.z
				end
			end
		end
	end
	return -halfW + HINGE_INSET, 0
end

-- Puts every swung leaf back.
function DoorSwing.restore()
	for model, pivot in opened do
		if model.Parent ~= nil then
			model:PivotTo(pivot)
		end
	end
	table.clear(opened)
end

-- Opens the doors under `furniture` (a plot's Furniture folder or the before clone's) that `path`
-- walks through. `origin` is the world CFrame of the house's room-local (0, 0).
function DoorSwing.apply(furniture: Instance?, origin: CFrame, path: TourPath.Path?)
	DoorSwing.restore()
	if furniture == nil or path == nil then
		return
	end
	local doors: { TourDoors.Door } = {}
	local models: { [string]: Model } = {}
	local halfWidth: { [string]: number } = {}
	local itemOf: { [string]: string } = {}
	for _, m in furniture:GetChildren() do
		local itemId = m:GetAttribute("ItemId")
		if m:IsA("Model") and type(itemId) == "string" then
			local info = Recipe.mountInfo(itemId)
			local fp = Recipe.footprintOf(itemId)
			local item = Catalog.byId[itemId]
			if info ~= nil and fp ~= nil and info.mount == "doorway" and item ~= nil and item.doorKind == "hinged" then
				local rel = origin:ToObjectSpace(m:GetPivot())
				local id = m:GetFullName()
				local z = rel.ZVector
				table.insert(doors, {
					id = id,
					x = Units.toMeters(rel.Position.X),
					z = Units.toMeters(rel.Position.Z),
					nx = z.X,
					nz = z.Z,
				})
				models[id] = m
				halfWidth[id] = fp.x / 2
				itemOf[id] = itemId
			end
		end
	end
	if #doors == 0 then
		return
	end
	local plan = TourDoors.plan(path.samples :: any, doors)
	for id, angle in plan do
		local model = models[id]
		local hx, hz = hingeOf(itemOf[id], halfWidth[id])
		local hinge = Vector3.new(Units.toStuds(hx), 0, Units.toStuds(hz))
		local pivot = model:GetPivot()
		opened[model] = pivot
		model:PivotTo(pivot * CFrame.new(hinge) * CFrame.Angles(0, angle, 0) * CFrame.new(-hinge))
	end
end

return DoorSwing
