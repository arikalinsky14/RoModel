--!strict
-- Decision F9: each room in scope gets a thin accent outline on its floor and its name painted
-- on the floor part near the centre. Built once when the plot is known, client only. The parts are tiny and
-- sit on the floor, below every cut wall stub, so they follow the cutaway without any code.
-- Selection raycasts use an Include list, so these parts are never hit; they also have CanQuery
-- off and the SurfaceGui is not Active, so they never block a tap.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local Units = require(ReplicatedStorage.Shared.Units)
local Theme = require("../ui/Theme")
local CameraMath = require(ReplicatedStorage.Shared.camera.CameraMath)
local FloorLabel = require(ReplicatedStorage.Shared.camera.FloorLabel)

local FOLDER_NAME = "RoomMarks"
local LINE_WIDTH = 0.06 -- meters
local LINE_HEIGHT = 0.005
local LIFT = 0.003
local INSET = 0.03
local TRANSPARENCY = 0.15
local NAME_ASPECT = 4 -- width over depth of the name part
local NAME_TEXT_TRANSPARENCY = 0.35
local PIXELS_PER_STUD = 40
local FLOOR_WAIT = 10 -- seconds to wait for the server-built floor part

local RoomMarks = {}

local folder: Folder? = nil
local nameGuis: { SurfaceGui } = {}
type NameEntry = {
	label: TextLabel,
	floor: BasePart,
	floorCenter: { x: number, z: number },
	floorSize: { x: number, z: number },
	room: Types.RoomRect,
	widthM: number,
}
local nameLabels: { NameEntry } = {}
local yawConn: RBXScriptConnection? = nil
local lastYaw = CameraMath.DEFAULT_YAW
local YAW_EPS = 1 -- degrees
local generation = 0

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

-- The name lives on the room's own server-built floor part (no second surface to z-fight).
local function placeLabel(e: NameEntry, yaw: number, rotation: number)
	local room = e.room
	local cx, cz = FloorLabel.nearPos(
		{ x = room.min.x + room.size.x / 2, z = room.min.z + room.size.z / 2 },
		{ x = room.size.x, z = room.size.z },
		yaw,
		e.widthM,
		rotation
	)
	local px, py = FloorLabel.scalePos(e.floorCenter, e.floorSize, { x = cx, z = cz })
	e.label.Position = UDim2.fromScale(px, py)
	e.label.Rotation = rotation
end

local function nameLabel(floor: BasePart, room: Types.RoomRect, origin: CFrame, distance: number)
	local rel = origin:ToObjectSpace(floor.CFrame).Position
	local fx, fz = Units.toMeters(rel.X), Units.toMeters(rel.Z)
	local sx, sz = Units.toMeters(floor.Size.X), Units.toMeters(floor.Size.Z)
	local widthM = FloorLabel.textWidth(room.size.x, distance)
	local widthPx = Units.toStuds(widthM) * PIXELS_PER_STUD
	local gui = Instance.new("SurfaceGui")
	gui.Name = "RoomName_" .. room.id
	gui.Adornee = floor
	gui.Face = Enum.NormalId.Top
	gui.Active = false
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.Parent = floor
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Size = UDim2.fromOffset(widthPx, widthPx / NAME_ASPECT)
	label.BackgroundTransparency = 1
	label.FontFace = Theme.fontBold
	label.Text = room.name
	label.TextScaled = true
	label.TextColor3 = Theme.world.markText
	label.TextTransparency = NAME_TEXT_TRANSPARENCY
	label.Active = false
	label.Parent = gui
	local entry: NameEntry = {
		label = label,
		floor = floor,
		floorCenter = { x = fx, z = fz },
		floorSize = { x = sx, z = sz },
		room = room,
		widthM = widthM,
	}
	placeLabel(entry, CameraMath.DEFAULT_YAW, FloorLabel.rotationForYaw(CameraMath.DEFAULT_YAW))
	table.insert(nameLabels, entry)
	return gui
end

-- Camera yaw in the zone's frame (CameraMath convention: forward = (sin yaw, cos yaw)).
local function cameraYaw(origin: CFrame): number?
	local cam = workspace.CurrentCamera
	if not cam then
		return nil
	end
	local f = origin:VectorToObjectSpace(cam.CFrame.LookVector)
	if f.X * f.X + f.Z * f.Z < 1e-6 then
		return nil
	end
	return math.deg(math.atan2(f.X, f.Z))
end

function RoomMarks.stop()
	if yawConn then
		yawConn:Disconnect()
		yawConn = nil
	end
	table.clear(nameLabels)
	for _, g in nameGuis do
		g:Destroy()
	end
	table.clear(nameGuis)
	if folder then
		folder:Destroy()
		folder = nil
	end
end

function RoomMarks.start(zone: Types.ZoneDef, origin: CFrame, roomModel: Instance)
	RoomMarks.stop()
	generation += 1
	local mine = generation
	local distance = CameraMath.default(zone).distance
	local f = Instance.new("Folder")
	f.Name = FOLDER_NAME
	for _, room in zone.rooms do
		local x0, z0 = room.min.x + INSET, room.min.z + INSET
		local w, d = room.size.x - 2 * INSET, room.size.z - 2 * INSET
		local cx, cz = x0 + w / 2, z0 + d / 2
		line(f, "Top_" .. room.id, origin, cx, z0 + LINE_WIDTH / 2, w, LINE_WIDTH)
		line(f, "Bottom_" .. room.id, origin, cx, z0 + d - LINE_WIDTH / 2, w, LINE_WIDTH)
		line(f, "Left_" .. room.id, origin, x0 + LINE_WIDTH / 2, cz, LINE_WIDTH, d)
		line(f, "Right_" .. room.id, origin, x0 + w - LINE_WIDTH / 2, cz, LINE_WIDTH, d)
		task.spawn(function()
			local floor = roomModel:WaitForChild("Floor_" .. room.id, FLOOR_WAIT)
			if mine ~= generation or not floor or not floor:IsA("BasePart") then
				return
			end
			table.insert(nameGuis, nameLabel(floor, room, origin, distance))
		end)
	end
	f.Parent = workspace
	folder = f
	lastYaw = CameraMath.DEFAULT_YAW
	yawConn = RunService.RenderStepped:Connect(function()
		local yaw = cameraYaw(origin)
		if not yaw then
			return
		end
		local d = math.abs((yaw - lastYaw + 180) % 360 - 180)
		if d < YAW_EPS then
			return
		end
		lastYaw = yaw
		local rotation = FloorLabel.rotationForYaw(yaw)
		for _, e in nameLabels do
			placeLabel(e, yaw, rotation)
		end
	end)
end

return RoomMarks
