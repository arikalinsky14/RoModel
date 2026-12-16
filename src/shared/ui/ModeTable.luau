--!strict
-- The HUD mode transition table of phase 2 (plan, "HUD modes and transitions") as pure data, so
-- the client entry and the controllers agree and a spec can pin every row.

export type Mode = "idle" | "placing" | "selected" | "previewing" | "locked"
export type Event =
	"catalogPick"
	| "tapTarget" -- an item, wall, stub, or a floor with nothing selected
	| "tapEmptyFloor"
	| "tapUnlockedTier"
	| "tapLockedTier"
	| "move"
	| "replace"
	| "removeOk"
	| "changeOption" -- another tier or option while previewing
	| "confirmOk"
	| "confirmRefused"
	| "cancel" -- cancel button, Esc, undo or redo
	| "placeEnd" -- placing confirm ok, cancel, Esc
	| "replaceOk"
	| "lockedSnapshot"

local ModeTable = {}

local ROWS: { [string]: { [string]: Mode } } = {
	idle = { catalogPick = "placing", tapTarget = "selected" },
	selected = {
		tapTarget = "selected",
		tapEmptyFloor = "idle",
		tapUnlockedTier = "previewing",
		tapLockedTier = "selected",
		move = "placing",
		replace = "placing",
		removeOk = "idle",
		catalogPick = "placing",
	},
	previewing = {
		changeOption = "previewing",
		tapUnlockedTier = "previewing",
		confirmOk = "selected",
		confirmRefused = "previewing",
		cancel = "selected",
		tapTarget = "selected",
		tapEmptyFloor = "selected",
		catalogPick = "placing",
	},
	placing = { placeEnd = "idle", replaceOk = "selected" },
}

-- The mode after `event`, or nil when the table has no such row (the event is ignored). A locked
-- snapshot wins from every mode; nothing leaves locked except a snapshot that unlocks it.
function ModeTable.next(from: Mode, event: Event): Mode?
	if event == "lockedSnapshot" then
		return "locked"
	end
	local row = ROWS[from]
	return if row then row[event] else nil
end

-- True when leaving `from` on `event` must restore a live preview first.
function ModeTable.restoresPreview(from: Mode, event: Event): boolean
	if from ~= "previewing" then
		return false
	end
	local to = ModeTable.next(from, event)
	return to ~= nil and to ~= "previewing" or event == "lockedSnapshot"
end

return ModeTable
