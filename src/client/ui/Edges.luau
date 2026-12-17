--!strict
-- The live screen-edge anchors for the HUD (maths in shared/ui/SafeEdges). Reads the device safe
-- insets through a hidden probe ScreenGui (ScreenInsets.DeviceSafeInsets, full size) and the
-- Roblox top bar rect from GuiService.TopbarInset, and recomputes when the viewport, the top bar
-- or the probe changes. One module, so the plain Hud and every React bar agree.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SafeEdges = require(ReplicatedStorage.Shared.ui.SafeEdges)
local Viewport = require(ReplicatedStorage.Shared.ui.Viewport)

local Edges = {}

local listeners: { (SafeEdges.Edges) -> () } = {}
local current: SafeEdges.Edges? = nil
local signature = ""
local probe: Frame? = nil
local ref: Frame? = nil -- full screen, no insets: the origin and size the probe is measured against
local started = false

local function viewportSize(): Vector2
	local cam = workspace.CurrentCamera
	return if cam then cam.ViewportSize else Vector2.new(1280, 720)
end

local function read(): SafeEdges.Input
	local vp = viewportSize()
	local safe: SafeEdges.Insets = { left = 0, right = 0, top = 0, bottom = 0 }
	local p, r = probe, ref
	if p ~= nil and r ~= nil and p.AbsoluteSize.X > 0 and p.AbsoluteSize.Y > 0 and r.AbsoluteSize.X > 0 then
		-- Measured against the full-screen reference, so whatever origin AbsolutePosition uses
		-- (inset-adjusted or not) cancels out.
		local pos, size = p.AbsolutePosition - r.AbsolutePosition, p.AbsoluteSize
		local full = r.AbsoluteSize
		safe = {
			left = math.max(0, pos.X),
			top = math.max(0, pos.Y),
			right = math.max(0, full.X - pos.X - size.X),
			bottom = math.max(0, full.Y - pos.Y - size.Y),
		}
	end
	local tb = GuiService.TopbarInset
	return {
		w = vp.X,
		h = vp.Y,
		safe = safe,
		topbar = { minX = tb.Min.X, minY = tb.Min.Y, maxX = tb.Max.X, maxY = tb.Max.Y },
		small = Viewport.isSmall(vp.Y),
	}
end

local function sign(i: SafeEdges.Input): string
	return string.format(
		"%.1f,%.1f|%.1f,%.1f,%.1f,%.1f|%.1f,%.1f,%.1f,%.1f",
		i.w,
		i.h,
		i.safe.left,
		i.safe.right,
		i.safe.top,
		i.safe.bottom,
		i.topbar.minX,
		i.topbar.minY,
		i.topbar.maxX,
		i.topbar.maxY
	)
end

local function refresh()
	local input = read()
	local sig = sign(input)
	if sig == signature and current ~= nil then
		return
	end
	signature = sig
	local nextEdges = SafeEdges.compute(input)
	current = nextEdges
	for _, fn in table.clone(listeners) do
		fn(nextEdges)
	end
end

local function probeGui(name: string, insets: Enum.ScreenInsets, playerGui: PlayerGui): Frame
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ScreenInsets = insets
	gui.IgnoreGuiInset = true
	local frame = Instance.new("Frame")
	frame.Name = "Probe"
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Active = false
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = gui
	gui.Parent = playerGui
	return frame
end

local function start()
	if started then
		return
	end
	started = true
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	ref = probeGui("EdgeRef", Enum.ScreenInsets.None, playerGui)
	local frame = probeGui("EdgeProbe", Enum.ScreenInsets.DeviceSafeInsets, playerGui)
	probe = frame

	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(refresh)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(refresh)
	local camConn: RBXScriptConnection? = nil
	local function watchCamera()
		if camConn then
			camConn:Disconnect()
			camConn = nil
		end
		local cam = workspace.CurrentCamera
		if cam then
			camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
		end
		refresh()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	watchCamera()
end

-- The current edges (computed on first use).
function Edges.get(): SafeEdges.Edges
	start()
	if current == nil then
		refresh()
	end
	return current :: SafeEdges.Edges
end

-- Calls fn with the new edges whenever they change. Returns a disconnect function.
function Edges.onChanged(fn: (SafeEdges.Edges) -> ()): () -> ()
	start()
	table.insert(listeners, fn)
	return function()
		local i = table.find(listeners, fn)
		if i then
			table.remove(listeners, i)
		end
	end
end

return Edges
