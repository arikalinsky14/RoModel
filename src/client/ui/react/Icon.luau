--!strict
-- Hosts a code-built icon Frame (Icons.luau) inside a React tree. Give `make` (an Icons function)
-- or `name` (an Icons key; an unknown name shows the good glyph).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Icons = require("../Icons")

local useEffect: any = React.useEffect
local useRef: any = React.useRef

local function Icon(
	props: {
		make: ((Color3?) -> Frame)?,
		name: string?,
		color: Color3?,
		-- Real group transparency over the whole glyph (0 solid, 1 hidden); hosts in a CanvasGroup.
		transparency: number?,
		size: number,
		order: number?,
		position: UDim2?,
		anchor: Vector2?,
	}
)
	local ref = useRef(nil :: Frame?)
	useEffect(function()
		local host = ref.current
		if host == nil then
			return function() end
		end
		local make = props.make
		if make == nil then
			make = (Icons :: any)[props.name or ""]
			if type(make) ~= "function" then
				make = Icons.good
			end
		end
		local icon = (make :: (Color3?) -> Frame)(props.color)
		icon.Parent = host
		-- Image glyphs fill more of the button than drawn ones (hosts size for 60%).
		if icon:GetAttribute("ImageGlyph") == true then
			local px = math.floor(props.size * Icons.IMAGE_GLYPH_FRACTION / 0.6)
			host.Size = UDim2.fromOffset(px, px)
		end
		return function()
			icon:Destroy()
		end
	end, { props.make, props.name, props.color, props.transparency ~= nil } :: { any })
	local fade = props.transparency
	return React.createElement(if fade ~= nil then "CanvasGroup" else "Frame", {
		ref = ref,
		GroupTransparency = fade,
		BackgroundTransparency = 1,
		AnchorPoint = props.anchor or Vector2.zero,
		Position = props.position or UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(props.size, props.size),
		LayoutOrder = props.order or 0,
	})
end

return Icon
