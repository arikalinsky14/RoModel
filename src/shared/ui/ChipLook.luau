--!strict
-- How a refinish chip draws its texture (phase 6 task 15c), pure. A fine surface texture tiled at
-- chip size reads as a pale square at phone size, so a ceiling chip shows the colour map close up
-- (a few blobs, not a grain of tiles) over a darker backdrop, which the slightly transparent map
-- lets through so the relief reads. No text, no numbers for the player (hard rule 3).

local ChipLook = {}

ChipLook.CEILING_BACKDROP = "#8A8478" -- darker warm grey behind a ceiling texture
ChipLook.CEILING_TRANSPARENCY = 0.12 -- how much of the backdrop shows through the map

-- Edge of one texture tile in pixels for a chip `size` pixels wide holding a swatch 66 percent of it.
-- Ceilings show about one tile across the swatch, other surfaces keep the fine grain.
function ChipLook.tilePixels(kind: string, size: number): number
	local base = if kind == "ceiling" then 0.66 else 0.3
	return math.max(math.floor(size * base), 8)
end

-- The colour behind the map: ceilings use the dark backdrop; the real finish colour otherwise
-- (nil: the caller's neutral track colour).
function ChipLook.backdrop(kind: string, color: string?): string?
	if kind == "ceiling" then
		return ChipLook.CEILING_BACKDROP
	end
	return color
end

function ChipLook.imageTransparency(kind: string): number
	return if kind == "ceiling" then ChipLook.CEILING_TRANSPARENCY else 0
end

return ChipLook
