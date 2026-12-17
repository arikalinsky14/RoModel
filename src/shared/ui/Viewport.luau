--!strict
-- The one Small cut for every layout: a camera viewport shorter than this is Small (phones in
-- landscape), anything taller is Big.
local Viewport = {}

Viewport.SMALL_HEIGHT = 700

function Viewport.isSmall(viewportY: number): boolean
	return viewportY < Viewport.SMALL_HEIGHT
end

return Viewport
