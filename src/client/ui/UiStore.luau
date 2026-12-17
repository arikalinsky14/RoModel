--!strict
-- The one client UI state instance. Main.client feeds it; React panels read it through useUi.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Store = require(ReplicatedStorage.Shared.ui.Store)
local InfoRows = require(ReplicatedStorage.Shared.ui.InfoRows)
local Types = require(ReplicatedStorage.Shared.Types)

export type Mode = "idle" | "placing" | "selected" | "previewing" | "locked"
export type Preview = { tier: Types.Tier, option: string?, delta: number }
export type UiState = {
	snapshot: Types.Snapshot,
	mode: Mode,
	target: string?,
	preview: Preview?,
	ghostCost: number?,
	endsAt: number?,
	drawerOpen: boolean, -- the Hud's catalog drawer
	info: InfoRows.Info?,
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
	},
	mode = "idle",
	drawerOpen = false,
}

local UiStore: Store.Store<UiState> = Store.new(initial)

return UiStore
