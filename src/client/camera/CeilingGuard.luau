--!strict
-- Keeps ceilings out of the dollhouse view (phase 6 task 4). HouseBuilder tags every ceiling slab
-- "Ceiling". A ceiling is hidden on this client (LocalTransparencyModifier 1) unless a plot it
-- sits in was shown with setShown: the eye mode and the walk-through (task 6) show their house's
-- ceilings and hide them again on leaving. Every plot is hidden by default, so the roofs-down
-- showcase never covers a house with ceiling slabs either. Hidden slabs also stay out of
-- SelectionController's tap rays (it skips them while hidden). Shown slabs cast shadows (local
-- CastShadow), hidden ones do not, so the sun never leaks through a visible ceiling. setShaded
-- turns the shadows on ahead of the ceilings showing: the engine relights a moment after CastShadow
-- changes, and a ceiling that appears in the same frame lets light through until it has.
local CollectionService = game:GetService("CollectionService")

local TAG = "Ceiling"

local CeilingGuard = {}

local shown: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local shaded: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local connections: { RBXScriptConnection } = {}

local function under(part: Instance, set: { [Instance]: boolean }): boolean
	local cur: Instance? = part.Parent
	while cur ~= nil do
		if set[cur] then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function apply(inst: Instance)
	if inst:IsA("BasePart") then
		-- a stain the renovation preview replaced stays hidden until the preview ends
		local previewHidden = inst:GetAttribute("PreviewHidden") == true
		local visible = under(inst, shown) and not previewHidden
		inst.LocalTransparencyModifier = if visible then 0 else 1
		-- the stain decal draws on its own, so it follows the part
		for _, child in inst:GetChildren() do
			if child:IsA("Decal") then
				child.LocalTransparencyModifier = inst.LocalTransparencyModifier
			end
		end
		-- HouseBuilder builds slabs with CastShadow off so the dollhouse stays sunlit. A shown
		-- ceiling must block the sun, or light leaks through it in eye mode and the walk-through.
		inst.CastShadow = visible or under(inst, shaded)
	end
end

local function applyAll()
	for _, inst in CollectionService:GetTagged(TAG) do
		apply(inst)
	end
end

-- Hides every ceiling now and every one that arrives later. Safe to call twice.
function CeilingGuard.start()
	CeilingGuard.stop()
	table.insert(connections, CollectionService:GetInstanceAddedSignal(TAG):Connect(apply))
	applyAll()
end

-- Disconnects and forgets which plots were shown (ceilings keep their last local state).
function CeilingGuard.stop()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	table.clear(shown)
	table.clear(shaded)
end

-- Shows or hides the ceilings under `plot` (the plot Model; any ancestor of the slabs works).
function CeilingGuard.setShown(plot: Instance, on: boolean)
	shown[plot] = if on then true else nil
	for _, inst in CollectionService:GetTagged(TAG) do
		if inst:IsDescendantOf(plot) then
			apply(inst)
		end
	end
end

-- Shadows only: the ceilings under `plot` block the sun whether or not they are shown yet.
function CeilingGuard.setShaded(plot: Instance, on: boolean)
	shaded[plot] = if on then true else nil
	for _, inst in CollectionService:GetTagged(TAG) do
		if inst:IsDescendantOf(plot) then
			apply(inst)
		end
	end
end

-- Hides the ceilings of every plot but those in `keep`, and shows `keep`'s. The showcase tour
-- uses it to own the guard: whatever eye mode left shown on the own plot goes back to hidden.
function CeilingGuard.hideAllBut(keep: { Instance })
	local old: { Instance } = {}
	for root in shown do
		if not table.find(keep, root) then
			table.insert(old, root)
		end
	end
	for _, root in old do
		shown[root] = nil
	end
	for root in shaded do
		if not table.find(old, root) then
			table.insert(old, root)
		end
	end
	table.clear(shaded)
	for _, root in keep do
		shown[root] = true
	end
	if #keep == 0 then
		applyAll() -- the overhead shots: every ceiling goes back to hidden, whatever touched it
		return
	end
	for _, inst in CollectionService:GetTagged(TAG) do
		for _, root in old do
			if inst:IsDescendantOf(root) then
				apply(inst)
				break
			end
		end
		for _, root in keep do
			if inst:IsDescendantOf(root) then
				apply(inst)
				break
			end
		end
	end
end

-- Puts one ceiling part (a slab or its stain) back to what the guard wants now.
function CeilingGuard.refresh(part: Instance)
	apply(part)
end

function CeilingGuard.isShown(plot: Instance): boolean
	return shown[plot] == true
end

return CeilingGuard
