--!strict
-- Preview, compare, confirm and cancel for every ladder tier (plan decision 24). The belt writes
-- UiStore.preview and mode "previewing"; this module shows the result locally and sends Renovate
-- only on confirm. Nothing here changes the server's models: an item is hidden locally (its parts'
-- LocalTransparencyModifier) and a local copy built with the new reno stands in; a surface is
-- repainted by SurfacePainter on the client and put back by painting the snapshot's own look,
-- which is exactly what the server applied. Main owns the HUD mode (mode table in the plan).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Assembler = require(ReplicatedStorage.Shared.furniture.Assembler)
local CounterJoin = require(ReplicatedStorage.Shared.furniture.CounterJoin)
local CollectionService = game:GetService("CollectionService")
local Ladder = require(ReplicatedStorage.Shared.reno.Ladder)
local Look = require(ReplicatedStorage.Shared.reno.Look)
local Materials = require(ReplicatedStorage.Shared.reno.Materials)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SurfacePainter = require(ReplicatedStorage.Shared.reno.SurfacePainter)
local ZoneClient = require("../round/ZoneClient")
local Types = require(ReplicatedStorage.Shared.Types)
local LadderModel = require(ReplicatedStorage.Shared.ui.LadderModel)
local Store = require(ReplicatedStorage.Shared.ui.Store)
local CeilingGuard = require("../camera/CeilingGuard")
local Haptics = require("../ui/Haptics")
local Hud = require("../ui/Hud")
local Theme = require("../ui/Theme")
local InputActions = require("../input/InputActions")
local UiStore = require("../ui/UiStore")

export type Context = {
	hud: Hud.Hud,
	remotes: Remotes.Remotes,
	furniture: Folder,
	roomModel: Instance,
	selection: { clear: () -> (), selected: () -> string? },
}

local BLUEPRINT = Theme.world.blueprint
local HIDE_STEP = "RenovatePreviewHide"

local RenovateController = {}

local ctx: Context? = nil
local conns: { () -> () } = {}
local rconns: { RBXScriptConnection } = {}
local snapshot: Types.Snapshot = {
	placements = {},
	surfaces = {},
	canUndo = false,
	canRedo = false,
	spent = 0,
	budget = 0,
	fixes = {},
	revealed = {},
	locked = false,
	walls = { removed = {}, added = {}, doors = {}, closed = {} },
}

-- Per-preview state.
local active = false
local targetId = ""
local targetIds: { string } = {} -- every previewed target; more than one only for surfaces
local tier: Types.Tier = "keep"
local option: string? = nil
local isItem = false
local comparing = false
local pending = false
local session = 0
local previewModel: Model? = nil
local previewHighlight: Highlight? = nil
-- parts and decals, each with its modifier from before
local hidden: { [Instance]: number } = {}
-- surfaces: server Flaw parts (and their decals) hidden locally, and the client-owned holder of
-- preview marks
local flawHidden: { [Instance]: number } = {}
local markHolders: { Folder } = {}
local markFollows: { RBXScriptConnection } = {}
local builtKey = ""

local function findPlacement(id: string): Types.Placement?
	for _, p in snapshot.placements do
		if p.id == id then
			return p
		end
	end
	return nil
end

-- Counts snapshots received; a confirm compares it to tell whether its snapshot already arrived.
local snapSeq = 0
-- Ids a confirm settled before the server's snapshot arrived: repainted from it when it does.
local awaitingSnapshot: { string } = {}

local function findSurface(id: string): Types.Surface?
	for _, s in snapshot.surfaces do
		if s.id == id then
			return s
		end
	end
	return nil
end

local function exists(id: string): boolean
	return findPlacement(id) ~= nil or findSurface(id) ~= nil
end

local function allExist(): boolean
	for _, id in targetIds do
		if not exists(id) then
			return false
		end
	end
	return #targetIds > 0
end

local function sameList(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	for i, id in a do
		if b[i] ~= id then
			return false
		end
	end
	return true
end

-- Items ---------------------------------------------------------------------------------------

-- A decal keeps drawing when only its part is hidden (the ceiling water stain is a decal), so
-- decals take the modifier too.
local function hideOne(inst: Instance, into: { [Instance]: number })
	if inst:IsA("BasePart") or inst:IsA("Decal") then
		local any = inst :: any
		if into[inst] == nil then
			into[inst] = any.LocalTransparencyModifier
		end
		any.LocalTransparencyModifier = 1
	end
end

local function hideReal()
	local c = ctx
	if not c then
		return
	end
	local model = c.furniture:FindFirstChild(targetId)
	if model then
		for _, d in model:GetDescendants() do
			hideOne(d, hidden)
		end
	end
end

local function restoreReal()
	for inst, prev in hidden do
		if inst.Parent then
			(inst :: any).LocalTransparencyModifier = prev
		end
	end
	hidden = {}
end

local function destroyPreviewModel()
	if previewHighlight then
		previewHighlight:Destroy()
		previewHighlight = nil
	end
	if previewModel then
		previewModel:Destroy()
		previewModel = nil
	end
end

local function buildItemPreview()
	local c, p = ctx, findPlacement(targetId)
	local cam = workspace.CurrentCamera
	if not (c and p and cam) then
		return
	end
	destroyPreviewModel()
	local real = c.furniture:FindFirstChild(targetId)
	if not (real and real:IsA("Model")) then
		return -- the server's rebuilt model has not arrived yet; ChildAdded retries
	end
	local reno = Ladder.apply(p.reno, tier, option)
	local ext = CounterJoin.compute(ZoneClient.get(), snapshot.placements)[p.id]
	local ok, model = pcall(function()
		return Assembler.build(
			p.itemId,
			p.swatch,
			{ damage = p.damage, reno = reno, topSwatch = p.topSwatch, topExtend = ext }
		)
	end)
	if not ok then
		warn("RenovateController: cannot build preview for " .. p.itemId)
		return
	end
	model.Name = "RenovatePreview"
	model:PivotTo(real:GetPivot())
	local hl = Instance.new("Highlight")
	hl.Name = "SelectionHighlight"
	hl.OutlineColor = BLUEPRINT
	hl.FillTransparency = 1
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Adornee = model
	hl.Parent = model
	previewHighlight = hl
	previewModel = model
	builtKey = tostring(tier) .. "|" .. tostring(option)
	hideReal()
	if not comparing then
		model.Parent = cam
	else
		restoreReal()
	end
end

-- The cutaway rewrites the modifier of wall mounted items as the camera turns, which would bring
-- the old, dirty model back over the preview, so hidden things are hidden again each frame.
local function keepHidden()
	if not active then
		return
	end
	if isItem and previewModel and previewModel.Parent ~= nil and not comparing then
		hideReal()
	end
	for inst in flawHidden do
		(inst :: any).LocalTransparencyModifier = 1
	end
end

-- Surfaces ------------------------------------------------------------------------------------

local function surfaceParts(id: string): ({ BasePart }, Vector3?)
	local c = ctx
	local out: { BasePart } = {}
	local normal: Vector3? = nil
	if not c then
		return out, nil
	end
	for _, d in c.roomModel:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("SurfaceId") == id then
			table.insert(out, d)
			local parent = d.Parent
			if normal == nil and parent then
				local nx, nz = parent:GetAttribute("NormalX"), parent:GetAttribute("NormalZ")
				if type(nx) == "number" and type(nz) == "number" then
					-- the wall model's normal points away from its room; the painter wants into the room
					normal = -Vector3.new(nx, 0, nz)
				end
			end
		end
	end
	-- the same order as the server, so the flaw mark lands on the same part
	table.sort(out, function(a: BasePart, b: BasePart): boolean
		return a.Name < b.Name
	end)
	return out, normal
end

-- Includes surfaces a wall edit created (the snapshot carries their start looks).
local function startOf(id: string): Types.StartSurface?
	return ZoneClient.startLook(id)
end

local function unhideFlaws()
	-- decals first: a ceiling stain's refresh below sets its decal and must have the last word
	for decal, prev in flawHidden do
		if decal:IsA("Decal") then
			decal.LocalTransparencyModifier = prev
		end
	end
	for part, prev in flawHidden do
		if part:IsA("BasePart") and part.Parent then
			-- Cutaway listens for this and reapplies the wall's current alpha over `prev`
			part:SetAttribute("PreviewHidden", nil)
			if CollectionService:HasTag(part, "Ceiling") then
				-- a ceiling stain follows the guard (shown in eye mode only), not the value from before
				CeilingGuard.refresh(part)
			else
				part.LocalTransparencyModifier = prev
			end
		end
	end
	flawHidden = {}
end

local function clearMarks()
	for _, follow in markFollows do
		follow:Disconnect()
	end
	markFollows = {}
	for _, holder in markHolders do
		holder:Destroy()
	end
	markHolders = {}
end

-- Shows one surface with `reno` on it. Only Color and Material change on the server's parts,
-- locally. With marks, the server's Flaw parts are hidden with LocalTransparencyModifier and the
-- preview's own marks live in a client-owned holder (a preview, not a plain repaint).
local function paintOne(id: string, reno: Types.Reno, marks: boolean)
	local s, start = findSurface(id), startOf(id)
	if not (s and start) then
		return
	end
	local look = Look.surface({
		id = s.id,
		kind = s.kind,
		cond = s.cond,
		flaw = s.flaw,
		reno = reno,
		color = start.color,
		material = start.material,
		materialId = start.materialId,
	})
	local parts, normal = surfaceParts(id)
	local color = Color3.fromHex(look.color)
	local material = (Enum.Material :: any)[Materials.partMaterial(look.material, look.materialId)]
		or Enum.Material.SmoothPlastic
	for _, part in parts do
		part.Color = color
		part.Material = material
		-- a ceiling texture (popcorn, knockdown) is a material variant
		part.MaterialVariant = Materials.variantName(look.materialId) or ""
	end
	if not marks then
		return
	end
	for _, part in parts do
		for _, child in part:GetChildren() do
			if child:IsA("BasePart") and child.Name == "Flaw" then
				child:SetAttribute("PreviewHidden", true)
				hideOne(child, flawHidden)
				for _, d in child:GetDescendants() do
					hideOne(d, flawHidden)
				end
			end
		end
	end
	local cam = workspace.CurrentCamera
	if parts[1] and cam then
		-- SurfacePainter builds the mark on a scratch copy, so no real part is touched
		local scratch = parts[1]:Clone()
		scratch:ClearAllChildren()
		SurfacePainter.apply({ scratch }, look, { normal = normal })
		local holder = Instance.new("Folder")
		holder.Name = "RenovateMarks"
		for _, child in scratch:GetChildren() do
			child.Parent = holder
		end
		scratch:Destroy()
		holder.Parent = cam
		table.insert(markHolders, holder)
		-- the marks are not children of the wall's Full, so copy its cutaway alpha each frame
		local full = parts[1]
		local function follow()
			for _, mark in holder:GetChildren() do
				if mark:IsA("BasePart") then
					mark.LocalTransparencyModifier = full.LocalTransparencyModifier
				end
			end
		end
		follow()
		table.insert(markFollows, RunService.RenderStepped:Connect(follow))
	end
end

-- Paints every previewed surface: "after" with the previewed tier and its marks, "before" as the
-- snapshot says, "settled" as the confirmed tier made it (what the server now has, even when the
-- snapshot saying so has not arrived yet) with no preview marks.
local function paintSurfaces(how: "after" | "before" | "settled")
	clearMarks()
	for _, id in targetIds do
		local s = findSurface(id)
		if s then
			local reno = if how == "before" then s.reno else Ladder.apply(s.reno, tier, option)
			paintOne(id, reno, how == "after")
		end
	end
	if how ~= "after" then
		unhideFlaws()
	end
end

-- Shared ---------------------------------------------------------------------------------------

local function showAfter()
	if isItem then
		if previewModel and previewModel.Parent == nil then
			local cam = workspace.CurrentCamera
			if cam then
				previewModel.Parent = cam
			end
		end
		hideReal()
	else
		paintSurfaces("after")
	end
end

local function showBefore()
	if isItem then
		if previewModel then
			previewModel.Parent = nil
		end
		restoreReal()
	else
		paintSurfaces("before")
	end
end

local function render(force: boolean?)
	if comparing then
		showBefore()
	elseif isItem then
		if force ~= true and previewModel and builtKey == tostring(tier) .. "|" .. tostring(option) then
			showAfter()
		else
			buildItemPreview()
		end
	else
		showAfter()
	end
end

-- Puts every local change back. Safe to call twice. settled: the confirm succeeded, so surfaces keep
-- the confirmed look instead of the snapshot's (which may still be the old one; the server's reply
-- and its snapshot are not ordered).
local function restore(settled: boolean?)
	if not active then
		return
	end
	active = false
	session += 1
	pending = false
	comparing = false
	if isItem then
		destroyPreviewModel()
		restoreReal()
	else
		paintSurfaces(if settled == true then "settled" else "before")
	end
end

-- Ends the preview. "selected" hands the HUD back to the selected mode, "idle" drops the target
-- too, "quiet" leaves the next mode to the caller.
local function finish(how: "selected" | "idle" | "quiet", settled: boolean?)
	local c = ctx
	restore(settled)
	if not c then
		return
	end
	if how == "idle" then
		c.selection.clear()
		c.hud:setMode("idle")
	elseif how == "selected" then
		c.hud:setMode("selected")
	end
end

local function deltaFor(): number
	return LadderModel.optionCostMany(targetIds, snapshot, ZoneClient.get(), tier, option) or 0
end

local function begin(id: string, ids: { string }, p: UiStore.Preview)
	if active then
		restore()
	end
	targetId, targetIds = id, table.clone(ids)
	if not allExist() then
		return
	end
	active = true
	session += 1
	tier, option = p.tier, p.option
	isItem = findPlacement(id) ~= nil
	pending, comparing = false, false
	render()
end

local function onStore(state: UiStore.UiState)
	if state.mode ~= "previewing" then
		-- selected, idle, placing or locked: no preview may stay up
		if active then
			restore()
		end
		return
	end
	local p, id = state.preview, state.target
	if not (p and id) then
		return
	end
	local ids = state.targets or { id }
	if not active or id ~= targetId or not sameList(ids, targetIds) then
		begin(id, ids, p)
	elseif p.tier ~= tier or p.option ~= option then
		tier, option = p.tier, p.option
		render()
	end
end

local function confirm()
	local c = ctx
	if not (c and active) or pending then
		return
	end
	pending = true
	local mine = session
	local id, t, o = targetId, tier, option
	local ids = table.clone(targetIds)
	local seq0 = snapSeq
	task.spawn(function()
		local ok, result = pcall(function(): Types.Result
			if #ids > 1 then
				return c.remotes.RenovateMany:InvokeServer(ids, t, o)
			end
			return c.remotes.Renovate:InvokeServer(id, t, o)
		end)
		if session ~= mine or not active then
			return
		end
		pending = false
		if ok and type(result) == "table" and result.ok then
			Haptics.confirm()
			if snapSeq ~= seq0 then
				-- the new snapshot already arrived: paint the server's own look, not our choice
				finish("selected")
			else
				awaitingSnapshot = ids
				finish("selected", true)
			end
		else
			c.hud:shake("confirm")
		end
	end)
end

-- The cancel button, Esc and Backspace: ignored while a confirm is in flight, so its reply decides.
-- Cancelling also disarms the tier (decision F8).
local function cancel()
	if not active or pending then
		return
	end
	UiStore.set({ armed = Store.CLEAR })
	finish("selected")
end

-- Public ---------------------------------------------------------------------------------------

function RenovateController.isPreviewing(): boolean
	return active
end

-- Cancel from outside the HUD (right click): same as the X button.
function RenovateController.cancelPreview()
	cancel()
end

-- Restores the preview and returns to the selected mode even with a confirm in flight (undo,
-- redo, a tap); the late reply is dropped because restore bumps the session.
function RenovateController.forceRestore()
	if active then
		pending = false
		finish("selected")
	end
end

-- Restores the preview and leaves the mode to the caller (catalog pick, locked).
function RenovateController.endQuiet()
	finish("quiet")
end

-- A new snapshot: rebuild the preview from the new state while the target exists, else end it
-- and deselect. A locked snapshot ends everything (Main sets mode locked).
function RenovateController.setSnapshot(s: Types.Snapshot)
	snapshot = s
	snapSeq += 1
	if #awaitingSnapshot > 0 then
		-- the confirmed ids take the server's own look (hardwood is stored as found_oak, not the
		-- option the player picked)
		local ids = awaitingSnapshot
		awaitingSnapshot = {}
		if not active then
			for _, sid in ids do
				local surf = findSurface(sid)
				if surf then
					paintOne(sid, surf.reno, false)
				end
			end
		end
	end
	if not active then
		return
	end
	if s.locked then
		finish("quiet")
		return
	end
	if not allExist() then
		finish("idle")
		return
	end
	-- the server just rebuilt or repainted the target; show the preview over the new state
	render(true)
	local delta = deltaFor()
	local cur = UiStore.get().preview
	if cur and cur.delta ~= delta then
		UiStore.set({ preview = { tier = tier, option = option, delta = delta } })
	end
end

function RenovateController.stop()
	RunService:UnbindFromRenderStep(HIDE_STEP)
	finish("quiet")
	for _, d in conns do
		d()
	end
	conns = {}
	for _, r in rconns do
		r:Disconnect()
	end
	rconns = {}
	InputActions.unbind("preview_cancel")
	InputActions.unbind("preview_confirm")
	ctx = nil
end

function RenovateController.start(context: Context)
	RenovateController.stop()
	ctx = context
	local hud = context.hud
	table.insert(conns, hud.onConfirm.connect(confirm))
	table.insert(conns, hud.onCancel.connect(cancel))
	RunService:BindToRenderStep(HIDE_STEP, Enum.RenderPriority.Last.Value + 1, keepHidden)
	table.insert(
		conns,
		hud.onCompare.connect(function(down: boolean)
			if not active then
				return
			end
			comparing = down
			render()
		end)
	)
	table.insert(conns, UiStore.subscribe(onStore))
	-- the server rebuilds an item's model when its reno changes; swap the hidden target again
	table.insert(
		rconns,
		context.furniture.ChildAdded:Connect(function(child: Instance)
			if active and isItem and child.Name == targetId then
				render(true)
			end
		end)
	)
	InputActions.bindKey("preview_cancel", { Enum.KeyCode.Escape, Enum.KeyCode.Backspace }, cancel)
	InputActions.bindKey("preview_confirm", { Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter }, confirm)
end

return RenovateController
