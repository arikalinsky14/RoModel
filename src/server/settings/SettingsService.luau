--!strict
-- Per-player settings (decision F4). The theme is saved in DataStore PlayerSettings_v1 and
-- mirrored to the player attribute "Theme". Order on join: Theme = "dark" at once, then load,
-- then SettingsLoaded = true (also true when the load fails or DataStore is unavailable).
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RateLimit = require(Shared.net.RateLimit)
local Remotes = require(Shared.Remotes)
local SettingsArgs = require(Shared.ui.SettingsArgs)

local STORE_NAME = "PlayerSettings_v1"
local SAVE_DEBOUNCE = 5 -- seconds
local LIMIT_COUNT = 4
local LIMIT_WINDOW = 10 -- seconds

local SettingsService = {}

local started = false
local store: DataStore? = nil
local themes: { [Player]: SettingsArgs.Theme } = {}
local dirty: { [Player]: boolean } = {}
local saveQueued: { [Player]: boolean } = {}
local limiter = RateLimit.new(LIMIT_COUNT, LIMIT_COUNT / LIMIT_WINDOW, os.clock)

local function keyFor(player: Player): string
	return "u" .. tostring(player.UserId)
end

local function getStore(): DataStore?
	if store then
		return store
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	end
	return store
end

local function save(player: Player, theme: SettingsArgs.Theme)
	local ds = getStore()
	if not ds then
		return
	end
	local ok, err = pcall(function()
		ds:SetAsync(keyFor(player), { theme = theme })
	end)
	if not ok then
		-- Studio without API access lands here; keep quiet there
		warn("SettingsService: save failed: " .. tostring(err))
	end
end

local function flush(player: Player)
	if not dirty[player] then
		return
	end
	local theme = themes[player]
	dirty[player] = nil
	if theme then
		save(player, theme)
	end
end

local function queueSave(player: Player)
	dirty[player] = true
	if saveQueued[player] then
		return
	end
	saveQueued[player] = true
	task.delay(SAVE_DEBOUNCE, function()
		saveQueued[player] = nil
		if player.Parent ~= nil then
			flush(player)
		end
	end)
end

local function load(player: Player): SettingsArgs.Theme
	local ds = getStore()
	if not ds then
		return "dark"
	end
	local ok, value = pcall(function()
		return ds:GetAsync(keyFor(player))
	end)
	if not ok then
		warn("SettingsService: load failed: " .. tostring(value))
		return "dark"
	end
	return SettingsArgs.themeFromSaved(value)
end

local function onAdded(player: Player)
	if themes[player] ~= nil then
		return
	end
	themes[player] = "dark"
	player:SetAttribute("Theme", "dark")
	task.spawn(function()
		local loaded = load(player)
		-- a change made while loading wins over the stored value
		if player.Parent ~= nil and not dirty[player] then
			themes[player] = loaded
			player:SetAttribute("Theme", loaded)
		end
		player:SetAttribute("SettingsLoaded", true)
	end)
end

local function onRemoving(player: Player)
	flush(player)
	themes[player] = nil
	dirty[player] = nil
	saveQueued[player] = nil
	limiter:forget(player)
end

function SettingsService.start(remotes: Remotes.Remotes)
	if started then
		return
	end
	started = true
	remotes.SetTheme.OnServerEvent:Connect(function(player: Player, value: any)
		local theme = SettingsArgs.parseTheme(value)
		if theme == nil or themes[player] == nil then
			return
		end
		if not limiter:take(player) then
			return
		end
		if themes[player] == theme then
			return
		end
		themes[player] = theme
		player:SetAttribute("Theme", theme)
		queueSave(player)
	end)
	Players.PlayerAdded:Connect(onAdded)
	Players.PlayerRemoving:Connect(onRemoving)
	for _, player in Players:GetPlayers() do
		onAdded(player)
	end
	game:BindToClose(function()
		for player in dirty do
			flush(player)
		end
	end)
end

return SettingsService
