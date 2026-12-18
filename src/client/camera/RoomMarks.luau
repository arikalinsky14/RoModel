--!strict
-- Decision F9, trimmed 2026-12-17 (Ari: no room name labels): each room in scope gets a thin
-- accent outline on its floor. Built when the plot is known and again when wall edits change the
-- rooms, client only. The parts sit on
-- the floor below every cut wall stub, so they follow the cutaway without any code. Selection
-- raycasts use an Include list and the parts have CanQuery off, so they never block a tap.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local Units = require(ReplicatedStorage.Shared.Units)
local Scope = require(ReplicatedStorage.Shared.zones.Scope)
local Theme = require("../ui/Theme")

local FOLDER_NAME = "RoomMarks"
local LINE_WIDTH = 0.06 -- meters
local LINE_HEIGHT = 0.005
local LIFT = 0.003
local INSET = 0.03
local TRANSPARENCY = 0.15

local RoomMarks = {}

local folder: Folder? = nil
local pulsing = false
local PULSE_SECONDS = 0.9

local function flat(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
end

local function line(parent: Instance, name: string, origin: CFrame, cx: number, cz: number, sx: number, sz: number)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(Units.toStuds(sx), Units.toStuds(LINE_HEIGHT), Units.toStuds(sz))
	p.CFrame = origin * CFrame.new(Units.toStuds(cx), Units.toStuds(LIFT + LINE_HEIGHT / 2), Units.toStuds(cz))
	p.Color = Theme.world.outline
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = TRANSPARENCY
	flat(p)
	p.Parent = parent
end

-- Flashes the outlines in the refusal colour and fades them back (a wall edit that would shut a room
-- in). One flash at a time.
function RoomMarks.pulse()
	local f = folder
	if f == nil or pulsing then
		return
	end
	pulsing = true
	local info = TweenInfo.new(PULSE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, p in f:GetChildren() do
		if p:IsA("BasePart") then
			local color, transparency = p.Color, p.Transparency
			p.Color = Theme.world.brick
			p.Transparency = 0
			TweenService:Create(p, info, { Color = color, Transparency = transparency }):Play()
		end
	end
	task.delay(PULSE_SECONDS, function()
		pulsing = false
	end)
end

function RoomMarks.stop()
	pulsing = false
	if folder then
		folder:Destroy()
		folder = nil
	end
end

function RoomMarks.start(zone: Types.ZoneDef, origin: CFrame)
	RoomMarks.stop()
	local f = Instance.new("Folder")
	f.Name = FOLDER_NAME
	-- the scope's rooms only (the rest of the house is drawn plain); a merged room is several rects
	local rects = if zone.scopeRooms ~= nil then Scope.rooms(zone) else zone.rooms
	for i, room in rects do
		local tag = ("%s_%d"):format(room.id, i)
		local x0, z0 = room.min.x + INSET, room.min.z + INSET
		local w, d = room.size.x - 2 * INSET, room.size.z - 2 * INSET
		local cx, cz = x0 + w / 2, z0 + d / 2
		line(f, "Top_" .. tag, origin, cx, z0 + LINE_WIDTH / 2, w, LINE_WIDTH)
		line(f, "Bottom_" .. tag, origin, cx, z0 + d - LINE_WIDTH / 2, w, LINE_WIDTH)
		line(f, "Left_" .. tag, origin, x0 + LINE_WIDTH / 2, cz, LINE_WIDTH, d)
		line(f, "Right_" .. tag, origin, x0 + w - LINE_WIDTH / 2, cz, LINE_WIDTH, d)
	end
	f.Parent = workspace
	folder = f
end

return RoomMarks
