--!strict
-- MapBuilder: puts the whole map together in Workspace.YeetMap. Each place has
-- its own builder; this file adds the spawn, training pad, markers and sky.
--   MapBuilder.ensure()  builds only if the map is missing (used by GameService)
--   MapBuilder.build()   rebuilds from scratch (run from the command bar)
-- The flight camera uses |z| < 62, y < 90 over the runway: keep that box empty.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Kit = require(script.Parent.MapKit)
local Biomes = require(ReplicatedStorage.Modules.BiomeConfig)
local BiomeBuilder = require(script.Parent.BiomeBuilder)
local PenBuilder = require(script.Parent.PenBuilder)
local ShopBuilder = require(script.Parent.ShopBuilder)
local StationBuilder = require(script.Parent.StationBuilder)
local Surroundings = require(script.Parent.Surroundings)
local Hub = GameConfig.Hub

local INK, WHITE, UPRIGHT, CANDY = Kit.INK, Kit.WHITE, Kit.UPRIGHT, Kit.CANDY
local NEON = Enum.Material.Neon
local BALL, CYLINDER = Enum.PartType.Ball, Enum.PartType.Cylinder
local rgb = Color3.fromRGB
local part, deco, drum, orb, bar = Kit.part, Kit.deco, Kit.drum, Kit.orb, Kit.bar
local billboard, signText, persistentModel, placeMesh, placePad = Kit.billboard, Kit.signText, Kit.persistentModel, Kit.placeMesh, Kit.placePad
local PINK, CYAN = rgb(255, 0, 200), rgb(0, 255, 220)
local PLASTIC = Enum.Material.SmoothPlastic

local MapBuilder = {}
local MAP_NAME = "YeetMap"
-- One builder per biome, in the order of GameConfig.Biomes: MeadowBuilder and so on.
local BUILDERS: { any } = {}
for index, biome in GameConfig.Biomes do
	BUILDERS[index] = (require :: any)(script.Parent[biome.Key .. "Builder"])
end

local function buildHub(map: Instance)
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
	spawnPad.MaterialVariant = Biomes.StudVariant
	spawnPad.TopSurface = Enum.SurfaceType.Smooth
	spawnPad.Duration = 0
	spawnPad.Parent = hub
	part(hub, "SpawnRim", Vector3.new(12, 0.3, 12), Hub.SpawnPosition + Vector3.new(0, 0.08, 0), rgb(94, 66, 200))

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

	-- Under the Meadow's bridge as seen from the pens, so the train stays in view.
	billboard(hub, Vector3.new(-10, 38, 0), UDim2.fromScale(46, 7.4), GameConfig.Title, rgb(255, 226, 60), 700)
	hub.Parent = map
end

-- AMBIENCE: slow particles in big boxes over the runway -----------------------
local AIR: { any } = {
	{ Texture = "SquareParticle.png", Colors = ColorSequence.new(rgb(255, 180, 215), rgb(255, 235, 245)), Size = 0.55, Velocity = Vector3.new(3, -3, 2), Height = 46, Light = 0.1 },
	{ Texture = "SquareParticle.png", Colors = ColorSequence.new(rgb(150, 220, 80), rgb(255, 190, 70)), Size = 0.6, Velocity = Vector3.new(4, -4, 2), Height = 46, Light = 0.1 },
	{ Texture = "sparkles_main.dds", Colors = ColorSequence.new(rgb(255, 226, 150)), Size = 0.8, Velocity = Vector3.new(7, 1, 0), Height = 18, Light = 0.4 },
	{ Texture = "sparkles_main.dds", Colors = ColorSequence.new(WHITE), Size = 0.8, Velocity = Vector3.new(-6, -9, 3), Height = 60, Light = 0.3 },
	{ Texture = "sparkles_main.dds", Colors = ColorSequence.new(rgb(255, 150, 220), rgb(150, 220, 255)), Size = 0.9, Velocity = Vector3.new(0, 4, 0), Height = 30, Light = 0.7 },
	{ Texture = "sparkles_main.dds", Colors = ColorSequence.new(rgb(150, 220, 255), rgb(200, 140, 255)), Size = 0.9, Velocity = Vector3.new(-3, 1, 0), Height = 40, Light = 0.9 },
	{ Texture = "SquareParticle.png", Colors = ColorSequence.new(rgb(255, 150, 50), rgb(110, 90, 100)), Size = 0.6, Velocity = Vector3.new(-3, 5, 1), Height = 30, Light = 0.6 },
	{ Texture = "sparkles_main.dds", Colors = ColorSequence.new(rgb(190, 250, 255)), Size = 0.8, Velocity = Vector3.new(0, 6, 0), Height = 30, Light = 0.4 },
	{ Texture = "sparkles_main.dds", Colors = ColorSequence.new(rgb(255, 240, 180), WHITE), Size = 0.9, Velocity = Vector3.new(3, -2, 1), Height = 46, Light = 0.5 },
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
	local half, line = GameConfig.RunwayHalfWidth, Biomes.getStyle(index).Line
	local step = if index == 1 then 100 elseif index == 2 then 250 elseif index == 3 then 500 elseif index < #GameConfig.Biomes then 1000 else 2000
	for meters = biome.Start + step, biome.End, step do
		local x = GameConfig.toX(meters)
		if meters < biome.End then
			deco(zone, "MarkerLine", Vector3.new(1, 0.2, half * 2), CFrame.new(x, -5.02, 0), line).Transparency = 0.4
			-- Between the outer lane and the things along the wall: low enough to
			-- stay under a flying egg, far enough out that nothing hides it.
			local label = billboard(zone, Vector3.new(x, 1.5, -half + 12.5), UDim2.fromScale(12, 3.6), GameConfig.commas(meters) .. "m", WHITE, 350);
			(label.Parent :: BillboardGui).StudsOffset = Vector3.new(0, 0, 8) -- toward the camera, clear of the props
		end
	end
end

-- Where the biome names hang, and from how far away they show. Some biomes end
-- with a bridge over the lane, which would cut through the next name.
local NAME_Y = { [3] = 180 }
local NAME_RANGE = { [2] = 128, [6] = 212 }

local function buildRunway(map: Folder)
	local half = Biomes.LaneHalfWidth
	-- Kept out of the workspace: BiomeView shows the chunks near the camera.
	local old = ReplicatedStorage:FindFirstChild("YeetScenery")
	if old then
		old:Destroy()
	end
	local scenery = Instance.new("Folder")
	scenery.Name = "YeetScenery"
	for index, biome in GameConfig.Biomes do
		local x0, x1 = GameConfig.toX(biome.Start), GameConfig.toX(biome.End)
		local zone = persistentModel("Signs")
		if index > 1 then
			billboard(zone, Vector3.new(x0, NAME_Y[index] or 122, 0), UDim2.fromScale(120, 22), string.upper(biome.Name), biome.Glow, NAME_RANGE[index] or 1400)
		end
		buildMarkers(zone, biome, index)
		buildAir(zone, index, x0, x1)
		zone.Parent = BUILDERS[index].build(map, scenery)
	end
	scenery.Parent = ReplicatedStorage

	-- The canyon ends in a stepped wall, with the sky behind it.
	local endX = GameConfig.toX(GameConfig.MaxDistance)
	local style = Biomes.getStyle(#GameConfig.Biomes)
	local finish = persistentModel("Finish")
	for step = 0, 2 do
		-- Wider than the lane, so no gap shows beside it.
		for index = -5, 4 do
			local size = Vector3.new(12, 16 + step * 14, half / 3)
			part(finish, "EndWall", size, Vector3.new(endX + 6 + step * 12, size.Y / 2 - 5, (index + 0.5) * half / 3), if (index + step) % 2 == 0 then style.WallA else style.WallB, nil, { MaterialVariant = Biomes.StudVariant })
		end
		part(finish, "EndGlow", Vector3.new(0.6, 1.2, half * 2), Vector3.new(endX - 0.2 + step * 12, 10 + step * 14, 0), CYAN, NEON, { CanCollide = false })
	end
	finish.Parent = map
end

local function setupLighting()
	-- Roblox's photo of the moon would hang over the Cosmic biome's own planets.
	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	-- Tiny, not 0: a size of exactly 0 may upset the renderer.
	sky.MoonAngularSize = 0.05
	sky.Parent = Lighting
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
	Surroundings.build(map)
	buildHub(map)
	StationBuilder.build(map)
	ShopBuilder.build(map)
	task.wait()
	PenBuilder.build(map)
	task.wait()
	buildRunway(map)
	BiomeBuilder.buildClouds(map)
	return map
end

function MapBuilder.ensure(): Folder
	return workspace:FindFirstChild(MAP_NAME) :: Folder? or MapBuilder.build()
end

return MapBuilder
