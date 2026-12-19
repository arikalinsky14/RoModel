--!strict
-- The renovation belt for the selected target, bottom left after the catalog button: Move and Rotate (items), the
-- ladder left to right, Remove apart. Move and Rotate are panel buttons with a secondaryIcon glyph.
-- Tier buttons (Remove included) are tiles in a tier colour (TierStyle) with a cream glyph; the armed
-- tier keeps its colour and gains a 3 px accent ring and 1.08 scale (icons plan decisions 3 and 4,
-- amending F8). Wall actions keep panel styling. It only renders
-- LadderModel. Picking a tier arms it and writes UiStore.preview and mode "previewing"; showing the
-- preview and sending Renovate belong to the renovate controller. No words except a tool name in a
-- tag over a pressed button for about a second (decision F7); prices stay.
-- While previewing only the option picker shows, so nothing competes with the Hud's commit cluster.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local SafeEdges = require(ReplicatedStorage.Shared.ui.SafeEdges)
local BeltLayout = require(ReplicatedStorage.Shared.ui.BeltLayout)
local Ladder = require(ReplicatedStorage.Shared.reno.Ladder)
local LadderModel = require(ReplicatedStorage.Shared.ui.LadderModel)
local IconNames = require(ReplicatedStorage.Shared.ui.IconNames)
local TierStyle = require(ReplicatedStorage.Shared.ui.TierStyle)
local WallModel = require(ReplicatedStorage.Shared.ui.WallModel)
local Store = require(ReplicatedStorage.Shared.ui.Store)
local ZoneClient = require("../../round/ZoneClient")
local Types = require(ReplicatedStorage.Shared.Types)
local InputActions = require("../../input/InputActions")
local ToolButton = require("./ToolButton")
local Icons = require("../Icons")
local Metrics = require("./Metrics")
local Shake = require("../Shake")
local Theme = require("../Theme")
local UiStore = require("../UiStore")
local OptionPicker = require("./OptionPicker")
local useTheme = require("./useTheme")
local useUi = require("./useUi")
local useEdges = require("./useEdges")
local useViewport = require("./useViewport")

local e = React.createElement
local useState: any = React.useState
local useEffect: any = React.useEffect
local useRef: any = React.useRef
local useMemo: any = React.useMemo

local HOLD_DELAY = 0.4
local HOLD_REPEAT = 0.2
local LOCK_HIDE = 0.3
local LOCK_SLOP = 10
local PULSE_SECONDS = 1
local TAG_SECONDS = 1
local TAG_H = 22
local ARMED_SCALE = 1.08

local function tierColor(theme: Theme.Tokens, tier: Types.Tier): Color3
	return (theme :: any)[TierStyle.colorKey(tier)]
end

local TIER_ICON: { [string]: (Color3?) -> Frame } = {
	keep = Icons.revert,
	clean = Icons.sponge,
	repaint = Icons.roller,
	refinish = Icons.sander,
	reface = Icons.cabinetDoor,
	replace = Icons.catalog,
	remove = Icons.sledgehammer,
}

-- Tier tile glyph: the uploaded mask drawn in one colour, else the drawn icon. Cached per tier so the
-- Icon host sees a stable `make`.
local DRAWN_TIER_ICON = TIER_ICON
TIER_ICON = {}
for tier, drawn in DRAWN_TIER_ICON do
	TIER_ICON[tier] = function(color: Color3?): Frame
		local ink = color or Theme.tokens().tileInk
		-- Replace routes to the store, so it wears the catalog glyph
		local key = if tier == "replace" then IconNames.hud.catalog else IconNames.toolKey(tier :: Types.Tier)
		local img = Icons.image(key, ink, ink)
		if img ~= nil then
			return img
		end
		return drawn(color)
	end
end

-- Structural actions of a selected wall face, in the same row as its surface tiers.
local WALL_ICON: { [string]: (Color3?) -> Frame } = {
	remove = Icons.sledgehammer,
	cutDoor = Icons.doorCut,
	closeDoor = Icons.doorClose,
	move = Icons.move,
}

export type Props = {
	onMove: () -> (),
	onRotate: (kind: string) -> (),
	onRemove: () -> (),
	-- items only: opens the catalog in a pick-to-replace state
	onReplace: (() -> ())?,
	-- a structural action of the selected wall face (remove, cut door, close door, move); `refused`
	-- is true for a dimmed button
	onWallAction: ((tool: WallModel.Tool, refused: boolean) -> ())?,
}

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

local function usePreferred(): string
	local value, setValue = useState(InputActions.preferred())
	useEffect(function()
		return InputActions.onPreferredChanged(function(p: string)
			setValue(p)
		end)
	end, {})
	return value
end

local function ToolBelt(props: Props)
	local theme = useTheme()
	local ui = useUi(function(s: UiStore.UiState)
		return {
			mode = s.mode,
			target = s.target,
			targets = s.targets,
			snapshot = s.snapshot,
			preview = s.preview,
			drawerOpen = s.drawerOpen,
			armed = s.armed,
			wallActions = s.wallActions,
		}
	end)
	local viewport = useViewport()
	local edges = useEdges()
	local pulsing, setPulsing = useState(false)
	-- name tag over the last pressed button: x is the screen centre, a new press replaces it
	local tag, setTag = useState(nil :: { name: string, x: number }?)
	local tagToken = useRef(0)
	local holdToken = useRef(0)
	local held = useRef(false)
	local hovering = useRef(false) -- a mouse is over a button: its tag stays until it leaves
	local scrollRef = useRef(nil :: ScrollingFrame?)
	-- width of the safe area, which a notch makes narrower than the camera viewport
	local areaW, setAreaW = useState(0)
	local preferred = usePreferred()
	-- info card for a locked button: touch hold shows it until finger up, mouse hover until 0.3 s
	-- after the cursor leaves. lockToken invalidates pending timers; lockHeld swallows the tap
	-- that follows a hold.
	local lockToken = useRef(0)
	local lockHeld = useRef(false)
	local lockStart = useRef(Vector2.zero)

	local active = (ui.mode == "selected" or ui.mode == "previewing") and ui.target ~= nil
	local model: LadderModel.Model? = useMemo(function(): LadderModel.Model?
		if not active then
			return nil
		end
		if ui.targets ~= nil then
			return LadderModel.buildMany(ui.targets :: { string }, ui.snapshot, ZoneClient.get())
		end
		return LadderModel.build(ui.target :: string, ui.snapshot, ZoneClient.get())
	end, { active, ui.target, ui.targets, ui.snapshot } :: { any })

	-- leaving the target or the mode cancels a pending pulse
	useEffect(function()
		setPulsing(false)
	end, { ui.target } :: { any })

	local pulseToken = useRef(0)
	local function pulseWorking()
		pulseToken.current += 1
		local mine = pulseToken.current
		setPulsing(true)
		task.delay(PULSE_SECONDS, function()
			if pulseToken.current == mine then
				setPulsing(false)
			end
		end)
	end
	local function hideLockInfo()
		lockToken.current += 1
		local info = UiStore.get().info
		if info ~= nil and info.kind == "lock" then
			UiStore.set({ info = Store.CLEAR })
		end
	end
	useEffect(function()
		return function()
			pulseToken.current += 1
			tagToken.current += 1
			holdToken.current += 1
			hideLockInfo()
		end
	end, {})
	-- a new target or a hidden or closed belt drops a lock card that was left up
	useEffect(function()
		hideLockInfo()
	end, { ui.target, ui.mode } :: { any })

	local small = not Metrics.isBig(viewport.Y)
	local size = Metrics.beltSize(viewport.Y)
	local beltH = size + Metrics.LABEL_H
	-- the store dock covers the belt row: no tag over it (a Replace tag would sit behind the dock)
	local tagEl = if tag ~= nil and not ui.drawerOpen
		then e("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0, tag.x, 1, -(edges.bottomLeft.y - Metrics.PAD + beltH + 2 * Metrics.PAD + 2)),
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
		else nil
	if not active or model == nil or #model.buttons == 0 then
		-- Move or Remove leave the belt at once; their name tag still finishes its second
		if tagEl == nil then
			return nil
		end
		return e("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, { Tag = tagEl })
	end
	local m = model :: LadderModel.Model
	local target = ui.target :: string
	local targets: { string } = ui.targets or { target }
	local kind: "item" | "wall" | "floor" | "ceiling" = "floor"
	for _, p in ui.snapshot.placements do
		if p.id == target then
			kind = "item"
		end
	end
	local itemId: string? = nil
	for _, p in ui.snapshot.placements do
		if p.id == target then
			itemId = p.itemId
		end
	end
	if kind ~= "item" then
		for _, s in ui.snapshot.surfaces do
			if s.id == target then
				kind = s.kind
			end
		end
	end

	local screenW = if areaW > 0 then areaW else viewport.X
	local layout = BeltLayout.belt(screenW, small, size, Metrics.PAD, SafeEdges.beltLeft(edges), edges.bottomRight.x)
	local width = layout.cell

	-- x of each button inside the row, filled while building; the tag and the scroll use it
	local function showTag(tool: string, x: number)
		local name = LadderModel.toolName(tool)
		if name == nil then
			return
		end
		local scroll = scrollRef.current
		local canvasX = if scroll ~= nil then scroll.CanvasPosition.X else 0
		tagToken.current += 1
		local mine = tagToken.current
		setTag({ name = name, x = SafeEdges.beltLeft(edges) - Metrics.PAD + x - canvasX + width / 2 })
		task.delay(TAG_SECONDS, function()
			if tagToken.current == mine and not hovering.current then
				setTag(nil)
			end
		end)
	end
	-- mouse hover shows the same tag the press shows and keeps it until the cursor leaves
	local function hoverTag(tool: string, x: number)
		if preferred ~= "KeyboardAndMouse" then
			return
		end
		hovering.current = true
		showTag(tool, x)
	end
	local function hoverLeave()
		if not hovering.current then
			return
		end
		hovering.current = false
		tagToken.current += 1
		setTag(nil)
	end

	-- first button x of each tier inside the row, filled while building; used to scroll to it
	local offsets: { [string]: number } = {}

	local function scrollToWorking()
		local scroll = scrollRef.current
		if scroll == nil then
			return
		end
		local first: number? = nil
		for _, b in m.buttons do
			local x = offsets[b.tier]
			if b.works and x ~= nil and (first == nil or x < first) then
				first = x
			end
		end
		if first ~= nil then
			local view = scroll.AbsoluteSize.X
			local x = first - Metrics.PAD
			if x < scroll.CanvasPosition.X or x + width > scroll.CanvasPosition.X + view then
				scroll.CanvasPosition = Vector2.new(x, 0)
			end
		end
	end

	local function startPreview(tier: Types.Tier, option: string?, cost: number?)
		UiStore.set({
			preview = { tier = tier, option = option, delta = cost or 0 },
			armed = tier,
			mode = "previewing",
		})
	end

	local function showLockInfo(b: LadderModel.Button)
		if b.locked and b.lockIcon ~= nil then
			UiStore.set({ info = { kind = "lock", tier = b.tier, cond = b.lockIcon } })
		end
	end

	local function onTier(b: LadderModel.Button, button: GuiObject)
		-- tapping the armed tier again puts it down, even when it is now locked for this target
		-- (a confirmed Clean leaves the target good, so Clean locks while still armed). With no
		-- preview up (after a confirm, the tier stays armed) a tap on the armed tier previews it again.
		if LadderModel.armedTierTap(ui.armed, b.tier, ui.mode, b.locked) == "disarm" then
			lockHeld.current = false
			UiStore.set({ armed = Store.CLEAR })
			return
		end
		if lockHeld.current and b.locked then
			-- the release after a long press already showed the card; no shake
			lockHeld.current = false
			return
		end
		if b.locked then
			Shake.play(button)
			pulseWorking()
			scrollToWorking()
			return
		end
		if b.tier == "remove" then
			props.onRemove()
			return
		end
		if b.tier == "replace" and kind == "item" then
			UiStore.set({ armed = Store.CLEAR })
			if props.onReplace ~= nil then
				props.onReplace()
			end
			return
		end
		local options = Ladder.options(
			kind,
			b.tier,
			itemId,
			if kind == "ceiling"
				then LadderModel.currentCeilingFinish(targets, ui.snapshot, ZoneClient.startLook)
				else nil,
			LadderModel.isDeckTargets(targets, ui.snapshot)
		)
		if #options > 0 then
			startPreview(
				b.tier,
				options[1],
				LadderModel.optionCostMany(targets, ui.snapshot, ZoneClient.get(), b.tier, options[1])
			)
		else
			startPreview(b.tier, nil, b.cost)
		end
	end

	local function onLockPress(b: LadderModel.Button, input: InputObject)
		if not b.locked or input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		lockToken.current += 1
		local mine = lockToken.current
		lockHeld.current = false
		lockStart.current = Vector2.new(input.Position.X, input.Position.Y)
		task.delay(HOLD_DELAY, function()
			if lockToken.current == mine then
				lockHeld.current = true
				showLockInfo(b)
			end
		end)
	end
	-- a finger that slides off (belt scroll) is not a long press
	local function onLockMove(_rbx: GuiObject, input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch or lockHeld.current then
			return
		end
		local moved = Vector2.new(input.Position.X, input.Position.Y) - lockStart.current
		if moved.Magnitude > LOCK_SLOP then
			lockToken.current += 1
		end
	end
	local function onLockRelease(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			hideLockInfo()
			-- Activated, when it fires, comes right after this; a drag off the button never fires it,
			-- so the swallow flag must not outlive the release
			task.delay(0.15, function()
				lockHeld.current = false
			end)
		end
	end
	local function onLockEnter(b: LadderModel.Button)
		if b.locked and preferred == "KeyboardAndMouse" then
			lockToken.current += 1
			showLockInfo(b)
		end
	end
	local function onLockLeave()
		if preferred ~= "KeyboardAndMouse" then
			return
		end
		lockToken.current += 1
		local mine = lockToken.current
		task.delay(LOCK_HIDE, function()
			if lockToken.current == mine then
				hideLockInfo()
			end
		end)
	end

	local children: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Top,
			Padding = UDim.new(0, layout.gap),
		}),
	}
	local contentW = 0
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	if m.move then
		local moveX = contentW + Metrics.PAD
		children.Move = e(ToolButton, {
			order = nextOrder(),
			size = size,
			width = width,
			make = Icons.move,
			bg = theme.panel,
			fg = theme.secondaryIcon,
			onPress = function()
				showTag("move", moveX)
			end,
			onMouseEnter = function()
				hoverTag("move", moveX)
			end,
			onMouseLeave = hoverLeave,
			onActivated = function()
				props.onMove()
			end,
		})
		contentW += width + layout.gap
	end
	if m.rotate then
		local rotateX = contentW + Metrics.PAD
		children.Rotate = e(ToolButton, {
			order = nextOrder(),
			size = size,
			width = width,
			make = Icons.rotate,
			bg = theme.panel,
			fg = theme.secondaryIcon,
			onPress = function()
				showTag("rotate", rotateX)
			end,
			keyCap = if preferred == "KeyboardAndMouse" then "R" else nil,
			onMouseEnter = function()
				hoverTag("rotate", rotateX)
			end,
			onMouseLeave = hoverLeave,
			onActivated = function()
				if not held.current then
					props.onRotate("tap")
				end
				held.current = false
			end,
			onInputBegan = function(_rbx: GuiObject, input: InputObject)
				if not isPress(input) then
					return
				end
				holdToken.current += 1
				local mine = holdToken.current
				held.current = false
				task.delay(HOLD_DELAY, function()
					while holdToken.current == mine do
						held.current = true
						props.onRotate("hold")
						task.wait(HOLD_REPEAT)
					end
				end)
			end,
			onInputEnded = function(_rbx: GuiObject, input: InputObject)
				if isPress(input) then
					holdToken.current += 1
				end
			end,
		})
		contentW += width + layout.gap
	end

	local ladderButtons: { LadderModel.Button } = {}
	local removeButton: LadderModel.Button? = nil
	for _, b in m.buttons do
		if b.tier == "remove" then
			removeButton = b
		else
			table.insert(ladderButtons, b)
		end
	end
	for _, b in ladderButtons do
		local isArmed = ui.armed == b.tier
		local buttonX = contentW + Metrics.PAD
		offsets[b.tier] = buttonX
		children["Tier_" .. b.tier] = e(ToolButton, {
			order = nextOrder(),
			size = size,
			width = width,
			make = TIER_ICON[b.tier],
			bg = if b.locked then theme.tierLocked else tierColor(theme, b.tier),
			fg = theme.tileInk,
			tile = true,
			ring = if isArmed then theme.accent else nil,
			scale = if isArmed then ARMED_SCALE else nil,
			cost = b.cost,
			locked = b.locked,
			lockIcon = b.lockIcon,
			pulse = pulsing and b.works,
			onPress = function()
				showTag(b.tier, buttonX)
			end,
			onActivated = function(button: GuiObject)
				onTier(b, button)
			end,
			onInputBegan = function(_rbx: GuiObject, input: InputObject)
				onLockPress(b, input)
			end,
			onInputEnded = function(_rbx: GuiObject, input: InputObject)
				onLockRelease(input)
			end,
			onInputChanged = onLockMove,
			onMouseEnter = function()
				hoverTag(b.tier, buttonX)
				onLockEnter(b)
			end,
			onMouseLeave = function()
				hoverLeave()
				onLockLeave()
			end,
		})
		contentW += width + layout.gap
	end
	-- a wall face selected in idle mode: its structural actions follow the surface tiers, one row
	local wallButtons: { WallModel.Button } = {}
	if kind == "wall" and ui.mode == "selected" and ui.wallActions ~= nil and ui.targets == nil then
		wallButtons = (ui.wallActions :: WallModel.Model).buttons
	end
	if #wallButtons > 0 then
		contentW += layout.spacer + layout.gap
		children.WallGap = e("Frame", {
			LayoutOrder = nextOrder(),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(layout.spacer, 1),
		})
		for _, wb in wallButtons do
			local wallX = contentW + Metrics.PAD
			children["Wall_" .. wb.tool] = e(ToolButton, {
				order = nextOrder(),
				size = size,
				width = width,
				make = WALL_ICON[wb.tool],
				bg = theme.panel,
				fg = if wb.tool == "remove" then theme.over else theme.secondaryIcon,
				cost = wb.cost,
				locked = wb.refused,
				onPress = function()
					showTag(wb.tool, wallX)
				end,
				onMouseEnter = function()
					hoverTag(wb.tool, wallX)
				end,
				onMouseLeave = hoverLeave,
				onActivated = function(button: GuiObject)
					if wb.refused then
						Shake.play(button)
					end
					if props.onWallAction ~= nil then
						props.onWallAction(wb.tool, wb.refused)
					end
				end,
			})
			contentW += width + layout.gap
		end
	end
	if removeButton ~= nil then
		local rb = removeButton :: LadderModel.Button
		contentW += layout.spacer + layout.gap
		children.Gap = e("Frame", {
			LayoutOrder = nextOrder(),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(layout.spacer, 1),
		})
		local removeX = contentW + Metrics.PAD
		children.Remove = e(ToolButton, {
			order = nextOrder(),
			size = size,
			width = width,
			make = TIER_ICON.remove,
			bg = if rb.locked then theme.tierLocked else tierColor(theme, "remove"),
			fg = theme.tileInk,
			tile = true,
			ring = if ui.armed == "remove" then theme.accent else nil,
			scale = if ui.armed == "remove" then ARMED_SCALE else nil,
			cost = rb.cost,
			locked = rb.locked,
			onPress = function()
				showTag("remove", removeX)
			end,
			lockIcon = rb.lockIcon,
			onActivated = function(button: GuiObject)
				onTier(rb, button)
			end,
			onInputBegan = function(_rbx: GuiObject, input: InputObject)
				onLockPress(rb, input)
			end,
			onInputEnded = function(_rbx: GuiObject, input: InputObject)
				onLockRelease(input)
			end,
			onInputChanged = onLockMove,
			onMouseEnter = function()
				hoverTag("remove", removeX)
				onLockEnter(rb)
			end,
			onMouseLeave = function()
				hoverLeave()
				onLockLeave()
			end,
		})
		contentW += width + layout.gap
	end

	-- Fits, or scrolls horizontally, no wider than the space between the catalog button and the
	-- right margin.
	contentW = math.max(contentW - layout.gap, 1)
	local beltW = math.min(contentW, layout.maxW)

	local showPicker = ui.mode == "previewing"
		and ui.preview ~= nil
		and #Ladder.options(
				kind,
				ui.preview.tier,
				itemId,
				if kind == "ceiling" and ui.target ~= nil
					then LadderModel.currentCeilingFinish({ ui.target }, ui.snapshot, ZoneClient.startLook)
					else nil,
				ui.target ~= nil and LadderModel.isDeckTargets({ ui.target }, ui.snapshot)
			)
			> 0

	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		[React.Change.AbsoluteSize] = function(rbx: Frame)
			setAreaW(rbx.AbsoluteSize.X)
		end,
	}, {
		Belt = e("ScrollingFrame", {
			Visible = BeltLayout.beltVisible(ui.mode, ui.drawerOpen),
			ref = scrollRef,
			AnchorPoint = Vector2.new(0, 1),
			-- the belt buttons line up with the catalog button; the cost labels sit above them
			Position = UDim2.new(0, SafeEdges.beltLeft(edges) - Metrics.PAD, 1, -(edges.bottomLeft.y - Metrics.PAD)),
			Size = UDim2.fromOffset(beltW + 2 * Metrics.PAD, beltH + 2 * Metrics.PAD),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.fromOffset(contentW + 2 * Metrics.PAD, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			ScrollingDirection = Enum.ScrollingDirection.X,
			ScrollBarThickness = 3,
			ClipsDescendants = true,
		}, {
			Row = e("Frame", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(Metrics.PAD, Metrics.PAD),
				Size = UDim2.fromOffset(contentW, beltH),
			}, children),
		}),
		Tag = tagEl,
		Picker = if showPicker
			then e(OptionPicker, {
				kind = kind,
				target = target,
				targets = targets,
				snapshot = ui.snapshot,
				preview = ui.preview,
				size = size,
				maxWidth = BeltLayout.pickerMaxWidth(screenW, small, SafeEdges.beltLeft(edges), edges.bottomRight.x),
				viewportY = viewport.Y,
			})
			else nil,
	})
end

return ToolBelt
