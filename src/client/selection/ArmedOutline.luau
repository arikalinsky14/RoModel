--!strict
-- While a belt tier is armed (decision F8), every target it fits wears a thin accent outline:
-- items in the furniture folder and the walls and floors of this zone. Refreshed when the armed
-- tier, snapshot, mode or target changes and when a rebuilt item model arrives. Highlights are
-- client-only and capped, so a busy house stays cheap on a phone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local LadderModel = require(ReplicatedStorage.Shared.ui.LadderModel)
local Scope = require(ReplicatedStorage.Shared.zones.Scope)
local Theme = require("../ui/Theme")
local UiStore = require("../ui/UiStore")

export type Context = {
	furniture: Folder,
	roomModel: Instance,
	-- the live zone view; targets outside its scope rooms are never outlined (nil: no filtering)
	zone: (() -> Types.ZoneDef)?,
}

local MAX_OUTLINES = 24
local FILL_TRANSPARENCY = 0.88

local ArmedOutline = {}

local ctx: Context? = nil
local unsub: (() -> ())? = nil
local childConn: RBXScriptConnection? = nil
local highlights: { Highlight } = {}
local lastKey = ""
local queued = false

local function clear()
	for _, h in highlights do
		h:Destroy()
	end
	highlights = {}
end

-- The Wall_ model or floor part carrying this SurfaceId (same lookup as the selection highlight).
local function findSurface(c: Context, id: string): Instance?
	for _, d in c.roomModel:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("SurfaceId") == id then
			if string.sub(id, 1, 5) == "wall_" and d.Parent and d.Parent:IsA("Model") then
				return d.Parent
			end
			return d
		end
	end
	return nil
end

local function rebuild()
	local c = ctx
	clear()
	if not c then
		return
	end
	local state = UiStore.get()
	local tier = state.armed
	if tier == nil or (state.mode ~= "selected" and state.mode ~= "previewing") then
		return
	end
	local zone = if c.zone then c.zone() else nil
	local scoped = zone ~= nil and zone.scopeRooms ~= nil
	local itemById: { [string]: Types.Placement } = {}
	for _, p in state.snapshot.placements do
		itemById[p.id] = p
	end
	for _, id in LadderModel.fitting(state.snapshot, tier) do
		if scoped and zone ~= nil then
			local item = itemById[id]
			local inScope = if item ~= nil then Scope.hasItem(zone, item) else Scope.hasSurface(zone, id)
			if not inScope then
				continue
			end
		end
		if #highlights >= MAX_OUTLINES then
			break
		end
		-- the selected target already wears the selection outline
		if id == state.target then
			continue
		end
		local adornee: Instance? = c.furniture:FindFirstChild(id)
		if adornee == nil or not adornee:IsA("Model") then
			adornee = findSurface(c, id)
		end
		if adornee ~= nil then
			local hl = Instance.new("Highlight")
			hl.Name = "ArmedHighlight"
			hl.OutlineColor = Theme.world.outline
			hl.OutlineTransparency = 0
			hl.FillColor = Theme.world.outline
			hl.FillTransparency = FILL_TRANSPARENCY
			hl.DepthMode = Enum.HighlightDepthMode.Occluded
			hl.Adornee = adornee
			hl.Parent = adornee
			table.insert(highlights, hl)
		end
	end
end

local function key(state: UiStore.UiState): string
	if state.armed == nil then
		return ""
	end
	return table.concat({ state.armed, state.mode, state.target or "", tostring(state.snapshot) }, "|")
end

-- Several store writes land in one frame (mode, preview, target); rebuild once.
local function schedule()
	if queued then
		return
	end
	queued = true
	task.defer(function()
		queued = false
		rebuild()
	end)
end

function ArmedOutline.stop()
	if unsub then
		unsub()
		unsub = nil
	end
	if childConn then
		childConn:Disconnect()
		childConn = nil
	end
	clear()
	ctx = nil
	lastKey = ""
end

function ArmedOutline.start(context: Context)
	ArmedOutline.stop()
	ctx = context
	unsub = UiStore.subscribe(function(state: UiStore.UiState)
		local k = key(state)
		if k == lastKey then
			return
		end
		lastKey = k
		schedule()
	end)
	-- the server rebuilds an item's model when its reno changes; outline the new one
	childConn = context.furniture.ChildAdded:Connect(function()
		if UiStore.get().armed ~= nil then
			schedule()
		end
	end)
end

return ArmedOutline
