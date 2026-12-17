--!strict
-- Mounts the React root for phase 2 UI into its own ScreenGui. Phase 1 Hud stays plain Instances.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)

local Mount = {}

export type Handle = {
	gui: ScreenGui,
	root: any,
}

-- Creates the ReactHud ScreenGui under PlayerGui and renders `tree` (an empty fragment by default).
function Mount.mount(tree: any?): Handle
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "ReactHud"
	gui.ResetOnSpawn = false
	-- No Roblox insets: the HUD places itself from the true screen edges (ui/Edges).
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	local root = ReactRoblox.createRoot(gui)
	root:render(tree or React.createElement(React.Fragment))
	return { gui = gui, root = root }
end

return Mount
