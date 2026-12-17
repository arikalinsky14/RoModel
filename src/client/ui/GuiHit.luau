--!strict
-- Is a screen point over a visible, drawn GUI object? Shared by the HUD and the hover poll.
local GuiService = game:GetService("GuiService")

local GuiHit = {}

local function drawn(o: GuiObject): boolean
	if o:IsA("GuiButton") or o.BackgroundTransparency < 1 then
		return true
	end
	if o:IsA("ImageLabel") or o:IsA("ImageButton") then
		return (o :: ImageLabel).ImageTransparency < 1
	end
	if o:IsA("TextLabel") then
		return o.TextTransparency < 1
	end
	return false
end

-- x, y are inset-adjusted (as InputObject.Position). root limits the search to one ScreenGui
-- (nil: all of PlayerGui). Our ScreenGuis ignore the Roblox inset, so their objects live in raw
-- screen coordinates (AbsolutePosition space) and the inset is added back here. Callers keep
-- passing the same inset-adjusted point they use for world rays.
function GuiHit.over(playerGui: PlayerGui, x: number, y: number, root: Instance?): boolean
	local inset = GuiService:GetGuiInset()
	for _, o in playerGui:GetGuiObjectsAtPosition(x + inset.X, y + inset.Y) do
		local gui = o:FindFirstAncestorWhichIsA("ScreenGui")
		if gui == nil or not gui.Enabled or (root ~= nil and gui ~= root) then
			continue
		end
		local shown = o.Visible
		local anc = o.Parent
		while shown and anc and anc ~= gui do
			if anc:IsA("GuiObject") and not anc.Visible then
				shown = false
			end
			anc = anc.Parent
		end
		if shown and drawn(o) then
			return true
		end
	end
	return false
end

return GuiHit
