--!strict
-- Pure token data for both UI themes (decision F3). Hex strings and numbers only, so Lune can
-- test it; src/client/ui/Theme.luau turns the hex into Color3. Both sets have identical keys.
export type Set = {
	panel: string,
	panelTransparency: number,
	ink: string,
	-- Muted ink is the ink colour drawn at this transparency.
	mutedTransparency: number,
	stroke: string,
	strokeTransparency: number,
	secondaryIcon: string,
	accent: string,
	accentInk: string,
	points: string,
	under: string,
	over: string,
	track: string,
	trackTransparency: number,
	tagBg: string,
	tagInk: string,
	-- Belt tier tiles (icons plan decision 3): same in both themes so colour means the same thing.
	tierCare: string,
	tierRefresh: string,
	tierCostly: string,
	tierLocked: string,
	tileInk: string,
}

local light: Set = {
	panel = "#F5EFE3",
	panelTransparency = 0,
	ink = "#22303F",
	mutedTransparency = 0.4,
	stroke = "#D9CFBD",
	strokeTransparency = 0,
	secondaryIcon = "#2F5A8C",
	accent = "#E8833A",
	accentInk = "#FFFFFF",
	points = "#2F5A8C",
	under = "#8FAE7E",
	over = "#D0473E",
	track = "#E4DBCB",
	trackTransparency = 0,
	tagBg = "#2F5A8C",
	tagInk = "#FFFFFF",
	tierCare = "#2F5A8C",
	tierRefresh = "#3C4D5E",
	tierCostly = "#B0443A",
	tierLocked = "#4A5560",
	tileInk = "#F2E8D8",
}

local dark: Set = {
	panel = "#1E2832",
	panelTransparency = 0.14,
	ink = "#F2E8D8",
	mutedTransparency = 0.4,
	stroke = "#F2E8D8",
	strokeTransparency = 0.86,
	secondaryIcon = "#F2E8D8",
	accent = "#E8833A",
	accentInk = "#1E2832",
	points = "#F0A467",
	under = "#7FC4A4",
	over = "#E5534B",
	track = "#F2E8D8",
	trackTransparency = 0.84,
	tagBg = "#F2E8D8",
	tagInk = "#1E2832",
	tierCare = "#2F5A8C",
	tierRefresh = "#3C4D5E",
	tierCostly = "#B0443A",
	tierLocked = "#4A5560",
	tileInk = "#F2E8D8",
}

return { light = light, dark = dark }
