--!strict
-- MapBuilder: generates the hub, 5 pens, training pad, launch pad and the
-- 5-biome runway into Workspace.YeetMap. The toy-brick ground, walls and
-- scenery come from BiomeBuilder; tune them in BiomeConfig.
--   MapBuilder.ensure()  builds only if the map is missing (used by GameService)
--   MapBuilder.build()   rebuilds from scratch (run from the command bar)
-- Blender props replace the part-built ones when a Model with the same name is
-- in ReplicatedStorage.Assets.Props (origin at the bottom centre).
-- The flight camera uses |z| < 72, y < 90 over the runway: keep that box empty.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Biomes = require(ReplicatedStorage.Modules.BiomeConfig)
local BiomeBuilder = require(script.Parent.BiomeBuilder)
local Hub = GameConfig.Hub

local MapBuilder = {}

local MAP_NAME = "YeetMap"
local INK = Color3.fromRGB(28, 20, 46)
local WHITE = Color3.new(1, 1, 1)
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local BALL, CYLINDER = Enum.PartType.Ball, Enum.PartType.Cylinder
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- stands a cylinder on end
local rgb = Color3.fromRGB
local PINK, CYAN = rgb(255, 0, 200), rgb(0, 255, 220)
local CANDY = { rgb(255, 80, 130), rgb(255, 206, 40), rgb(80, 220, 120), rgb(70, 170, 255), rgb(180, 100, 255) }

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

local function buildSlingshot(hub: Instance, z: number)
	if placeMesh(hub, "Slingshot", Vector3.new(1.5, 1, z), nil, math.pi / 2) then
		return
	end
	local wood, dark = rgb(168, 104, 58), rgb(112, 66, 40)
	drum(hub, "SlingBase", Vector3.new(1.5, 1.1, z), 0.9, 6, rgb(130, 90, 240), nil, true)
	deco(hub, "SlingStem", Vector3.new(1.7, 2.4, 1.7), CFrame.new(1.5, 2.6, z), dark, Enum.Material.Wood, nil, true)
	for _, side in { -1, 1 } do
		local elbow, tip = Vector3.new(1.5, 3.4, z), Vector3.new(1.5, 8.2, z + 3.7 * side)
		bar(hub, "SlingArm", elbow, tip, 1.4, wood, Enum.Material.Wood)
		bar(hub, "SlingGrip", elbow:Lerp(tip, 0.72), elbow:Lerp(tip, 0.92), 1.8, rgb(255, 80, 130))
		orb(hub, "SlingTip", tip + Vector3.new(0, 0.4, 0), 2, rgb(255, 226, 60), NEON)
	end
	ribbon(hub, Vector3.new(1.3, 7.6, z - 3.4), Vector3.new(1.3, 7.6, z + 3.4), -Vector3.xAxis, 3.4, 0.7, ColorSequence.new(rgb(255, 70, 110)), NumberSequence.new(0))
end

local function buildStand(hub: Instance, side: number, rng: Random)
	local x, length = -74, 74
	for row = 1, 3 do
		local height = row * 3.4
		local z = side * (85 + row * 6)
		deco(hub, "StandStep", Vector3.new(length, height, 6), CFrame.new(x, height / 2 + 0.6, z), if row % 2 == 0 then rgb(255, 255, 255) else rgb(120, 96, 220), nil, nil, true)
		-- The crowd: egg people with eyes.
		for seat = 1, 8 do
			local at = Vector3.new(x - length / 2 + seat * 8.4 - 1 + rng:NextNumber(-1.4, 1.4), height + 2.6, z)
			eggShape(hub, "Fan", Vector3.new(3.2, 4.2, 3.2), at, CANDY[rng:NextInteger(1, #CANDY)]:Lerp(WHITE, 0.25))
			for _, eye in { -0.55, 0.55 } do
				orb(hub, "FanEye", at + Vector3.new(eye, 0.6, -side * 1.45), 0.6, INK)
			end
		end
	end
	for stripe = 1, 8 do
		deco(hub, "Awning", Vector3.new(length / 8 + 0.1, 0.8, 24), CFrame.new(x - length / 2 + (stripe - 0.5) * length / 8, 23, side * 97) * CFrame.Angles(side * 0.16, 0, 0), if stripe % 2 == 0 then WHITE else rgb(255, 80, 130), nil, nil, true)
	end
	for _, end_ in { -1, 1 } do
		deco(hub, "AwningPost", Vector3.new(1.4, 25, 1.4), CFrame.new(x + end_ * (length / 2 - 1), 12, side * 108), rgb(120, 96, 220))
		deco(hub, "AwningPost", Vector3.new(1.4, 21, 1.4), CFrame.new(x + end_ * (length / 2 - 1), 11, side * 86), rgb(120, 96, 220))
	end
end

local function buildBunting(hub: Instance, from: Vector3, to: Vector3)
	local flags = 7
	local last = from
	for index = 1, flags + 1 do
		local s = index / (flags + 1)
		local point = from:Lerp(to, s) - Vector3.new(0, 10 * s * (1 - s), 0)
		bar(hub, "Rope", last, point, 0.18, WHITE)
		if index <= flags then
			deco(hub, "Flag", Vector3.new(1.7, 1.7, 0.15), CFrame.new(point - Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, 0, math.rad(45)), CANDY[index % #CANDY + 1])
		end
		last = point
	end
end

local function buildHub(map: Folder)
	local hub = persistentModel("Hub")
	local rng = Random.new(77)
	part(hub, "Walkway", Vector3.new(70, 0.2, 12), Vector3.new(-44, 1, 0), rgb(150, 236, 104))

	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "Spawn"
	spawnPad.Size = Vector3.new(10, 0.4, 10)
	-- Face +X, down the runway.
	spawnPad.CFrame = CFrame.new(Hub.SpawnPosition + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, math.rad(-90), 0)
	spawnPad.Anchored = true
	spawnPad.Color = rgb(150, 120, 255)
	spawnPad.Material = PLASTIC
	spawnPad.TopSurface = Enum.SurfaceType.Smooth
	spawnPad.Duration = 0
	spawnPad.Parent = hub

	-- Training pad
	local pad = Hub.TrainingPad
	local padX, padW = (pad.MinX + pad.MaxX) / 2, pad.MaxX - pad.MinX
	billboard(hub, Vector3.new(padX, 24, 0), UDim2.fromScale(17, 3.4), "TRAINING PAD", rgb(255, 226, 60), 260)
	if not placePad(hub, "TrainingPad", Vector3.new(padX, 1, 0)) then
		part(hub, "TrainingRim", Vector3.new(padW + 2, 0.5, pad.HalfWidth * 2 + 2), Vector3.new(padX, 1.1, 0), rgb(255, 150, 20))
		part(hub, "TrainingPad", Vector3.new(padW, 0.6, pad.HalfWidth * 2), Vector3.new(padX, 1.2, 0), rgb(255, 206, 40))
		for _, z in { -pad.HalfWidth + 2, pad.HalfWidth - 2 } do
			part(hub, "RackBar", Vector3.new(0.5, 0.5, 9), Vector3.new(padX, 5, z), rgb(215, 220, 235), Enum.Material.Metal, { CanCollide = false, Orientation = Vector3.new(0, 90, 0) })
			for _, x in { -3.5, 3.5 } do
				part(hub, "RackPost", Vector3.new(0.7, 4, 0.7), Vector3.new(padX + x, 3, z), rgb(90, 80, 130))
				deco(hub, "RackPlate", Vector3.new(1, 3.6, 3.6), CFrame.new(padX + x * 1.2, 5, z), rgb(255, 70, 110), nil, CYLINDER, true)
				deco(hub, "RackHub", Vector3.new(1.2, 1.4, 1.4), CFrame.new(padX + x * 1.2, 5, z), WHITE, nil, CYLINDER)
			end
		end
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				local corner = Vector3.new(padX + x * (padW / 2 + 0.2), 1.3, z * (pad.HalfWidth + 0.2))
				drum(hub, "PadPost", corner, 2.4, 1.6, rgb(255, 150, 20))
				orb(hub, "PadBulb", corner + Vector3.new(0, 3, 0), 1.8, rgb(255, 240, 150), NEON)
			end
		end
	end

	-- Launch pad with one slingshot per lane
	local launch = Hub.LaunchPad
	local launchX, launchW = (launch.MinX + launch.MaxX) / 2, launch.MaxX - launch.MinX
	local sculpted = placePad(hub, "LaunchPad", Vector3.new(0, 1, 0)) ~= nil
	if not sculpted then
		part(hub, "LaunchPad", Vector3.new(launchW, 0.5, launch.HalfWidth * 2), Vector3.new(launchX, 1.15, 0), rgb(255, 92, 130))
	end
	billboard(hub, Vector3.new(launchX, 27, 0), UDim2.fromScale(24, 4.6), "LAUNCH PAD", rgb(255, 130, 165), 260)
	for index = 1, GameConfig.MaxPlayers do
		local z = GameConfig.getLaneZ(index)
		part(hub, "DropSpot", Vector3.new(6, 0.2, 22), Vector3.new(Hub.HatchDropX, 1.05, z), rgb(190, 240, 255))
		if sculpted then
			placePad(hub, "Catapult", Vector3.new(0, 1, z), { Lane = index })
			continue
		end
		part(hub, "LaneSpot", Vector3.new(0.3, 9, 9), Vector3.new(launchX, 1.35, z), rgb(255, 190, 210), nil, { Shape = CYLINDER, Orientation = Vector3.new(0, 0, 90) })
		deco(hub, "LaneBullseye", Vector3.new(0.3, 5, 5), CFrame.new(launchX, 1.42, z) * UPRIGHT, CANDY[index], nil, CYLINDER)
		buildSlingshot(hub, z)
	end

	-- Signs hang high enough to keep the view down the lane clear.
	billboard(hub, Vector3.new(launchX, 50, 0), UDim2.fromScale(76, 12), GameConfig.Title, rgb(255, 226, 60), 700)

	-- Lamp posts and bunting down both sides, with the crowd behind them
	for _, side in { -1, 1 } do
		local z = side * 77.5
		local last: Vector3? = nil
		for _, x in { -119, -92, -65, -38 } do
			drum(hub, "LampPost", Vector3.new(x, 1, z), 15, 1.1, rgb(90, 80, 130), nil, true)
			drum(hub, "LampFoot", Vector3.new(x, 1, z), 1.4, 2.8, rgb(130, 90, 240))
			local bulb = orb(hub, "LampBulb", Vector3.new(x, 17, z), 3.4, rgb(255, 240, 190), NEON)
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness = rgb(255, 225, 160), 26, 0.8
			light.Parent = bulb
			local top = Vector3.new(x, 15, z)
			if last then
				buildBunting(hub, last, top)
			end
			last = top
		end
		buildStand(hub, side, rng)
	end
	hub.Parent = map
end

local function buildPens(map: Folder)
	local pens = Instance.new("Folder")
	pens.Name = "Pens"
	local colors = {
		rgb(255, 92, 110), rgb(255, 170, 50), rgb(80, 210, 110), rgb(70, 160, 255), rgb(180, 100, 255),
	}
	for index = 1, GameConfig.MaxPlayers do
		local pen = persistentModel("Pen" .. index)
		local x, z, color = Hub.PenCenterX, GameConfig.getLaneZ(index), colors[index]
		local halfD, halfW = Hub.PenDepth / 2, Hub.PenWidth / 2
		local pale, deep = color:Lerp(WHITE, 0.55), color:Lerp(INK, 0.3)
		part(pen, "Floor", Vector3.new(Hub.PenDepth, 0.4, Hub.PenWidth), Vector3.new(x, 1.1, z), color:Lerp(WHITE, 0.6))
		deco(pen, "Aisle", Vector3.new(Hub.PenDepth - 2, 0.1, 5), CFrame.new(x, 1.36, z), color:Lerp(WHITE, 0.78))
		-- Fence on three sides; the front stays open toward the runway.
		part(pen, "FenceBack", Vector3.new(1, 5, Hub.PenWidth), Vector3.new(x - halfD, 3.5, z), color)
		deco(pen, "FenceCap", Vector3.new(1.6, 0.7, Hub.PenWidth + 0.6), CFrame.new(x - halfD, 6.2, z), pale)
		for _, side in { -1, 1 } do
			part(pen, "FenceSide", Vector3.new(Hub.PenDepth, 3, 0.8), Vector3.new(x, 2.5, z + halfW * side), color)
			deco(pen, "FenceCap", Vector3.new(Hub.PenDepth, 0.6, 1.3), CFrame.new(x, 4.2, z + halfW * side), pale)
			for post = 1, 3 do
				local spot = Vector3.new(x - halfD + post * 9, 1, z + (halfW - 0.1) * side)
				if not placeMesh(pen, "PenFencePost", spot) then
					deco(pen, "FencePost", Vector3.new(1.3, 4.6, 1.3), CFrame.new(spot + Vector3.new(0, 2.3, 0)), deep)
					orb(pen, "FenceKnob", spot + Vector3.new(0, 5, 0), 1.4, pale)
				end
			end
			part(pen, "GatePost", Vector3.new(1.6, 7, 1.6), Vector3.new(x + halfD, 4.5, z + (halfW - 0.4) * side), color)
			part(pen, "GateBulb", Vector3.new(2.2, 2.2, 2.2), Vector3.new(x + halfD, 8.6, z + (halfW - 0.4) * side), WHITE, NEON, { Shape = BALL })
			-- Little flowers in the strip between the slots and the fence
			for flower = 1, 3 do
				local at = Vector3.new(x + halfD - 10 - flower * 8, 1.3, z + (halfW - 1.7) * side)
				drum(pen, "Stem", at, 1.1, 0.25, rgb(70, 190, 80))
				orb(pen, "Bloom", at + Vector3.new(0, 1.3, 0), 1, CANDY[(flower + index) % #CANDY + 1])
			end
		end
		-- Number badge and egg crest on the back wall
		local badge = deco(pen, "Badge", Vector3.new(0.6, 7, 7), CFrame.new(x - halfD + 0.2, 9.4, z), deep, nil, CYLINDER)
		deco(pen, "BadgeRim", Vector3.new(0.5, 8, 8), CFrame.new(x - halfD, 9.4, z), pale, nil, CYLINDER)
		signText(badge, Enum.NormalId.Right, tostring(index), WHITE)
		local label = billboard(pen, Vector3.new(x + halfD, 13, z), UDim2.fromScale(22, 4), "Empty Pen", color:Lerp(WHITE, 0.35), 220)
		label.Name = "OwnerLabel"

		for slotIndex = 1, Hub.SlotsPerPen do
			local column, row = (slotIndex - 1) % 2, math.floor((slotIndex - 1) / 2)
			local slot = part(pen, "Slot" .. slotIndex, Vector3.new(6, 0.5, 6), Vector3.new(x + halfD - 6 - row * 8, 1.5, z + (if column == 0 then -7 else 7)), color:Lerp(WHITE, 0.15))
			deco(pen, "SlotRim", Vector3.new(6.8, 0.25, 6.8), CFrame.new(slot.Position.X, 1.42, slot.Position.Z), deep)
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Place pet"
			prompt.ObjectText = "Slot " .. slotIndex
			prompt.HoldDuration = 0.15
			prompt.MaxActivationDistance = 9
			prompt.RequiresLineOfSight = false
			prompt:SetAttribute("OwnerUserId", 0)
			prompt:SetAttribute("Kind", "Place")
			CollectionService:AddTag(prompt, "OwnerPrompt")
			prompt.Parent = slot
		end
		pen.Parent = pens
	end
	pens.Parent = map
end

-- AMBIENCE: slow particles in big boxes over the runway -----------------------
local AIR: { any } = {
	{ Texture = "SquareParticle.png", Colors = ColorSequence.new(rgb(255, 180, 215), rgb(255, 235, 245)), Size = 0.55, Velocity = Vector3.new(3, -3, 2), Height = 46, Light = 0.1 },
	{ Texture = "sparkles_main.dds", Colors = ColorSequence.new(rgb(0, 235, 255), rgb(255, 60, 220)), Size = 0.9, Velocity = Vector3.new(0, 3, 0), Height = 26, Light = 0.9 },
	{ Texture = "sparkles_main.dds", Colors = ColorSequence.new(rgb(255, 210, 70), rgb(255, 60, 20)), Size = 1, Velocity = Vector3.new(4, 8, 0), Height = 14, Light = 0.9 },
	{ Texture = "sparkles_main.dds", Colors = ColorSequence.new(WHITE), Size = 0.8, Velocity = Vector3.new(-6, -9, 3), Height = 60, Light = 0.3 },
	{ Texture = "SquareParticle.png", Colors = ColorSequence.new(PINK, CYAN), Size = 0.9, Velocity = Vector3.new(0, 4, 0), Height = 30, Light = 0.9 },
}
local function buildAir(zone: Instance, index: number, x0: number, x1: number)
	local style = AIR[index]
	local count = math.max(math.floor((x1 - x0) / 330), 1)
	local span = (x1 - x0) / count
	for slice = 1, count do
		local box = deco(zone, "Air", Vector3.new(span, 30, 170), CFrame.new(x0 + (slice - 0.5) * span, style.Height - GameConfig.LaneDrop, 0), WHITE)
		box.Transparency = 1
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/" .. style.Texture
		emitter.Color = style.Colors
		emitter.LightEmission = style.Light
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, style.Size), NumberSequenceKeypoint.new(1, 0) })
		emitter.Shape = Enum.ParticleEmitterShape.Box
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		emitter.Speed = NumberRange.new(0)
		emitter.Acceleration = style.Velocity * 0.3
		emitter.Lifetime = NumberRange.new(4, 7)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-60, 60)
		emitter.Rate = 12
		emitter.Parent = box
	end
end

-- Billboards and lines every so many metres.
local function buildMarkers(zone: Instance, biome: any, index: number)
	local scale, half, line = GameConfig.MetersPerStud, GameConfig.RunwayHalfWidth, Biomes.getStyle(index).Line
	local step = if index == 1 then 100 elseif index == 2 then 250 elseif index == 3 then 500 else 1000
	for meters = biome.Start + step, biome.End, step do
		local x = meters / scale
		if meters < biome.End then
			deco(zone, "MarkerLine", Vector3.new(1, 0.2, half * 2), CFrame.new(x, -5.02, 0), line).Transparency = 0.4
			billboard(zone, Vector3.new(x, 21, -half + 20), UDim2.fromScale(30, 9), GameConfig.commas(meters) .. "m", WHITE, 700)
		end
	end
end

local function buildRunway(map: Folder)
	local scale, half = GameConfig.MetersPerStud, Biomes.LaneHalfWidth
	-- Kept out of the workspace: BiomeView shows the chunks near the camera.
	local old = ReplicatedStorage:FindFirstChild("YeetScenery")
	if old then
		old:Destroy()
	end
	local scenery = Instance.new("Folder")
	scenery.Name = "YeetScenery"
	for index, biome in GameConfig.Biomes do
		local x0, x1 = biome.Start / scale, biome.End / scale
		local zone = persistentModel("Signs")
		if index > 1 then
			billboard(zone, Vector3.new(x0, 122, 0), UDim2.fromScale(120, 22), string.upper(biome.Name), biome.Glow, 1400)
		end
		buildMarkers(zone, biome, index)
		buildAir(zone, index, x0, x1)
		zone.Parent = BiomeBuilder.build(map, scenery, index)
	end
	scenery.Parent = ReplicatedStorage

	-- The canyon ends in a stepped wall, with the planet behind it.
	local endX = GameConfig.MaxDistance / scale
	local style = Biomes.getStyle(#GameConfig.Biomes)
	local finish = persistentModel("Finish")
	for step = 0, 2 do
		for index = -3, 2 do
			local size = Vector3.new(12, 16 + step * 14, half / 3)
			part(finish, "EndWall", size, Vector3.new(endX + 6 + step * 12, size.Y / 2 - 5, (index + 0.5) * half / 3), if (index + step) % 2 == 0 then style.WallA else style.WallB, nil, { MaterialVariant = Biomes.StudVariant })
		end
		part(finish, "EndGlow", Vector3.new(0.6, 1.2, half * 2), Vector3.new(endX - 0.2 + step * 12, 10 + step * 14, 0), PINK, NEON, { CanCollide = false })
	end
	finish.Parent = map
end

local function setupLighting()
	Lighting.ClockTime = 13.6
	Lighting.GeographicLatitude = 28
	Lighting.Brightness = 2.3
	Lighting.Ambient = Color3.fromRGB(108, 110, 120)
	Lighting.OutdoorAmbient = Color3.fromRGB(134, 138, 150)
	Lighting.ShadowSoftness = 0.5
	local function effect(className: string, name: string, props: any)
		local item = Lighting:FindFirstChild(name) or Instance.new(className)
		item.Name = name
		for key, value in props do
			(item :: any)[key] = value
		end
		item.Parent = Lighting
	end
	effect("Atmosphere", "YeetAtmosphere", { Density = 0.14, Offset = 0.1, Haze = 0, Glare = 0, Color = Color3.fromRGB(190, 222, 255), Decay = Color3.fromRGB(120, 180, 255) })
	effect("BloomEffect", "YeetBloom", { Intensity = 0.4, Size = 20, Threshold = 1.8 })
	effect("ColorCorrectionEffect", "YeetColor", { Saturation = 0.05, Contrast = 0.05 })
end

function MapBuilder.build(): Folder
	local old = workspace:FindFirstChild(MAP_NAME)
	if old then
		old:Destroy()
	end
	-- A folder, not a model, so each part of the map picks its own streaming mode.
	local map = Instance.new("Folder")
	map.Name = MAP_NAME
	map.Parent = workspace
	setupLighting()
	BiomeBuilder.buildPlatform(map)
	buildHub(map)
	task.wait()
	buildPens(map)
	task.wait()
	buildRunway(map)
	BiomeBuilder.buildClouds(map)
	return map
end

function MapBuilder.ensure(): Folder
	return workspace:FindFirstChild(MAP_NAME) :: Folder? or MapBuilder.build()
end

return MapBuilder
