--!strict
-- Sizes and edge offsets shared by the React bars, the tool belt, the option picker and the info
-- card (which sits above both). The maths lives in shared/ui/HudLayout so Lune can test it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HudLayout = require(ReplicatedStorage.Shared.ui.HudLayout)
local SafeEdges = require(ReplicatedStorage.Shared.ui.SafeEdges)
local Viewport = require(ReplicatedStorage.Shared.ui.Viewport)

local Metrics = {}

Metrics.LABEL_H = HudLayout.LABEL_H -- cost labels above a belt button face
Metrics.PAD = 8 -- room around the belt row
Metrics.COST_H = 14 -- option cost label under a picker chip
Metrics.NAME_H = 18 -- the option name line at the top of the picker
Metrics.PICKER_PAD = 12 + Metrics.NAME_H -- added to the picker's row height

-- True on the Big layout (viewport height at or above the shared Small cut).
function Metrics.isBig(viewportY: number): boolean
	return not Viewport.isSmall(viewportY)
end

function Metrics.margin(viewportY: number): number
	return HudLayout.margin(Viewport.isSmall(viewportY))
end

function Metrics.gap(viewportY: number): number
	return HudLayout.gap(Viewport.isSmall(viewportY))
end

-- Belt button size, and the size of every other normal HUD button, for a viewport height.
function Metrics.beltSize(viewportY: number): number
	return HudLayout.button(Viewport.isSmall(viewportY))
end

-- X of the gear (after undo and redo), and of the belt, picker and info card.
function Metrics.gearLeft(viewportY: number): number
	return HudLayout.gearLeft(Viewport.isSmall(viewportY))
end

function Metrics.beltLeft(viewportY: number): number
	return HudLayout.beltLeft(Viewport.isSmall(viewportY))
end

-- Distance from the bottom edge to the bottom of the belt buttons.
function Metrics.beltBottom(viewportY: number): number
	return HudLayout.beltBottom(Viewport.isSmall(viewportY))
end

-- Picker frame height for a row height.
function Metrics.pickerHeight(rowH: number): number
	return rowH + Metrics.PICKER_PAD
end

-- Distance from the bottom edge to the bottom of the info card: above the belt buttons, or above
-- the option picker while previewing (the belt is hidden then).
function Metrics.cardBottom(viewportY: number, pickerRowH: number?): number
	local small = Viewport.isSmall(viewportY)
	if pickerRowH ~= nil then
		return HudLayout.margin(small) + Metrics.pickerHeight(pickerRowH) + 8
	end
	return HudLayout.beltBottom(small) + Metrics.LABEL_H + HudLayout.button(small) + 8
end

-- Same as cardBottom, from the live screen edges (bottom inset included).
function Metrics.cardBottomAt(edges: SafeEdges.Edges, pickerRowH: number?): number
	if pickerRowH ~= nil then
		return edges.bottomLeft.y + Metrics.pickerHeight(pickerRowH) + 8
	end
	return SafeEdges.beltBottom(edges) + Metrics.LABEL_H + HudLayout.button(edges.small) + 8
end

return Metrics
