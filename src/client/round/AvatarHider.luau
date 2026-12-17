--!strict
-- Hides every other player's character on this client outside the renovate phase, so the
-- showcase never shows who owns which house (characters stand beside their own plots, and bots
-- have none). Parts and accessories go through LocalTransparencyModifier, face decals through
-- their own Transparency (both local to this client), and the overhead name and health display
-- is switched off. Characters that spawn or respawn while hidden are caught as they appear.
local Players = game:GetService("Players")

local AvatarHider = {}

local localPlayer = Players.LocalPlayer
local hidden = false
-- original values to restore, keyed by instance (weak so destroyed characters drop out)
local savedDecals: { [Decal]: number } = setmetatable({}, { __mode = "k" }) :: any
local savedDisplay: { [Humanoid]: Enum.HumanoidDisplayDistanceType } = setmetatable({}, { __mode = "k" }) :: any
local watched: { [Model]: { RBXScriptConnection } } = {}
local playerConns: { [Player]: RBXScriptConnection } = {}
local playerAdded: RBXScriptConnection? = nil
local playerRemoving: RBXScriptConnection? = nil

local function hide(inst: Instance)
	if inst:IsA("BasePart") then
		inst.LocalTransparencyModifier = 1
	elseif inst:IsA("Decal") then
		if savedDecals[inst] == nil then
			savedDecals[inst] = inst.Transparency
		end
		inst.Transparency = 1
	elseif inst:IsA("Humanoid") then
		if savedDisplay[inst] == nil then
			savedDisplay[inst] = inst.DisplayDistanceType
		end
		inst.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
end

local function show(inst: Instance)
	if inst:IsA("BasePart") then
		inst.LocalTransparencyModifier = 0
	elseif inst:IsA("Decal") then
		local original = savedDecals[inst]
		if original ~= nil then
			inst.Transparency = original
			savedDecals[inst] = nil
		end
	elseif inst:IsA("Humanoid") then
		local original = savedDisplay[inst]
		if original ~= nil then
			inst.DisplayDistanceType = original
			savedDisplay[inst] = nil
		end
	end
end

local function unwatch(character: Model)
	local conns = watched[character]
	if conns then
		for _, c in conns do
			c:Disconnect()
		end
		watched[character] = nil
	end
end

local function watch(character: Model)
	if watched[character] then
		return
	end
	for _, d in character:GetDescendants() do
		hide(d)
	end
	watched[character] = {
		character.DescendantAdded:Connect(hide),
		character.AncestryChanged:Connect(function()
			if character.Parent == nil then
				unwatch(character)
			end
		end),
	}
end

local function track(player: Player)
	if player == localPlayer or playerConns[player] then
		return
	end
	playerConns[player] = player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
end

local function untrack(player: Player)
	local conn = playerConns[player]
	if conn then
		conn:Disconnect()
		playerConns[player] = nil
	end
end

-- true hides every other character, false restores them. Safe to call repeatedly.
function AvatarHider.setHidden(value: boolean)
	if value == hidden then
		return
	end
	hidden = value
	if value then
		for _, player in Players:GetPlayers() do
			track(player)
		end
		playerAdded = Players.PlayerAdded:Connect(track)
		playerRemoving = Players.PlayerRemoving:Connect(function(player: Player)
			untrack(player)
			if player.Character then
				unwatch(player.Character)
			end
		end)
		return
	end
	if playerAdded then
		playerAdded:Disconnect()
		playerAdded = nil
	end
	if playerRemoving then
		playerRemoving:Disconnect()
		playerRemoving = nil
	end
	for player in playerConns do
		untrack(player)
	end
	for character in watched do
		for _, d in character:GetDescendants() do
			show(d)
		end
		unwatch(character)
	end
end

return AvatarHider
