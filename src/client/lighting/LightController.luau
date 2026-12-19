--!strict
-- Real light for the house on view (phase 6 decision 6). setViewed(root) names the plot (own
-- house in renovate, toured house in showcase) or the before-view clone; its light items get a
-- PointLight or SpotLight from their Catalog `light` row, at most CAP at a time, nearest to where
-- the camera looks first. Shadows stay off. setViewed(nil) or a new root removes every light.
-- Light items are found by the ItemId attribute HouseService puts on each placed model.
-- Phase 6 task 15c: warm(root, seconds) lists a house's light items a slice of a frame at a time
-- ahead of its turn, so setViewed on it at the cut to that house is only a lookup.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Catalog = require(ReplicatedStorage.Shared.furniture.Catalog)
local LightPick = require(ReplicatedStorage.Shared.lighting.LightPick)
local Types = require(ReplicatedStorage.Shared.Types)

local LightController = {}

local SCAN_SECONDS = 0.25
local EYE_BRIGHTNESS = 1.2 -- eye mode multiplies brightness (task 6 sets it through setEye)
local FLOOR_Y = 1 -- studs: the focus ray meets this plane when the camera looks down
local LIGHT_NAME = "RoLight"
local ATTACH_NAME = "RoLightAt"

type Lit = { model: Model, attachment: Attachment, light: Light, def: Types.LightDef }

local root: Instance? = nil
local eye = false
local lit: { [string]: Lit } = {} -- by the model's Instance full name key (see keyOf)
local conn: RBXScriptConnection? = nil
type Known = { [Model]: { def: Types.LightDef, mount: string?, outdoor: boolean? } }
-- The light items of one root, kept current by DescendantAdded and DescendantRemoving.
type Entry = {
	root: Instance,
	known: Known,
	watch: { RBXScriptConnection },
	list: { Instance }, -- descendants still to look at
	next: number,
	done: boolean,
}
local known: Known = {}
local active: Entry? = nil -- the viewed root's entry
local warmed: { [Instance]: Entry } = {} -- entries kept between views (warm), by root
local sinceScan = 0

local function color(hex: string): Color3
	local r, g, b = string.match(hex, "^#(%x%x)(%x%x)(%x%x)$")
	if r == nil then
		return Color3.new(1, 1, 1)
	end
	return Color3.fromRGB(tonumber(r, 16) :: number, tonumber(g, 16) :: number, tonumber(b, 16) :: number)
end

local function brightnessOf(def: Types.LightDef): number
	return def.brightness * (if eye then EYE_BRIGHTNESS else 1)
end

local function keyOf(model: Model): string
	return model:GetFullName()
end

-- Where the light sits: the top of the item (shade, bulb), or a little below the bottom of a
-- ceiling fixture, so the glass or shade is lit from outside and does not blow out white.
local CEILING_DROP = 0.6 -- studs below a ceiling fixture
local function lightPosition(model: Model, mount: string?): Vector3
	local cf, size = model:GetBoundingBox()
	local y = if mount == "ceiling" then -size.Y / 2 - CEILING_DROP else size.Y / 2 - 0.2
	local world: Vector3 = cf:PointToWorldSpace(Vector3.new(0, y, 0))
	return world
end

local function anyPart(model: Model): BasePart?
	if model.PrimaryPart then
		return model.PrimaryPart
	end
	return model:FindFirstChildWhichIsA("BasePart", true)
end

local function remove(key: string)
	local l = lit[key]
	lit[key] = nil
	if l then
		l.light:Destroy()
		l.attachment:Destroy()
	end
end

local function clearAll()
	for key in lit do
		remove(key)
	end
end

local function add(key: string, model: Model, def: Types.LightDef, mount: string?, outdoor: boolean?)
	local part = anyPart(model)
	if part == nil then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = ATTACH_NAME
	attachment.Parent = part
	attachment.WorldPosition = lightPosition(model, mount) -- after parenting: world space needs the part
	local light: Light
	if def.kind == "spot" then
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Bottom
		s.Angle = 100
		light = s
	else
		light = Instance.new("PointLight")
	end
	light.Name = LIGHT_NAME
	light.Color = color(def.color)
	light.Range = def.range
	light.Brightness = brightnessOf(def)
	-- an outdoor flame casts shadows so the dining wall stops it (no leak into the house); other lights stay off
	light.Shadows = outdoor == true
	if outdoor == true then
		-- the flame and its ring sit around the light: they must not shadow it
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and (string.find(d.Name, "_flame") ~= nil or string.find(d.Name, "_ring") ~= nil) then
				d.CastShadow = false
			end
		end
	end
	light.Parent = attachment
	lit[key] = { model = model, attachment = attachment, light = light, def = def }
end

-- Light candidates are cached and kept current by DescendantAdded / DescendantRemoving on the
-- viewed root, so the 0.25 s timer only re-ranks and never walks the whole plot.
local function consider(into: Known, inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local itemId = inst:GetAttribute("ItemId")
	local item = if type(itemId) == "string" then Catalog.byId[itemId] else nil
	if item ~= nil and item.light ~= nil then
		into[inst] = { def = item.light, mount = item.mount, outdoor = item.outdoor == "only" }
	end
end

local function scan()
	local r = root
	if r == nil or r.Parent == nil then
		clearAll()
		return
	end
	local candidates: { LightPick.Candidate } = {}
	local found: { [string]: { model: Model, def: Types.LightDef, mount: string?, outdoor: boolean? } } = {}
	for model, info in known do
		if model:IsDescendantOf(r) then
			local key = keyOf(model)
			local pos = lightPosition(model, info.mount)
			found[key] = { model = model, def = info.def, mount = info.mount, outdoor = info.outdoor }
			table.insert(candidates, { id = key, x = pos.X, y = pos.Y, z = pos.Z })
		else
			known[model] = nil
		end
	end
	local cam = workspace.CurrentCamera
	local focus: LightPick.Focus = { x = 0, y = 0, z = 0 }
	if cam then
		local p, look = cam.CFrame.Position, cam.CFrame.LookVector
		focus = LightPick.focusPoint(p.X, p.Y, p.Z, look.X, look.Y, look.Z, FLOOR_Y)
	end
	local current: { string } = {}
	for key in lit do
		table.insert(current, key)
	end
	local want: { [string]: boolean } = {}
	for _, key in LightPick.pick(candidates, focus, LightPick.CAP, current, LightPick.MARGIN) do
		want[key] = true
	end
	for key, l in lit do
		if not want[key] or found[key] == nil or found[key].model ~= l.model then
			remove(key)
		end
	end
	for key in want do
		local f = found[key]
		if lit[key] == nil and f ~= nil then
			add(key, f.model, f.def, f.mount, f.outdoor)
		end
	end
end

local function dropEntry(e: Entry)
	for _, c in e.watch do
		c:Disconnect()
	end
	table.clear(e.watch)
end

local function stopLoop()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	local e = active
	active = nil
	-- an entry kept by warm() stays for the next view of its root; any other is dropped
	if e ~= nil and warmed[e.root] ~= e then
		dropEntry(e)
	end
	known = {}
end

-- Starts watching `viewed` and queues its descendants for consider.
local function newEntry(viewed: Instance): Entry
	local into: Known = {}
	local e: Entry = { root = viewed, known = into, watch = {}, list = viewed:GetDescendants(), next = 1, done = false }
	table.insert(
		e.watch,
		viewed.DescendantAdded:Connect(function(inst: Instance)
			consider(into, inst)
		end)
	)
	table.insert(
		e.watch,
		viewed.DescendantRemoving:Connect(function(inst: Instance)
			if inst:IsA("Model") then
				into[inst] = nil
			end
		end)
	)
	return e
end

-- Looks at descendants until `stop` (os.clock time) or the end; true when the entry is complete.
local function advance(e: Entry, stop: number?): boolean
	local list = e.list
	local i = e.next
	local n = #list
	while i <= n do
		consider(e.known, list[i])
		i += 1
		if stop ~= nil and i % 64 == 0 and os.clock() >= stop then
			break
		end
	end
	e.next = i
	if i > n then
		e.done = true
		e.list = {}
	end
	return e.done
end

-- Works about `seconds` on listing the light items of `root` and keeps the result for setViewed.
-- Call it each frame until it returns true.
function LightController.warm(house: Instance, seconds: number): boolean
	local e = warmed[house]
	if e == nil then
		e = newEntry(house)
		warmed[house] = e
	end
	if e.done then
		return true
	end
	return advance(e, os.clock() + seconds)
end

-- Lets go of the entry warm() kept for `root` (the tour moved on).
function LightController.forget(house: Instance)
	local e = warmed[house]
	if e ~= nil then
		warmed[house] = nil
		if active ~= e then
			dropEntry(e)
		end
	end
end

-- The house on view: a plot model, the before-view clone, or nil for none.
function LightController.setViewed(viewed: Instance?)
	if viewed == root then
		return
	end
	clearAll()
	stopLoop()
	root = viewed
	if viewed == nil then
		return
	end
	sinceScan = 0
	local e = warmed[viewed] or newEntry(viewed)
	advance(e, nil)
	active = e
	known = e.known
	scan()
	conn = RunService.Heartbeat:Connect(function(dt: number)
		sinceScan += dt
		if sinceScan >= SCAN_SECONDS then
			sinceScan = 0
			scan()
		end
	end)
end

-- Eye mode raises brightness (task 6).
function LightController.setEye(on: boolean)
	if eye == on then
		return
	end
	eye = on
	for _, l in lit do
		l.light.Brightness = brightnessOf(l.def)
	end
end

function LightController.viewed(): Instance?
	return root
end

-- Lights currently on (for tests and debugging).
function LightController.count(): number
	local n = 0
	for _ in lit do
		n += 1
	end
	return n
end

return LightController
