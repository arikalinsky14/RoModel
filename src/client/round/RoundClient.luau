--!strict
-- Follows the public round state (decision 16). The RoundState push is the source of truth;
-- GetRound is asked once at start for a late joiner and retried while the server rate limits it
-- (it answers nil). A push that lands first wins over a slower GetRound answer. The state is
-- mirrored into UiStore as `round`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local UiStore = require("../ui/UiStore")
local ZoneClient = require("./ZoneClient")

local RETRY_SECONDS = 1
local MAX_TRIES = 8
local PHASES: { [string]: boolean } = { lobby = true, brief = true, renovate = true, showcase = true, results = true }

local RoundClient = {}

local current: Types.RoundPublic? = nil
local listeners: { [number]: (Types.RoundPublic) -> () } = {}
local nextId = 0
local started = false
local gotPush = false

local function valid(s: any): boolean
	return type(s) == "table" and type(s.round) == "number" and type(s.phase) == "string" and PHASES[s.phase] == true
end

local function apply(s: Types.RoundPublic)
	current = s
	if s.brief ~= nil then
		ZoneClient.apply(s.brief.zone) -- before the store push, so panels read the new zone
	end
	UiStore.set({ round = s })
	for _, fn in table.clone(listeners) do
		local ok, err = pcall(fn, s)
		if not ok then
			warn("RoundClient listener failed: " .. tostring(err))
		end
	end
end

function RoundClient.start(remotes: Remotes.Remotes)
	if started then
		return
	end
	started = true
	remotes.RoundState.OnClientEvent:Connect(function(s: any)
		if valid(s) then
			gotPush = true
			apply(s :: Types.RoundPublic)
		end
	end)
	task.spawn(function()
		for _ = 1, MAX_TRIES do
			if gotPush then
				return
			end
			local ok, res = pcall(function()
				return remotes.GetRound:InvokeServer()
			end)
			if ok and valid(res) then
				if not gotPush then
					apply(res :: Types.RoundPublic)
				end
				return
			end
			task.wait(RETRY_SECONDS)
		end
		warn("RoundClient: no round state from the server")
	end)
end

function RoundClient.state(): Types.RoundPublic?
	return current
end

function RoundClient.phase(): Types.RoundPhase?
	local s = current
	return if s then s.phase else nil
end

-- fn(state) runs after every state change. Returns a function that disconnects it.
function RoundClient.onChanged(fn: (Types.RoundPublic) -> ()): () -> ()
	nextId += 1
	local id = nextId
	listeners[id] = fn
	return function()
		listeners[id] = nil
	end
end

return RoundClient
