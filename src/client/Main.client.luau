--!strict
-- Client entry. Disables character controls, waits for the plot, starts every client module and
-- runs the one input router (decision 26): touch and mouse button 1 go through one Gestures
-- instance, and each gesture is offered to placement, then selection, then the camera.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local React = require(ReplicatedStorage.Packages.React)
local Gestures = require(ReplicatedStorage.Shared.input.Gestures)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TestZone = require(ReplicatedStorage.Shared.zones.TestZone)
local Store = require(ReplicatedStorage.Shared.ui.Store)
local Types = require(ReplicatedStorage.Shared.Types)
local Cutaway = require("./camera/Cutaway")
local DollhouseCamera = require("./camera/DollhouseCamera")
local InputActions = require("./input/InputActions")
local PlacementController = require("./placement/PlacementController")
local SelectionController = require("./selection/SelectionController")
local Hud = require("./ui/Hud")
local Icons = require("./ui/Icons")
local Mount = require("./ui/react/Mount")
local ToolBelt = require("./ui/react/ToolBelt")
local TopBar = require("./ui/react/TopBar")
local UiStore = require("./ui/UiStore")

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
}
local applySnapshot: ((Types.Snapshot) -> ())? = nil
remotes.PlacementsChanged.OnClientEvent:Connect(function(s: Types.Snapshot)
	if type(s) ~= "table" or type(s.placements) ~= "table" then
		return
	end
	snapshot = s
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
if roomId ~= TestZone.id then
	warn("Main: unknown room " .. tostring(roomId) .. ", using the test zone")
end
local plot = workspace:WaitForChild("Plots"):WaitForChild("Plot_" .. tostring(slot))
local roomModel = plot:WaitForChild("Room") :: Model
local furniture = plot:WaitForChild("Furniture") :: Folder

-- 4. Start the modules.
DollhouseCamera.start(TestZone, origin)
-- arrow panning and Q/E turning yield to placement, which uses those keys
DollhouseCamera.setKeysEnabled(function()
	return not PlacementController.isActive()
end)
Cutaway.start(roomModel, origin)
local hud = Hud.new()
-- keep the handle so later tasks can render into it and unmount it
local _reactHandle = Mount.mount(React.createElement(React.Fragment, nil, {
	TopBar = React.createElement(TopBar),
	ToolBelt = React.createElement(ToolBelt, {
		onMove = function()
			hud.onMove.fire()
		end,
		onRotate = function(kind: string)
			hud.onRotate.fire(kind)
		end,
		onRemove = function()
			hud.onRemove.fire()
		end,
	}),
}))
Icons.story(player:WaitForChild("PlayerGui"))
-- Mirror every HUD mode change into the store. A locked snapshot overrides the mode. The
-- selected target id follows the selection; leaving selected or previewing clears it.
local baseSetMode = hud.setMode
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
		patch.preview = Store.CLEAR
	elseif mode ~= "previewing" then
		patch.target = Store.CLEAR
		patch.preview = Store.CLEAR
	end
	UiStore.set(patch)
end
-- The belt starts a preview by writing the store; the HUD follows with its previewing cluster.
UiStore.subscribe(function(state: UiStore.UiState)
	if state.mode == "previewing" and hudMode ~= "previewing" then
		hudMode = "previewing"
		baseSetMode(hud, "previewing")
	end
end)
PlacementController.start({
	hud = hud,
	camera = DollhouseCamera,
	remotes = remotes,
	room = TestZone,
	origin = origin,
	furniture = furniture,
})
SelectionController.start({
	hud = hud,
	remotes = remotes,
	furniture = furniture,
	room = TestZone,
	placement = PlacementController,
	roomModel = roomModel,
	cutaway = Cutaway,
})

applySnapshot = function(s: Types.Snapshot)
	PlacementController.setSnapshot(s)
	SelectionController.setSnapshot(s)
	hud:setCanUndo(s.canUndo)
	hud:setCanRedo(s.canRedo)
	if s.locked then
		UiStore.set({
			snapshot = s,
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
local firstPlacingDone = false
hud:pulse("catalog")
hud.onCatalogPick.connect(function(itemId: string, swatch: number)
	hud:stopPulse()
	SelectionController.clear()
	PlacementController.begin(itemId, swatch)
	if not firstPlacingDone and PlacementController.isActive() then
		hud:pulse("confirm")
	end
end)
PlacementController.onEnded(function()
	if not firstPlacingDone then
		firstPlacingDone = true
		hud:stopPulse()
	end
end)

hud.onUndo.connect(function()
	invoke(remotes.Undo)
end)
hud.onRedo.connect(function()
	invoke(remotes.Redo)
end)
InputActions.bindKey("undo", { Enum.KeyCode.Z }, function()
	invoke(remotes.Undo)
end, { "Control" })
InputActions.bindKey("redo", { Enum.KeyCode.Y }, function()
	invoke(remotes.Redo)
end, { "Control" })

-- 7. Input router.
local gestures = Gestures.new()
local tracked: { [any]: Vector2 } = {}
local mouseDown = false

local function dispatch(events: { Gestures.Event })
	for _, e in events do
		if PlacementController.handleGesture(e) then
			continue
		end
		if SelectionController.handleGesture(e) then
			continue
		end
		DollhouseCamera.handleGesture(e)
	end
end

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
	local pending: { [any]: Vector2 } = table.clone(tracked)
	tracked = {}
	mouseDown = false
	for id, pos in pending do
		dispatch(gestures:feed(id, "cancel", pos.X, pos.Y, os.clock()))
	end
end)
