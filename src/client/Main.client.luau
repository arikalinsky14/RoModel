--!strict
-- Client entry. Disables character controls, waits for the plot, starts every client module and
-- runs the one input router (decision 26): touch and mouse button 1 go through one Gestures
-- instance, and each gesture is offered to placement, then selection, then the camera.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local React = require(ReplicatedStorage.Packages.React)
local Gestures = require(ReplicatedStorage.Shared.input.Gestures)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ladder = require(ReplicatedStorage.Shared.reno.Ladder)
local CeilingId = require(ReplicatedStorage.Shared.zones.CeilingId)
local LadderModel = require(ReplicatedStorage.Shared.ui.LadderModel)
local Scope = require(ReplicatedStorage.Shared.zones.Scope)
local ZoneClient = require("./round/ZoneClient")
local Store = require(ReplicatedStorage.Shared.ui.Store)
local Types = require(ReplicatedStorage.Shared.Types)
local CatalogTabs = require(ReplicatedStorage.Shared.ui.CatalogTabs)
local Catalog = require(ReplicatedStorage.Shared.furniture.Catalog)
local Cutaway = require("./camera/Cutaway")
local RoomMarks = require("./camera/RoomMarks")
local RoofGuard = require("./camera/RoofGuard")
local CeilingGuard = require("./camera/CeilingGuard")
local DollhouseCamera = require("./camera/DollhouseCamera")
local InputActions = require("./input/InputActions")
local ArmedOutline = require("./selection/ArmedOutline")
local LightController = require("./lighting/LightController")
local PlacementController = require("./placement/PlacementController")
local RenovateController = require("./renovate/RenovateController")
local RevealEffect = require("./renovate/RevealEffect")
local RoundClient = require("./round/RoundClient")
local AutoPlay = require("./dev/AutoPlay")
local ShowcaseTour = require("./round/ShowcaseTour")
local LobbyTour = require("./round/LobbyTour")
local AvatarHider = require("./round/AvatarHider")
local SelectionController = require("./selection/SelectionController")
local WallToolController = require("./wall/WallToolController")
local GuiHit = require("./ui/GuiHit")
local Hud = require("./ui/Hud")
local Icons = require("./ui/Icons")
local NoticeModel = require(ReplicatedStorage.Shared.ui.NoticeModel)
local Report = require(ReplicatedStorage.Shared.ui.Report)
local BriefCard = require("./ui/react/BriefCard")
local SurpriseNotice = require("./ui/react/SurpriseNotice")
local InfoCard = require("./ui/react/InfoCard")
local LobbyScreen = require("./ui/react/LobbyScreen")
local Mount = require("./ui/react/Mount")
local SettingsSheet = require("./ui/react/SettingsSheet")
local Theme = require("./ui/Theme")
local SettingsArgs = require(ReplicatedStorage.Shared.ui.SettingsArgs)
local ToolBelt = require("./ui/react/ToolBelt")
local WallBelt = require("./ui/react/WallBelt")
local TopBar = require("./ui/react/TopBar")
local UiStore = require("./ui/UiStore")
local ResultsScreen = require("./ui/react/ResultsScreen")
local VoteBar = require("./ui/react/VoteBar")

local MOUSE_ID = "mouse"

local player = Players.LocalPlayer

-- 1. Character controls off, so WASD pans the camera.
task.spawn(function()
	pcall(function()
		local scripts = player:WaitForChild("PlayerScripts")
		local module = scripts:WaitForChild("PlayerModule", 10)
		if module then
			local playerModule: any = (require :: any)(module)
			playerModule:GetControls():Disable()
		end
	end)
end)

-- 2. Remotes, and the snapshot listener before the plot wait so no push is missed.
local remotes = Remotes.get()
local snapshot: Types.Snapshot = {
	placements = {},
	surfaces = {},
	canUndo = false,
	canRedo = false,
	spent = 0,
	budget = 0,
	fixes = {},
	revealed = {},
	locked = false,
	walls = { removed = {}, added = {}, doors = {}, closed = {} },
}
local applySnapshot: ((Types.Snapshot) -> ())? = nil
local gotSnapshot = false
remotes.PlacementsChanged.OnClientEvent:Connect(function(s: Types.Snapshot)
	if type(s) ~= "table" or type(s.placements) ~= "table" then
		return
	end
	snapshot = s
	gotSnapshot = true
	if applySnapshot then
		applySnapshot(s)
	end
end)

-- 3. Plot hand-off (decision 25).
while player:GetAttribute("PlotOrigin") == nil do
	player:GetAttributeChangedSignal("PlotOrigin"):Wait()
end
local origin = player:GetAttribute("PlotOrigin") :: CFrame
local roomId = player:GetAttribute("RoomId")
local slot = player:GetAttribute("PlotSlot")
-- the plot hand-off names the zone the plot was built with (a zone id, validated by ZoneClient)
if not ZoneClient.apply(roomId) and roomId ~= ZoneClient.id() then
	warn("Main: unknown room " .. tostring(roomId) .. ", using " .. ZoneClient.id())
end
local plot = workspace:WaitForChild("Plots"):WaitForChild("Plot_" .. tostring(slot))
ShowcaseTour.setOwnSlot(slot :: number)
LobbyTour.setHouse(plot, origin)
local roomModel = plot:WaitForChild("Room") :: Model
local furniture = plot:WaitForChild("Furniture") :: Folder

-- Info card source: "hold" (touch, hides on finger up) or "hover" (mouse, hides 0.3 s after the
-- cursor leaves). The belt shows its own lock info and is not tracked here.
local HOVER_INTERVAL = 0.1
local HOVER_HIDE = 0.3
local tracked: { [any]: Vector2 } = {}
local infoSource: "hold" | "hover" | nil = nil
local hoverLastSeen = 0
local function clearInfo()
	infoSource = nil
	UiStore.set({ info = Store.CLEAR })
end
local function showHoverInfo(id: string)
	hoverLastSeen = os.clock()
	local current = UiStore.get().info
	if current ~= nil and current.kind == "lock" then
		return
	end
	if current ~= nil and current.kind == "target" and current.id == id then
		infoSource = "hover"
		return
	end
	infoSource = "hover"
	UiStore.set({ info = { kind = "target", id = id } })
end

-- 4. Start the modules.
DollhouseCamera.start(ZoneClient.get(), origin)
-- arrow panning and Q/E turning yield to placement, which uses those keys
DollhouseCamera.setKeysEnabled(function()
	return not PlacementController.isActive()
end)
Cutaway.start(roomModel, origin, ZoneClient.get())
RoomMarks.start(ZoneClient.get(), origin)
RoofGuard.start(plot, roomModel)
LightController.setViewed(plot) -- the own house is on view until a tour takes over
CeilingGuard.start()
-- Eye mode (phase 6 decision 4): ceilings of the own house show, the cutaway rests, the roof stays
-- hidden. Leaving (zoom out, new zone, idle spin) puts all three back.
-- the ceilings fade from the camera height against the ceiling plane, so nothing pops at the eye
-- mode threshold and zooming out of eye mode never shows slab tops. The cutaway rests only while the
-- camera is under the plane.
local ceilingsHidden = true
local function updateCeilings()
	if not ShowcaseTour.isActive() and not LobbyTour.isWalking() then
		local fade = DollhouseCamera.ceilingFade()
		CeilingGuard.setFade(plot, fade)
		Cutaway.setSuspended(DollhouseCamera.underCeiling())
		local hidden = fade <= 0
		if hidden ~= ceilingsHidden then
			ceilingsHidden = hidden
			SelectionController.refreshVisibility()
		end
	end
end
DollhouseCamera.onChanged(updateCeilings)
DollhouseCamera.onEyeChanged(function(on: boolean)
	-- while the showcase owns the guard (ShowcaseTour active, the toured house shows its ceilings)
	-- the own plot's ceilings are left alone
	updateCeilings()
	if ShowcaseTour.isActive() then
		Cutaway.setSuspended(on)
	end
	if not ShowcaseTour.isActive() then
		LightController.setEye(on) -- the tour sets the light eye itself while it walks
	end
	PlacementController.setEye(on)
	if not on then
		-- a ceiling cannot be seen or tapped outside eye mode: its selection, outline, label and
		-- ladder go. select(nil) puts the HUD back to idle (clear() leaves the mode alone, so the
		-- belt would stay up with the ceiling's costs)
		for _, id in SelectionController.selectedAll() do
			if CeilingId.is(id) then
				SelectionController.select(nil)
				break
			end
		end
	end
	SelectionController.refreshVisibility()
end)
-- Wall edits change the rooms: every module that reads them takes the rebuilt live zone. (The wall
-- models themselves are picked up by Cutaway's own ChildAdded watch.)
ZoneClient.onGeometry(function(zone: Types.ZoneDef)
	PlacementController.setRoom(zone)
	SelectionController.setRoom(zone)
	DollhouseCamera.setRoom(zone)
	Cutaway.setZone(zone)
	RoomMarks.start(zone, origin)
	-- the wall tool reads the snapshot's walls, so applySnapshot's setSnapshot is its one evaluation
end)
-- Theme (decision F4): wait up to 3 s for SettingsLoaded so the HUD never flashes the wrong theme,
-- then follow the player attribute "Theme". Unknown values are ignored.
local ECHO_IGNORE = 2 -- seconds after a tap that differing server Theme updates are ignored
local PICK_LIMIT = 4 -- matches the server limit: 4 taps per 10 s
local PICK_WINDOW = 10
local lastPick: { mode: Theme.Mode, at: number }? = nil
local pickTimes: { number } = {}
do
	local deadline = os.clock() + 3
	while player:GetAttribute("SettingsLoaded") ~= true and os.clock() < deadline do
		task.wait(0.05)
	end
	local function applyTheme()
		local mode = SettingsArgs.parseTheme(player:GetAttribute("Theme"))
		if mode == nil then
			return
		end
		-- late echoes of older picks must not flicker the theme right after a tap
		if lastPick ~= nil and mode ~= lastPick.mode and os.clock() - lastPick.at < ECHO_IGNORE then
			return
		end
		Theme.set(mode)
	end
	applyTheme()
	player:GetAttributeChangedSignal("Theme"):Connect(applyTheme)
end
local hud = Hud.new()
-- the first time eye mode is within reach the camera itself nudges toward the room (DollhouseCamera)
-- keep the handle so later tasks can render into it and unmount it
-- the item whose replacement the next catalog pick chooses (set by the belt's Replace)
local pendingReplace: string? = nil
local function buildTree(phase: Types.RoundPhase?): any
	local renovating = phase == "renovate"
	return React.createElement(React.Fragment, nil, {
		LobbyScreen = React.createElement(LobbyScreen),
		BriefCard = React.createElement(BriefCard),
		TopBar = if renovating then React.createElement(TopBar) else nil,
		SurpriseNotice = if renovating then React.createElement(SurpriseNotice) else nil,
		SettingsSheet = React.createElement(SettingsSheet, {
			onOpen = function()
				hud:closeCatalog()
			end,
			onDebug = function(action: string, arg: any)
				task.spawn(function()
					pcall(function()
						remotes.Debug:InvokeServer(action, arg)
					end)
				end)
			end,
			onPick = function(mode: Theme.Mode)
				local now = os.clock()
				local kept: { number } = {}
				for _, t in pickTimes do
					if now - t < PICK_WINDOW then
						table.insert(kept, t)
					end
				end
				pickTimes = kept
				if #pickTimes >= PICK_LIMIT then
					return
				end
				table.insert(pickTimes, now)
				lastPick = { mode = mode, at = now }
				Theme.set(mode)
				remotes.SetTheme:FireServer(mode)
			end,
		}),
		VoteBar = if phase == "showcase" then React.createElement(VoteBar, { ownSlot = slot }) else nil,
		ResultsScreen = if phase == "results" then React.createElement(ResultsScreen, { ownSlot = slot }) else nil,
		InfoCard = if renovating then React.createElement(InfoCard.Card) else nil,
		ToolBelt = if renovating
			then React.createElement(ToolBelt, {
				onMove = function()
					hud.onMove.fire()
				end,
				onRotate = function(kind: string)
					hud.onRotate.fire(kind)
				end,
				onRemove = function()
					hud.onRemove.fire()
				end,
				onWallAction = function(tool: string, refused: boolean)
					WallToolController.actOnSelection(tool :: any, refused)
				end,
				onReplace = function()
					-- items only: pick the new item from the catalog (pick-to-replace state)
					local id = SelectionController.selected()
					if id ~= nil and UiStore.get().mode == "selected" then
						pendingReplace = id
						local tab: string? = nil
						for _, p in UiStore.get().snapshot.placements do
							if p.id == id then
								local base = Catalog.byId[p.itemId]
								if base ~= nil then
									tab = CatalogTabs.tabOf(base.category)
								end
							end
						end
						hud:openCatalog(tab)
					end
				end,
			})
			else nil,
		WallBelt = if renovating
			then React.createElement(WallBelt, {
				onAction = function(tool: string, refused: boolean)
					WallToolController.action(tool :: any, refused)
				end,
			})
			else nil,
	})
end
-- Outside renovate only the More menu (SettingsSheet) stays mounted.
local reactHandle = Mount.mount(buildTree(nil))
Icons.story(player:WaitForChild("PlayerGui"))
-- Mirror every HUD mode change into the store. A locked snapshot overrides the mode. The
-- selected target id follows the selection; leaving selected or previewing clears it.
local baseSetMode = hud.setMode
-- the whole selection when it holds more than one surface, else nil (cleared in the store)
local function multiTargets(): any
	local all = SelectionController.selectedAll()
	if #all > 1 then
		return all
	end
	return Store.CLEAR
end
local hudMode: Hud.Mode = "idle"
hud.setMode = function(self: Hud.Hud, mode: Hud.Mode)
	hudMode = mode
	baseSetMode(self, mode)
	local patch: { [string]: any } = {}
	if UiStore.get().snapshot.locked then
		patch.mode = "locked"
	elseif mode ~= UiStore.get().mode then
		patch.mode = mode
	end
	if mode == "selected" then
		patch.target = SelectionController.selected() or Store.CLEAR
		patch.targets = multiTargets()
		patch.preview = Store.CLEAR
	elseif mode ~= "previewing" then
		patch.target = Store.CLEAR
		patch.targets = Store.CLEAR
		patch.preview = Store.CLEAR
	end
	-- an armed tier lives only in selected and previewing (decision F8)
	if mode ~= "selected" and mode ~= "previewing" then
		patch.armed = Store.CLEAR
	end
	UiStore.set(patch)
end
-- The belt starts a preview by writing the store; the HUD follows with its previewing cluster.
UiStore.subscribe(function(state: UiStore.UiState)
	if pendingReplace ~= nil and (state.mode ~= "selected" or state.target ~= pendingReplace) then
		pendingReplace = nil
	end
	if state.mode == "previewing" and hudMode ~= "previewing" then
		hudMode = "previewing"
		baseSetMode(hud, "previewing")
	end
end)
PlacementController.start({
	hud = hud,
	camera = DollhouseCamera,
	remotes = remotes,
	room = ZoneClient.get(),
	origin = origin,
	furniture = furniture,
	roomModel = roomModel,
})
SelectionController.start({
	hud = hud,
	remotes = remotes,
	furniture = furniture,
	room = ZoneClient.get(),
	placement = PlacementController,
	roomModel = roomModel,
	cutaway = Cutaway,
	isPreviewing = RenovateController.isPreviewing,
	onSelectionChanged = function()
		if UiStore.get().mode == "selected" then
			UiStore.set({ target = SelectionController.selected() or Store.CLEAR, targets = multiTargets() })
		end
	end,
	onHold = function(id: string)
		-- a mouse hold is already covered by hover; a touch hold shows the card until finger up
		if tracked[MOUSE_ID] ~= nil then
			showHoverInfo(id)
		else
			infoSource = "hold"
			UiStore.set({ info = { kind = "target", id = id } })
		end
	end,
})
WallToolController.start({
	hud = hud,
	remotes = remotes,
	camera = {
		screenToRoom = DollhouseCamera.screenToRoom,
		isEye = function(): boolean
			return DollhouseCamera.isEye()
		end,
	},
	origin = origin,
	furniture = furniture,
	selection = SelectionController,
})
ArmedOutline.start({ furniture = furniture, roomModel = roomModel, zone = ZoneClient.get })
RenovateController.start({
	hud = hud,
	remotes = remotes,
	furniture = furniture,
	roomModel = roomModel,
	selection = SelectionController,
})

-- surprise ids already shown this session: a reveal plays once, never again on undo and redo
local seenReveals: { [string]: boolean } = {}
local noticeFeed = NoticeModel.new()
local revealPhase: Types.RoundPhase? = nil
applySnapshot = function(s: Types.Snapshot)
	-- rooms first: the live zone must follow the walls before anything reads the new snapshot
	ZoneClient.setWalls(s.walls)
	ZoneClient.setStartExtra(s.startExtra)
	PlacementController.setSnapshot(s)
	-- before selection: a preview whose target vanished clears the selection itself
	RenovateController.setSnapshot(s)
	SelectionController.setSnapshot(s)
	WallToolController.setSnapshot(s)
	hud:setCanUndo(s.canUndo and not s.locked)
	hud:setCanRedo(s.canRedo and not s.locked)
	hud:setLocked(s.locked)
	if s.locked then
		-- locked: placement and preview cancelled, selection cleared (camera, info and report stay)
		RenovateController.endQuiet()
		PlacementController.cancel(true)
		WallToolController.stop()
		SelectionController.clear()
		pendingReplace = nil
		hud:setMode("idle")
		UiStore.set({
			snapshot = s,
			armed = Store.CLEAR,
			mode = "locked",
			target = Store.CLEAR,
			preview = Store.CLEAR,
			ghostCost = Store.CLEAR,
		})
	else
		UiStore.set({ snapshot = s, mode = if UiStore.get().mode == "locked" then "idle" else UiStore.get().mode })
	end
end
applySnapshot(snapshot)
-- the snapshot already carries the replaced wall; the blotches cover it for 1.5 s then fade
local seeded = false
local function playReveals(s: Types.Snapshot)
	if not seeded then
		-- the first real snapshot (a rejoin may already hold the mold) only seeds, never plays
		if gotSnapshot then
			seeded = true
			Report.takeNew(seenReveals, s.revealed)
			NoticeModel.seed(noticeFeed, s.revealed)
		end
		return
	end
	for _, r in Report.takeNew(seenReveals, s.revealed) do
		RevealEffect.play(roomModel, r.target, r.good)
	end
	local fresh = NoticeModel.take(noticeFeed, s.revealed)
	if #fresh > 0 then
		UiStore.set({ notices = NoticeModel.enqueue(UiStore.get().notices, fresh) })
	end
end
playReveals(snapshot)
UiStore.subscribe(function(state: UiStore.UiState)
	-- surprise ids repeat between rounds, so a new brief clears what was seen and any old notice
	local phase = if state.round then state.round.phase else nil
	if phase ~= revealPhase then
		revealPhase = phase
		if phase == "brief" then
			table.clear(seenReveals)
			NoticeModel.reset(noticeFeed)
			if #state.notices > 0 then
				UiStore.set({ notices = {} })
			end
		end
	end
	playReveals(state.snapshot)
end)

-- RenovateEndsAt is a server time (workspace:GetServerTimeNow base), set once the round starts.
local function readEndsAt()
	local v = player:GetAttribute("RenovateEndsAt")
	UiStore.set({ endsAt = if type(v) == "number" then v else Store.CLEAR })
end
readEndsAt()
player:GetAttributeChangedSignal("RenovateEndsAt"):Connect(readEndsAt)

-- 5. HUD wiring.
local function invoke(remote: RemoteFunction)
	task.spawn(function()
		local ok, err = pcall(function()
			return remote:InvokeServer()
		end)
		if not ok then
			warn("Main: remote failed: " .. tostring(err))
		end
	end)
end

-- 6. Teaching: pulse the next control, no text.
-- Session start: the catalog button pulses until the first pick or placement.
local firstPlacingDone = false
hud:pulse("catalog")
-- the drawer opens on the category of the room in view
hud:setFocusCategory(function(): Types.Category?
	return CatalogTabs.roomCategory(ZoneClient.get().rooms, Cutaway.focusedRoomId())
end)
hud.onDrawerOpened.connect(function()
	-- opening the catalog puts the armed tool and the wall tool down
	WallToolController.stop()
	UiStore.set({ drawerOpen = true, armed = Store.CLEAR })
end)
hud.onDrawerClosed.connect(function()
	UiStore.set({ drawerOpen = false })
	pendingReplace = nil
end)
hud.onCatalogPick.connect(function(itemId: string, swatch: number, topSwatch: number?)
	if UiStore.get().snapshot.locked then
		return
	end
	hud:stopPulse()
	local replaceId = pendingReplace
	pendingReplace = nil
	-- a pick while previewing restores the preview first (the mode becomes placing)
	WallToolController.stop()
	RenovateController.endQuiet()
	SelectionController.clear()
	UiStore.set({ armed = Store.CLEAR })
	if replaceId ~= nil then
		PlacementController.beginReplace(replaceId, itemId, swatch, topSwatch)
	else
		PlacementController.begin(itemId, swatch, topSwatch)
	end
	if PlacementController.isActive() then
		if not firstPlacingDone then
			hud:pulse("confirm")
		end
	elseif hudMode ~= "idle" then
		hud:setMode("idle")
	end
end)
-- a replace that the server accepted selects the new item
PlacementController.onEnded(function(placedId: string?, replaced: boolean?)
	if replaced and placedId ~= nil then
		task.spawn(function()
			local model = furniture:WaitForChild(placedId, 3)
			if model and not PlacementController.isActive() and UiStore.get().mode == "idle" then
				SelectionController.select(placedId)
			end
		end)
	end
end)
PlacementController.onEnded(function()
	if not firstPlacingDone then
		firstPlacingDone = true
		hud:stopPulse()
	end
end)

-- Round phases (decision 17, phase table). The renovate HUD and the input router work only in
-- renovate. Lobby and brief spin the camera over the player's own house, showcase and results
-- do the same until the tour camera (task 11) takes over. The More menu stays in every phase.
local inRenovate = false
local lastPhase: Types.RoundPhase? = nil
local phaseApplied = false
local function applyPhase(phase: Types.RoundPhase?)
	local renovating = phase == "renovate"
	if phaseApplied and phase == lastPhase then
		return
	end
	phaseApplied = true
	lastPhase = phase
	inRenovate = renovating
	-- walk-throughs while waiting: ends (and restores the dollhouse) before the phase sets up
	LobbyTour.setPhase(phase)
	AvatarHider.setHidden(not renovating) -- no owners or bots to spot while houses are on show
	if renovating then
		reactHandle.root:render(buildTree(phase))
		hud:setVisible(true)
		WallToolController.stop()
		hud:setMode("idle")
		DollhouseCamera.orbit(false)
		DollhouseCamera.setControlEnabled(true)
		-- the round starts on the scope rooms (the lobby spin leaves any yaw), and the cutaway
		-- looks again for wall models: a round reset puts the start walls back even when the
		-- scope is the same as last round's
		DollhouseCamera.reframe()
		Cutaway.rescan()
		if not firstPlacingDone then
			hud:pulse("catalog")
		end
		return
	end
	if phase == "showcase" then
		-- leave eye mode first, while the tour is not yet active: the eye leave hides the own
		-- plot's ceilings, and once the tour runs the showcase owns CeilingGuard (see the eye
		-- listener), so a leave after this point would be skipped and leave them shown
		DollhouseCamera.orbit(true)
		-- the tour camera and the before view take over (task 11)
		local st = RoundClient.state()
		if st and st.show then
			ShowcaseTour.begin(st.show)
		end
	elseif ShowcaseTour.finish() then
		-- results and lobby: the dollhouse camera goes back to the player's own house, orbiting
		DollhouseCamera.start(ZoneClient.get(), origin)
		Cutaway.start(roomModel, origin, ZoneClient.get())
		LightController.setViewed(plot)
	end
	-- leaving renovate (or never in it): drop placement, preview, selection, armed tier and card
	RenovateController.endQuiet()
	PlacementController.cancel(true)
	WallToolController.stop()
	SelectionController.clear()
	pendingReplace = nil
	clearInfo()
	hud:setMode("idle")
	hud:setVisible(false)
	UiStore.set({ armed = Store.CLEAR, target = Store.CLEAR, preview = Store.CLEAR, ghostCost = Store.CLEAR })
	reactHandle.root:render(buildTree(phase))
	DollhouseCamera.setControlEnabled(false)
	DollhouseCamera.orbit(true)
end
ShowcaseTour.setHome(function()
	-- the plot on show is gone: back to the player's own house, orbiting
	DollhouseCamera.start(ZoneClient.get(), origin)
	DollhouseCamera.setControlEnabled(false)
	DollhouseCamera.orbit(true)
	Cutaway.start(roomModel, origin, ZoneClient.get())
	LightController.setViewed(plot)
end)
RoundClient.onChanged(function(s: Types.RoundPublic)
	if s.phase == "showcase" and s.show then
		ShowcaseTour.begin(s.show) -- a later push may refresh the list
	end
	applyPhase(s.phase)
end)
-- A new zone means the server rebuilt this plot's room shell in place. Wait for the room to
-- carry the zone's tag (attributes arrive after the parts they follow), then restart the
-- modules that read the zone. Registered before RoundClient.start so the first brief that
-- changes the zone is not missed.
local zoneRestart = 0
ZoneClient.onChanged(function(zone: Types.ZoneDef)
	zoneRestart += 1
	local mine = zoneRestart
	task.spawn(function()
		local deadline = os.clock() + 5
		while roomModel:GetAttribute("ZoneId") ~= zone.zoneId and os.clock() < deadline do
			task.wait(0.1)
		end
		if mine ~= zoneRestart then
			return
		end
		local timedOut = roomModel:GetAttribute("ZoneId") ~= zone.zoneId
		task.wait() -- one frame for the last children to replicate
		PlacementController.setRoom(zone)
		SelectionController.setRoom(zone)
		-- after the 5 s timeout in renovate the pose is kept: a reset would yank the player's view
		if not (timedOut and inRenovate) then
			DollhouseCamera.start(zone, origin)
		end
		DollhouseCamera.setControlEnabled(inRenovate)
		DollhouseCamera.orbit(not inRenovate)
		Cutaway.start(roomModel, origin, zone)
		RoomMarks.start(zone, origin)
		LobbyTour.zoneChanged()
	end)
end)

RoundClient.start(remotes)
applyPhase(RoundClient.phase())

-- undo and redo restore a live preview first (previewing -> selected), then go to the server
local function undo()
	if not inRenovate then
		return
	end
	UiStore.set({ armed = Store.CLEAR })
	RenovateController.forceRestore()
	invoke(remotes.Undo)
end
local function redo()
	if not inRenovate then
		return
	end
	UiStore.set({ armed = Store.CLEAR })
	RenovateController.forceRestore()
	invoke(remotes.Redo)
end
hud.onUndo.connect(undo)
hud.onRedo.connect(redo)
-- hold B to compare with the before view (touch and mouse hold the vote bar's compare button)
InputActions.bindHold("compare", { Enum.KeyCode.B }, function(held: boolean)
	ShowcaseTour.setCompare(held)
end)
InputActions.bindKey("undo", { Enum.KeyCode.Z }, undo, { "Control" })
InputActions.bindKey("redo", { Enum.KeyCode.Y }, redo, { "Control" })

-- 7. Input router.
local gestures = Gestures.new()
local mouseDown = false

local function kindOf(id: string): ("item" | "wall" | "floor" | "ceiling")?
	local snap = UiStore.get().snapshot
	for _, p in snap.placements do
		if p.id == id then
			return "item"
		end
	end
	for _, sf in snap.surfaces do
		if sf.id == id then
			return sf.kind
		end
	end
	return nil
end

-- Sticky tools (decision F8): a still tap while a tier is armed. Returns true when the tap is
-- fully handled here. A tap on a target the tier does not fit disarms (in selected mode) and returns
-- false, so the normal selection tap runs. Surfaces of the selected kind join or leave the selection.
local function armedTap(x: number, y: number): boolean
	local state = UiStore.get()
	local tier = state.armed
	if tier == nil or state.snapshot.locked or PlacementController.isActive() then
		return false
	end
	if state.mode ~= "selected" and state.mode ~= "previewing" then
		return false
	end
	local id = SelectionController.idAt(x, y)
	if id == nil then
		return true -- empty ground: the preview or selection stays, the tier stays armed
	end
	if not LadderModel.fits(id, state.snapshot, tier) then
		if state.mode == "previewing" then
			return true -- a tap the tier does not fit leaves a live preview alone
		end
		UiStore.set({ armed = Store.CLEAR })
		return false
	end
	local kind = kindOf(id)
	if kind == nil then
		return true
	end
	-- a target outside the scope is never added or previewed (the server would refuse it anyway)
	local zone = ZoneClient.get()
	if kind == "item" then
		local inScope = false
		for _, p in state.snapshot.placements do
			if p.id == id then
				inScope = Scope.hasItem(zone, p)
			end
		end
		if not inScope then
			return true
		end
	elseif not Scope.hasSurface(zone, id) then
		return true
	end
	-- keep the option picked so far when it applies to this kind of target, else the first one
	local function previewOn(ids: { string }, sample: string)
		local itemId: string? = nil
		for _, p in UiStore.get().snapshot.placements do
			if p.id == sample then
				itemId = p.itemId
			end
		end
		local options = Ladder.options(
			kind,
			tier,
			itemId,
			if kind == "ceiling"
				then LadderModel.currentCeilingFinish(ids, UiStore.get().snapshot, ZoneClient.startLook)
				else nil,
			LadderModel.isDeckTargets(ids, UiStore.get().snapshot)
		)
		local option: string? = options[1]
		local cur = state.preview
		if cur ~= nil and cur.option ~= nil and table.find(options, cur.option) ~= nil then
			option = cur.option
		end
		UiStore.set({
			preview = {
				tier = tier,
				option = option,
				delta = LadderModel.optionCostMany(ids, state.snapshot, ZoneClient.get(), tier, option) or 0,
			},
			mode = "previewing",
		})
	end
	-- surfaces of the selected kind: the tap adds the surface to the selection or takes it out, and
	-- the preview follows the whole selection
	local chosen = SelectionController.selectedAll()
	if kind ~= "item" and #chosen > 0 and LadderModel.commonKind(chosen, state.snapshot) == kind then
		if state.mode == "previewing" and #chosen == 1 and chosen[1] == id then
			return true -- the lone previewed surface: a tap on it changes nothing
		end
		RenovateController.forceRestore()
		if SelectionController.toggle(id) then
			local now = SelectionController.selectedAll()
			if #now > 0 then
				if LadderModel.fitsAll(now, UiStore.get().snapshot, tier) then
					previewOn(now, now[1])
				else
					UiStore.set({ armed = Store.CLEAR })
				end
			end
			return true
		end
	end
	if state.mode == "previewing" and id == state.target then
		return true
	end
	RenovateController.forceRestore()
	SelectionController.select(id)
	previewOn({ id }, id)
	return true
end

local function dispatch(events: { Gestures.Event })
	if not inRenovate then
		return
	end
	for _, e in events do
		-- only a still tap acts on an armed tier; drags and holds never reach here as taps
		if e.type == "tap" and armedTap(e.x, e.y) then
			continue
		end
		-- any tap while previewing restores the preview first, then acts as in selected mode
		-- a hold restores a live preview on purpose, like a tap: it selects the target
		-- with a tier armed, a hold in a preview only opens the info card: it must not end
		-- a sticky preview or select a target the tier may not fit
		local state = UiStore.get()
		if e.type == "hold" and state.armed ~= nil and state.mode == "previewing" then
			SelectionController.holdInfoOnly(e.x, e.y)
			continue
		end
		if e.type == "tap" or e.type == "hold" then
			RenovateController.forceRestore()
		end
		if PlacementController.handleGesture(e) then
			continue
		end
		-- the wall tool owns taps and one finger drags while it is on; two finger gestures go on
		if WallToolController.handleGesture(e) then
			continue
		end
		if SelectionController.handleGesture(e) then
			continue
		end
		DollhouseCamera.handleGesture(e)
	end
end

-- Cancel for keys and a still right click: placing cancels, a preview cancels (and disarms),
-- otherwise an armed tool in selected mode is put down. Roblox keeps Escape for its own menu on
-- PC, so Backspace and the right click are the dependable routes.
local function cancelAction()
	if not inRenovate then
		return
	end
	if WallToolController.isActive() then
		WallToolController.back()
	elseif PlacementController.isActive() then
		PlacementController.cancel()
	elseif RenovateController.isPreviewing() then
		RenovateController.cancelPreview()
	elseif UiStore.get().armed ~= nil then
		UiStore.set({ armed = Store.CLEAR })
	end
end
InputActions.bindKey("disarm", { Enum.KeyCode.Escape, Enum.KeyCode.Backspace }, function()
	-- placing and previewing have their own bindings; this one covers selected mode
	if not PlacementController.isActive() and not RenovateController.isPreviewing() then
		cancelAction()
	end
end)

-- X steps the wall tool back like Backspace does; it does nothing otherwise
InputActions.bindKey("wall_back", { Enum.KeyCode.X }, function()
	if inRenovate and WallToolController.isActive() then
		WallToolController.back()
	end
end)

-- The Wall card of the structure tab (decision 16): placing and an armed tool end and give way to
-- wall drawing. The drawer closes with the pick. Arming again while it is on does nothing new.
local function armWallTool()
	if not inRenovate or UiStore.get().snapshot.locked or WallToolController.isActive() then
		return
	end
	RenovateController.endQuiet()
	PlacementController.cancel(true)
	SelectionController.clear()
	pendingReplace = nil
	clearInfo()
	UiStore.set({ armed = Store.CLEAR, preview = Store.CLEAR, target = Store.CLEAR, targets = Store.CLEAR })
	WallToolController.enter()
end
hud.onWallPick.connect(armWallTool)

-- A right press and release that never moves past the tap slop is a cancel; a right drag is
-- the camera's orbit and never counts.
local rightStart: Vector2? = nil
local rightMoved = false
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseButton2 and not processed then
		if hud:isOver(input.Position.X, input.Position.Y) then
			return
		end
		rightStart = Vector2.new(input.Position.X, input.Position.Y)
		rightMoved = false
	end
end)
UserInputService.InputChanged:Connect(function(input: InputObject)
	local start = rightStart
	if start ~= nil and input.UserInputType == Enum.UserInputType.MouseMovement then
		local p = Vector2.new(input.Position.X, input.Position.Y)
		if (p - start).Magnitude > Gestures.defaults.tapMaxDistance then
			rightMoved = true
		end
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton2 and rightStart ~= nil then
		local start = rightStart :: Vector2
		rightStart = nil
		local p = Vector2.new(input.Position.X, input.Position.Y)
		if not rightMoved and (p - start).Magnitude <= Gestures.defaults.tapMaxDistance then
			cancelAction()
		end
	end
end)

local function fingerId(input: InputObject): any?
	if input.UserInputType == Enum.UserInputType.Touch then
		return input
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		return MOUSE_ID
	end
	return nil
end

local function feed(id: any, phase: string, input: InputObject)
	if phase == "end" or phase == "cancel" then
		tracked[id] = nil
		-- a touch hold's card hides on finger up
		if id ~= MOUSE_ID and infoSource == "hold" then
			clearInfo()
		end
	else
		tracked[id] = Vector2.new(input.Position.X, input.Position.Y)
	end
	dispatch(gestures:feed(id, phase, input.Position.X, input.Position.Y, os.clock()))
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	local id = fingerId(input)
	if id == nil or processed then
		return
	end
	if hud:isOver(input.Position.X, input.Position.Y) then
		return
	end
	if id == MOUSE_ID then
		mouseDown = true
	end
	feed(id, "begin", input)
end)
UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
	local id: any? = nil
	if input.UserInputType == Enum.UserInputType.Touch then
		id = input
	elseif input.UserInputType == Enum.UserInputType.MouseMovement and mouseDown then
		id = MOUSE_ID
	end
	if id == nil or not tracked[id] then
		return
	end
	if input.UserInputState == Enum.UserInputState.Cancel then
		if id == MOUSE_ID then
			mouseDown = false
		end
		feed(id, "cancel", input)
	elseif not processed then
		feed(id, "move", input)
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	local id = fingerId(input)
	if id == nil or not tracked[id] then
		return
	end
	if id == MOUSE_ID then
		mouseDown = false
	end
	local phase = if input.UserInputState == Enum.UserInputState.Cancel then "cancel" else "end"
	feed(id, phase, input)
end)
RunService.RenderStepped:Connect(function()
	dispatch(gestures:tick(os.clock()))
end)

UserInputService.WindowFocusReleased:Connect(function()
	if infoSource ~= nil then
		clearInfo()
	end
	local pending: { [any]: Vector2 } = table.clone(tracked)
	tracked = {}
	mouseDown = false
	for id, pos in pending do
		dispatch(gestures:feed(id, "cancel", pos.X, pos.Y, os.clock()))
	end
end)

-- Hover info, mouse only: polls at most 10 rays per second while the preferred input is keyboard
-- and mouse. The card hides 0.3 s after the cursor leaves the target. No information is
-- hover-only: a touch hold or a tap reaches the same card.
local hoverClock = 0
RunService.Heartbeat:Connect(function(dt: number)
	if not inRenovate or InputActions.preferred() ~= "KeyboardAndMouse" or WallToolController.isActive() then
		if infoSource == "hover" then
			clearInfo()
		end
		return
	end
	hoverClock += dt
	local now = os.clock()
	if hoverClock >= HOVER_INTERVAL then
		hoverClock = 0
		local loc = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
		local id: string? = nil
		if not GuiHit.over(player.PlayerGui, loc.X, loc.Y) then
			id = SelectionController.idAt(loc.X, loc.Y)
		end
		if id ~= nil then
			showHoverInfo(id)
		end
	end
	if infoSource == "hover" and now - hoverLastSeen >= HOVER_HIDE then
		clearInfo()
	end
end)

-- Studio autopilot: does nothing unless Studio and Workspace attribute AutoPlay is true.
AutoPlay.start()
