--!strict
-- BiomeBuilder: toy-brick canyon biomes and the launch platform, driven by
-- BiomeConfig. MapBuilder calls it.
--   BiomeBuilder.build(parent, scenery, biomeIndex)  one stretch of canyon
--   BiomeBuilder.buildPlatform(parent)               hub ground, launch edge, lawn
--   BiomeBuilder.buildClouds(parent)
-- Ground, walls, terraces and landmarks are Persistent models, so they never
-- stream out. Everything smaller goes into chunks under `scenery` (in
-- ReplicatedStorage); BiomeView shows the chunks near each player's camera.
-- Keep |z| < 62 and y < 90 over the lane empty: the cameras fly there.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)

type Style = Config.Style

local BiomeBuilder = {}

local WHITE = Color3.new(1, 1, 1)
local CAVE_DARK = Color3.fromRGB(14, 12, 30)
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local PERSISTENT = Enum.ModelStreamingMode.Persistent
local HALF_TURN = CFrame.Angles(0, math.pi, 0)

local EDGE = GameConfig.PlatformEdge
local PLATFORM_Y = GameConfig.getGroundY(EDGE)
local LANE_Y = GameConfig.getGroundY(EDGE + 1)
local WALL_Z = Config.LaneHalfWidth
local TERRACE_END_Z = WALL_Z + (Config.TerraceSteps + 1) * Config.TerraceDepth

-- PARTS ----------------------------------------------------------------------
local made = 0
local function breathe()
	made += 1
	if made % 200 == 0 then
		task.wait() -- never freeze the server or Studio
	end
end

-- A scenery brick: anchored, studded, no collision, no shadow.
local function brick(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or SMOOTH
	if not material then
		p.MaterialVariant = Config.StudVariant
	end
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	breathe()
	return p
end

-- A brick given by its lowest and highest corners.
local function box(parent: Instance, name: string, low: Vector3, high: Vector3, color: Color3, material: Enum.Material?): Part
	return brick(parent, name, high - low, CFrame.new((low + high) / 2), color, material)
end

-- Something to stand on or bump into. Invisible unless a colour is given.
local function solid(parent: Instance, name: string, low: Vector3, high: Vector3, color: Color3?): Part
	local p = box(parent, name, low, high, color or WHITE)
	p.CanCollide, p.CanQuery = true, true
	p.Transparency = if color then 0 else 1
	return p
end

local function persistent(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.ModelStreamingMode = PERSISTENT
	model.Parent = parent
	return model
end

-- Orders a pair along Z so callers can mirror with `side`.
local function zRange(side: number, near: number, far: number): (number, number)
	return math.min(side * near, side * far), math.max(side * near, side * far)
end

-- Grid squares between two coordinates. Lines sit on multiples of `tile`, so
-- neighbouring areas always line up; the squares at the ends are cut to fit.
local function gridCells(from: number, to: number, tile: number): { { Low: number, High: number, Index: number } }
	local cells = {}
	for index = math.floor(from / tile), math.ceil(to / tile) - 1 do
		table.insert(cells, { Low = math.max(index * tile, from), High = math.min((index + 1) * tile, to), Index = index })
	end
	return cells
end

local function checkerboard(parent: Instance, x0: number, x1: number, halfWidth: number, y: number, style: Style, tile: number)
	local rows = gridCells(-halfWidth, halfWidth, tile)
	for _, column in gridCells(x0, x1, tile) do
		for _, row in rows do
			local color = if (column.Index + row.Index) % 2 == 0 then style.GroundA else style.GroundB
			box(parent, "Tile", Vector3.new(column.Low, y - 1, row.Low), Vector3.new(column.High, y, row.High), color)
		end
	end
end

-- MODELS -----------------------------------------------------------------------
-- Sculpted models are stored around the origin, standing on y = 0.
local missing: { [string]: boolean } = {}
local function placeModel(parent: Instance, style: Style, name: string, at: CFrame, scale: number, rng: Random?): { BasePart }
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local models = assets and assets:FindFirstChild("Scenery")
	local template = models and models:FindFirstChild(style.Models .. name)
	local parts: { BasePart } = {}
	if not template then
		if not missing[style.Models .. name] then
			missing[style.Models .. name] = true
			warn(`[BiomeBuilder] ReplicatedStorage.Assets.Scenery has no {style.Models}{name}`)
		end
		return parts
	end
	local tint = style.Tint
	for _, item in template:GetChildren() do
		if item:IsA("BasePart") then
			local p = item:Clone()
			for key in p:GetAttributes() do
				p:SetAttribute(key, nil) -- only the importer needs them
			end
			p.Size = item.Size * scale
			p.CFrame = at * (item.CFrame.Rotation + item.Position * scale)
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
			p.CastShadow = item.Material ~= NEON
			if tint and rng and item.Name == tint.Part then
				p.Color = tint.Colors[rng:NextInteger(1, #tint.Colors)]
			end
			p.Parent = parent
			table.insert(parts, p)
			breathe()
		end
	end
	return parts
end

-- Animator moves these on each client. `seed` keeps parts of one thing together.
local function animate(p: BasePart, motion: string, seed: number, hinge: Vector3?, spin: Vector3?)
	p:SetAttribute("Motion", motion)
	p:SetAttribute("Seed", seed)
	p:SetAttribute("Hinge", hinge)
	p:SetAttribute("Spin", spin)
	CollectionService:AddTag(p, "Mover")
end

-- WALLS ------------------------------------------------------------------------
-- Top of a terrace. Step 0 is the top of the wall.
local function terraceY(step: number): number
	return LANE_Y + Config.WallHeight + step * Config.TerraceHeight
end

-- One flat checkered cliff face. `middle` is the middle of its bottom edge,
-- `outward` the way it faces.
local function buildCliff(parent: Instance, style: Style, middle: Vector3, outward: Vector3, length: number)
	local frame = CFrame.lookAlong(middle, outward)
	local columns, rows = math.max(math.floor(length / style.Tile + 0.5), 1), 2
	local width, height = length / columns, Config.WallHeight / rows
	for column = 1, columns do
		for row = 1, rows do
			brick(parent, "Wall", Vector3.new(width, height, 1), frame * CFrame.new(-length / 2 + (column - 0.5) * width, (row - 0.5) * height, 0.5), if (column + row) % 2 == 0 then style.WallA else style.WallB)
		end
	end
end

local function buildTerraces(parent: Instance, style: Style, side: number, x0: number, x1: number, steppedEnd: boolean)
	local tile, depth = style.Tile, Config.TerraceDepth
	for step = 0, Config.TerraceSteps do
		local top, near = terraceY(step), WALL_Z + step * depth
		local startX = if steppedEnd then x0 + step * tile else x0
		local bottom = if step == 0 then top - 1 else top - Config.TerraceHeight - 0.5
		-- Solid hill under the bricks, half a stud smaller so nothing flickers
		local z0, z1 = zRange(side, near + 0.5, Config.HillOuterZ)
		solid(parent, "Hill", Vector3.new(startX + 0.5, LANE_Y - 1, z0), Vector3.new(x1 - 0.2, top - 0.5, z1), style.Hill).CastShadow = true

		z0, z1 = zRange(side, near, near + depth)
		for _, cell in gridCells(startX, x1, tile) do
			box(parent, "Terrace", Vector3.new(cell.Low, bottom, z0), Vector3.new(cell.High, top, z1), if (cell.Index + step) % 2 == 0 then style.GroundA else style.GroundB)
		end

		-- The same steps around the end that faces the hub
		local rest = TERRACE_END_Z - near - depth
		if steppedEnd and rest > 0 then
			local count = math.ceil(rest / tile)
			for index = 1, count do
				z0, z1 = zRange(side, near + depth + (index - 1) * rest / count, near + depth + index * rest / count)
				local color = if (index + math.floor(startX / tile) + step) % 2 == 0 then style.GroundA else style.GroundB
				box(parent, "Terrace", Vector3.new(startX, bottom, z0), Vector3.new(startX + tile, top, z1), color)
			end
		end
	end
end

-- CHUNKS -------------------------------------------------------------------------
-- Finds the chunk a thing belongs to by its X.
type Chunks = (x: number) -> Instance
local function chunkMaker(scenery: Instance, biomeIndex: number, x0: number, x1: number): Chunks
	local count = math.max(math.floor((x1 - x0) / Config.ChunkLength + 0.5), 1)
	local length = (x1 - x0) / count
	local chunks: { Instance } = {}
	for index = 1, count do
		local chunk = Instance.new("Folder")
		chunk.Name = `Biome{biomeIndex}_{index}`
		chunk:SetAttribute("From", x0 + (index - 1) * length)
		chunk:SetAttribute("To", x0 + index * length)
		chunk.Parent = scenery
		chunks[index] = chunk
	end
	return function(x)
		return chunks[math.clamp(math.floor((x - x0) / length) + 1, 1, count)]
	end
end

-- SCENERY ------------------------------------------------------------------------
-- The jagged ground hanging over a cliff, in slightly different sizes.
local function buildOverhang(chunkAt: Chunks, style: Style, middle: Vector3, outward: Vector3, length: number, rng: Random)
	local frame = CFrame.lookAlong(middle, outward)
	local count = math.max(math.floor(length / (10 * style.DripScale) + 0.5), 1)
	local width = length / count
	for index = 1, count do
		-- A little bigger than its space, never smaller: no gaps.
		local scale = width / 10 * rng:NextNumber(1, 1.12)
		local at = frame * CFrame.new(-length / 2 + (index - 0.5) * width, Config.WallHeight + 0.05 - style.DripTop * scale, 0.05)
		placeModel(chunkAt(at.X), style, "WallDrip", at, scale)
	end
end

local function buildCave(parent: Instance, style: Style, x: number, side: number)
	local frame = CFrame.lookAlong(Vector3.new(x, LANE_Y, side * WALL_Z), Vector3.new(0, 0, -side))
	local w, h = Config.CaveWidth + 1, Config.CaveHeight + 1
	brick(parent, "Opening", Vector3.new(w, h, 0.4), frame * CFrame.new(0, h / 2, 0), CAVE_DARK, SMOOTH)
	placeModel(parent, style, "CaveArch", frame, 1)
end

local function buildScenery(chunkAt: Chunks, style: Style, side: number, x0: number, laneStart: number, x1: number, steppedEnd: boolean, landmarks: { Vector3 }, rng: Random)
	-- Models face the lane, give or take.
	local function put(kind: string, scale: number, x: number, y: number, z: number, sway: number)
		for _, mark in landmarks do -- Y holds how much room it needs
			if z > TERRACE_END_Z - 20 and (Vector3.new(x, 0, side * z) - Vector3.new(mark.X, 0, mark.Z)).Magnitude < mark.Y then
				return
			end
		end
		local face = if side > 0 then CFrame.identity else HALF_TURN
		-- The street sign points down the lane and reads the same from both sides.
		local turn = if kind == "Sign" then CFrame.identity else face * CFrame.Angles(0, rng:NextNumber(-sway, sway), 0)
		local parts = placeModel(chunkAt(x), style, kind, CFrame.new(x, y, side * z) * turn, scale, rng)
		if kind == "FloatRock" then
			local seed = rng:NextNumber(0, 6)
			for _, p in parts do
				if string.match(p.Name, "^Float") then
					animate(p, "Bob", seed)
				end
			end
		end
	end
	-- One of each in turn, so the same thing never stands twice in a row.
	local function dealer(kinds: { string }): () -> string
		local at = rng:NextInteger(1, #kinds)
		return function()
			at = at % #kinds + 1
			return kinds[at]
		end
	end

	for step = 0, Config.TerraceSteps do
		local from = (if steppedEnd then x0 + step * style.Tile else x0) + 5
		local length = x1 - 5 - from
		local z, y = WALL_Z + step * Config.TerraceDepth, terraceY(step)
		local tree, small = dealer(style.Trees), dealer(style.Small)
		local count = math.floor(length / style.TreeGap + 0.5)
		for index = 1, count do
			put(tree(), rng:NextNumber(0.9, 1.15), from + (index - 0.5 + rng:NextNumber(-0.25, 0.25)) * length / count, y, z + 7.5, 0.5)
		end
		count = math.floor(length / style.SmallGap + 0.5)
		for index = 1, count do
			put(small(), rng:NextNumber(0.9, 1.2), from + (index - rng:NextNumber(0, 0.3)) * length / count - 5, y, z + rng:NextNumber(4, 6), 0.6)
		end
	end

	-- Big ones on the hilltop, for the skyline
	local tree = dealer(style.Trees)
	local from = (if steppedEnd then x0 + Config.TerraceSteps * style.Tile else x0) + 12
	local count = math.floor((x1 - 12 - from) / style.HillGap + 0.5)
	for index = 1, count do
		put(tree(), style.HillScale * rng:NextNumber(0.85, 1.15), from + (index - 0.5) * (x1 - 12 - from) / count, terraceY(Config.TerraceSteps) - 0.7, TERRACE_END_Z + rng:NextNumber(14, 60), 0.6)
	end

	local edge = style.Edge
	if edge then
		for x = x0 + 14, x1 - 6, 31 do
			put(edge, 1, x, terraceY(0), WALL_Z + 1, 0)
			put(edge, 1, x + 10, terraceY(0), WALL_Z + 1, 0)
		end
	end

	-- Small enough to stay outside |z| 62
	local foot = dealer(style.Foot)
	for x = laneStart + style.CaveGap, x1 - 10, style.CaveGap do
		put(foot(), 1, x - 3, LANE_Y, WALL_Z - 5.5, 0.3)
		put(foot(), 0.8, x + 4, LANE_Y, WALL_Z - 5, 0.3)
	end
end

-- Where two biomes meet: mixed bricks across the lane, and broken courses of
-- both colours up the walls.
local function buildSeam(ground: Instance, chunkAt: Chunks, before: Style, style: Style, x: number)
	local tile = Config.SeamTile
	for _, row in gridCells(-WALL_Z, WALL_Z, tile) do
		for column = -2, 1 do
			-- Mostly the old biome on its side, mostly the new one on the other.
			local own = if column < 0 then before else style
			local other = if column < 0 then style else before
			local near = column == -1 or column == 0
			local pick = if near and row.Index % 2 == 0 or row.Index % 5 == (column + 2) then other else own
			box(ground, "Seam", Vector3.new(x + column * tile, LANE_Y - 0.5, row.Low), Vector3.new(x + (column + 1) * tile, LANE_Y + 0.08, row.High), if (row.Index + column) % 2 == 0 then pick.GroundA else pick.GroundB)
		end
	end
	for _, side in { -1, 1 } do
		-- One face of the model for both walls: turning it would swap the biomes.
		placeModel(chunkAt(x), style, "Gate", CFrame.new(x, LANE_Y, side * (WALL_Z - 3)), 1.3)
		for step = 0, Config.TerraceSteps do
			placeModel(chunkAt(x), style, "Gate", CFrame.new(x, terraceY(step), side * (WALL_Z + step * Config.TerraceDepth + 3)), 1.3)
		end
		-- Interlocking bricks on the wall itself
		local rows = 6
		local height = Config.WallHeight / rows
		for row = 1, rows do
			local reach = if row % 2 == 0 then 4 else 8
			for way, own in { [-1] = before, [1] = style } do
				local z0, z1 = zRange(side, WALL_Z - (if row % 2 == 0 then 1.6 else 1), WALL_Z + 0.5)
				local x0, x1 = math.min(x, x + way * reach), math.max(x, x + way * reach)
				box(ground, "Seam", Vector3.new(x0, LANE_Y + (row - 1) * height, z0), Vector3.new(x1, LANE_Y + row * height, z1), if row % 2 == 0 then own.WallA else own.GroundB)
			end
		end
	end
end

local function buildLandmark(parent: Instance, style: Style, mark: Config.Landmark, x: number)
	local model = persistent(parent, mark.Name)
	local y = mark.Y or terraceY(Config.TerraceSteps) - 1
	local at = Vector3.new(x, y, mark.Z)
	local parts = placeModel(model, style, mark.Name, CFrame.new(at), mark.Scale)
	for _, p in parts do
		if p.Name == "Sails" or p.Name == "SailsFrame" then
			animate(p, "Spin", 0, at + Vector3.new(-21.5, 56, 0) * mark.Scale, Vector3.new(0.5, 0, 0))
		elseif p.Name == "Ring" then
			-- Around the ring's own tilted axis, from tools/models/glitch_void.py
			animate(p, "Spin", 0, at + Vector3.new(0, 79.2, 0) * mark.Scale, Vector3.new(0.4087, 0.9118, 0.0402) * 0.06)
		end
	end
	if mark.Name == "Volcano" then
		local vent = brick(model, "Vent", Vector3.new(24, 1, 24) * mark.Scale, CFrame.new(at + Vector3.new(0, 104, 0) * mark.Scale), WHITE, SMOOTH)
		vent.Transparency = 1
		local smoke = Instance.new("ParticleEmitter")
		smoke.Texture = "rbxasset://textures/particles/SquareParticle.png"
		smoke.Color = ColorSequence.new(Color3.fromRGB(255, 130, 60), Color3.fromRGB(80, 60, 70))
		smoke.Size = NumberSequence.new(7, 10)
		smoke.Transparency = NumberSequence.new(0.35, 1)
		smoke.Lifetime = NumberRange.new(5, 7)
		smoke.Speed = NumberRange.new(9, 14)
		smoke.Rotation = NumberRange.new(0, 90)
		smoke.Rate = 4
		smoke.Parent = vent
	end
end

-- BIOME --------------------------------------------------------------------------
function BiomeBuilder.build(parent: Instance, scenery: Instance, biomeIndex: number): Folder
	local style = Config.getStyle(biomeIndex)
	local biome = GameConfig.Biomes[biomeIndex]
	local first = biomeIndex == 1
	local start = biome.Start / GameConfig.MetersPerStud
	local x1 = biome.End / GameConfig.MetersPerStud
	-- The first lane starts at the platform; its walls carry on past it.
	local laneStart = if first then EDGE else start
	local x0 = if first then Config.Platform.HillStartX else laneStart
	local rng = Random.new(Config.Seed + biomeIndex)
	local chunkAt = chunkMaker(scenery, biomeIndex, x0, x1)

	local zone = Instance.new("Folder")
	zone.Name = `Biome{biomeIndex}_{biome.Name}`
	local ground, walls, terraces = persistent(zone, "Ground"), persistent(zone, "Walls"), persistent(zone, "Terraces")

	checkerboard(ground, laneStart, x1, WALL_Z, LANE_Y, style, style.Tile)
	solid(ground, "Floor", Vector3.new(laneStart, LANE_Y - 4, -WALL_Z - 1), Vector3.new(x1, LANE_Y, WALL_Z + 1))
	if biomeIndex > 1 then
		buildSeam(ground, chunkAt, Config.getStyle(biomeIndex - 1), style, x0)
	end

	local clear: { Vector3 } = {}
	for _, mark in style.Landmarks do
		buildLandmark(zone, style, mark, start + mark.X)
		table.insert(clear, Vector3.new(start + mark.X, mark.Clear, mark.Z))
	end

	for _, side in { -1, 1 } do
		-- One stud longer at the hub end, to close the corner between the two cliffs
		local from = if first then x0 - 1 else x0
		local middle, inward = Vector3.new((from + x1) / 2, LANE_Y, side * WALL_Z), Vector3.new(0, 0, -side)
		buildCliff(walls, style, middle, inward, x1 - from)
		buildOverhang(chunkAt, style, middle, inward, x1 - from, rng)
		if first then
			middle = Vector3.new(x0, LANE_Y, side * (WALL_Z + TERRACE_END_Z) / 2)
			buildCliff(walls, style, middle, -Vector3.xAxis, TERRACE_END_Z - WALL_Z)
			buildOverhang(chunkAt, style, middle, -Vector3.xAxis, TERRACE_END_Z - WALL_Z, rng)
		end
		buildTerraces(terraces, style, side, x0, x1, first)
		for x = laneStart + style.CaveGap / 2, x1 - Config.CaveWidth - 3, style.CaveGap do
			buildCave(chunkAt(x), style, x, side)
		end
		buildScenery(chunkAt, style, side, x0, laneStart, x1, first, clear, rng)
	end
	zone.Parent = parent
	return zone
end

-- PLATFORM ------------------------------------------------------------------------
function BiomeBuilder.buildPlatform(parent: Instance)
	local P = Config.Platform
	local style = Config.getStyle(1)
	local root = Instance.new("Folder")
	root.Name = "Platform"
	root.Parent = parent
	local ground = persistent(root, "Ground")
	local hubBack = GameConfig.Hub.PenCenterX - GameConfig.Hub.PenDepth / 2 - 10
	local lawnEnd = GameConfig.Hub.GiantLawnEndX

	-- What you stand on comes first, in case someone spawns during the build
	solid(ground, "Floor", Vector3.new(lawnEnd, LANE_Y - 1, -P.HalfWidth), Vector3.new(P.HillStartX, PLATFORM_Y, P.HalfWidth))
	solid(ground, "Floor", Vector3.new(P.HillStartX, LANE_Y - 1, -WALL_Z - 1), Vector3.new(EDGE, PLATFORM_Y, WALL_Z + 1))
	-- What you see: hub, the narrower part between the hills, and the giants' lawn
	checkerboard(ground, hubBack, P.HillStartX, P.HalfWidth, PLATFORM_Y, style, style.Tile)
	checkerboard(ground, P.HillStartX, EDGE, WALL_Z, PLATFORM_Y, style, style.Tile)
	checkerboard(ground, lawnEnd, hubBack, P.HalfWidth, PLATFORM_Y, style, P.LawnTileSize)
	solid(ground, "Meadow", Vector3.new(P.MeadowX, PLATFORM_Y - 6, -Config.HillOuterZ), Vector3.new(P.HillStartX + 1, PLATFORM_Y - 0.4, Config.HillOuterZ), style.Hill)

	-- Front edge: dirt under a grass lip, then the glowing launch line
	for _, cell in gridCells(-WALL_Z, WALL_Z, style.Tile) do
		box(ground, "Dirt", Vector3.new(EDGE - 1, LANE_Y, cell.Low), Vector3.new(EDGE, PLATFORM_Y - 1, cell.High), if cell.Index % 2 == 0 then style.WallA else style.WallB)
	end
	box(ground, "LineWhite", Vector3.new(EDGE - 1.6, PLATFORM_Y - 0.5, -WALL_Z), Vector3.new(EDGE - 1, PLATFORM_Y + 0.3, WALL_Z), WHITE, NEON)
	box(ground, "LineOrange", Vector3.new(EDGE - 1, PLATFORM_Y - 0.5, -WALL_Z), Vector3.new(EDGE + 0.2, PLATFORM_Y + 0.5, WALL_Z), P.LineColor, NEON)

	-- Steps back up from the lane. A hidden ramp makes them smooth to walk.
	local drop = PLATFORM_Y - LANE_Y
	for _, side in { -1, 1 } do
		local z0, z1 = zRange(side, WALL_Z - P.StepWidth, WALL_Z)
		for index = 1, P.StepCount do
			local x = EDGE + (index - 1) * P.StepLength / P.StepCount
			local top = PLATFORM_Y - (index - 0.5) * drop / P.StepCount
			box(ground, "Step", Vector3.new(x, LANE_Y - 0.5, z0), Vector3.new(x + P.StepLength / P.StepCount, top, z1), if index % 2 == 0 then style.GroundA else style.GroundB)
		end
		local ramp = Instance.new("WedgePart")
		ramp.Name = "Ramp"
		ramp.Size = Vector3.new(P.StepWidth, drop, P.StepLength)
		-- A wedge is tall at its back, so its front looks down the lane.
		ramp.CFrame = CFrame.lookAlong(Vector3.new(EDGE + P.StepLength / 2, (PLATFORM_Y + LANE_Y) / 2, (z0 + z1) / 2), Vector3.xAxis)
		ramp.Transparency = 1
		ramp.Anchored = true
		ramp.CastShadow = false
		ramp.Parent = ground
	end

	-- Trees around the lawn, clear of the giants (|z| < 100)
	local rng = Random.new(Config.Seed)
	local trees = Instance.new("Folder")
	trees.Name = "Trees"
	trees.Parent = root
	local function plant(x: number, z: number)
		local tree = Instance.new("Model")
		tree.Name = "Tree"
		tree.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		placeModel(tree, style, style.Trees[rng:NextInteger(1, #style.Trees)], CFrame.new(x, PLATFORM_Y - 0.4, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), rng:NextNumber(1.1, 1.5))
		tree.Parent = trees
	end
	for _, side in { -1, 1 } do
		local gap = (hubBack - lawnEnd) / P.BackTrees
		for index = 1, P.BackTrees do
			plant(lawnEnd + (index - 0.5 + rng:NextNumber(-0.3, 0.3)) * gap, side * (P.HalfWidth + rng:NextNumber(12, 45)))
		end
	end
	for index = -3, 3 do
		plant(lawnEnd - rng:NextNumber(14, 40), index * 32)
	end
end

function BiomeBuilder.buildClouds(parent: Instance)
	local rng = Random.new(Config.Seed)
	local clouds = persistent(parent, "Clouds")
	local C = Config.Clouds
	for index = 1, C.Count do
		local side = if index % 2 == 0 then 1 else -1
		local at = Vector3.new(-260 + index * 60, rng:NextNumber(C.MinY, C.MaxY), side * rng:NextNumber(70, 300))
		local s = rng:NextNumber(0.8, 1.5)
		for _, puff in {
			{ Vector3.new(16, 7, 38), Vector3.zero },
			{ Vector3.new(14, 8, 22), Vector3.new(1, 5, -3) },
			{ Vector3.new(12, 7, 11), Vector3.new(0, 10, -1) },
			{ Vector3.new(11, 7, 12), Vector3.new(-1, 3, 14) },
			{ Vector3.new(20, 5, 20), Vector3.new(2, -1, 6) },
		} do
			brick(clouds, "Cloud", puff[1] * s, CFrame.new(at + puff[2] * s), WHITE)
		end
	end
end

return BiomeBuilder
