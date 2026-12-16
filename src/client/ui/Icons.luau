--!strict
-- Placeholder icons drawn from Frames and UIStroke in the charcoal family style, one stroke
-- weight. Each function returns a square Frame that fills its parent. No glyphs, no images.
local Theme = require("./Theme")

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
	local c = color or Theme.charcoal
	local f = root()
	line(f, 0.2, 0.52, 0.42, 0.74, c)
	line(f, 0.42, 0.74, 0.8, 0.28, c)
	return f
end

function Icons.cross(color: Color3?): Frame
	local c = color or Theme.charcoal
	local f = root()
	line(f, 0.24, 0.24, 0.76, 0.76, c)
	line(f, 0.76, 0.24, 0.24, 0.76, c)
	return f
end

function Icons.arrowUp(color: Color3?): Frame
	return arrow(color or Theme.charcoal, 0, -1)
end

function Icons.arrowDown(color: Color3?): Frame
	return arrow(color or Theme.charcoal, 0, 1)
end

function Icons.arrowLeft(color: Color3?): Frame
	return arrow(color or Theme.charcoal, -1, 0)
end

function Icons.arrowRight(color: Color3?): Frame
	return arrow(color or Theme.charcoal, 1, 0)
end

-- Nearly full turn, head clockwise.
function Icons.rotate(color: Color3?): Frame
	local f = root()
	curvedArrow(f, arc(0.5, 0.5, 0.3, 100, 390, 14), false, color or Theme.charcoal)
	return f
end

function Icons.undo(color: Color3?): Frame
	local f = root()
	curvedArrow(f, arc(0.5, 0.55, 0.28, 420, 180, 10), false, color or Theme.charcoal)
	return f
end

function Icons.redo(color: Color3?): Frame
	local f = root()
	curvedArrow(f, arc(0.5, 0.55, 0.28, 420, 180, 10), true, color or Theme.charcoal)
	return f
end

function Icons.move(color: Color3?): Frame
	local c = color or Theme.charcoal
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
	local c = color or Theme.charcoal
	local f = root()
	box(f, 0.28, 0.38, 0.44, 0.46, c)
	line(f, 0.2, 0.3, 0.8, 0.3, c)
	line(f, 0.4, 0.2, 0.6, 0.2, c)
	line(f, 0.5, 0.48, 0.5, 0.74, c)
	return f
end

-- Grid of four squares.
function Icons.catalog(color: Color3?): Frame
	local c = color or Theme.charcoal
	local f = root()
	box(f, 0.16, 0.16, 0.28, 0.28, c)
	box(f, 0.56, 0.16, 0.28, 0.28, c)
	box(f, 0.16, 0.56, 0.28, 0.28, c)
	box(f, 0.56, 0.56, 0.28, 0.28, c)
	return f
end

function Icons.turnLeft(color: Color3?): Frame
	local f = root()
	curvedArrow(f, arc(0.5, 0.62, 0.3, 190, 350, 8), true, color or Theme.charcoal)
	return f
end

function Icons.turnRight(color: Color3?): Frame
	local f = root()
	curvedArrow(f, arc(0.5, 0.62, 0.3, 190, 350, 8), false, color or Theme.charcoal)
	return f
end

return Icons
