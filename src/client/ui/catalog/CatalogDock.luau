--!strict
-- The bottom catalog dock. Owns the open state, the last tab, the chosen colours, the layout
-- variant (grid or cards, follows the preferred input) and the dock frame. Views (GridView,
-- CardsView) draw inside the frame; Hud is the only user.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.furniture.Catalog)
local CatalogTabs = require(ReplicatedStorage.Shared.ui.CatalogTabs)
local SafeEdges = require(ReplicatedStorage.Shared.ui.SafeEdges)
local StoreModel = require(ReplicatedStorage.Shared.ui.StoreModel)
local Scope = require(ReplicatedStorage.Shared.zones.Scope)
local Types = require(ReplicatedStorage.Shared.Types)
local InputActions = require("../../input/InputActions")
local Theme = require("../Theme")
local CardsView = require("./CardsView")
local GridView = require("./GridView")
local Parts = require("./Parts")
local ZoneClient = require("../../round/ZoneClient")

local CatalogDock = {}

export type Props = {
	gui: ScreenGui,
	bind: (fn: () -> ()) -> (),
	onPick: (itemId: string, swatch: number, top: number?) -> (),
	onWallPick: () -> (),
	onOpened: () -> (),
	onClosed: () -> (),
}

export type Dock = {
	setOpen: (open: boolean, tab: string?) -> (),
	isOpen: () -> boolean,
	setFocusCategory: (fn: () -> Types.Category?) -> (),
	relayout: (edges: SafeEdges.Edges) -> (),
	destroy: () -> (),
}

function CatalogDock.new(props: Props): Dock
	local frame = Instance.new("Frame")
	frame.Name = "Dock"
	frame.AnchorPoint = Vector2.new(0, 1)
	frame.Visible = false
	frame.BorderSizePixel = 0
	Parts.corner(frame)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	props.bind(function()
		local now = Theme.tokens()
		frame.BackgroundColor3 = now.panel
		frame.BackgroundTransparency = now.panelTransparency
		stroke.Color = now.stroke
		stroke.Transparency = now.strokeTransparency
	end)
	frame.Parent = props.gui

	-- the Patio tab shows only while the round's scope has an outdoor room (checked at each open)
	local function currentTabs(): { string }
		local zone = ZoneClient.get()
		local rooms = if zone.scopeRooms ~= nil then Scope.rooms(zone) else zone.rooms
		return CatalogTabs.tabs(Catalog.items, CatalogTabs.hasOutdoor(rooms))
	end
	local tabs = currentTabs()
	local choice = Parts.newChoice()
	local thumbs = Parts.thumbs()
	local focusCategory: (() -> Types.Category?)? = nil
	local lastTab: string? = nil
	local open = false
	local edges: SafeEdges.Edges? = nil
	local variant: StoreModel.Variant = StoreModel.variant(InputActions.preferred())

	local view: Parts.View? = nil
	local binder: Parts.Binder? = nil
	local setOpen: (boolean, string?) -> ()

	-- One repaint hooked into Hud's theme list, forwarded to the live view only.
	props.bind(function()
		if binder then
			binder.run()
		end
	end)

	local function pick(itemId: string)
		-- pick first: a close handler must not clear state the pick still needs
		props.onPick(itemId, choice.swatch[itemId] or 1, choice.top[itemId])
		setOpen(false)
	end
	local function pickWall()
		props.onWallPick()
		setOpen(false)
	end

	local function currentMetrics(e: SafeEdges.Edges): any
		local maxH = 0.45 * e.h
		if variant == "grid" then
			return StoreModel.gridMetrics(e.small, maxH)
		end
		return StoreModel.cardMetrics(e.small, maxH)
	end

	local function layoutView()
		local e, v = edges, view
		if e == nil or v == nil then
			return
		end
		local rect = StoreModel.dockRect({
			w = e.w,
			h = e.h,
			left = SafeEdges.beltLeft(e),
			right = e.bottomRight.x,
			bottom = SafeEdges.beltBottom(e),
			small = e.small,
		}, variant)
		frame.Position = UDim2.new(0, rect.x, 1, -rect.bottom)
		frame.Size = UDim2.fromOffset(rect.w, rect.h)
		v.layout(rect, currentMetrics(e))
	end

	local function destroyView()
		if view then
			view.destroy()
			view = nil
		end
		if binder then
			binder.clear()
			binder = nil
		end
	end

	local function buildView()
		destroyView()
		local made = Parts.binder()
		binder = made
		local make = if variant == "cards" then CardsView.new else GridView.new
		view = make({
			parent = frame,
			bind = made.bind,
			thumbs = thumbs,
			choice = choice,
			tabs = tabs,
			pick = pick,
			pickWall = pickWall,
			close = function()
				setOpen(false)
			end,
			onTab = function(tab: string)
				lastTab = tab
			end,
		})
		layoutView()
	end
	buildView()

	setOpen = function(want: boolean, tab: string?)
		local was = open
		open = want
		frame.Visible = want
		if want and not was then
			props.onOpened()
		elseif was and not want then
			props.onClosed()
		end
		if want and not was then
			local fresh = currentTabs()
			if table.concat(fresh, ",") ~= table.concat(tabs, ",") then
				tabs = fresh
				buildView()
			end
			local cat = if tab ~= nil and table.find(tabs, tab)
				then tab
				else CatalogTabs.defaultTab(tabs, if focusCategory then focusCategory() else nil, lastTab)
			if view then
				view.show(cat)
			end
		end
	end

	-- A live layout switch rebuilds the view on the same tab; colours stay in choice.
	local offPreferred = InputActions.onPreferredChanged(function(preferred: InputActions.Preferred)
		local now = StoreModel.variant(preferred)
		if now == variant then
			return
		end
		variant = now
		buildView()
		if open and view then
			view.show(lastTab)
		end
	end)

	return {
		setOpen = setOpen,
		isOpen = function(): boolean
			return open
		end,
		setFocusCategory = function(fn: () -> Types.Category?)
			focusCategory = fn
		end,
		relayout = function(e: SafeEdges.Edges)
			edges = e
			layoutView()
		end,
		destroy = function()
			offPreferred()
			destroyView()
			thumbs.destroy()
			frame:Destroy()
		end,
	}
end

return CatalogDock
