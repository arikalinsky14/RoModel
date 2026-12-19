--!strict
-- Remote instances live in ReplicatedStorage.Remotes. The server creates them once.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Remotes = {
	Place: RemoteFunction,
	Move: RemoteFunction,
	Renovate: RemoteFunction,
	RenovateMany: RemoteFunction,
	Replace: RemoteFunction,
	Remove: RemoteFunction,
	Undo: RemoteFunction,
	Redo: RemoteFunction,
	EditWall: RemoteFunction,
	PlotAssigned: RemoteEvent,
	PlacementsChanged: RemoteEvent,
	SetTheme: RemoteEvent,
	RoundState: RemoteEvent,
	GetRound: RemoteFunction,
	Vote: RemoteFunction,
	Debug: RemoteFunction,
}

local FOLDER_NAME = "Remotes"
local WAIT_SECONDS = 10

local FUNCTIONS = {
	"Place",
	"Move",
	"Renovate",
	"RenovateMany",
	"Replace",
	"Remove",
	"Undo",
	"Redo",
	"EditWall",
	"GetRound",
	"Vote",
	"Debug",
}
local EVENTS = { "PlotAssigned", "PlacementsChanged", "SetTheme", "RoundState" }

-- Place(itemId, swatch, cellX, cellZ, rot, wall: string?, face: string?, surface: string?, topSwatch: number?) -> Result
--   topSwatch is an index into the item's topSwatches (items that have them only); default 1
--   wall is a run id plus face "a" or "b" (interior wall mounts) or an exterior wall id with face nil
-- Move(id, cellX, cellZ, rot, wall: string?, face: string?, surface: string?) -> Result
--   surface is the id of the item a decor piece sits on; nil for everything else
-- Renovate(targetId: string, tier: Types.Tier, option: string?) -> Result
-- RenovateMany(targets: {string}, tier: Types.Tier, option: string?) -> Result
--   1 to 32 distinct target ids, one tier and option; all or nothing, one undo step, one Renovate token
-- SetTheme(theme: "dark" | "light") client to server, event
-- RoundState(state: Types.RoundPublic) server to all clients, event
-- GetRound() -> Types.RoundPublic? (nil when rate limited; retry)
-- Vote(slot: number, stars: number) -> Result
-- EditWall(action: "remove" | "add" | "door" | "close" | "move", ...args) -> Result
--   remove(runId) | add(ax, az, bx, bz) | door(runId, at) | close(doorId) | move(runId, ax, az, bx, bz)
--   at = cell offset from the run's a end to the door's first cell; width is fixed server side
--   (6 cells = 0.9 metres). Run endpoints: a <= b on the varying axis (server normalises added runs).
--   Clients pass exactly the action's arguments and nothing more: the server counts trailing
--   arguments (select("#")) and refuses an extra one, even a nil, as bad_args.
-- Undo() and Redo(): a step that holds a wall edit draws from the EditWall rate limit (2 per second,
--   burst 5), the rest from the normal one.
-- Debug(action: string, arg: any) -> Result  (alpha debug menu, docs/debug-menu.md)
--   skip | addTime(seconds 10..600) | setRenovate(seconds 10..900) | fast(boolean) | clear. Refused with
--   "forbidden" unless DebugAccess allows the player; rate limited to 2 per second.
-- Replace(oldId, itemId, swatch, cellX, cellZ, rot, wall: string?, face: string?, surface: string?, topSwatch: number?)
--   -> Result

local Remotes = {}

local function expect(inst: Instance, class: string, name: string)
	if not inst:IsA(class) then
		error(string.format("Remotes: %s must be a %s but is a %s", name, class, inst.ClassName), 3)
	end
end

local function collect(wait: (string) -> Instance?): Remotes
	local out: any = {}
	for _, spec in { { FUNCTIONS, "RemoteFunction" }, { EVENTS, "RemoteEvent" } } do
		for _, name in spec[1] :: { string } do
			local inst = wait(name)
			if not inst then
				error(string.format("Remotes: %s missing from the Remotes folder", name), 2)
			end
			expect(inst, spec[2] :: string, name)
			out[name] = inst
		end
	end
	return out :: Remotes
end

function Remotes.setupServer(): Remotes
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	local folder: Instance
	if existing then
		expect(existing, "Folder", FOLDER_NAME)
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	for _, spec in { { FUNCTIONS, "RemoteFunction" }, { EVENTS, "RemoteEvent" } } do
		for _, name in spec[1] :: { string } do
			if not folder:FindFirstChild(name) then
				local r = Instance.new(spec[2] :: string)
				r.Name = name
				r.Parent = folder
			end
		end
	end
	return collect(function(name)
		return folder:FindFirstChild(name)
	end)
end

function Remotes.get(): Remotes
	local deadline = os.clock() + WAIT_SECONDS
	local function remaining(): number
		return math.max(0, deadline - os.clock())
	end
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, remaining())
	if not folder then
		error(
			string.format(
				"Remotes folder not found in ReplicatedStorage after %d seconds; did the server call Remotes.setupServer?",
				WAIT_SECONDS
			),
			2
		)
	end
	expect(folder, "Folder", FOLDER_NAME)
	return collect(function(name)
		return folder:WaitForChild(name, remaining())
	end)
end

return Remotes
