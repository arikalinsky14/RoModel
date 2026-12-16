--!strict
-- Phase 1 UI palette and shared metrics. Plain data, no Instances.
local Theme = {
	plaster = Color3.fromHex("#F4EFE6"),
	plasterDark = Color3.fromHex("#E4DDCF"),
	charcoal = Color3.fromHex("#2A2928"),
	blueprint = Color3.fromHex("#2F5D8C"),
	orange = Color3.fromHex("#E8743B"),
	brick = Color3.fromHex("#C0463C"),
	sage = Color3.fromHex("#9CAF88"),
	amber = Color3.fromHex("#D9A441"),
	muted = Color3.fromHex("#8A857C"),
	cornerRadius = UDim.new(0, 12),
	font = Enum.Font.BuilderSans,
	-- One stroke weight for every icon, in pixels.
	iconStroke = 3,
	minTouch = 44,
}

return Theme
