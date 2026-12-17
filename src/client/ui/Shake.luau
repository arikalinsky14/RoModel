--!strict
-- Shared "no" wiggle: a quick left-right rotation of a GuiObject that settles back to 0.
-- Used by the tool belt for locked tiers; later tasks reuse it for refused confirms.
local TweenService = game:GetService("TweenService")

local Shake = {}

local STEPS = { 7, -7, 5, -5, 0 }
local STEP_TIME = 0.05

local running: { [GuiObject]: number } = {}

function Shake.play(gui: GuiObject)
	local token = (running[gui] or 0) + 1
	running[gui] = token
	task.spawn(function()
		for _, angle in STEPS do
			if running[gui] ~= token or gui.Parent == nil then
				break
			end
			local tween =
				TweenService:Create(gui, TweenInfo.new(STEP_TIME, Enum.EasingStyle.Sine), { Rotation = angle })
			tween:Play()
			tween.Completed:Wait()
			tween:Destroy()
		end
		if running[gui] == token then
			running[gui] = nil
			if gui.Parent ~= nil then
				gui.Rotation = 0
			end
		end
	end)
end

return Shake
