--!strict
-- Tap a placed item to select it, then move or remove it. The client input router offers every
-- gesture here after the placement controller. The server re-checks Remove.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gestures = require(ReplicatedStorage.Shared.input.Gestures)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local PlaceMath = require(ReplicatedStorage.Shared.placement.PlaceMath)
local Recipe = require(ReplicatedStorage.Shared.furniture.Recipe)
local Hud = require("../ui/Hud")

export type PlacementApi = {
	beginMove: (id: string) -> (),
	isActive: () -> boolean,
}

export type Context = {
	hud: Hud.Hud,
	remotes: Remotes.Remotes,
	furniture: Folder,
	room: Types.ZoneDef,
	placement: PlacementApi,
}

local BLUEPRINT = Color3.fromHex("#2F5D8C")
local RAY_LENGTH = 2000

local SelectionController = {}

local ctx: Context? = nil
local conns: { () -> () } = {}
local selectedId: string? = nil
local highlight: Highlight? = nil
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
}

-- Drops the selection. setIdle is false when another controller owns the HUD mode now.
local function deselect(setIdle: boolean)
	if highlight then
		highlight:Destroy()
		highlight = nil
	end
	local had = selectedId ~= nil
	selectedId = nil
	local c = ctx
	if c and had and setIdle then
		c.hud:setMode("idle")
	end
end

local function exists(id: string): boolean
	for _, p in snapshot.placements do
		if p.id == id then
			return true
		end
	end
	return false
end

function SelectionController.select(id: string?)
	local c = ctx
	if not c then
		return
	end
	if id == nil then
		deselect(true)
		return
	end
	if id == selectedId then
		return
	end
	local model = c.furniture:FindFirstChild(id)
	if not (model and model:IsA("Model")) then
		return
	end
	deselect(false)
	local hl = Instance.new("Highlight")
	hl.Name = "SelectionHighlight"
	hl.OutlineColor = BLUEPRINT
	hl.FillTransparency = 1
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Adornee = model
	hl.Parent = model
	highlight = hl
	selectedId = id
	c.hud:setMode("selected")
end

-- Drops the selection without touching the HUD mode (the caller is about to change it).
function SelectionController.clear()
	deselect(false)
end

function SelectionController.selected(): string?
	return selectedId
end

local function pick(x: number, y: number): string?
	local c, cam = ctx, workspace.CurrentCamera
	if not (c and cam) then
		return nil
	end
	local ray = cam:ScreenPointToRay(x, y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { c.furniture }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * RAY_LENGTH, params)
	if not hit then
		return nil
	end
	local node: Instance? = hit.Instance
	while node and node.Parent ~= c.furniture do
		node = node.Parent
	end
	if node and node:IsA("Model") then
		return node.Name
	end
	return nil
end

function SelectionController.handleGesture(e: Gestures.Event): boolean
	local c = ctx
	if not c or e.type ~= "tap" or c.placement.isActive() then
		return false
	end
	local id = pick(e.x, e.y)
	if id then
		SelectionController.select(id)
		return true
	end
	if selectedId ~= nil then
		deselect(true)
		return true
	end
	return false
end

function SelectionController.setSnapshot(s: Types.Snapshot)
	snapshot = s
	local id = selectedId
	if id and not exists(id) then
		local c = ctx
		deselect(not (c and c.placement.isActive()))
	end
end

local function onMove()
	local c, id = ctx, selectedId
	if not (c and id) then
		return
	end
	c.placement.beginMove(id)
	-- Placement owns the HUD mode once a session started; otherwise fall back to idle.
	deselect(not c.placement.isActive())
end

local function onRemove()
	local c, id = ctx, selectedId
	if not (c and id) then
		return
	end
	task.spawn(function()
		local ok, result = pcall(function(): Types.Result
			return c.remotes.Remove:InvokeServer(id)
		end)
		if ok and type(result) == "table" and result.ok then
			return
		end
		if ctx == c and selectedId == nil and not c.placement.isActive() and exists(id) then
			SelectionController.select(id)
		end
	end)
	deselect(true)
end

local function onRotate()
	local c, id = ctx, selectedId
	if not (c and id) or c.placement.isActive() then
		return
	end
	for _, p in snapshot.placements do
		if p.id == id then
			task.spawn(function()
				local ok, err = pcall(function()
					-- a rotate clears the wall snap and may step the item off the wall to fit
					local turned = PlaceMath.rotateOffWall(c.room, Recipe.footprintOf, snapshot.placements, p)
					if not turned then
						return nil -- no shake effect exists yet; the item stays put
					end
					return c.remotes.Move:InvokeServer(id, turned.cellX, turned.cellZ, turned.rot, nil)
				end)
				if not ok then
					warn("SelectionController: rotate failed: " .. tostring(err))
				end
			end)
			return
		end
	end
end

function SelectionController.stop()
	for _, d in conns do
		d()
	end
	conns = {}
	deselect(false)
	ctx = nil
	snapshot = {
		placements = {},
		surfaces = {},
		canUndo = false,
		canRedo = false,
		spent = 0,
		budget = 0,
		fixes = {},
		revealed = {},
		locked = false,
	}
end

function SelectionController.start(context: Context)
	SelectionController.stop()
	ctx = context
	table.insert(conns, context.hud.onMove.connect(onMove))
	table.insert(conns, context.hud.onRemove.connect(onRemove))
	table.insert(conns, context.hud.onRotate.connect(onRotate))
end

return SelectionController
