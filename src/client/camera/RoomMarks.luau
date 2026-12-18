--!strict
-- Decision F9, trimmed 2026-12-17 (Ari: no room name labels): the scope gets one thin accent
-- outline on its floor, continuous round all its rooms. Built when the plot is known and again when wall edits change the
-- rooms, client only. The parts sit on
-- the floor below every cut wall stub, so they follow the cutaway without any code. Selection
-- raycasts use an Include list and the parts have CanQuery off, so they never block a tap.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local Units = require(ReplicatedStorage.Shared.Units)
local CellOutline = require(ReplicatedStorage.Shared.camera.CellOutline)
local Scope = require(ReplicatedStorage.Shared.zones.Scope)
local Theme = require("../ui/Theme")

local G = Units.GRID
local FOLDER_NAME = "RoomMarks"
local LINE_WIDTH = 0.06 -- meters
-- The floor top sits exactly at the plot origin (HouseBuilder invariant). A sliver a hundredth of a
-- stud above it z-fights away at dollhouse distance, so the line is a clear 0.12 stud slab that starts
-- 0.06 stud above the floor top. Both are in studs; they are not scaled.
local LINE_HEIGHT_STUDS = 0.12
local LIFT_STUDS = 0.06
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
	p.Size = Vector3.new(Units.toStuds(sx), LINE_HEIGHT_STUDS, Units.toStuds(sz))
	p.CFrame = origin * CFrame.new(Units.toStuds(cx), LIFT_STUDS + LINE_HEIGHT_STUDS / 2, Units.toStuds(cz))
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
	-- the scope's rooms only (the rest of the house is drawn plain); a merged room is several rects.
	-- One outline goes round the whole scope: the walls and doorways between scope rooms count as
	-- inside, so a pair like living and entry reads as one area.
	local rects = if zone.scopeRooms ~= nil then Scope.rooms(zone) else zone.rooms
	local cells: CellOutline.Cells = {}
	for _, room in rects do
		local x0, z0 = math.floor(room.min.x / G + 0.5), math.floor(room.min.z / G + 0.5)
		local x1 = math.floor((room.min.x + room.size.x) / G + 0.5) - 1
		local z1 = math.floor((room.min.z + room.size.z) / G + 0.5) - 1
		CellOutline.addRect(cells, x0, z0, x1, z1)
	end
	-- rooms outside the scope stay outside: a wall between them and the scope is not filled
	local blocked: CellOutline.Cells = {}
	for _, room in zone.rooms do
		local x0, z0 = math.floor(room.min.x / G + 0.5), math.floor(room.min.z / G + 0.5)
		local x1 = math.floor((room.min.x + room.size.x) / G + 0.5) - 1
		local z1 = math.floor((room.min.z + room.size.z) / G + 0.5) - 1
		for z = z0, z1 do
			for x = x0, x1 do
				if not CellOutline.has(cells, x, z) then
					CellOutline.add(blocked, x, z)
				end
			end
		end
	end
	local grow = LINE_WIDTH / 2 + INSET
	for i, s in CellOutline.segments(CellOutline.close(cells, 1, blocked)) do
		-- the loop runs clockwise, so the room is on the right of the travel direction
		local dx, dz = s.x1 - s.x0, s.z1 - s.z0
		local len = math.abs(dx) + math.abs(dz)
		local ux, uz = dx / len, dz / len
		local cx = (s.x0 + s.x1) / 2 * G - uz * grow
		local cz = (s.z0 + s.z1) / 2 * G + ux * grow
		local alongX = dx ~= 0
		local length = len * G - 2 * INSET + LINE_WIDTH
		line(
			f,
			"Edge_" .. i,
			origin,
			cx,
			cz,
			if alongX then length else LINE_WIDTH,
			if alongX then LINE_WIDTH else length
		)
	end
	f.Parent = workspace
	folder = f
end

return RoomMarks
