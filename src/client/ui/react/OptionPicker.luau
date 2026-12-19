--!strict
-- The option row above the belt while a tier with options is previewing: paint dots, finish
-- chips, front thumbnails, floor and wall material chips. Tapping an option updates
-- UiStore.preview. Where options cost different amounts, the cost sits under each one. No words.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local SafeEdges = require(ReplicatedStorage.Shared.ui.SafeEdges)
local Catalog = require(ReplicatedStorage.Shared.furniture.Catalog)
local Ladder = require(ReplicatedStorage.Shared.reno.Ladder)
local Look = require(ReplicatedStorage.Shared.reno.Look)
local LadderModel = require(ReplicatedStorage.Shared.ui.LadderModel)
local Money = require(ReplicatedStorage.Shared.ui.Money)
local ChipLook = require(ReplicatedStorage.Shared.ui.ChipLook)
local OptionNames = require(ReplicatedStorage.Shared.ui.OptionNames)
local Materials = require(ReplicatedStorage.Shared.reno.Materials)
local Palette = require(ReplicatedStorage.Shared.reno.Palette)
local ZoneClient = require("../../round/ZoneClient")
local InputActions = require("../../input/InputActions")
local RenovateController = require("../../renovate/RenovateController")
local Icon = require("./Icon")
local Types = require(ReplicatedStorage.Shared.Types)
local Metrics = require("./Metrics")
local Theme = require("../Theme")
local UiStore = require("../UiStore")
local useEdges = require("./useEdges")
local useTheme = require("./useTheme")

local e = React.createElement

local GAP = 8
local CLOSE = 44 -- close X target, a full touch target
local TAG_H = 24
local useState: any = React.useState
local useEffect: any = React.useEffect
local useRef: any = React.useRef

local function usePreferred(): string
	local value, setValue = useState(InputActions.preferred())
	useEffect(function()
		return InputActions.onPreferredChanged(function(p: string)
			setValue(p)
		end)
	end, {})
	return value
end

export type Props = {
	kind: "item" | "wall" | "floor" | "ceiling",
	target: string,
	-- every selected surface (just the target for a single selection); costs are summed over them
	targets: { string },
	snapshot: Types.Snapshot,
	preview: UiStore.Preview,
	size: number,
	maxWidth: number,
	-- distance from the bottom of the screen safe area to the bottom of the picker, pixels
	viewportY: number,
}

local function hex(color: string?): Color3
	if color == nil then
		return Theme.tokens().track
	end
	return Color3.fromHex(color)
end

-- Panel and frame line: a little darker than the door, a little lighter on a dark door.
local function detail(door: Color3): Color3
	local lum = 0.299 * door.R + 0.587 * door.G + 0.114 * door.B
	return if lum < 0.25 then door:Lerp(Color3.new(1, 1, 1), 0.3) else door:Lerp(Color3.new(0, 0, 0), 0.25)
end

-- A small drawn cabinet front: raised or shaker door with a knob or a bar pull, in the colours
-- the new front would really have on the target. Without colours it falls back to theme colours.
local function FrontThumb(props: { front: Palette.Front, size: number, colors: { door: string, handle: string }? })
	local theme = useTheme()
	local doorColor = if props.colors ~= nil then Color3.fromHex(props.colors.door) else theme.panel
	local handleColor = if props.colors ~= nil then Color3.fromHex(props.colors.handle) else nil
	local line = if props.colors ~= nil then detail(doorColor) else theme.muted
	local raised = string.find(props.front.door45, "raised", 1, true) ~= nil
	local knob = string.find(props.front.handle, "knob", 1, true) ~= nil
	local pad = math.floor(props.size * 0.2)
	local inner = props.size - 2 * pad
	local panel = if raised
		then e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.55, 0.55),
			BackgroundColor3 = line,
			BorderSizePixel = 0,
		})
		else e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.62, 0.62),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
		}, {
			Outline = e("UIStroke", { Color = line, Thickness = 3 }),
		})
	local handle = if knob
		then e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -math.floor(inner * 0.16), 0.5, 0),
			Size = UDim2.fromOffset(8, 8),
			BackgroundColor3 = handleColor or theme.points,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, {
			Round = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		})
		else e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -math.floor(inner * 0.16), 0.5, 0),
			Size = UDim2.fromOffset(4, math.floor(inner * 0.4)),
			BackgroundColor3 = handleColor or theme.ink,
			BorderSizePixel = 0,
			ZIndex = 2,
		})
	return e("Frame", {
		Position = UDim2.fromOffset(pad, pad),
		Size = UDim2.fromOffset(inner, inner),
		BackgroundColor3 = doorColor,
		BorderSizePixel = 0,
	}, { Panel = panel, Handle = handle, Corner = e("UICorner", { CornerRadius = UDim.new(0, 6) }) })
end

-- The visual for one option, drawn inside a square chip.
local function swatch(kind: string, tier: string, id: string, size: number, target: Types.Placement?): any
	if tier == "repaint" then
		local paint = Palette.paints.byId[id]
		return e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.64, 0.64),
			BackgroundColor3 = hex(if paint ~= nil then paint.color else nil),
			BorderSizePixel = 0,
		}, { Round = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	elseif tier == "reface" then
		local front = Palette.fronts.byId[id]
		if front == nil then
			-- Reupholstering: the option is a swatch index, shown as its fabric colour.
			local upItem = if target ~= nil then Catalog.byId[target.itemId] else nil
			local upSwatch = if upItem ~= nil then upItem.swatches[tonumber(id) or 0] else nil
			local fin = if upSwatch ~= nil then upSwatch.finishes.fabric else nil
			if fin == nil then
				return nil
			end
			return e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.66, 0.66),
				BackgroundColor3 = hex(fin.color),
				BorderSizePixel = 0,
			}, { Round = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		end
		local colors: { door: string, handle: string }? = nil
		local item = if target ~= nil then Catalog.byId[target.itemId] else nil
		local sw = if item ~= nil and target ~= nil then item.swatches[target.swatch] else nil
		if target ~= nil and sw ~= nil then
			colors = Look.frontColors(target.itemId, sw, target.reno, id)
		end
		return e(FrontThumb, { front = front, size = size, colors = colors })
	elseif tier == "refinish" and kind == "item" then
		local finish = Palette.itemFinishes.byId[id]
		if finish == nil then
			return nil
		end
		return e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.66, 0.66),
			BackgroundColor3 = hex(finish.wood.color),
			BorderSizePixel = 0,
		}, {
			Round = e("UICorner", { CornerRadius = UDim.new(0, 6) }),
			Top = e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.fromScale(1, 0.28),
				BackgroundColor3 = hex(finish.stone.color),
				BorderSizePixel = 0,
			}, { Round = e("UICorner", { CornerRadius = UDim.new(0, 6) }) }),
		})
	end
	local color: string? = nil
	local materialId: string? = nil
	if tier == "refinish" and kind == "wall" then
		local f = Palette.wallFinishes.byId[id]
		color = if f ~= nil then f.color else nil
		materialId = if f ~= nil then f.materialId else nil
	elseif tier == "refinish" and kind == "ceiling" then
		local f = Palette.ceilingFinishes.byId[id]
		color = if f ~= nil then f.color else nil
		materialId = if f ~= nil then f.materialId else nil
	elseif tier == "refinish" then
		-- deck stains (phase 7) are floor finishes too; the ladder only offers them on the deck
		local f = Palette.floorFinishes.byId[id] or Palette.deckFinishes.byId[id]
		color = if f ~= nil then f.color else nil
		materialId = if f ~= nil then f.materialId else nil
	elseif tier == "replace" then
		local list = if kind == "wall"
			then Palette.surfaceReplace.wall
			elseif kind == "ceiling" then Palette.surfaceReplace.ceiling
			else Palette.surfaceReplace.floor
		local f = list.byId[id]
		if f == nil and kind == "floor" then
			f = Palette.surfaceReplace.deck.byId[id]
		end
		color = if f ~= nil then f.color else nil
		materialId = if f ~= nil then f.materialId else nil
	end
	-- knockdown and popcorn ceilings are drawn from shapes (big soft blobs against dense fine dots)
	local style = if kind == "ceiling" then ChipLook.ceilingStyle(materialId) else nil
	if style ~= nil then
		local dots: { [string]: any } = { Round = e("UICorner", { CornerRadius = UDim.new(0, 6) }) }
		for i, d in style.dots do
			dots["D" .. i] = e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(d.x, d.y),
				Size = UDim2.fromScale(d.r * 2, d.r * 2),
				BackgroundColor3 = hex(style.dotColor),
				BackgroundTransparency = style.dotTransparency,
				BorderSizePixel = 0,
			}, { Round = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		end
		return e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.66, 0.66),
			BackgroundColor3 = hex(style.backdrop),
			BorderSizePixel = 0,
			ClipsDescendants = true,
		}, dots)
	end
	-- a textured option shows its colour map tiled, so popcorn, knockdown and smooth read apart
	local material = if materialId ~= nil then Materials.byId[materialId] else nil
	if material ~= nil and material.colorMap ~= nil then
		return e("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.66, 0.66),
			BackgroundColor3 = hex(ChipLook.backdrop(kind, color)),
			BorderSizePixel = 0,
			Image = "rbxassetid://" .. tostring(material.colorMap),
			ImageColor3 = if color ~= nil then hex(color) else Color3.new(1, 1, 1),
			ImageTransparency = ChipLook.imageTransparency(kind),
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(ChipLook.tilePixels(kind, size), ChipLook.tilePixels(kind, size)),
		}, { Round = e("UICorner", { CornerRadius = UDim.new(0, 6) }) })
	end
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.66, 0.66),
		BackgroundColor3 = hex(color),
		BorderSizePixel = 0,
	}, { Round = e("UICorner", { CornerRadius = UDim.new(0, 6) }) })
end

local function OptionPicker(props: Props)
	local theme = useTheme()
	local edges = useEdges()
	local preferred = usePreferred()
	local tag, setTag = useState(nil :: { name: string, x: number }?)
	local scrollRef = useRef(nil :: ScrollingFrame?)
	local holdToken = useRef(0)
	local heldShown = useRef(false)
	-- a hold that is still counting down must not show a name on a picker that is gone
	useEffect(function()
		return function()
			holdToken.current += 1
		end
	end, {})
	-- the name tag clears when the options change under it
	useEffect(function()
		setTag(nil)
	end, { props.preview.tier, props.target })
	local tier = props.preview.tier
	local placement: Types.Placement? = nil
	if props.kind == "item" then
		for _, p in props.snapshot.placements do
			if p.id == props.target then
				placement = p
				break
			end
		end
	end
	local current = if props.kind == "ceiling"
		then LadderModel.currentCeilingFinish(props.targets, props.snapshot, ZoneClient.startLook)
		else nil
	local options = Ladder.options(
		props.kind,
		tier,
		if placement ~= nil then placement.itemId else nil,
		current,
		LadderModel.isDeckTargets(props.targets, props.snapshot)
	)
	if #options == 0 then
		return nil
	end
	local costs: { [string]: number } = {}
	local differ = false
	local first: number? = nil
	for _, id in options do
		local c = LadderModel.optionCostMany(props.targets, props.snapshot, ZoneClient.get(), tier, id) or 0
		costs[id] = c
		if first == nil then
			first = c
		elseif first ~= c then
			differ = true
		end
	end

	local chipW = props.size
	local rowH = props.size + (if differ then Metrics.COST_H else 0)
	local contentW = #options * (chipW + GAP) - GAP
	local width = math.min(contentW + 16 + CLOSE + GAP, props.maxWidth)
	local swatchList = if placement ~= nil and Catalog.byId[placement.itemId] ~= nil
		then Catalog.byId[placement.itemId].swatches
		else nil
	local function showName(id: string, index: number)
		local scroll = scrollRef.current
		local canvasX = if scroll ~= nil then scroll.CanvasPosition.X else 0
		local x = math.clamp(8 + (index - 1) * (chipW + GAP) + chipW / 2 - canvasX, 0, width)
		setTag({ name = OptionNames.name(id, swatchList), x = x })
	end
	local function hideName()
		holdToken.current += 1
		setTag(nil)
	end
	local children: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, GAP),
		}),
		Pad = e("UIPadding", {
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
			PaddingTop = UDim.new(0, 6),
		}),
	}
	for i, id in options do
		local chosen = props.preview.option == id
		local kids: { [string]: any } = {
			Layout = e("UIListLayout", {
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
			}),
			Chip = e("Frame", {
				LayoutOrder = 1,
				Size = UDim2.fromOffset(chipW, chipW),
				BackgroundColor3 = theme.track,
				BackgroundTransparency = theme.trackTransparency,
				BorderSizePixel = 0,
			}, {
				Round = e("UICorner", { CornerRadius = Theme.cornerRadius }),
				Ring = e("UIStroke", {
					Color = if chosen then theme.accent else theme.stroke,
					Thickness = if chosen then 4 else 1,
					Transparency = if chosen then 0 else theme.strokeTransparency,
				}),
				Swatch = swatch(props.kind, tier, id, chipW, placement),
			}),
		}
		if differ then
			kids.Cost = e("TextLabel", {
				LayoutOrder = 2,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(chipW + GAP, Metrics.COST_H),
				FontFace = Theme.fontMedium,
				Text = Money.format(costs[id]),
				TextSize = 12,
				TextColor3 = theme.ink,
			})
		end
		children["Option_" .. id] = e("TextButton", {
			LayoutOrder = i,
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(chipW, rowH),
			[React.Event.MouseEnter] = function()
				if preferred == "KeyboardAndMouse" then
					showName(id, i)
				end
			end,
			[React.Event.MouseLeave] = function()
				if preferred == "KeyboardAndMouse" then
					hideName()
				end
			end,
			[React.Event.InputBegan] = function(_: any, input: InputObject)
				if input.UserInputType ~= Enum.UserInputType.Touch then
					return
				end
				holdToken.current += 1
				local mine = holdToken.current
				local scroll = scrollRef.current
				local startX = if scroll ~= nil then scroll.CanvasPosition.X else 0
				heldShown.current = false
				task.delay(OptionNames.HOLD_SECONDS, function()
					local now = scrollRef.current
					local moved = now ~= nil and math.abs(now.CanvasPosition.X - startX) > 4
					if holdToken.current == mine and not moved then
						heldShown.current = true
						showName(id, i)
					end
				end)
			end,
			[React.Event.InputEnded] = function(_: any, input: InputObject)
				if input.UserInputType == Enum.UserInputType.Touch then
					hideName()
				end
			end,
			[React.Event.Activated] = function()
				-- a press held long enough to show the name only looked; releasing it changes nothing
				if heldShown.current then
					heldShown.current = false
					return
				end
				UiStore.set({
					preview = { tier = tier, option = id, delta = costs[id] },
					mode = "previewing",
				})
			end,
		}, kids)
	end

	return e("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, SafeEdges.beltLeft(edges), 1, -edges.bottomLeft.y),
		Size = UDim2.fromOffset(width, Metrics.pickerHeight(rowH)),
		BackgroundColor3 = theme.panel,
		BackgroundTransparency = theme.panelTransparency,
		BorderSizePixel = 0,
	}, {
		Round = e("UICorner", { CornerRadius = Theme.cornerRadius }),
		Tag = if tag ~= nil
			then e("TextLabel", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0, tag.x, 0, -4),
				Size = UDim2.fromOffset(0, TAG_H),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = theme.tagBg,
				BorderSizePixel = 0,
				FontFace = Theme.fontBold,
				Text = tag.name,
				TextSize = 14,
				TextColor3 = theme.tagInk,
				ZIndex = 10,
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0, 6) }),
				Pad = e("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
			})
			else nil,
		Close = e("TextButton", {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -4, 1, -4),
			Size = UDim2.fromOffset(CLOSE, CLOSE),
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 5,
			[React.Event.Activated] = function()
				RenovateController.cancelPreview()
			end,
		}, {
			Glyph = e(Icon, {
				name = "cross",
				size = 22,
				color = theme.muted,
				anchor = Vector2.new(0.5, 0.5),
				position = UDim2.fromScale(0.5, 0.5),
			}),
		}),
		Scroll = e("ScrollingFrame", {
			ref = scrollRef,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(1, -(CLOSE + GAP), 1, 0),
			CanvasSize = UDim2.fromOffset(contentW + 16, 0),
			ScrollingDirection = Enum.ScrollingDirection.X,
			ScrollBarThickness = 3,
		}, children),
	})
end

return OptionPicker
