--!strict
-- Heights shared by the tool belt, the option picker and the info card (which sits above both).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Viewport = require(ReplicatedStorage.Shared.ui.Viewport)
local Theme = require("../Theme")

local Metrics = {}

Metrics.LABEL_H = 28 -- cost and band labels under a belt button
Metrics.PAD = 8 -- room around the belt row
Metrics.COST_H = 14 -- option cost label under a picker chip
Metrics.PICKER_PAD = 12 -- picker frame padding added to its row height

-- True on the Big layout (viewport height at or above the shared Small cut).
function Metrics.isBig(viewportY: number): boolean
	return not Viewport.isSmall(viewportY)
end

-- Belt button size for a viewport height.
function Metrics.beltSize(viewportY: number): number
	return if Metrics.isBig(viewportY) then 56 else Theme.minTouch
end

-- Belt block height plus the 8 px gap the picker leaves above it.
function Metrics.beltBlock(size: number): number
	return size + Metrics.LABEL_H + 2 * Metrics.PAD + 8
end

-- Tallest picker (with cost labels) plus a gap.
function Metrics.pickerBlock(size: number): number
	return size + Metrics.COST_H + Metrics.PICKER_PAD + 8
end

return Metrics
