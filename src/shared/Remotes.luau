--!strict
-- Remote instances live in ReplicatedStorage.Remotes. The server creates them once.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Remotes = {
	Place: RemoteFunction,
	Move: RemoteFunction,
	Remove: RemoteFunction,
	Undo: RemoteFunction,
	Redo: RemoteFunction,
	PlotAssigned: RemoteEvent,
	PlacementsChanged: RemoteEvent,
}

local FOLDER_NAME = "Remotes"
local WAIT_SECONDS = 10

local FUNCTIONS = { "Place", "Move", "Remove", "Undo", "Redo" }
local EVENTS = { "PlotAssigned", "PlacementsChanged" }

local Remotes = {}

local function collect(folder: Instance): Remotes
	local out: any = {}
	for _, name in FUNCTIONS do
		out[name] = folder:WaitForChild(name, WAIT_SECONDS)
	end
	for _, name in EVENTS do
		out[name] = folder:WaitForChild(name, WAIT_SECONDS)
	end
	return out :: Remotes
end

function Remotes.setupServer(): Remotes
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	local f = folder :: Instance
	for _, name in FUNCTIONS do
		if not f:FindFirstChild(name) then
			local r = Instance.new("RemoteFunction")
			r.Name = name
			r.Parent = f
		end
	end
	for _, name in EVENTS do
		if not f:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = f
		end
	end
	return collect(f)
end

function Remotes.get(): Remotes
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, WAIT_SECONDS)
	if not folder then
		error(
			string.format(
				"Remotes folder not found in ReplicatedStorage after %d seconds; did the server call Remotes.setupServer?",
				WAIT_SECONDS
			),
			2
		)
	end
	for _, name in FUNCTIONS do
		if not folder:WaitForChild(name, WAIT_SECONDS) then
			error(string.format("Remote %s missing from Remotes folder after %d seconds", name, WAIT_SECONDS), 2)
		end
	end
	for _, name in EVENTS do
		if not folder:WaitForChild(name, WAIT_SECONDS) then
			error(string.format("Remote %s missing from Remotes folder after %d seconds", name, WAIT_SECONDS), 2)
		end
	end
	return collect(folder)
end

return Remotes
