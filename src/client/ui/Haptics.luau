--!strict
-- Haptic feedback through HapticEffect. Every call is pcall-wrapped and does nothing where the
-- API or the device does not support it.
local Haptics = {}

local function play(effectName: string)
	pcall(function()
		local effectType = (Enum :: any).HapticEffectType[effectName]
		local effect = Instance.new("HapticEffect" :: any) :: any
		effect.Type = effectType
		effect.Parent = workspace
		effect:Play()
		task.delay(1, function()
			pcall(function()
				effect:Destroy()
			end)
		end)
	end)
end

-- Short tick for a confirmed placement or renovation.
function Haptics.confirm()
	play("UIClick")
end

-- Heavier pulse for the budget bar entering Over.
function Haptics.over()
	play("UIImpactHeavy")
end

-- Fires `fire` once per crossing into Over; arms again after the state leaves Over.
-- `initial` seeds the watcher so a house that is already Over on join does not buzz.
function Haptics.newOverWatcher(fire: () -> (), initial: string?): (state: string) -> ()
	local wasOver = initial == "Over"
	return function(state: string)
		local isOver = state == "Over"
		if isOver and not wasOver then
			fire()
		end
		wasOver = isOver
	end
end

return Haptics
