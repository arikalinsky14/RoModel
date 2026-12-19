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
local hiddenSlabs: { { part: Instance, parent: Instance } } = {} -- door slabs of the deck door taken out while the walk uses it
local opened: { [Model]: { orig: CFrame, swung: CFrame } } = {} -- door model -> its pivots before and after the swing
local FUZZ = 0.01 -- studs: a leaf this close to its swung pivot still counts as swung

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

-- The hinged door items of a Furniture folder, listed once and kept current by ChildAdded and
-- ChildRemoved, so apply() at a house change does not walk the folder (task 15c). warm() lists a
-- folder ahead of its turn. Keys are weak: a destroyed folder takes its entry with it.
type Cand = { model: Model, itemId: string, halfW: number }
type Cache = { list: { Cand }, dirty: boolean, conns: { RBXScriptConnection } }
local cache: { [Instance]: Cache } = setmetatable({}, { __mode = "k" }) :: any

local function list(furniture: Instance): ({ Cand }, boolean)
	local out: { Cand } = {}
	local complete = true
	for _, m in furniture:GetChildren() do
		local itemId = m:GetAttribute("ItemId")
		if m:IsA("Model") and type(itemId) == "string" then
			local info = Recipe.mountInfo(itemId)
			local fp = Recipe.footprintOf(itemId)
			local item = Catalog.byId[itemId]
			if info ~= nil and fp ~= nil and info.mount == "doorway" and item ~= nil and item.doorKind == "hinged" then
				table.insert(out, { model = m, itemId = itemId, halfW = fp.x / 2 })
			end
		elseif m:IsA("Model") then
			complete = false -- its ItemId has not arrived yet: list again next time
		end
	end
	return out, complete
end

local function candidates(furniture: Instance): Cache
	local c = cache[furniture]
	if c == nil then
		local made: Cache = { list = {}, dirty = true, conns = {} }
		local function mark()
			made.dirty = true
		end
		table.insert(made.conns, furniture.ChildAdded:Connect(mark))
		table.insert(made.conns, furniture.ChildRemoved:Connect(mark))
		cache[furniture] = made
		c = made
	end
	if c.dirty then
		local out, complete = list(furniture)
		c.list = out
		c.dirty = not complete
	end
	return c
end

-- Lists the doors of `furniture` now, so a later apply() only reads the list.
function DoorSwing.warm(furniture: Instance?)
	if furniture ~= nil then
		candidates(furniture)
	end
end

-- Hides a swung leaf while the camera is within TourDoors.HIDE_NEAR of it (this client only), so an
-- open leaf never blocks the view. `eye` is the camera position in world space.
local hiding: { [Model]: boolean } = {}
function DoorSwing.fadeNear(eye: Vector3)
	for model, pivots in opened do
		if model.Parent ~= nil then
			local nearest =
				math.min((model:GetPivot().Position - eye).Magnitude, (pivots.swung.Position - eye).Magnitude)
			local near = TourDoors.hides(Units.toMeters(nearest))
			if near ~= (hiding[model] == true) then
				hiding[model] = if near then true else nil
				for _, d in model:GetDescendants() do
					if d:IsA("BasePart") then
						d.LocalTransparencyModifier = if near then 1 else 0
					end
				end
			end
		end
	end
end

-- Puts every swung leaf back.
function DoorSwing.restore()
	for model in hiding do
		if model.Parent ~= nil then
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = 0
				end
			end
		end
	end
	table.clear(hiding)
	for _, h in hiddenSlabs do
		if h.part.Parent == nil and h.parent.Parent ~= nil then
			h.part.Parent = h.parent
		end
	end
	table.clear(hiddenSlabs)
	for model, pivots in opened do
		if model.Parent ~= nil then
			model:PivotTo(pivots.orig)
		end
	end
	table.clear(opened)
end

-- True when the swing no longer holds under `furniture`: its item count is not `count` (items
-- arrived or went), or a swung leaf is gone or was posed back by someone else (a rebuild of the
-- house). The tour asks every so often and swings again when this is true, so a leaf that is late
-- or re-posed is never left closed in the walk's way.
function DoorSwing.stale(furniture: Instance?, count: number): boolean
	if furniture == nil then
		return false
	end
	if #furniture:GetChildren() ~= count then
		return true
	end
	for model, pivots in opened do
		if model.Parent == nil or not model:GetPivot():FuzzyEq(pivots.swung, FUZZ) then
			return true
		end
	end
	return false
end

-- Opens the doors under `furniture` (a plot's Furniture folder or the before clone's) that `path`
-- walks through. `origin` is the world CFrame of the house's room-local (0, 0). Returns how many
-- items `furniture` held, for DoorSwing.stale.
function DoorSwing.apply(furniture: Instance?, origin: CFrame, path: TourPath.Path?): number
	DoorSwing.restore()
	if furniture == nil or path == nil then
		return 0
	end
	local count = #furniture:GetChildren()
	-- the sliding door onto the deck is an opaque slab: take it out (this client only) so the walk
	-- passes through an open doorway
	local room = if furniture.Parent then furniture.Parent:FindFirstChild("Room") else nil
	if room ~= nil and #path.gates > 0 then
		for _, part in room:GetDescendants() do
			if part:IsA("BasePart") and part:GetAttribute("Trim") == true and string.sub(part.Name, -5) == "_Door" then
				local rel = origin:ToObjectSpace(part.CFrame).Position
				local px, pz = Units.toMeters(rel.X), Units.toMeters(rel.Z)
				for _, g in path.gates do
					if math.abs(px - g.center.x) <= g.width / 2 and math.abs(pz - g.center.z) <= g.width / 2 then
						local parent = part.Parent
						if parent ~= nil then
							table.insert(hiddenSlabs, { part = part, parent = parent })
							part.Parent = nil
						end
						break
					end
				end
			end
		end
	end
	local doors: { TourDoors.Door } = {}
	local models: { [string]: Model } = {}
	local halfWidth: { [string]: number } = {}
	local itemOf: { [string]: string } = {}
	for _, cand in candidates(furniture).list do
		local m = cand.model
		if m.Parent == furniture then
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
			halfWidth[id] = cand.halfW
			itemOf[id] = cand.itemId
		end
	end
	if #doors == 0 then
		return count
	end
	local plan = TourDoors.plan(path.samples :: any, doors)
	for id, angle in plan do
		local model = models[id]
		local hx, hz = hingeOf(itemOf[id], halfWidth[id])
		local hinge = Vector3.new(Units.toStuds(hx), 0, Units.toStuds(hz))
		local pivot = model:GetPivot()
		local swung = pivot * CFrame.new(hinge) * CFrame.Angles(0, angle, 0) * CFrame.new(-hinge)
		opened[model] = { orig = pivot, swung = swung }
		model:PivotTo(swung)
	end
	return count
end

return DoorSwing
