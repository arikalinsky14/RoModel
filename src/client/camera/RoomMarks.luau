--!strict
-- Decision F9: each room in scope gets a thin accent outline on its floor and its name painted
-- flat near the centre. Built once when the plot is known, client only. The parts are tiny and
-- sit on the floor, below every cut wall stub, so they follow the cutaway without any code.
-- Selection raycasts use an Include list, so these parts are never hit; they also have CanQuery
-- off and the SurfaceGui is not Active, so they never block a tap.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Units = require(ReplicatedStorage.Shared.Units)
local Theme = require("../ui/Theme")

local FOLDER_NAME = "RoomMarks"
local LINE_WIDTH = 0.06 -- meters
local LINE_HEIGHT = 0.005
local LIFT = 0.003
local INSET = 0.03
local TRANSPARENCY = 0.15
local NAME_FRACTION = 1 / 3 -- of the room width
local NAME_ASPECT = 4 -- width over depth of the name part
local NAME_TEXT_TRANSPARENCY = 0.25

local RoomMarks = {}

local folder: Folder? = nil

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

local function nameLabel(parent: Instance, room: Types.RoomRect, origin: CFrame)
	local width = room.size.x * NAME_FRACTION
	local depth = width / NAME_ASPECT
	local p = Instance.new("Part")
	p.Name = "Name_" .. room.id
	p.Size = Vector3.new(Units.toStuds(width), Units.toStuds(LINE_HEIGHT), Units.toStuds(depth))
	p.CFrame = origin
		* CFrame.new(
			Units.toStuds(room.min.x + room.size.x / 2),
			Units.toStuds(LIFT + LINE_HEIGHT / 2),
			Units.toStuds(room.min.z + room.size.z / 2)
		)
	p.Transparency = 1
	flat(p)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.Active = false
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(400, 400 / NAME_ASPECT)
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Theme.fontBold
	label.Text = room.name
	label.TextScaled = true
	label.TextColor3 = Theme.world.markText
	label.TextTransparency = NAME_TEXT_TRANSPARENCY
	label.TextStrokeColor3 = Theme.world.markStroke
	label.TextStrokeTransparency = 0.7
	label.Active = false
	label.Parent = gui
	p.Parent = parent
end

function RoomMarks.stop()
	if folder then
		folder:Destroy()
		folder = nil
	end
end

function RoomMarks.start(zone: Types.ZoneDef, origin: CFrame)
	RoomMarks.stop()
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
		nameLabel(f, room, origin)
	end
	f.Parent = workspace
	folder = f
end

return RoomMarks
