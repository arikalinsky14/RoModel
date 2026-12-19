--!strict
-- Placeholder icons drawn from Frames and UIStroke in the ink family style, one stroke
-- weight. Each function returns a square Frame that fills its parent. No glyphs, no images.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require("./Theme")
local IconAssets = require(ReplicatedStorage.Shared.ui.IconAssets)
local IconNames = require(ReplicatedStorage.Shared.ui.IconNames)

local W = Theme.iconStroke

local Icons = {}

local function root(): Frame
	local f = Instance.new("Frame")
	f.Name = "Icon"
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 1)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = f
	return f
end

-- Image icon (icons plan decision 1): the same root Frame as the drawn icons, holding two white-mask
-- ImageLabels tinted by ink and accent. Accent nil draws both layers in ink. Nil when no asset exists for the key.
Icons.IMAGE_GLYPH_FRACTION = 0.72

function Icons.image(key: string, ink: Color3, accent: Color3?): Frame?
	local entry = IconAssets[key]
	if entry == nil then
		return nil
	end
	local f = root()
	-- Hosts size glyph holders for drawn icons (60% of the button); hosts widen to IMAGE_GLYPH_SCALE for these.
	f:SetAttribute("ImageGlyph", true)
	local function layer(name: string, id: string, color: Color3, order: number)
		local img = Instance.new("ImageLabel")
		img.Name = name
		img.BackgroundTransparency = 1
		img.BorderSizePixel = 0
		img.Size = UDim2.fromScale(1, 1)
		img.Image = id
		img.ImageColor3 = color
		img.ScaleType = Enum.ScaleType.Fit
		img.ZIndex = order
		img.Parent = f
	end
	layer("Ink", entry.ink, ink, 1)
	if entry.accent ~= nil then
		layer("Accent", entry.accent, accent or ink, 2)
	end
	return f
end

-- Coordinates are fractions (0 to 1) of the icon square.
local function line(parent: Instance, ax: number, ay: number, bx: number, by: number, color: Color3)
	local dx, dy = bx - ax, by - ay
	local seg = Instance.new("Frame")
	seg.Name = "Line"
	seg.AnchorPoint = Vector2.new(0.5, 0.5)
	seg.Position = UDim2.fromScale((ax + bx) / 2, (ay + by) / 2)
	seg.Size = UDim2.new(math.sqrt(dx * dx + dy * dy), W, 0, W)
	seg.Rotation = math.deg(math.atan2(dy, dx))
	seg.BorderSizePixel = 0
	seg.BackgroundColor3 = color
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = seg
	seg.Parent = parent
end

local function box(parent: Instance, x: number, y: number, w: number, h: number, color: Color3)
	local f = Instance.new("Frame")
	f.Name = "Box"
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = W
	stroke.Color = color
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = f
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.12, 0)
	corner.Parent = f
	f.Parent = parent
end

-- Arrow head at (tx, ty) pointing along (dx, dy).
local function head(parent: Instance, tx: number, ty: number, dx: number, dy: number, size: number, color: Color3)
	local len = math.sqrt(dx * dx + dy * dy)
	local bx, by = -dx / len, -dy / len
	for _, s in { 1, -1 } do
		local a = math.rad(40 * s)
		local rx = bx * math.cos(a) - by * math.sin(a)
		local ry = bx * math.sin(a) + by * math.cos(a)
		line(parent, tx, ty, tx + rx * size, ty + ry * size, color)
	end
end

local function arc(cx: number, cy: number, r: number, a0: number, a1: number, n: number): { { number } }
	local pts = {}
	for i = 0, n do
		local a = math.rad(a0 + (a1 - a0) * i / n)
		table.insert(pts, { cx + r * math.cos(a), cy + r * math.sin(a) })
	end
	return pts
end

-- Draws the polyline and an arrow head on its last point; mirror flips x.
local function curvedArrow(parent: Instance, pts: { { number } }, mirror: boolean, color: Color3)
	local function mx(x: number): number
		return if mirror then 1 - x else x
	end
	for i = 1, #pts - 1 do
		line(parent, mx(pts[i][1]), pts[i][2], mx(pts[i + 1][1]), pts[i + 1][2], color)
	end
	local a, b = pts[#pts - 1], pts[#pts]
	head(parent, mx(b[1]), b[2], mx(b[1]) - mx(a[1]), b[2] - a[2], 0.2, color)
end

local function arrow(color: Color3, dx: number, dy: number): Frame
	local f = root()
	local tipX, tipY = 0.5 + dx * 0.34, 0.5 + dy * 0.34
	line(f, 0.5 - dx * 0.34, 0.5 - dy * 0.34, tipX, tipY, color)
	head(f, tipX, tipY, dx, dy, 0.24, color)
	return f
end

function Icons.check(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.2, 0.52, 0.42, 0.74, c)
	line(f, 0.42, 0.74, 0.8, 0.28, c)
	return f
end

function Icons.cross(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.24, 0.24, 0.76, 0.76, c)
	line(f, 0.76, 0.24, 0.24, 0.76, c)
	return f
end

function Icons.arrowUp(color: Color3?): Frame
	return arrow(color or Theme.tokens().ink, 0, -1)
end

function Icons.arrowDown(color: Color3?): Frame
	return arrow(color or Theme.tokens().ink, 0, 1)
end

function Icons.arrowLeft(color: Color3?): Frame
	return arrow(color or Theme.tokens().ink, -1, 0)
end

function Icons.arrowRight(color: Color3?): Frame
	return arrow(color or Theme.tokens().ink, 1, 0)
end

-- Turning an item: a nearly full circular arrow around a small square. The square keeps it
-- apart from undo, redo and the straight arrows.
function Icons.rotate(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	curvedArrow(f, arc(0.5, 0.5, 0.4, 120, 400, 16), false, c)
	box(f, 0.38, 0.38, 0.24, 0.24, c)
	return f
end

function Icons.undo(color: Color3?): Frame
	local f = root()
	curvedArrow(f, arc(0.5, 0.55, 0.28, 420, 180, 10), false, color or Theme.tokens().ink)
	return f
end

function Icons.redo(color: Color3?): Frame
	local f = root()
	curvedArrow(f, arc(0.5, 0.55, 0.28, 420, 180, 10), true, color or Theme.tokens().ink)
	return f
end

function Icons.move(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.5, 0.14, 0.5, 0.86, c)
	line(f, 0.14, 0.5, 0.86, 0.5, c)
	head(f, 0.5, 0.12, 0, -1, 0.16, c)
	head(f, 0.5, 0.88, 0, 1, 0.16, c)
	head(f, 0.12, 0.5, -1, 0, 0.16, c)
	head(f, 0.88, 0.5, 1, 0, 0.16, c)
	return f
end

-- Trash can.
function Icons.remove(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.28, 0.38, 0.44, 0.46, c)
	line(f, 0.2, 0.3, 0.8, 0.3, c)
	line(f, 0.4, 0.2, 0.6, 0.2, c)
	line(f, 0.5, 0.48, 0.5, 0.74, c)
	return f
end

-- Grid of four squares.
function Icons.catalog(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.16, 0.16, 0.28, 0.28, c)
	box(f, 0.56, 0.16, 0.28, 0.28, c)
	box(f, 0.16, 0.56, 0.28, 0.28, c)
	box(f, 0.56, 0.56, 0.28, 0.28, c)
	return f
end

-- Outlined circle at (cx, cy) with radius r (fraction of the icon square).
local function ring(parent: Instance, cx: number, cy: number, r: number, color: Color3)
	local f = Instance.new("Frame")
	f.Name = "Ring"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(cx, cy)
	f.Size = UDim2.fromScale(r * 2, r * 2)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = W
	stroke.Color = color
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = f
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = f
	f.Parent = parent
end

-- Sponge: rounded block with pores.
function Icons.sponge(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.14, 0.32, 0.72, 0.38, c)
	ring(f, 0.34, 0.46, 0.05, c)
	ring(f, 0.58, 0.58, 0.05, c)
	ring(f, 0.7, 0.42, 0.04, c)
	return f
end

-- Paint roller: wide drum, arm and handle.
function Icons.roller(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.14, 0.16, 0.66, 0.24, c)
	line(f, 0.8, 0.28, 0.88, 0.28, c)
	line(f, 0.88, 0.28, 0.88, 0.5, c)
	line(f, 0.88, 0.5, 0.5, 0.5, c)
	line(f, 0.5, 0.5, 0.5, 0.64, c)
	box(f, 0.44, 0.64, 0.12, 0.22, c)
	return f
end

-- Sander: flat block with a handle knob on top and grit marks underneath.
function Icons.sander(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.16, 0.5, 0.68, 0.18, c)
	line(f, 0.32, 0.5, 0.4, 0.3, c)
	line(f, 0.68, 0.5, 0.6, 0.3, c)
	line(f, 0.38, 0.3, 0.62, 0.3, c)
	line(f, 0.22, 0.8, 0.3, 0.8, c)
	line(f, 0.46, 0.8, 0.54, 0.8, c)
	line(f, 0.7, 0.8, 0.78, 0.8, c)
	return f
end

-- Cabinet door: panel with an inset and a pull.
function Icons.cabinetDoor(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.22, 0.14, 0.56, 0.72, c)
	box(f, 0.32, 0.24, 0.36, 0.52, c)
	line(f, 0.64, 0.46, 0.64, 0.58, c)
	return f
end

-- Crate: box with a lid line and a cross brace.
function Icons.crate(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.16, 0.22, 0.68, 0.58, c)
	line(f, 0.16, 0.38, 0.84, 0.38, c)
	line(f, 0.26, 0.48, 0.74, 0.72, c)
	return f
end

-- Sledgehammer: long handle with a heavy head, tilted.
function Icons.sledgehammer(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.22, 0.84, 0.62, 0.36, c)
	line(f, 0.44, 0.2, 0.84, 0.5, c)
	line(f, 0.44, 0.2, 0.36, 0.34, c)
	line(f, 0.84, 0.5, 0.76, 0.62, c)
	line(f, 0.36, 0.34, 0.76, 0.62, c)
	return f
end

-- Revert arrow: short hook turning back to the left.
function Icons.revert(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.3, 0.36, 0.64, 0.36, c)
	line(f, 0.64, 0.36, 0.78, 0.5, c)
	line(f, 0.78, 0.5, 0.64, 0.7, c)
	line(f, 0.64, 0.7, 0.3, 0.7, c)
	head(f, 0.2, 0.36, -1, 0, 0.2, c)
	return f
end

-- Clipboard: board, clip and text lines.
function Icons.clipboard(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.22, 0.16, 0.56, 0.7, c)
	box(f, 0.38, 0.1, 0.24, 0.12, c)
	line(f, 0.34, 0.44, 0.66, 0.44, c)
	line(f, 0.34, 0.58, 0.66, 0.58, c)
	line(f, 0.34, 0.72, 0.54, 0.72, c)
	return f
end

-- Gear: ring with eight teeth.
function Icons.gear(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	ring(f, 0.5, 0.5, 0.2, c)
	for i = 0, 7 do
		local a = math.rad(i * 45)
		line(
			f,
			0.5 + math.cos(a) * 0.26,
			0.5 + math.sin(a) * 0.26,
			0.5 + math.cos(a) * 0.38,
			0.5 + math.sin(a) * 0.38,
			c
		)
	end
	return f
end

-- More: three round dots in a row (the menu that holds settings and, later, the other sheets).
function Icons.more(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	for i = -1, 1 do
		local d = Instance.new("Frame")
		d.Name = "Dot"
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Position = UDim2.fromScale(0.5 + i * 0.24, 0.5)
		d.Size = UDim2.fromScale(0.15, 0.15)
		d.BorderSizePixel = 0
		d.BackgroundColor3 = c
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = d
		d.Parent = f
	end
	return f
end

-- Sun: small ring with eight rays.
function Icons.sun(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	ring(f, 0.5, 0.5, 0.17, c)
	for i = 0, 7 do
		local a = math.rad(i * 45)
		line(
			f,
			0.5 + math.cos(a) * 0.27,
			0.5 + math.sin(a) * 0.27,
			0.5 + math.cos(a) * 0.38,
			0.5 + math.sin(a) * 0.38,
			c
		)
	end
	return f
end

-- Moon: crescent drawn as an arc of line segments (outer and inner curve).
function Icons.moon(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	local outer = arc(0.5, 0.5, 0.32, 60, 300, 12)
	local inner = arc(0.66, 0.5, 0.277, 270, 90, 10)
	for i = 1, #outer - 1 do
		line(f, outer[i][1], outer[i][2], outer[i + 1][1], outer[i + 1][2], c)
	end
	for i = 1, #inner - 1 do
		line(f, inner[i][1], inner[i][2], inner[i + 1][1], inner[i + 1][2], c)
	end
	return f
end

function Icons.clock(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	ring(f, 0.5, 0.5, 0.34, c)
	line(f, 0.5, 0.5, 0.5, 0.28, c)
	line(f, 0.5, 0.5, 0.66, 0.58, c)
	return f
end

-- Condition glyphs. Good is the check mark.
function Icons.good(color: Color3?): Frame
	return Icons.check(color)
end

-- Worn: a scuffed plank with short wear marks.
function Icons.worn(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.14, 0.3, 0.72, 0.4, c)
	line(f, 0.28, 0.42, 0.44, 0.42, c)
	line(f, 0.5, 0.56, 0.72, 0.56, c)
	return f
end

-- Damaged: a plank with a jagged crack.
function Icons.damaged(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.14, 0.26, 0.72, 0.48, c)
	line(f, 0.52, 0.26, 0.44, 0.44, c)
	line(f, 0.44, 0.44, 0.58, 0.54, c)
	line(f, 0.58, 0.54, 0.5, 0.74, c)
	return f
end

-- Broken: two halves pulled apart with a gap.
function Icons.broken(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.14, 0.3, 0.44, 0.3, c)
	line(f, 0.14, 0.3, 0.14, 0.7, c)
	line(f, 0.14, 0.7, 0.34, 0.7, c)
	line(f, 0.44, 0.3, 0.36, 0.5, c)
	line(f, 0.36, 0.5, 0.34, 0.7, c)
	line(f, 0.86, 0.3, 0.6, 0.3, c)
	line(f, 0.86, 0.3, 0.86, 0.7, c)
	line(f, 0.86, 0.7, 0.68, 0.7, c)
	line(f, 0.6, 0.3, 0.66, 0.52, c)
	line(f, 0.66, 0.52, 0.68, 0.7, c)
	return f
end

-- Target glyphs.
function Icons.door(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.28, 0.12, 0.44, 0.76, c)
	ring(f, 0.6, 0.5, 0.03, c)
	return f
end

function Icons.counter(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.12, 0.36, 0.88, 0.36, c)
	box(f, 0.18, 0.4, 0.64, 0.42, c)
	line(f, 0.5, 0.4, 0.5, 0.82, c)
	return f
end

-- Category glyphs for the catalog drawer tabs.
function Icons.kitchen(color: Color3?): Frame
	return Icons.counter(color)
end

-- Round table with a plate: top line, two legs, a ring above.
function Icons.dining(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	ring(f, 0.5, 0.3, 0.12, c)
	line(f, 0.14, 0.55, 0.86, 0.55, c)
	line(f, 0.28, 0.55, 0.22, 0.88, c)
	line(f, 0.72, 0.55, 0.78, 0.88, c)
	return f
end

-- Sofa: back, seat and two arms.
function Icons.living(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.2, 0.2, 0.6, 0.3, c)
	box(f, 0.1, 0.4, 0.2, 0.34, c)
	box(f, 0.7, 0.4, 0.2, 0.34, c)
	box(f, 0.28, 0.5, 0.44, 0.24, c)
	line(f, 0.2, 0.74, 0.2, 0.86, c)
	line(f, 0.8, 0.74, 0.8, 0.86, c)
	return f
end

-- Bed: headboard, mattress, pillow and two legs.
function Icons.bedroom(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.1, 0.24, 0.12, 0.5, c)
	box(f, 0.22, 0.5, 0.68, 0.18, c)
	box(f, 0.26, 0.4, 0.2, 0.1, c)
	line(f, 0.16, 0.74, 0.16, 0.86, c)
	line(f, 0.86, 0.68, 0.86, 0.86, c)
	return f
end

-- Bathtub: rim line, rounded body, two feet.
function Icons.bath(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.1, 0.42, 0.9, 0.42, c)
	box(f, 0.14, 0.42, 0.72, 0.3, c)
	line(f, 0.26, 0.72, 0.22, 0.86, c)
	line(f, 0.74, 0.72, 0.78, 0.86, c)
	line(f, 0.24, 0.42, 0.24, 0.16, c)
	return f
end

-- Patio: deck boards under a rail with two posts.
function Icons.deck(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.1, 0.34, 0.9, 0.34, c)
	line(f, 0.2, 0.34, 0.2, 0.62, c)
	line(f, 0.8, 0.34, 0.8, 0.62, c)
	box(f, 0.1, 0.62, 0.8, 0.1, c)
	line(f, 0.24, 0.72, 0.24, 0.86, c)
	line(f, 0.76, 0.72, 0.76, 0.86, c)
	return f
end

-- Table lamp: shade, stem, base.
function Icons.light(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.34, 0.14, 0.66, 0.14, c)
	line(f, 0.34, 0.14, 0.22, 0.46, c)
	line(f, 0.66, 0.14, 0.78, 0.46, c)
	line(f, 0.22, 0.46, 0.78, 0.46, c)
	line(f, 0.5, 0.46, 0.5, 0.82, c)
	line(f, 0.32, 0.86, 0.68, 0.86, c)
	return f
end

-- Potted plant: pot and two leaves.
function Icons.decor(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.3, 0.58, 0.4, 0.28, c)
	line(f, 0.5, 0.58, 0.5, 0.3, c)
	line(f, 0.5, 0.42, 0.26, 0.2, c)
	line(f, 0.5, 0.34, 0.74, 0.14, c)
	return f
end

function Icons.floor(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.1, 0.5, 0.5, 0.3, c)
	line(f, 0.5, 0.3, 0.9, 0.5, c)
	line(f, 0.9, 0.5, 0.5, 0.7, c)
	line(f, 0.5, 0.7, 0.1, 0.5, c)
	line(f, 0.3, 0.4, 0.7, 0.6, c)
	line(f, 0.7, 0.4, 0.3, 0.6, c)
	return f
end

-- Ceiling: a floor diamond seen from below, with a short hanging line (placeholder).
function Icons.ceiling(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.1, 0.4, 0.5, 0.2, c)
	line(f, 0.5, 0.2, 0.9, 0.4, c)
	line(f, 0.9, 0.4, 0.5, 0.6, c)
	line(f, 0.5, 0.6, 0.1, 0.4, c)
	line(f, 0.5, 0.6, 0.5, 0.84, c)
	return f
end

-- Piece glyphs for the info card. Frame: a cabinet box. Handle: a knob on a short stem.
function Icons.frame(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.2, 0.18, 0.6, 0.64, c)
	line(f, 0.2, 0.34, 0.8, 0.34, c)
	return f
end

function Icons.handle(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	ring(f, 0.5, 0.4, 0.16, c)
	line(f, 0.5, 0.56, 0.5, 0.84, c)
	return f
end

-- Wall: a brick pattern.
function Icons.wall(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.14, 0.2, 0.72, 0.6, c)
	line(f, 0.14, 0.5, 0.86, 0.5, c)
	line(f, 0.4, 0.2, 0.4, 0.5, c)
	line(f, 0.64, 0.5, 0.64, 0.8, c)
	return f
end

-- Wall tool: a wall course with a pencil drawing it.
function Icons.wallTool(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.12, 0.62, 0.4, 0.22, c)
	box(f, 0.52, 0.62, 0.36, 0.22, c)
	line(f, 0.3, 0.52, 0.78, 0.14, c)
	line(f, 0.36, 0.6, 0.84, 0.22, c)
	line(f, 0.3, 0.52, 0.22, 0.62, c)
	return f
end

-- Structure tab of the catalog: the wall course.
function Icons.structure(color: Color3?): Frame
	return Icons.wallTool(color)
end

-- Cut door: an empty doorway in a wall (frame, no slab).
function Icons.doorCut(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.1, 0.84, 0.32, 0.84, c)
	line(f, 0.68, 0.84, 0.9, 0.84, c)
	line(f, 0.32, 0.84, 0.32, 0.16, c)
	line(f, 0.68, 0.84, 0.68, 0.16, c)
	line(f, 0.32, 0.16, 0.68, 0.16, c)
	return f
end

-- Close door: the same doorway with the wall filled in.
function Icons.doorClose(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.1, 0.84, 0.9, 0.84, c)
	box(f, 0.32, 0.16, 0.36, 0.68, c)
	line(f, 0.32, 0.4, 0.68, 0.4, c)
	line(f, 0.32, 0.62, 0.68, 0.62, c)
	return f
end

-- Star outline (five points), drawn with the shared stroke.
function Icons.star(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	local pts = {}
	for i = 0, 9 do
		local r = if i % 2 == 0 then 0.46 else 0.19
		local a = math.rad(-90 + i * 36)
		table.insert(pts, { 0.5 + r * math.cos(a), 0.54 + r * math.sin(a) })
	end
	for i = 1, 10 do
		local a, b = pts[i], pts[i % 10 + 1]
		line(f, a[1], a[2], b[1], b[2], c)
	end
	return f
end

-- Star filled: the outline with spokes to every point, so the shape reads as solid.
local drawnStar = Icons.star

function Icons.starFilled(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = drawnStar(c)
	for i = 0, 9 do
		local r = if i % 2 == 0 then 0.4 else 0.17
		local a = math.rad(-90 + i * 36)
		line(f, 0.5, 0.54, 0.5 + r * math.cos(a), 0.54 + r * math.sin(a), c)
	end
	return f
end

-- Compare: two frames side by side with a divider, for the before and after view.
function Icons.compare(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.12, 0.22, 0.76, 0.56, c)
	line(f, 0.5, 0.14, 0.5, 0.86, c)
	line(f, 0.22, 0.5, 0.4, 0.5, c)
	head(f, 0.22, 0.5, -1, 0, 0.14, c)
	line(f, 0.6, 0.5, 0.78, 0.5, c)
	head(f, 0.78, 0.5, 1, 0, 0.14, c)
	return f
end

-- House: roof and walls with a door, for the player's own house in the showcase.
function Icons.house(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	line(f, 0.12, 0.46, 0.5, 0.14, c)
	line(f, 0.5, 0.14, 0.88, 0.46, c)
	box(f, 0.22, 0.44, 0.56, 0.42, c)
	line(f, 0.5, 0.86, 0.5, 0.62, c)
	return f
end

-- Stain: an uneven blotch with a drip.
function Icons.stain(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	ring(f, 0.46, 0.4, 0.26, c)
	line(f, 0.6, 0.62, 0.66, 0.84, c)
	ring(f, 0.7, 0.62, 0.05, c)
	return f
end

-- Room: walls and a floor line, open at the front.
function Icons.room(color: Color3?): Frame
	local c = color or Theme.tokens().ink
	local f = root()
	box(f, 0.16, 0.16, 0.68, 0.56, c)
	line(f, 0.1, 0.84, 0.9, 0.84, c)
	return f
end

-- Story: every icon in a grid, for eyeballing in Studio. Studio only, off unless the Workspace
-- attribute IconStory is true. Returns nil otherwise.
local STORY_NAMES = {
	"check",
	"cross",
	"arrowUp",
	"arrowDown",
	"arrowLeft",
	"arrowRight",
	"rotate",
	"undo",
	"redo",
	"move",
	"remove",
	"catalog",
	"sponge",
	"roller",
	"sander",
	"cabinetDoor",
	"crate",
	"sledgehammer",
	"revert",
	"clipboard",
	"clock",
	"gear",
	"more",
	"sun",
	"moon",
	"good",
	"worn",
	"damaged",
	"broken",
	"door",
	"counter",
	"kitchen",
	"dining",
	"living",
	"bath",
	"light",
	"decor",
	"deck",
	"floor",
	"ceiling",
	"room",
	"star",
	"starFilled",
	"compare",
	"house",
	"stain",
	"frame",
	"handle",
	"wall",
}

function Icons.story(parent: Instance): ScreenGui?
	if not (game:GetService("RunService"):IsStudio() and workspace:GetAttribute("IconStory") == true) then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "IconStory"
	gui.ResetOnSpawn = false
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Theme.tokens().panel
	back.BorderSizePixel = 0
	back.Parent = gui
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(72, 72)
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.Parent = back
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 24)
	pad.PaddingLeft = UDim.new(0, 24)
	pad.Parent = back
	local set: any = Icons
	for i, name in STORY_NAMES do
		local cell = Instance.new("Frame")
		cell.LayoutOrder = i
		cell.BackgroundColor3 = Theme.tokens().track
		cell.BorderSizePixel = 0
		local inset = Instance.new("UIPadding")
		inset.PaddingTop = UDim.new(0, 12)
		inset.PaddingBottom = UDim.new(0, 12)
		inset.PaddingLeft = UDim.new(0, 12)
		inset.PaddingRight = UDim.new(0, 12)
		inset.Parent = cell
		set[name]().Parent = cell
		cell.Parent = back
	end
	gui.Parent = parent
	return gui
end

-- Mapped icons try the uploaded image first and fall back to the drawing above (decision 6).
for fnName, key in IconNames.hud do
	local drawn = (Icons :: any)[fnName] :: (Color3?) -> Frame
	(Icons :: any)[fnName] = function(color: Color3?): Frame
		local tokens = Theme.tokens()
		local ink = color or tokens.ink
		-- On an accent background the caller passes accentInk; the accent layer would vanish, so match it.
		local accent = if ink == tokens.accentInk then ink else tokens.accent
		local img = Icons.image(key, ink, accent)
		if img ~= nil then
			return img
		end
		return drawn(color)
	end
end

return Icons
