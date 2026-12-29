--!strict
-- UIIcons: chunky 3D icons with a black outline, built from simple parts.
-- A bright viewport sits on a ring of black silhouettes, which makes the outline.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))

local UIIcons = {}

export type Options = { Outline: number?, Colors: { Color3 }? }
type Row = { any }
type Art = { View: { number }, Rows: { Row } }

local rgb = Color3.fromRGB
local PALETTE: { [string]: Color3 } = {
	white = rgb(255, 255, 255), ink = rgb(38, 34, 58), grey = rgb(150, 162, 190), steel = rgb(108, 136, 176), shine = rgb(255, 246, 240),
	red = rgb(255, 52, 92), pink = rgb(255, 122, 150), wine = rgb(150, 18, 62),
	orange = rgb(255, 140, 24), amber = rgb(255, 186, 60), gold = rgb(255, 188, 20), lemon = rgb(255, 232, 92),
	green = rgb(44, 200, 74), lime = rgb(130, 240, 110), forest = rgb(24, 148, 62),
	cyan = rgb(40, 210, 235), blue = rgb(30, 140, 255), sky = rgb(120, 214, 255), navy = rgb(24, 84, 200),
}

-- Rows are { shape, position xyz, size xyz, angles xyz in degrees, colour }.
-- +X is right, +Y is up and +Z faces the viewer. View turns the finished model.
-- Tri: a flat triangle pointing up (width, height, depth).
-- Leaf: a heart with its tip on the position (scale, unused, depth).
-- Arc: a curved band (radius, thickness, depth), then from, to and piece count.
local ART: { [string]: Art } = {
	Shop = { View = { 30, -32, 0 }, Rows = {
		{ "Block", 0, -0.72, 0, 2.1, 0.2, 1.5, 0, 0, 0, "wine" },
		{ "Block", 0, 0, 0.88, 2.4, 1.5, 0.2, 11, 0, 0, "red" },
		{ "Block", 0, 0, -0.88, 2.4, 1.5, 0.2, -11, 0, 0, "wine" },
		{ "Block", 1.16, 0, 0, 0.2, 1.5, 1.8, 0, 0, -11, "red" },
		{ "Block", -1.16, 0, 0, 0.2, 1.5, 1.8, 0, 0, 11, "wine" },
		{ "Block", 0, 0.76, 1.06, 2.9, 0.34, 0.32, 0, 0, 0, "pink" },
		{ "Block", 0, 0.76, -1.06, 2.9, 0.34, 0.32, 0, 0, 0, "pink" },
		{ "Block", 1.34, 0.76, 0, 0.32, 0.34, 2.4, 0, 0, 0, "pink" },
		{ "Block", -1.34, 0.76, 0, 0.32, 0.34, 2.4, 0, 0, 0, "pink" },
		{ "Block", -0.6, -0.08, 0.98, 0.26, 0.95, 0.12, 11, 0, 0, "wine" },
		{ "Block", 0, -0.08, 0.98, 0.26, 0.95, 0.12, 11, 0, 0, "wine" },
		{ "Block", 0.6, -0.08, 0.98, 0.26, 0.95, 0.12, 11, 0, 0, "wine" },
		{ "Block", 1.26, -0.08, 0.4, 0.12, 0.95, 0.26, 0, 0, -11, "wine" },
		{ "Block", 1.26, -0.08, -0.4, 0.12, 0.95, 0.26, 0, 0, -11, "wine" },
		{ "Block", 1.34, 1.35, 0, 0.26, 1.1, 0.36, 0, 0, 0, "steel" },
		{ "Block", -1.34, 1.35, 0, 0.26, 1.1, 0.36, 0, 0, 0, "steel" },
		{ "Block", 0, 1.98, 0, 2.94, 0.3, 0.38, 0, 0, 0, "steel" },
		{ "Block", -0.5, 2.0, 0.2, 1.3, 0.12, 0.04, 0, 0, 0, "white" },
		{ "Block", -0.75, 0.8, 1.23, 0.9, 0.12, 0.04, 0, 0, 0, "white" },
	} },
	Settings = { View = { 14, -22, 0 }, Rows = {
		{ "Arc", 0, 0, 0, 0.72, 0.6, 0.5, 0, 360, 12, "sky" },
		{ "Block", 1.12, 0.00, 0, 0.5, 0.44, 0.56, 0, 0, 0, "steel" },
		{ "Block", 0.79, 0.79, 0, 0.5, 0.44, 0.56, 0, 0, 45, "steel" },
		{ "Block", 0.00, 1.12, 0, 0.5, 0.44, 0.56, 0, 0, 90, "steel" },
		{ "Block", -0.79, 0.79, 0, 0.5, 0.44, 0.56, 0, 0, 135, "steel" },
		{ "Block", -1.12, 0.00, 0, 0.5, 0.44, 0.56, 0, 0, 180, "steel" },
		{ "Block", -0.79, -0.79, 0, 0.5, 0.44, 0.56, 0, 0, 225, "steel" },
		{ "Block", -0.00, -1.12, 0, 0.5, 0.44, 0.56, 0, 0, 270, "steel" },
		{ "Block", 0.79, -0.79, 0, 0.5, 0.44, 0.56, 0, 0, 315, "steel" },
	} },
	Rebirth = { View = { 16, -18, 0 }, Rows = {
		{ "Arc", 0, 0, 0, 1.15, 0.62, 0.7, 25, 135, 7, "lime" },
		{ "Tri", -1.13, 0.3, 0, 1.5, 1.05, 0.7, 0, 0, 165, "lime" },
		{ "Arc", 0, 0, 0, 1.15, 0.62, 0.7, 205, 315, 7, "cyan" },
		{ "Tri", 1.13, -0.3, 0, 1.5, 1.05, 0.7, 0, 0, -15, "cyan" },
		{ "Arc", 0, 0, 0.36, 1.27, 0.14, 0.06, 55, 105, 4, "white" },
		{ "Arc", 0, 0, 0.36, 1.03, 0.14, 0.06, 235, 285, 4, "white" },
	} },
	Backpack = { View = { 12, -24, 0 }, Rows = {
		{ "Block", 0, -0.1, 0, 2.3, 2.6, 1.3, 0, 0, 0, "orange" },
		{ "Block", 0, 0.95, 0.12, 2.5, 0.9, 1.5, 0, 0, 0, "red" },
		{ "Block", 0, -0.7, 0.85, 1.6, 1.1, 0.5, 0, 0, 0, "amber" },
		{ "Block", 0, -0.35, 1.14, 1.6, 0.16, 0.1, 0, 0, 0, "wine" },
		{ "Block", 0, 0.62, 0.95, 0.44, 0.7, 0.2, 0, 0, 0, "gold" },
		{ "Block", 1.34, -0.6, 0, 0.5, 1.2, 0.9, 0, 0, 0, "amber" },
		{ "Block", -1.34, -0.6, 0, 0.5, 1.2, 0.9, 0, 0, 0, "amber" },
		{ "Block", 0, 1.62, 0, 0.9, 0.26, 0.3, 0, 0, 0, "ink" },
	} },
	Slingshot = { View = { 8, -20, -8 }, Rows = {
		{ "Block", 0, -1.25, 0, 0.7, 2, 0.7, 0, 0, 0, "orange" },
		{ "Block", 0.62, 0.35, 0, 0.62, 1.8, 0.62, 0, 0, -28, "orange" },
		{ "Block", -0.62, 0.35, 0, 0.62, 1.8, 0.62, 0, 0, 28, "orange" },
		{ "Block", 1.02, 1.1, 0, 0.8, 0.5, 0.8, 0, 0, -28, "gold" },
		{ "Block", -1.02, 1.1, 0, 0.8, 0.5, 0.8, 0, 0, 28, "gold" },
		{ "Block", 0.52, 0.86, 0.5, 1.15, 0.24, 0.24, 0, 32, 20, "red" },
		{ "Block", -0.52, 0.86, 0.5, 1.15, 0.24, 0.24, 0, -32, -20, "red" },
		{ "Ball", 0, 0.78, 0.9, 0.9, 1.1, 0.9, 0, 0, 0, "white" },
	} },
	Odds = { View = { 32, -36, 8 }, Rows = {
		{ "Block", 0, 0, 0, 2.2, 2.2, 2.2, 0, 0, 0, "white" },
		{ "Cylinder", 0, 1.1, 0, 0.08, 0.74, 0.74, 0, 0, 90, "red" },
		{ "Cylinder", -0.58, 0.58, 1.1, 0.08, 0.5, 0.5, 0, 90, 0, "ink" },
		{ "Cylinder", 0.58, 0.58, 1.1, 0.08, 0.5, 0.5, 0, 90, 0, "ink" },
		{ "Cylinder", 0, 0, 1.1, 0.08, 0.5, 0.5, 0, 90, 0, "ink" },
		{ "Cylinder", -0.58, -0.58, 1.1, 0.08, 0.5, 0.5, 0, 90, 0, "ink" },
		{ "Cylinder", 0.58, -0.58, 1.1, 0.08, 0.5, 0.5, 0, 90, 0, "ink" },
		{ "Cylinder", 1.1, 0.58, 0.58, 0.08, 0.5, 0.5, 0, 0, 0, "ink" },
		{ "Cylinder", 1.1, 0, 0, 0.08, 0.5, 0.5, 0, 0, 0, "ink" },
		{ "Cylinder", 1.1, -0.58, -0.58, 0.08, 0.5, 0.5, 0, 0, 0, "ink" },
	} },
	Cash = { View = { 34, -34, 0 }, Rows = {
		{ "Block", 0, -0.62, 0, 2.9, 0.54, 1.6, 0, 0, 0, "forest" },
		{ "Block", 0.06, 0, 0, 2.9, 0.54, 1.6, 0, 5, 0, "green" },
		{ "Block", 0, 0.62, 0, 2.9, 0.54, 1.6, 0, -4, 0, "green" },
		{ "Block", 0, -0.31, 0, 2.7, 0.1, 1.45, 0, 0, 0, "ink" },
		{ "Block", 0, 0.31, 0, 2.7, 0.1, 1.45, 0, 0, 0, "ink" },
		{ "Block", 0, 0.9, 0, 2.5, 0.06, 1.2, 0, -4, 0, "lime" },
		{ "Block", 0, 0, 0, 0.8, 1.92, 1.78, 0, 0, 0, "gold" },
		{ "Block", -0.18, 0.02, 0, 0.18, 1.94, 1.82, 0, 0, 0, "lemon" },
	} },
	Strength = { View = { 14, -26, 24 }, Rows = {
		{ "Cylinder", 0, 0, 0, 4.9, 0.5, 0.5, 0, 0, 0, "grey" },
		{ "Cylinder", 0, 0, 0, 1.3, 0.64, 0.64, 0, 0, 0, "steel" },
		{ "Cylinder", 1.2, 0, 0, 0.62, 2.3, 2.3, 0, 0, 0, "orange" },
		{ "Cylinder", -1.2, 0, 0, 0.62, 2.3, 2.3, 0, 0, 0, "orange" },
		{ "Cylinder", 1.72, 0, 0, 0.5, 1.65, 1.65, 0, 0, 0, "ink" },
		{ "Cylinder", -1.72, 0, 0, 0.5, 1.65, 1.65, 0, 0, 0, "ink" },
		{ "Cylinder", 2.0, 0, 0, 0.1, 1.05, 1.05, 0, 0, 0, "amber" },
		{ "Cylinder", 1.2, 0, 0, 0.2, 2.36, 2.36, 0, 0, 0, "amber" },
		{ "Cylinder", -1.2, 0, 0, 0.2, 2.36, 2.36, 0, 0, 0, "amber" },
	} },
	Luck = { View = { 12, -16, -8 }, Rows = {
		{ "Block", 0.34, -1.1, -0.2, 0.28, 1.3, 0.3, 0, 0, 14, "forest" },
		{ "Block", 0.62, -1.85, -0.2, 0.28, 0.7, 0.3, 0, 0, 32, "forest" },
		{ "Leaf", 0, 0, 0, 1.25, 0, 0.6, 0, 0, 45, "green" },
		{ "Leaf", 0, 0, 0, 1.25, 0, 0.6, 0, 0, 135, "green" },
		{ "Leaf", 0, 0, 0, 1.25, 0, 0.6, 0, 0, 225, "green" },
		{ "Leaf", 0, 0, 0, 1.25, 0, 0.6, 0, 0, 315, "green" },
		{ "Ball", 0, 0, 0.24, 0.5, 0.5, 0.4, 0, 0, 0, "lime" },
	} },
	Trail = { View = { 0, 0, 0 }, Rows = {
		{ "Tri", -0.42, -0.42, -0.1, 1.5, 3.3, 0.5, 0, 0, 135, "second" },
		{ "Tri", -0.62, 0.34, -0.2, 0.62, 2.1, 0.4, 0, 0, 135, "second" },
		{ "Tri", 0.34, -0.62, -0.2, 0.62, 2.1, 0.4, 0, 0, 135, "second" },
		{ "Tri", -0.02, -0.02, 0.2, 0.8, 2.1, 0.3, 0, 0, 135, "mid" },
		{ "Ball", 0.72, 0.72, 0.2, 1.75, 1.75, 1.75, 0, 0, 0, "first" },
		{ "Ball", 0.48, 1.05, 1.0, 0.5, 0.34, 0.2, 0, 0, 30, "white" },
	} },
	XP = { View = { 10, -14, 0 }, Rows = {
		{ "Tri", 0, 0.72, 0, 2.9, 1.44, 0.8, 0, 0, 0, "blue" },
		{ "Tri", 0, -0.72, 0, 2.9, 1.44, 0.8, 0, 0, 180, "navy" },
		{ "Tri", 0, 0.5, 0.42, 2.0, 1.0, 0.12, 0, 0, 0, "sky" },
		{ "Tri", 0, -0.5, 0.42, 2.0, 1.0, 0.12, 0, 0, 180, "blue" },
		{ "Block", -0.62, 0.68, 0.46, 0.95, 0.12, 0.06, 0, 0, 45, "white" },
	} },
	Star = { View = { 10, -16, 6 }, Rows = {
		{ "Star", 0, 0, 0, 1.6, 0, 0.7, 0, 0, 0, "gold" },
		{ "Star", 0, 0, 0.36, 1.05, 0, 0.12, 0, 0, 0, "lemon" },
		{ "Ball", -0.3, 0.32, 0.44, 0.5, 0.2, 0.1, 0, 0, 40, "white" },
	} },
	Distance = { View = { 10, -22, -34 }, Rows = {
		{ "Ball", 0, -1.75, 0, 0.8, 1.6, 0.8, 0, 0, 0, "orange" },
		{ "Ball", 0, -1.6, 0.2, 0.46, 1.0, 0.6, 0, 0, 0, "lemon" },
		{ "Tri", -0.72, -0.85, 0, 1.0, 1.3, 0.3, 0, 0, 0, "red" },
		{ "Tri", 0.72, -0.85, 0, 1.0, 1.3, 0.3, 0, 0, 0, "red" },
		{ "Ball", 0, 0.75, 0, 1.3, 2.3, 1.3, 0, 0, 0, "red" },
		{ "Cylinder", 0, -0.1, 0, 1.75, 1.36, 1.36, 0, 0, 90, "white" },
		{ "Cylinder", 0, -1.05, 0, 0.3, 1.1, 1.1, 0, 0, 90, "steel" },
		{ "Cylinder", 0, 0.2, 0.66, 0.16, 0.86, 0.86, 0, 90, 0, "steel" },
		{ "Cylinder", 0, 0.2, 0.74, 0.1, 0.58, 0.58, 0, 90, 0, "sky" },
	} },
}

local function angles(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local SHAPES: { [string]: Enum.PartType } = { Cylinder = Enum.PartType.Cylinder, Wedge = Enum.PartType.Wedge }

local function part(model: Model, shape: string, at: CFrame, size: Vector3, color: Color3)
	local item = Instance.new("Part")
	item.Anchored = true
	item.Material = Enum.Material.SmoothPlastic
	item.TopSurface, item.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	item.Shape = SHAPES[shape] or Enum.PartType.Block
	item.Color, item.Size, item.CFrame = color, size, at
	if shape == "Ball" then
		-- A sphere mesh can be stretched; a Ball part can't.
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = item
	end
	item.Parent = model
end

local function triangle(model: Model, at: CFrame, width: number, height: number, depth: number, color: Color3)
	local half = Vector3.new(depth, height, width / 2)
	part(model, "Wedge", at * CFrame.new(-width / 4, 0, 0) * angles(0, 90, 0), half, color)
	part(model, "Wedge", at * CFrame.new(width / 4, 0, 0) * angles(0, -90, 0), half, color)
end

local function build(model: Model, view: CFrame, row: Row, color: Color3)
	local shape = row[1]
	local a, b, c = row[5], row[6], row[7]
	local spot = view * CFrame.new(row[2], row[3], row[4])
	if shape == "Arc" then
		local from, to, count = row[8], row[9], row[10]
		local step = (to - from) / count
		local length = 2 * (a + b / 2) * math.tan(math.rad(step / 2)) + 0.02
		for index = 1, count do
			local turn = angles(0, 0, from + (index - 0.5) * step)
			part(model, "Block", spot * turn * CFrame.new(a, 0, 0), Vector3.new(b, length, c), color)
		end
		return
	end
	local at = spot * angles(row[8], row[9], row[10])
	if shape == "Tri" then
		triangle(model, at, a, b, c, color)
	elseif shape == "Leaf" then
		for _, side in { -1, 1 } do
			part(model, "Ball", at * CFrame.new(side * 0.36 * a, 0.92 * a, 0), Vector3.new(0.86 * a, 0.86 * a, c), color)
		end
		triangle(model, at * CFrame.new(0, 0.45 * a, 0) * angles(0, 0, 180), 1.36 * a, 0.9 * a, c * 0.8, color)
		part(model, "Ball", at * CFrame.new(-0.36 * a, 1.0 * a, c * 0.42), Vector3.new(0.42 * a, 0.34 * a, c * 0.3), color:Lerp(PALETTE.white, 0.45))
	elseif shape == "Star" then
		-- Five points round a pentagon, which is itself five triangles.
		local inner = a * 0.46
		local base, reach = 2 * inner * math.sin(math.rad(36)), inner * math.cos(math.rad(36))
		for index = 0, 4 do
			local turn = at * angles(0, 0, index * 72)
			triangle(model, turn * CFrame.new(0, (a + reach) / 2, 0), base, a - reach, c, color)
			triangle(model, turn * CFrame.new(0, reach / 2, 0) * angles(0, 0, 180), base, reach, c, color)
		end
	else
		part(model, shape, at, Vector3.new(a, b, c), color)
	end
end

local function makeModel(kind: string, colors: { Color3 }?): Model
	local model = Instance.new("Model")
	if kind == "Egg" then
		local egg = PetFactory.createEgg(GameConfig.Biomes[1].Egg, 1) :: BasePart
		local pieces: { BasePart } = { egg }
		for _, item in egg:GetDescendants() do
			if item:IsA("BasePart") then
				table.insert(pieces, item)
			elseif item:IsA("JointInstance") then
				item:Destroy()
			end
		end
		local turn = angles(8, 0, 12) * egg.CFrame:Inverse()
		local places = {}
		for index, item in pieces do
			places[index] = turn * item.CFrame
		end
		for index, item in pieces do
			item.Anchored = true
			item.CFrame = places[index]
		end
		egg.Parent = model
		return model
	end
	local art = ART[kind] or ART.Star
	local first = colors and colors[1] or PALETTE.lemon
	local second = colors and (colors[2] or colors[1]) or PALETTE.orange
	local own = { first = first, second = second, mid = first:Lerp(second, 0.4) }
	local view = angles(art.View[1], art.View[2], art.View[3])
	for _, row in art.Rows do
		build(model, view, row, own[row[11]] or PALETTE[row[11]])
	end
	return model
end

-- How far a part reaches from its centre along the world axes.
local function reachOf(item: BasePart): Vector3
	local cf, half = item.CFrame, item.Size / 2
	local x, y, z = cf.XVector * half.X, cf.YVector * half.Y, cf.ZVector * half.Z
	local function along(axis: string): number
		local i, j, k = (x :: any)[axis], (y :: any)[axis], (z :: any)[axis]
		if item:IsA("MeshPart") or item:FindFirstChildOfClass("SpecialMesh") then
			return math.sqrt(i * i + j * j + k * k)
		elseif (item :: any).Shape == Enum.PartType.Cylinder then
			return math.abs(i) + math.sqrt(j * j + k * k)
		end
		return math.abs(i) + math.abs(j) + math.abs(k)
	end
	return Vector3.new(along("X"), along("Y"), along("Z"))
end

local FOV, MARGIN, COPIES = 10, 0.06, 12

-- Looks straight at the model from far away, sized so it just fits the square.
local function frameUp(model: Model, border: number): CFrame
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			local reach = reachOf(item)
			low, high = low:Min(item.Position - reach), high:Max(item.Position + reach)
		end
	end
	local size = high - low
	local half = math.max(size.X, size.Y) / 2 / (1 - 2 * border)
	local distance = half / math.tan(math.rad(FOV / 2)) + size.Z / 2
	return CFrame.new((low + high) / 2 + Vector3.new(0, 0, distance))
end

function UIIcons.make(kind: string, size: number, props: any?, parent: Instance?, options: Options?): Frame
	local host = Instance.new("Frame")
	host.Name = "Icon"
	host.BackgroundTransparency = 1
	host.BorderSizePixel = 0
	host.Active = false
	host.AnchorPoint = Vector2.new(0.5, 0.5)
	host.Position = UDim2.fromScale(0.5, 0.5)
	host.Size = UDim2.fromOffset(size, size)
	for key, value in props or {} :: any do
		(host :: any)[key] = value
	end

	local outline = (options and options.Outline or math.max(size * 0.045, 2)) / size
	local model = makeModel(kind, options and options.Colors)
	local lens = frameUp(model, MARGIN + outline)
	local function viewport(): ViewportFrame
		local view = Instance.new("ViewportFrame")
		view.BackgroundTransparency = 1
		view.BorderSizePixel = 0
		view.Active = false
		view.Size = UDim2.fromScale(1, 1)
		view.Ambient = rgb(180, 180, 180)
		view.LightColor = PALETTE.white
		view.LightDirection = Vector3.new(0.7, -1.6, -1)
		local camera = Instance.new("Camera")
		camera.FieldOfView = FOV
		camera.CFrame = lens
		camera.Parent = view
		view.CurrentCamera = camera
		return view
	end

	if outline > 0 then
		for index = 1, COPIES do
			local angle = index / COPIES * math.pi * 2
			local shadow = viewport()
			shadow.Name = "Outline"
			shadow.ImageColor3 = Color3.new()
			shadow.Position = UDim2.fromScale(math.cos(angle) * outline, math.sin(angle) * outline)
			model:Clone().Parent = shadow
			shadow.Parent = host
		end
	end
	local art = viewport()
	art.Name = "Art"
	art.ZIndex = 2
	model.Parent = art
	art.Parent = host
	host.Parent = parent
	return host
end

return UIIcons
