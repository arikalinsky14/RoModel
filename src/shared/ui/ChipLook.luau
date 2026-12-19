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
		-- Ceiling texture chips (phase 6 task 15d). Knockdown and popcorn tiles looked like the same pale
		-- speckled square at phone size, so they are drawn from shapes instead of the texture image:
		-- knockdown is a few large soft blobs, popcorn is dense fine dots on a darker shade, smooth stays a
		-- flat chip. Positions are fractions (0 to 1) of the swatch; the layout is fixed (no random), so a
		-- chip never changes between redraws.
		export type Dot = { x: number, y: number, r: number } -- centre and radius as fractions of the swatch

		export type Style = {
			backdrop: string,
			dotColor: string,
			dotTransparency: number,
			dots: { Dot },
		}

		local KNOCKDOWN_BLOBS: { Dot } = {
			{ x = 0.28, y = 0.30, r = 0.26 },
			{ x = 0.72, y = 0.24, r = 0.20 },
			{ x = 0.62, y = 0.62, r = 0.28 },
			{ x = 0.22, y = 0.76, r = 0.19 },
			{ x = 0.88, y = 0.84, r = 0.16 },
		}

		local POPCORN_COLS = 8

		local function popcornDots(): { Dot }
			local out: { Dot } = {}
			for row = 0, POPCORN_COLS - 1 do
				for col = 0, POPCORN_COLS - 1 do
					-- offset every other row and nudge by a fixed pattern so the grid does not read as a grid
					local n = row * POPCORN_COLS + col
					local jx = ((n * 37) % 11) / 11 - 0.5
					local jy = ((n * 53) % 13) / 13 - 0.5
					local shift = if row % 2 == 1 then 0.5 else 0
					out[#out + 1] = {
						x = math.clamp((col + 0.5 + shift + jx * 0.4) / POPCORN_COLS, 0.03, 0.97),
						y = math.clamp((row + 0.5 + jy * 0.4) / POPCORN_COLS, 0.03, 0.97),
						r = 0.034 + ((n * 7) % 3) * 0.008,
					}
				end
			end
			return out
		end

		-- The drawn style of a ceiling finish by its material id, nil for smooth (a flat chip).
		function ChipLook.ceilingStyle(materialId: string?): Style?
			if materialId == "knockdown_ceiling" then
				return {
					backdrop = "#B7B0A2",
					dotColor = "#F0EBDD",
					dotTransparency = 0.25,
					dots = KNOCKDOWN_BLOBS,
				}
			elseif materialId == "popcorn_ceiling" then
				return {
					backdrop = "#8C8473",
					dotColor = "#4E4638",
					dotTransparency = 0.1,
					dots = popcornDots(),
				}
			end
			return nil
		end

		return ChipLook.CEILING_BACKDROP
	end
	return color
end

function ChipLook.imageTransparency(kind: string): number
	return if kind == "ceiling" then ChipLook.CEILING_TRANSPARENCY else 0
end

return ChipLook
