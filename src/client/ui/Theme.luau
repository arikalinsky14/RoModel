--!strict
-- UI theme (decision F3): two token sets with identical names, dark (default) and light.
-- Token data lives in shared/ui/ThemeTokens; this module turns it into Color3 and notifies
-- listeners when the mode changes. World colours (3D ghosts, outlines) are never themed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ThemeTokens = require(ReplicatedStorage.Shared.ui.ThemeTokens)

export type Mode = "dark" | "light"

export type Tokens = {
	panel: Color3,
	panelTransparency: number,
	ink: Color3,
	mutedTransparency: number,
	-- Ink faded toward the panel by mutedTransparency, for places that take only a colour.
	muted: Color3,
	stroke: Color3,
	strokeTransparency: number,
	secondaryIcon: Color3,
	accent: Color3,
	accentInk: Color3,
	points: Color3,
	under: Color3,
	over: Color3,
	track: Color3,
	trackTransparency: number,
	tagBg: Color3,
	tagInk: Color3,
	tierCare: Color3,
	tierRefresh: Color3,
	tierCostly: Color3,
	tierLocked: Color3,
	tileInk: Color3,
}

local function build(set: ThemeTokens.Set): Tokens
	local ink = Color3.fromHex(set.ink)
	local panel = Color3.fromHex(set.panel)
	return {
		panel = panel,
		panelTransparency = set.panelTransparency,
		ink = ink,
		mutedTransparency = set.mutedTransparency,
		muted = ink:Lerp(panel, set.mutedTransparency),
		stroke = Color3.fromHex(set.stroke),
		strokeTransparency = set.strokeTransparency,
		secondaryIcon = Color3.fromHex(set.secondaryIcon),
		accent = Color3.fromHex(set.accent),
		accentInk = Color3.fromHex(set.accentInk),
		points = Color3.fromHex(set.points),
		under = Color3.fromHex(set.under),
		over = Color3.fromHex(set.over),
		track = Color3.fromHex(set.track),
		trackTransparency = set.trackTransparency,
		tagBg = Color3.fromHex(set.tagBg),
		tagInk = Color3.fromHex(set.tagInk),
		tierCare = Color3.fromHex(set.tierCare),
		tierRefresh = Color3.fromHex(set.tierRefresh),
		tierCostly = Color3.fromHex(set.tierCostly),
		tierLocked = Color3.fromHex(set.tierLocked),
		tileInk = Color3.fromHex(set.tileInk),
	}
end

local sets: { [string]: Tokens } = {
	dark = build(ThemeTokens.dark),
	light = build(ThemeTokens.light),
}

local current: Mode = "dark"
local listeners: { [number]: () -> () } = {}
local nextId = 0

local Theme = {
	cornerRadius = UDim.new(0, 12),
	-- Montserrat Bold: timer, money, points, tool names. Builder Sans Medium: rows, prices, small labels.
	fontBold = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold),
	fontMedium = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium),
	-- One stroke weight for every icon, in pixels.
	iconStroke = 3,
	minTouch = 44,
	-- Fixed colours for 3D things; the same in both modes.
	world = {
		blueprint = Color3.fromHex("#2F5D8C"),
		brick = Color3.fromHex("#C0463C"),
		outline = Color3.fromHex("#E8833A"),
	},
}

function Theme.mode(): Mode
	return current
end

function Theme.tokens(): Tokens
	return sets[current]
end

function Theme.set(mode: Mode)
	if mode ~= "dark" and mode ~= "light" then
		return
	end
	if mode == current then
		return
	end
	current = mode
	local snapshot: { () -> () } = {}
	for _, fn in listeners do
		table.insert(snapshot, fn)
	end
	for _, fn in snapshot do
		fn()
	end
end

-- Calls fn after every mode change. Returns a disconnect function.
function Theme.changed(fn: () -> ()): () -> ()
	nextId += 1
	local id = nextId
	listeners[id] = fn
	return function()
		listeners[id] = nil
	end
end

return Theme
