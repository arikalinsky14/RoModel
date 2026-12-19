--!strict
-- The one client UI state instance. Main.client feeds it; React panels read it through useUi.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Store = require(ReplicatedStorage.Shared.ui.Store)
local NoticeModel = require(ReplicatedStorage.Shared.ui.NoticeModel)
local InfoRows = require(ReplicatedStorage.Shared.ui.InfoRows)
local WallModel = require(ReplicatedStorage.Shared.ui.WallModel)
local Types = require(ReplicatedStorage.Shared.Types)

-- "wall" is the wall tool with nothing drawn (tool or a selected wall), "drawing" a ghost run or doorway
export type Mode = "idle" | "placing" | "selected" | "previewing" | "wall" | "drawing" | "locked"
export type Preview = { tier: Types.Tier, option: string?, delta: number }
export type UiState = {
	snapshot: Types.Snapshot,
	mode: Mode,
	target: string?,
	-- every selected surface when more than one is selected (target is the first); nil for a single
	-- selection and for items, which stay single select
	targets: { string }?,
	preview: Preview?,
	-- the belt tier that stays picked between targets (decision F8); nil when disarmed
	armed: Types.Tier?,
	ghostCost: number?,
	endsAt: number?,
	drawerOpen: boolean, -- the Hud's catalog drawer
	info: InfoRows.Info?,
	-- the wall tool's belt (mode, and the buttons of a selected wall); nil while the tool is off
	wall: WallModel.Model?,
	-- the structural actions (remove, cut door, move) of the wall face selected in idle mode, shown in
	-- the selection belt beside the surface tiers; nil when the selection is not an editable wall
	wallActions: WallModel.Model?,
	-- the public round state (phase, brief, house count); nil until the server has answered
	round: Types.RoundPublic?,
	-- surprise notices waiting to show; the first one is on screen
	notices: { NoticeModel.Notice },
}

local initial: UiState = {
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
		walls = { removed = {}, added = {}, doors = {}, closed = {} },
	},
	mode = "idle",
	drawerOpen = false,
	notices = {},
}

local UiStore: Store.Store<UiState> = Store.new(initial)

return UiStore
