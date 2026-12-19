--!strict
-- Keeps ceilings out of the dollhouse view (phase 6 task 4). HouseBuilder tags every ceiling slab
-- "Ceiling". A ceiling is hidden on this client (LocalTransparencyModifier 1) unless a plot it
-- sits in was shown with setShown: the eye mode and the walk-through (task 6) show their house's
-- ceilings and hide them again on leaving. Every plot is hidden by default, so the roofs-down
-- showcase never covers a house with ceiling slabs either. Hidden slabs also stay out of
-- SelectionController's tap rays (it skips them while hidden). Shown slabs cast shadows (local
-- CastShadow), hidden ones do not, so the sun never leaks through a visible ceiling.
local CollectionService = game:GetService("CollectionService")

local TAG = "Ceiling"

local CeilingGuard = {}

local shown: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local connections: { RBXScriptConnection } = {}
-- Zoom blend (task 16a): how far a plot's ceilings have faded in on the way into eye mode, 0..1.
-- A shown plot is fully in; a hidden plot with a fade above 0 is partly in.
local fades: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
-- Past this fade a ceiling casts its shadow; under it the dollhouse stays sunlit (a ceiling that
-- is mostly transparent must not darken the room it is fading in over).
local SHADOW_FADE = 0.5

-- The tagged parts under each plot, found once and kept until a ceiling is added or removed, so a
-- fade that changes every frame does not scan every tagged part in the place each time.
local slabCache: { [Instance]: { Instance } } = setmetatable({}, { __mode = "k" }) :: any

local function slabsOf(plot: Instance): { Instance }
	local list = slabCache[plot]
	if list == nil then
		list = {}
		for _, inst in CollectionService:GetTagged(TAG) do
			if inst:IsDescendantOf(plot) then
				table.insert(list, inst)
			end
		end
		slabCache[plot] = list
	end
	return list
end

local function dropCache()
	table.clear(slabCache)
end

local function isShown(part: Instance): boolean
	local cur: Instance? = part.Parent
	while cur ~= nil do
		if shown[cur] then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function fadeOf(part: Instance): number
	local cur: Instance? = part.Parent
	while cur ~= nil do
		local f = fades[cur]
		if f ~= nil then
			return f
		end
		cur = cur.Parent
	end
	return 0
end

local function apply(inst: Instance)
	if inst:IsA("BasePart") then
		-- a stain the renovation preview replaced stays hidden until the preview ends
		local previewHidden = inst:GetAttribute("PreviewHidden") == true
		local fade = if previewHidden then 0 else (if isShown(inst) then 1 else fadeOf(inst))
		-- HouseBuilder builds slabs with CastShadow off so the dollhouse stays sunlit. A ceiling
		-- that shows must block the sun, or light leaks through it in eye mode and the walk-through.
		-- Order matters: the shadow is set first, the visibility second, so a ceiling never shows
		-- for a frame without its shadow (a leak that "corrects itself"). Assumption: CastShadow is
		-- independent of LocalTransparencyModifier, so a hidden slab with CastShadow on would still
		-- shadow the room; that is why hidden ones turn it off.
		inst.CastShadow = fade >= SHADOW_FADE
		inst.LocalTransparencyModifier = 1 - fade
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
	table.insert(
		connections,
		CollectionService:GetInstanceAddedSignal(TAG):Connect(function(inst: Instance)
			dropCache()
			apply(inst)
		end)
	)
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(TAG):Connect(dropCache))
	applyAll()
end

-- Disconnects and forgets which plots were shown (ceilings keep their last local state).
function CeilingGuard.stop()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	table.clear(shown)
	table.clear(fades)
	dropCache()
end

-- Fades the ceilings under `plot` in by `fade` (0 hidden, 1 shown), driven by the camera height
-- against the ceiling plane. A plot shown with setShown stays fully in. Cheap when nothing changed.
function CeilingGuard.setFade(plot: Instance, fade: number)
	local f = math.clamp(fade, 0, 1)
	if (fades[plot] or 0) == f then
		return
	end
	fades[plot] = if f > 0 then f else nil
	for _, inst in slabsOf(plot) do
		apply(inst)
	end
end

-- Shows or hides the ceilings under `plot` (the plot Model; any ancestor of the slabs works).
function CeilingGuard.setShown(plot: Instance, on: boolean)
	shown[plot] = if on then true else nil
	for _, inst in slabsOf(plot) do
		apply(inst)
	end
end

-- Hides the ceilings of every plot but those in `keep`, and shows `keep`'s. The showcase tour
-- uses it to own the guard: whatever eye mode left shown on the own plot goes back to hidden.
function CeilingGuard.hideAllBut(keep: { Instance })
	table.clear(fades) -- the tour owns the guard; the own plot's zoom fade starts over after it
	local old: { Instance } = {}
	for root in shown do
		if not table.find(keep, root) then
			table.insert(old, root)
		end
	end
	for _, root in old do
		shown[root] = nil
	end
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
