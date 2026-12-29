--!strict
-- MapKit: the building helpers every map builder shares.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Biomes = require(ReplicatedStorage.Modules.BiomeConfig)

local MapKit = {}

local INK = Color3.fromRGB(28, 20, 46)
local WHITE = Color3.new(1, 1, 1)
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local BALL, CYLINDER = Enum.PartType.Ball, Enum.PartType.Cylinder
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- stands a cylinder on end

MapKit.INK, MapKit.WHITE, MapKit.UPRIGHT = INK, WHITE, UPRIGHT
MapKit.CANDY = { Color3.fromRGB(255, 80, 130), Color3.fromRGB(255, 206, 40), Color3.fromRGB(80, 220, 120), Color3.fromRGB(70, 170, 255), Color3.fromRGB(180, 100, 255) }
-- One colour per pen and lane.
MapKit.PEN_COLORS = { Color3.fromRGB(255, 92, 110), Color3.fromRGB(255, 170, 50), Color3.fromRGB(80, 210, 110), Color3.fromRGB(70, 160, 255), Color3.fromRGB(180, 100, 255) }

local function part(parent: Instance, name: string, size: Vector3, position: Vector3, color: Color3, material: Enum.Material?, props: any?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = position
	p.Color = color
	p.Material = material or PLASTIC
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props or {} do
		(p :: any)[key] = value
	end
	if not material and p.Shape == Enum.PartType.Block and p.Transparency == 0 then
		p.MaterialVariant = Biomes.StudVariant
	end
	p.Parent = parent
	return p
end

-- Scenery: never collides, never blocks a click or raycast, no shadow by default.
local function deco(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?, shadow: boolean?): Part
	local props: any = { CFrame = cframe, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = shadow == true }
	if shape then
		props.Shape = shape
	end
	return part(parent, name, size, cframe.Position, color, material, props)
end

-- Upright cylinder whose bottom sits at `bottom`.
local function drum(parent: Instance, name: string, bottom: Vector3, height: number, width: number, color: Color3, material: Enum.Material?, shadow: boolean?): Part
	return deco(parent, name, Vector3.new(height, width, width), CFrame.new(bottom + Vector3.new(0, height / 2, 0)) * UPRIGHT, color, material, CYLINDER, shadow)
end

local function orb(parent: Instance, name: string, position: Vector3, width: number, color: Color3, material: Enum.Material?): Part
	return deco(parent, name, Vector3.one * width, CFrame.new(position), color, material, BALL)
end

local function eggShape(parent: Instance, name: string, size: Vector3, position: Vector3, color: Color3, material: Enum.Material?): Part
	local egg = deco(parent, name, size, CFrame.new(position), color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = egg
	return egg
end

-- A straight bar between two points.
local function bar(parent: Instance, name: string, from: Vector3, to: Vector3, width: number, color: Color3, material: Enum.Material?): Part
	return deco(parent, name, Vector3.new(width, width, (to - from).Magnitude), CFrame.lookAt((from + to) / 2, to), color, material)
end

-- Clones a Blender prop. Returns nil when there isn't one, so callers build parts.
local function placeMesh(parent: Instance, name: string, bottom: Vector3, scale: number?, yaw: number?): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local props = assets and assets:FindFirstChild("Props")
	local template = props and props:FindFirstChild(name)
	if not template or not template:IsA("Model") then
		return nil
	end
	local copy = template:Clone()
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide, item.CanQuery, item.CanTouch, item.CastShadow = false, false, false, false
		end
	end
	if scale then
		copy:ScaleTo(copy:GetScale() * scale)
	end
	copy:PivotTo(CFrame.new(bottom) * CFrame.Angles(0, yaw or 0, 0))
	copy.Parent = parent
	return copy
end

-- A sculpted pad: meshes to look at, invisible "Collider" boxes to stand on.
-- PadFX animates the parts that have a Pivot (in world studs).
local function placePad(parent: Instance, name: string, at: Vector3, attributes: { [string]: any }?): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local pads = assets and assets:FindFirstChild("Pads")
	local template = pads and pads:FindFirstChild(name)
	if not template or not template:IsA("Model") then
		return nil
	end
	local copy = template:Clone()
	copy.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	for key, value in attributes or {} do
		copy:SetAttribute(key, value)
	end
	for _, item in copy:GetChildren() do
		if item:IsA("BasePart") then
			local solid = item.Name == "Collider"
			item.Anchored = true
			item.CanCollide, item.CanQuery, item.CanTouch, item.CastShadow = solid, solid, false, not solid and item.Material ~= NEON
			-- A catapult squashes as one piece, so all of it shares one hinge on the floor.
			local moves = name == "Catapult" or item:GetAttribute("Moves")
			local hinge = if name == "Catapult" then Vector3.zero else item:GetAttribute("Pivot")
			-- Stored around the origin. The model's own pivot does not survive saving.
			item.CFrame += at
			item:SetAttribute("Pivot", if moves and not solid then at + hinge else nil)
		end
	end
	copy.WorldPivot = CFrame.new(at)
	CollectionService:AddTag(copy, name)
	copy.Parent = parent
	return copy
end

local function billboard(parent: Instance, position: Vector3, size: UDim2, text: string, color: Color3, maxDistance: number): TextLabel
	local anchor = part(parent, "Label", Vector3.one, position, WHITE, nil, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local gui = Instance.new("BillboardGui")
	gui.Size = size
	gui.LightInfluence = 0
	gui.MaxDistance = maxDistance
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = INK
	stroke.Parent = label
	return label
end

-- Text painted on a part. Signs face -X, toward an egg flying down the runway.
local function signText(surface: BasePart, face: Enum.NormalId, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.LightInfluence = 0
	gui.MaxDistance = 500
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 14
	gui.Parent = surface
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.9, 0.8)
	label.Position = UDim2.fromScale(0.05, 0.1)
	label.BackgroundTransparency = 1
	label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.Parent = gui
end

-- Glowing ribbon between two points; bend is how far it bows along `bow`.
local function ribbon(parent: Instance, from: Vector3, to: Vector3, bow: Vector3, bend: number, width: number, colors: ColorSequence, transparency: NumberSequence)
	local anchor = deco(parent, "Ribbon", Vector3.one, CFrame.new((from + to) / 2), WHITE)
	anchor.Transparency = 1
	local out = bow.Unit
	local up = if math.abs(out.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	up = (up - out * up:Dot(out)).Unit
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = anchor, anchor
	-- Beams curve along +X of the first attachment and -X of the second.
	a.WorldCFrame = CFrame.fromMatrix(from, out, up)
	b.WorldCFrame = CFrame.fromMatrix(to, -out, up)
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.CurveSize0, beam.CurveSize1 = bend, bend
	beam.Width0, beam.Width1 = width, width
	beam.Segments = 16
	beam.FaceCamera = true
	beam.LightEmission = 0.7
	beam.LightInfluence = 0
	beam.Color = colors
	beam.Transparency = transparency
	beam.Parent = anchor
end

-- Flight cameras leave the hub, so what they see must never stream out.
local function persistentModel(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	return model
end

MapKit.part = part
MapKit.deco = deco
MapKit.drum = drum
MapKit.orb = orb
MapKit.eggShape = eggShape
MapKit.bar = bar
MapKit.placeMesh = placeMesh
MapKit.placePad = placePad
MapKit.billboard = billboard
MapKit.signText = signText
MapKit.ribbon = ribbon
MapKit.persistentModel = persistentModel

return MapKit
