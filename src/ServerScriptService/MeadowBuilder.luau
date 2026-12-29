--!strict
-- MeadowBuilder: biome 1, x -30 to 125. Map folder: YeetMap.Biome1_Backyard.
-- See docs/AGENTS.md. Three layers on each side of the lane:
--   near    the dirt wall at |z| 75 and what stands against it
--   middle  a plateau with the farm, and at the far end a ridge and a mountain
--           with the railway tunnel
--   far     pale hills
-- The same terrace heights as BiomeBuilder at x = 125 keep the seam closed.
-- Things that move are tagged "MeadowMover"; MeadowLife moves them on each
-- client. A thing made of several parts is welded to one anchored root.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BiomeBuilder = require(script.Parent.BiomeBuilder)
local MapKit = require(script.Parent.MapKit)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)

local MeadowBuilder = {}

local brick, box, solid, persistent = BiomeBuilder.brick, BiomeBuilder.box, BiomeBuilder.solid, BiomeBuilder.persistent
local zRange, gridCells, placeModel = BiomeBuilder.zRange, BiomeBuilder.gridCells, BiomeBuilder.placeModel

local style = Config.getStyle(1)
local rgb = Color3.fromRGB
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon

local GRASS, GRASS_LOW, GRASS_TOP = style.GroundA, style.GroundB, rgb(110, 218, 48)
local DIRT, DIRT_LOW, DIRT_TOP = style.WallA, style.WallB, rgb(154, 98, 62)
local STONE, STONE_LOW, STONE_TOP = rgb(150, 190, 216), rgb(104, 144, 182), rgb(198, 224, 240)
local CREAM, CREAM_LOW = rgb(255, 238, 196), rgb(236, 198, 140)
local RED, RED_LOW = rgb(226, 62, 40), rgb(164, 36, 36)
local BLUE, BLUE_LOW = rgb(62, 134, 236), rgb(40, 92, 184)
local YELLOW, YELLOW_LOW = rgb(255, 204, 44), rgb(236, 150, 30)
local WOOD, WOOD_LOW, PLANK = rgb(134, 76, 40), rgb(96, 54, 34), rgb(200, 136, 72)
local LEAF, LEAF_LOW, LEAF_TOP = rgb(74, 196, 40), rgb(38, 154, 38), rgb(124, 224, 56)
local WHITE, IRON, DARK = rgb(250, 250, 250), rgb(58, 60, 92), rgb(14, 12, 30)
local GLOW = rgb(255, 214, 96)
local WATER, WATER_LOW = rgb(78, 186, 250), rgb(44, 142, 232)
local PETALS = { rgb(255, 120, 170), rgb(255, 206, 40), rgb(250, 250, 250), rgb(255, 130, 60) }

-- LAYOUT (studs)
local X0, X1 = Config.Platform.HillStartX, GameConfig.Biomes[1].End / GameConfig.MetersPerStud
local EDGE = GameConfig.PlatformEdge
local PLATFORM_Y, LANE_Y = GameConfig.getGroundY(EDGE), GameConfig.getGroundY(EDGE + 1)
local WALL_Z = Config.LaneHalfWidth
local SHELF_Y = LANE_Y + Config.WallHeight -- top of the wall
local PLATEAU_Y, PLATEAU_Z = SHELF_Y + Config.TerraceHeight, WALL_Z + Config.TerraceDepth
local PLATEAU_X = X0 + 10
local RIDGE_X = 84 -- from here to the seam the terraces keep climbing
local TOP_Y = SHELF_Y + Config.TerraceSteps * Config.TerraceHeight
local OUTER_Z = Config.HillOuterZ
local FALL_X = 55 -- the waterfall on the left

local BRIDGE_X, DECK_Y = 112, 104 -- the underside stays at 95 or higher
local PILLAR_Z, PIER_Z, MOUTH_Z = 71.4, 112, 150
local PARK_Z = MOUTH_Z + 17 -- where the train waits, inside the mountain

-- A place to build in. Its front looks along -Z, y = 0 is the ground.
type Site = { Parent: Instance, At: CFrame }
type Chunks = (x: number) -> Instance

-- PARTS -----------------------------------------------------------------------
-- x and z are the middle of the block, y is its foot.
local function block(site: Site, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, turn: CFrame?, material: Enum.Material?): Part
	local at = site.At * CFrame.new(x, y + h / 2, z)
	return brick(site.Parent, "Block", Vector3.new(w, h, d), if turn then at * turn else at, color, material)
end

-- The same, with a shadow: for big shapes only.
local function big(site: Site, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, turn: CFrame?): Part
	local p = block(site, w, h, d, x, y, z, color, turn)
	p.CastShadow = true
	return p
end

-- Falls away toward its front, which `yaw` (degrees) turns.
local function wedge(site: Site, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, yaw: number)
	local p = Instance.new("WedgePart")
	p.Name = "Wedge"
	p.Size = Vector3.new(w, h, d)
	p.CFrame = site.At * CFrame.new(x, y + h / 2, z) * CFrame.Angles(0, math.rad(yaw), 0)
	p.Color = color
	p.Material = SMOOTH
	p.MaterialVariant = Config.StudVariant
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Parent = site.Parent
	BiomeBuilder.breathe()
end

local function beam(site: Site, from: Vector3, to: Vector3, width: number, color: Color3)
	brick(site.Parent, "Beam", Vector3.new(width, width, (to - from).Magnitude), site.At * CFrame.lookAt((from + to) / 2, to), color)
end

-- Eight-sided drum out of four crossed blocks. Slightly different heights keep
-- their tops from flickering.
local function drum(site: Site, width: number, h: number, x: number, y: number, z: number, color: Color3)
	for index = 0, 3 do
		block(site, width, h - index * 0.06, width * 0.414, x, y, z, color, CFrame.Angles(0, index * math.pi / 4, 0)).CastShadow = index == 0
	end
end

-- Two mirrored roof slabs, from (inner, top) down to (outer, bottom). Ridge along Z.
local function slabs(site: Site, z: number, depth: number, inner: number, top: number, outer: number, bottom: number, thick: number, color: Color3)
	local angle = math.atan2(top - bottom, outer - inner)
	local length = math.sqrt((top - bottom) ^ 2 + (outer - inner) ^ 2)
	for _, way in { -1, 1 } do
		local at = CFrame.new(way * (inner + outer) / 2, (top + bottom) / 2, z) * CFrame.Angles(0, 0, -way * angle)
		brick(site.Parent, "Roof", Vector3.new(length, thick, depth), site.At * at * CFrame.new(0, thick / 2, 0), color).CastShadow = true
	end
end

-- Fills the triangle under a roof.
local function gable(site: Site, width: number, rise: number, depth: number, x: number, y: number, z: number, color: Color3)
	wedge(site, depth, rise, width / 2, x + width / 4, y, z, color, -90)
	wedge(site, depth, rise, width / 2, x - width / 4, y, z, color, 90)
end

local function glow(site: Site, w: number, h: number, d: number, x: number, y: number, z: number)
	block(site, w, h, d, x, y, z, GLOW, nil, NEON)
end

-- A window on a front wall at z: frame, warm glass, crossbar, sill.
local function window(site: Site, w: number, h: number, x: number, y: number, z: number, frame: Color3)
	block(site, w + 1.6, h + 1.6, 0.8, x, y - 0.8, z - 0.2, frame)
	glow(site, w, h, 0.4, x, y, z - 0.6)
	block(site, 0.6, h, 0.4, x, y, z - 0.8, frame)
	block(site, w + 2.4, 0.9, 1.8, x, y - 1.2, z - 0.7, frame)
end

local function lantern(site: Site, x: number, y: number, z: number)
	block(site, 2, 0.6, 2, x, y, z, IRON)
	glow(site, 1.4, 1.8, 1.4, x, y + 0.6, z)
	block(site, 2.2, 0.8, 2.2, x, y + 2.4, z, IRON)
end

-- MOVING THINGS ---------------------------------------------------------------
local function move(p: BasePart, motion: string, attributes: { [string]: any }?)
	p:SetAttribute("Motion", motion)
	for key, value in attributes or {} do
		p:SetAttribute(key, value)
	end
	CollectionService:AddTag(p, "MeadowMover")
end

-- Welds parts to one invisible anchored root, so moving the root moves them all.
local function group(parent: Instance, at: CFrame, parts: { BasePart }, motion: string, attributes: { [string]: any }?)
	local root = brick(parent, "Root", Vector3.one, at, WHITE, SMOOTH)
	root.Transparency = 1
	for _, p in parts do
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = root, p
		weld.C0 = at:ToObjectSpace(p.CFrame)
		weld.Parent = p
		p.Massless = true
		p.Anchored = false
	end
	move(root, motion, attributes)
end

local function getParts(model: Instance): { BasePart }
	local parts: { BasePart } = {}
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") then
			table.insert(parts, item)
		end
	end
	return parts
end

-- TERRAIN ---------------------------------------------------------------------
-- Uneven bricks over a cliff. `frame` stands at the middle of its foot and
-- looks outward. With a stone foot the lowest row is blue stone.
local function bricks(parent: Instance, frame: CFrame, length: number, height: number, cell: number, stoneFoot: boolean, rng: Random)
	local columns = math.max(math.floor(length / cell + 0.5), 1)
	local width = length / columns
	for column = 1, columns do
		local x, y = -length / 2 + (column - 0.5) * width, 0
		if stoneFoot then
			y = rng:NextNumber(6.5, 10)
			local out = rng:NextNumber(1, 2.2)
			brick(parent, "Stone", Vector3.new(width, y, out + 1), frame * CFrame.new(x, y / 2, (1 - out) / 2), if column % 2 == 0 then STONE else STONE_LOW)
		end
		local rows = math.max(math.floor((height - y) / cell + 0.5), 1)
		local tall = (height - y) / rows
		for row = 1, rows do
			local out = rng:NextNumber(0.1, 1.1)
			local tone = rng:NextInteger(1, 6) + (if row == 1 then 2 elseif row == rows then -1 else 0)
			local color = if tone <= 1 then DIRT_TOP elseif tone <= 4 then DIRT else DIRT_LOW
			brick(parent, "Dirt", Vector3.new(width, tall, out + 1), frame * CFrame.new(x, y + (row - 0.5) * tall, (1 - out) / 2), color)
		end
	end
end

-- Jagged grass hanging over an edge: short light pieces over long dark ones.
local function lip(parent: Instance, from: Vector3, to: Vector3, out: Vector3, scale: number, rng: Random)
	local length = (to - from).Magnitude
	local count = math.max(math.floor(length / (6.5 * scale) + 0.5), 1)
	local width = length / count
	for index = 1, count do
		local long = index % 2 == 0
		local h = (if long then rng:NextNumber(4.6, 7.5) else rng:NextNumber(2.4, 4)) * scale
		local thick = if long then 1.6 else 2.3
		local at = from:Lerp(to, (index - 0.5) / count) + out * (thick / 2 - 0.3) - Vector3.new(0, h / 2 - (if long then -0.15 else 0.12), 0)
		brick(parent, "Lip", Vector3.new(width + (if long then 0 else 0.7), h, thick), CFrame.lookAlong(at, out), if long then GRASS_LOW else GRASS_TOP)
	end
end

local function tiles(parent: Instance, side: number, x0: number, x1: number, near: number, far: number, y: number, tile: number)
	local z0, z1 = zRange(side, near, far)
	local rows = gridCells(z0, z1, tile)
	for _, column in gridCells(x0, x1, tile) do
		for _, row in rows do
			box(parent, "Grass", Vector3.new(column.Low, y - 1, row.Low), Vector3.new(column.High, y, row.High), if (column.Index + row.Index) % 2 == 0 then GRASS else GRASS_LOW)
		end
	end
end

-- A step of hill that reaches the seam. Seen from the hub and from the lane.
local function hill(parent: Instance, side: number, x0: number, x1: number, near: number, far: number, bottom: number, top: number, rng: Random)
	local z0, z1 = zRange(side, near + 0.5, far)
	box(parent, "Body", Vector3.new(x0 + 0.5, bottom - 1, z0), Vector3.new(x1 - 0.2, top - 1, z1), DIRT).CastShadow = true
	z0, z1 = zRange(side, near - 0.6, far)
	box(parent, "Cap", Vector3.new(x0 - 0.6, top - 1.4, z0), Vector3.new(x1, top, z1), if math.floor(top / 10) % 2 == 0 then GRASS else GRASS_LOW)
	local inward, height = Vector3.new(0, 0, -side), top - bottom - 1
	local seen = math.min(far, near + 80) -- nobody sees the rest of the hub side
	local cell = if height > 20 then 15 else 11
	bricks(parent, CFrame.lookAlong(Vector3.new((x0 + x1) / 2, bottom, side * near), inward), x1 - x0, height, cell, false, rng)
	bricks(parent, CFrame.lookAlong(Vector3.new(x0, bottom, side * (near + seen) / 2), -Vector3.xAxis), seen - near, height, cell, false, rng)
	lip(parent, Vector3.new(x0, top, side * near), Vector3.new(x1, top, side * near), inward, 1, rng)
	lip(parent, Vector3.new(x0, top, side * near), Vector3.new(x0, top, side * seen), -Vector3.xAxis, 1, rng)
end

local function buildTerrain(zone: Instance, chunkAt: Chunks, side: number, rng: Random)
	local walls, terraces = persistent(zone, "Walls"), persistent(zone, "Terraces")
	local inward = Vector3.new(0, 0, -side)

	-- Solid hills under it all
	local z0, z1 = zRange(side, WALL_Z + 0.5, OUTER_Z)
	solid(terraces, "Hill", Vector3.new(X0 + 0.5, LANE_Y - 1, z0), Vector3.new(X1 - 0.2, SHELF_Y - 0.5, z1), style.Hill).CastShadow = true
	z0, z1 = zRange(side, PLATEAU_Z + 0.5, OUTER_Z)
	solid(terraces, "Hill", Vector3.new(PLATEAU_X + 0.5, SHELF_Y - 1, z0), Vector3.new(X1 - 0.2, PLATEAU_Y - 0.5, z1), style.Hill).CastShadow = true

	-- The wall along the lane, one stud longer to close the corner, and round to the hub
	bricks(walls, CFrame.lookAlong(Vector3.new((X0 - 1 + X1) / 2, LANE_Y, side * WALL_Z), inward), X1 - X0 + 1, Config.WallHeight - 1, 10.5, true, rng)
	bricks(walls, CFrame.lookAlong(Vector3.new(X0, LANE_Y, side * (WALL_Z + 60)), -Vector3.xAxis), 120, Config.WallHeight - 1, 14, true, rng)
	bricks(walls, CFrame.lookAlong(Vector3.new(X0, LANE_Y, side * (WALL_Z + 120 + OUTER_Z) / 2), -Vector3.xAxis), OUTER_Z - WALL_Z - 120, Config.WallHeight - 1, 22, true, rng)
	bricks(walls, CFrame.lookAlong(Vector3.new((PLATEAU_X + RIDGE_X) / 2, SHELF_Y, side * PLATEAU_Z), inward), RIDGE_X - PLATEAU_X, 9, 10, false, rng)
	bricks(walls, CFrame.lookAlong(Vector3.new(PLATEAU_X, SHELF_Y, side * (PLATEAU_Z + 50)), -Vector3.xAxis), 100, 9, 12, false, rng)
	for x = X0 + 5, X1 - 5, 10 do
		if side > 0 or math.abs(x - FALL_X) > 5 then
			local at = CFrame.lookAlong(Vector3.new(x, SHELF_Y + 0.05 - style.DripTop, side * (WALL_Z - 1)), inward)
			placeModel(chunkAt(x), style, "WallDrip", at, 1)
		end
	end
	lip(walls, Vector3.new(X0, SHELF_Y, side * (WALL_Z - 1)), Vector3.new(X0, SHELF_Y, side * 195), -Vector3.xAxis, 1.3, rng)
	lip(walls, Vector3.new(X0, SHELF_Y, side * 195), Vector3.new(X0, SHELF_Y, side * OUTER_Z), -Vector3.xAxis, 2.4, rng)
	lip(walls, Vector3.new(PLATEAU_X, PLATEAU_Y, side * PLATEAU_Z), Vector3.new(RIDGE_X, PLATEAU_Y, side * PLATEAU_Z), inward, 1, rng)
	lip(walls, Vector3.new(PLATEAU_X, PLATEAU_Y, side * PLATEAU_Z), Vector3.new(PLATEAU_X, PLATEAU_Y, side * 180), -Vector3.xAxis, 1.2, rng)

	tiles(terraces, side, X0, X1, WALL_Z - 1, PLATEAU_Z, SHELF_Y, 10)
	tiles(terraces, side, X0, PLATEAU_X, PLATEAU_Z, 190, SHELF_Y, 20)
	tiles(terraces, side, PLATEAU_X, RIDGE_X + 6, PLATEAU_Z, 135, PLATEAU_Y, 15)
	tiles(terraces, side, PLATEAU_X, RIDGE_X + 6, 135, 260, PLATEAU_Y, 30)

	-- The ridge climbs as high as the next biome's terraces
	for step = 2, Config.TerraceSteps do
		local top = SHELF_Y + step * Config.TerraceHeight
		hill(terraces, side, RIDGE_X + (step - 2) * 2.5, X1, WALL_Z + step * Config.TerraceDepth, OUTER_Z, top - Config.TerraceHeight, top, rng)
	end
end

-- PLANTS ----------------------------------------------------------------------
-- A sculpted tree whose leaves sway.
local function swayingTree(parent: Instance, kind: string, at: CFrame, scale: number, rng: Random)
	local leaves: { BasePart } = {}
	for _, p in placeModel(parent, style, kind, at, scale) do
		if string.match(p.Name, "^Leaves") then
			table.insert(leaves, p)
		end
	end
	group(parent, at * CFrame.new(0, 4 * scale, 0), leaves, "Sway", { Seed = rng:NextNumber(0, 6) })
end

-- A big stepped fir out of blocks.
local function blockFir(parent: Instance, foot: Vector3, scale: number, rng: Random)
	local site: Site = { Parent = parent, At = CFrame.new(foot) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0) }
	local s = scale
	block(site, 3 * s, 5 * s, 3 * s, 0, -0.5, 0, WOOD)
	for index, tier in { { 13, 4.5, LEAF_LOW }, { 10.5, 4.5, LEAF }, { 7.5, 4.5, LEAF }, { 4.4, 4, LEAF_TOP } } :: { { any } } do
		local w: number, h: number = tier[1] * s, tier[2] * s
		local p = block(site, w, h, w * 0.92, rng:NextNumber(-0.4, 0.4) * s, (3.4 + (index - 1) * 4.3) * s, rng:NextNumber(-0.4, 0.4) * s, tier[3], CFrame.Angles(0, index * 0.2, 0))
		p.CastShadow = index == 1
	end
end

-- A big round tree out of blocks.
local function blockOak(parent: Instance, foot: Vector3, scale: number, rng: Random)
	local site: Site = { Parent = parent, At = CFrame.new(foot) * CFrame.Angles(0, rng:NextNumber(-0.6, 0.6), 0) }
	local s = scale
	block(site, 5.5 * s, 3 * s, 5 * s, 0, -0.5, 0, WOOD_LOW)
	block(site, 3.8 * s, 9 * s, 3.6 * s, 0, 1 * s, 0, WOOD)
	big(site, 17 * s, 6 * s, 15 * s, 0, 8 * s, 0, LEAF_LOW)
	big(site, 14 * s, 6.5 * s, 13.5 * s, 1 * s, 12 * s, -0.5 * s, LEAF, CFrame.Angles(0, 0.3, 0))
	block(site, 8 * s, 5 * s, 8 * s, -6.5 * s, 9.5 * s, -3 * s, LEAF, CFrame.Angles(0, 0.5, 0))
	block(site, 9.5 * s, 5 * s, 9 * s, 0.5 * s, 17 * s, 0.5 * s, LEAF_TOP, CFrame.Angles(0, 0.1, 0))
end

local function buildPlants(zone: Instance, chunkAt: Chunks, side: number, clear: { Vector3 }, rng: Random)
	local function isFree(x: number, z: number, room: number): boolean
		for _, mark in clear do -- Y holds how much room it needs
			if math.sqrt((x - mark.X) ^ 2 + (z - mark.Z) ^ 2) < mark.Y + room then
				return false
			end
		end
		return true
	end
	local face = if side > 0 then 0 else math.pi

	-- On top of the wall: a fence, swaying trees, bushes and flowers
	local trees = persistent(zone, "Trees")
	local kinds, small = { "Oak", "Tower", "Lean" }, { "Bush", "Flower", "Rock", "Flower", "Bush" }
	for index = 0, 6 do
		local x = -21 + index * 21 + rng:NextNumber(-3, 3)
		if isFree(x, side * 82, 6) then
			swayingTree(trees, kinds[index % 3 + 1], CFrame.new(x, SHELF_Y, side * 82.5) * CFrame.Angles(0, face + rng:NextNumber(-0.5, 0.5), 0), rng:NextNumber(0.85, 1.05), rng)
		end
	end
	for index = 0, 9 do
		local x = X0 + 6 + index * 15.5
		if isFree(x, side * 77, 5) then
			if index % 3 == 1 then
				placeModel(chunkAt(x), style, "Fence", CFrame.new(x, SHELF_Y, side * (WALL_Z + 1)) * CFrame.Angles(0, face, 0), 1)
			else
				placeModel(chunkAt(x), style, small[index % #small + 1], CFrame.new(x, SHELF_Y, side * 78.5) * CFrame.Angles(0, face + rng:NextNumber(-0.6, 0.6), 0), rng:NextNumber(1, 1.4), rng)
			end
		end
	end

	-- Along the plateau's edge, behind the farm and up the ridge
	for index = 0, 5 do
		local x = PLATEAU_X + 7 + index * 17
		if isFree(x, side * 95, 5) then
			blockFir(chunkAt(x), Vector3.new(x, PLATEAU_Y, side * (95 + rng:NextNumber(0, 5))), rng:NextNumber(0.8, 1.1), rng)
		end
	end
	for index = 0, 13 do
		local x, z = PLATEAU_X + 8 + (index % 7) * 13.5, 152 + math.floor(index / 7) * 32 + rng:NextNumber(-7, 7)
		if isFree(x, side * z, 8) then
			local plant = if index % 3 == 0 then blockOak else blockFir
			plant(chunkAt(x), Vector3.new(x, PLATEAU_Y, side * z), rng:NextNumber(1.3, 1.8), rng)
		end
	end
	for _, spot in { { 93, 49, 110, 0.9 }, { 97, 59, 124, 0.8 }, { 118, 39, 96, 0.7 }, { 97, 39, 96, 1 }, { 119, 59, 124, 0.7 } } do
		if isFree(spot[1], side * spot[3], 0) then
			blockFir(chunkAt(spot[1]), Vector3.new(spot[1], spot[2], side * spot[3]), spot[4], rng)
		end
	end
end

-- AGAINST THE WALL ------------------------------------------------------------
-- These sites stand at the foot of the wall and look at the lane. Nothing may
-- come closer to it than z = -12.5.
local function wallSite(parent: Instance, side: number, x: number): Site
	local y = if x < EDGE then PLATFORM_Y else LANE_Y
	return { Parent = parent, At = CFrame.lookAlong(Vector3.new(x, y, side * WALL_Z), Vector3.new(0, 0, -side)) }
end

local function crate(site: Site, size: number, x: number, y: number, z: number, turn: number)
	local yaw = CFrame.Angles(0, turn, 0)
	block(site, size, size, size, x, y, z, PLANK, yaw)
	for _, level in { 0, size * 0.78 } do
		block(site, size + 0.5, size * 0.24, size + 0.5, x, y + level, z, WOOD, yaw)
	end
end

local function mushroom(site: Site, s: number, x: number, z: number, lean: number, cap: Color3, capLow: Color3)
	local tilt = CFrame.Angles(0, lean * 2, lean)
	block(site, 2.6 * s, 2.4 * s, 2.6 * s, x, -0.3, z, CREAM_LOW, tilt)
	block(site, 1.9 * s, 4.5 * s, 1.9 * s, x, 1.4 * s, z, CREAM, tilt)
	block(site, 8 * s, 1.6 * s, 7.4 * s, x, 5 * s, z, capLow, tilt)
	block(site, 7 * s, 2 * s, 6.4 * s, x, 6.3 * s, z, cap, tilt)
	block(site, 4.2 * s, 1.4 * s, 3.8 * s, x, 8.2 * s, z, cap, tilt)
	block(site, 1.8 * s, 1.4 * s, 0.6 * s, x - 1.6 * s, 6.5 * s, z - 3.2 * s, WHITE, tilt)
	block(site, 1.4 * s, 1.1 * s, 0.6 * s, x + 1.8 * s, 6.8 * s, z - 3.2 * s, WHITE, tilt)
end

local function mushrooms(site: Site, x: number)
	mushroom(site, 1.15, x, -6.2, 0.08, RED, RED_LOW)
	mushroom(site, 0.7, x + 6, -7.4, -0.14, YELLOW, YELLOW_LOW)
	mushroom(site, 0.5, x - 5, -8, 0.16, YELLOW, YELLOW_LOW)
end

local function flowerBox(site: Site, x: number, y: number, rng: Random)
	block(site, 10, 2.4, 3, x, y, -3, WOOD)
	block(site, 10.8, 0.8, 3.6, x, y + 1.8, -3, PLANK)
	for _, way in { -1, 1 } do
		block(site, 1.2, 3, 2, x + way * 3.5, y - 2.4, -2, WOOD_LOW)
	end
	for index = 0, 3 do
		local at = x - 3.6 + index * 2.4
		local h = rng:NextNumber(1.2, 2.6)
		block(site, 2.3, h, 2.4, at, y + 2.4, -3, if index % 2 == 0 then LEAF else LEAF_LOW)
		block(site, 1.5, 1.3, 1.5, at, y + 2.3 + h, -3.3, PETALS[index + 1], CFrame.Angles(0, 0.6, 0.2))
	end
end

local function ladder(site: Site, x: number, y: number, h: number, z: number)
	for _, way in { -1, 1 } do
		block(site, 0.9, h, 0.9, x + way * 2.1, y, z, WOOD)
	end
	for rung = 1, math.floor(h / 2.6) do
		block(site, 4, 0.8, 0.7, x, y + rung * 2.6 - 1.4, z - 0.2, PLANK)
	end
end

-- A step of rock and earth leaning on the wall, green on top.
local function buttress(site: Site, x: number, rng: Random)
	for index, step in { { 20, 8, 10 }, { 14, 7, 7.5 }, { 8.5, 6, 5.5 } } do
		local w, h, d = step[1], step[2], step[3]
		local y = if index == 1 then 0 elseif index == 2 then 8 else 15
		local shift = x + (index - 1) * 2.4
		big(site, w, h - 1, d, shift, y, -d / 2, if index == 1 then STONE_LOW elseif index == 2 then DIRT_LOW else DIRT)
		block(site, w * 0.45, h * 0.6, 1, shift - w * 0.2, y, -d - 0.2, if index == 1 then STONE else DIRT)
		block(site, w + 1, 1.6, d + 1, shift, y + h - 1.4, -d / 2, GRASS)
		local at = site.At * CFrame.new(shift, y + h + 0.2, -d - 0.4)
		lip(site.Parent, at * Vector3.new(-w / 2, 0, 0), at * Vector3.new(w / 2, 0, 0), site.At.LookVector, 0.6, rng)
	end
end

-- A timber-framed mine tunnel with a cart on its rails.
local function mine(site: Site, x: number)
	block(site, 16, 18, 0.6, x, 0, -2.4, DARK, nil, SMOOTH)
	for _, way in { -1, 1 } do
		block(site, 6, 5, 6, x + way * 10.5, 0, -3.6, STONE_LOW)
		block(site, 4.6, 4, 5, x + way * 10.8, 5, -3.4, STONE)
		block(site, 3.4, 19, 4.4, x + way * 8.2, 0, -4.2, WOOD, CFrame.Angles(0, 0, way * 0.05))
		block(site, 4.2, 1.6, 5.2, x + way * 8.4, 4.6, -4.2, IRON)
		beam(site, Vector3.new(x + way * 7.4, 13, -5), Vector3.new(x + way * 3, 18, -5), 2, PLANK)
		block(site, 0.9, 0.8, 9.5, x + way * 2.2, 0.5, -7.4, IRON)
	end
	big(site, 25, 4, 5.4, x, 18, -4.4, WOOD)
	block(site, 21, 2, 6.2, x, 21.6, -4.4, PLANK)
	for index = 0, 2 do
		block(site, 7.4, 0.6, 1.5, x, 0, -4.5 - index * 3.1, WOOD_LOW)
	end
	block(site, 0.4, 2, 0.4, x, 16.2, -7.4, IRON)
	lantern(site, x, 13.2, -7.4)
	-- The cart carries ore
	block(site, 6.4, 1.4, 5.4, x, 1.6, -8.6, IRON)
	block(site, 7.4, 3.4, 6.2, x, 3, -8.8, BLUE_LOW)
	block(site, 8, 1, 6.8, x, 6, -8.8, YELLOW)
	block(site, 3, 3, 3, x - 1.6, 6, -8.6, YELLOW, CFrame.Angles(0.4, 0.5, 0.3))
	block(site, 2.6, 2.6, 2.6, x + 1.7, 6, -8.9, STONE_TOP, CFrame.Angles(0.3, 0.2, 0.6))
end

-- A plank platform halfway up, with ladders from the floor and to the top.
local function scaffold(site: Site, x: number)
	local y = 14
	big(site, 24, 1.6, 9, x, y, -5, PLANK)
	block(site, 25, 1.4, 1.2, x, y - 0.8, -9.6, WOOD)
	for _, way in { -1, 0, 1 } do
		beam(site, Vector3.new(x + way * 9.5, y, -8.6), Vector3.new(x + way * 9.5, y - 9, -1.6), 1.7, WOOD_LOW)
	end
	for _, way in { -11, -4, 4 } do
		block(site, 1.2, 4.6, 1.2, x + way, y + 1.6, -9, WHITE)
	end
	block(site, 16, 1.1, 0.7, x - 3.6, y + 4, -9, WHITE)
	ladder(site, x + 8.5, 0, y + 2.6, -10.2)
	ladder(site, x - 8, y + 1.6, 14, -3)
	crate(site, 4.6, x + 1, y + 1.6, -4.6, 0.2)
	crate(site, 3.4, x + 1.4, y + 6.2, -4.4, -0.3)
	crate(site, 3.6, x + 6, y + 1.6, -4, 0.5)
	lantern(site, x - 11, y + 6.2, -9)
end

local function cave(site: Site, x: number)
	local s = 1.15
	block(site, (Config.CaveWidth + 1) * s, (Config.CaveHeight + 1) * s, 0.4, x, 0, -2.3, DARK, nil, SMOOTH)
	placeModel(site.Parent, style, "CaveArch", site.At * CFrame.new(x, 0, -2), s)
end

-- A stream crosses the shelf and falls into a pool by the lane.
local function waterfall(zone: Instance, side: number)
	local model = persistent(zone, "Waterfall")
	local site: Site = { Parent = model, At = CFrame.lookAlong(Vector3.new(FALL_X, LANE_Y, side * WALL_Z), Vector3.new(0, 0, -side)) }
	local high, low = PLATEAU_Y - LANE_Y, SHELF_Y - LANE_Y
	-- Plateau pond, a short fall, the shelf, then the long fall
	block(site, 16, 0.5, 13, 0, high - 0.1, 21, WATER, nil, SMOOTH)
	block(site, 9, 10.4, 1.4, 0, low, 11.6, WATER, nil, SMOOTH)
	block(site, 9, 0.6, 14, 0, low - 0.1, 5.6, WATER, nil, SMOOTH)
	block(site, 9, low + 0.4, 1.6, 0, 0, -2.4, WATER, nil, SMOOTH)
	block(site, 2.2, low + 0.8, 1.2, -2.4, 0, -3, WATER_LOW, nil, SMOOTH)
	block(site, 1.6, low + 0.8, 1.2, 2.6, 0, -3, rgb(150, 220, 255), nil, SMOOTH)
	block(site, 18, 0.7, 9.4, 0, 0, -6.6, WATER, nil, SMOOTH)
	-- Rocks on both banks, all the way down
	for _, way in { -1, 1 } do
		block(site, 5, 14, 5, way * 7.4, 0, -2, STONE_LOW)
		block(site, 4.4, 12, 4, way * 7, 14, -1.8, STONE, CFrame.Angles(0, 0.12, 0))
		block(site, 4.6, 11, 4.4, way * 7, 25, -1.4, STONE_LOW, CFrame.Angles(0, -0.1, 0))
		block(site, 3.4, 2.6, 13, way * 6, low - 0.6, 6, STONE)
		block(site, 4, 13, 4, way * 6.6, low, 11.8, STONE_LOW)
		block(site, 3.4, 2.6, 7, way * 10, 0, -6.6, STONE)
		block(site, 5, 2, 2.6, way * 6.6, 0, -11, STONE_LOW)
	end
	block(site, 8.4, 1.4, 2.4, 0, 0, -11.2, STONE)
	-- Foam: two rows of blocks that slide down, and some that bob in the pool
	for index = 0, 5 do
		local foam = block(site, 2.4, 1.6, 0.9, (index % 3 - 1) * 2.9, low - 1, -3.6, WHITE, nil, SMOOTH)
		move(foam, "Fall", { Seed = index / 6, Drop = low - 1 })
	end
	for index = -1, 1 do
		move(block(site, 3.4, 1.6, 2.4, index * 3, 0.2, -4.6, WHITE, CFrame.Angles(0, index, 0), SMOOTH), "Bob", { Seed = index * 2 })
	end
end

local function buildWalls(zone: Instance, chunkAt: Chunks, rng: Random)
	local function at(side: number, x: number): Site
		return wallSite(chunkAt(x), side, x)
	end
	-- Local x runs the other way on the left, so everything is placed at x = 0.
	-- X 6 to 18 stays free: Surroundings has steps up to the platform there.
	local left, right = -1, 1
	flowerBox(at(left, -20), 0, 9, rng)
	crate(at(left, -5), 5, 0, 0, -4.4, 0.2)
	crate(at(left, -5), 3.6, 0.4, 5, -4.2, -0.3)
	mine(at(left, 31), 0)
	waterfall(zone, left)
	scaffold(at(left, 82), 0)
	mushroom(at(left, 97), 0.7, 0, -6, -0.1, RED, RED_LOW)

	flowerBox(at(right, -21), 0, 9, rng)
	ladder(at(right, -7), 0, 0, 28, -3)
	buttress(at(right, 30), 0, rng)
	mushrooms(at(right, 47), 0)
	flowerBox(at(right, 47), 0, 15, rng)
	cave(at(right, 62), 0)
	mine(at(right, 88), 0)
end

-- THE FARM --------------------------------------------------------------------
local function buildBarn(parent: Instance, at: CFrame)
	local site: Site = { Parent = persistent(parent, "Barn"), At = at }
	local w, d = 30, 34
	big(site, w + 3, 3, d + 3, 0, -0.5, 0, STONE_LOW)
	big(site, w, 9, d, 0, 2.5, 0, RED_LOW)
	big(site, w - 0.8, 9, d - 0.8, 0, 11.5, 0, RED)
	-- Gambrel: steep below, shallow above, over a filled gable
	block(site, 20, 9, d - 1, 0, 20.5, 0, RED)
	for _, way in { -1, 1 } do
		wedge(site, d - 1, 9, 5, way * 12.5, 20.5, 0, RED, -90 * way)
	end
	gable(site, 20, 6, d - 1, 0, 29.5, 0, RED)
	slabs(site, 0, d + 4, 9.4, 30, 17, 18.6, 2.2, IRON)
	slabs(site, 0, d + 5, 0, 36, 10.6, 29.4, 2.4, rgb(84, 88, 128))
	block(site, 3, 1.6, d + 6, 0, 37, 0, IRON)
	-- Front: big crossed doors, a glowing hayloft, white corners
	local f = -d / 2
	block(site, 15, 14.5, 1.2, 0, 2.4, f - 0.4, WHITE)
	for _, way in { -1, 1 } do
		block(site, 6.2, 12.6, 0.8, way * 3.4, 2.6, f - 1, RED_LOW)
		beam(site, Vector3.new(way * 0.8, 3.6, f - 1.5), Vector3.new(way * 6, 14.4, f - 1.5), 1, WHITE)
		beam(site, Vector3.new(way * 6, 3.6, f - 1.5), Vector3.new(way * 0.8, 14.4, f - 1.5), 1, WHITE)
		block(site, 2, 17.8, 2, way * (w / 2 - 0.4), 2.5, f + 0.4, WHITE)
	end
	block(site, 24, 1.6, 1.4, 0, 19.6, f, WHITE)
	window(site, 5, 5.4, 0, 23, f - 0.2, WHITE)
	beam(site, Vector3.new(0, 32, f + 2), Vector3.new(0, 32, f - 6), 1.6, WOOD)
	-- The side that looks at the lane or the hub
	for _, way in { -1, 1 } do
		local flank: Site = { Parent = site.Parent, At = at * CFrame.Angles(0, way * math.pi / 2, 0) }
		for _, x in { -9, 0, 9 } do
			window(flank, 3.4, 4, x, 9, -w / 2, WHITE)
		end
	end
	block(site, 6, 5, 5, 20, 0, -11, YELLOW_LOW, CFrame.Angles(0, 0.3, 0))
	block(site, 6, 5, 5, 20, 0, -4, YELLOW, CFrame.Angles(0, -0.2, 0))
	block(site, 6, 4.6, 5, 20, 5, -7.6, YELLOW, CFrame.Angles(0, 0.1, 0))
end

local function buildSilo(parent: Instance, at: CFrame)
	local site: Site = { Parent = persistent(parent, "Silo"), At = at }
	drum(site, 14.5, 3, 0, -0.5, 0, STONE_LOW)
	drum(site, 12.6, 32, 0, 2, 0, CREAM)
	for index = 0, 2 do
		drum(site, 13.6, 1.8, 0, 9 + index * 9, 0, RED)
	end
	drum(site, 14.4, 2.2, 0, 33.6, 0, BLUE_LOW)
	drum(site, 11, 3, 0, 35.6, 0, BLUE)
	drum(site, 6.4, 2.6, 0, 38.4, 0, BLUE)
	ladder(site, 0, 0, 33, -7.4)
end

local function buildHouse(parent: Instance, at: CFrame)
	local site: Site = { Parent = persistent(parent, "Farmhouse"), At = at }
	local w, d = 30, 20
	big(site, w + 3, 3, d + 3, 0, -0.5, 0, STONE_LOW)
	big(site, w, 8, d, 0, 2.5, 0, CREAM_LOW)
	big(site, w + 1, 9, d + 1, 0, 10.5, 0, CREAM)
	block(site, w + 1.8, 1.4, d + 1.8, 0, 9.8, 0, WOOD)
	-- Main roof along the front, with a gable breaking through it
	local side: Site = { Parent = site.Parent, At = at * CFrame.Angles(0, math.pi / 2, 0) }
	gable(side, d + 1, 11, w + 1, 0, 19.5, 0, CREAM)
	slabs(side, 0, w + 5, 0, 31, 13, 17.6, 2.4, BLUE)
	slabs(side, 0, w + 5.6, 9.6, 21.2, 14, 16.6, 2.8, BLUE_LOW)
	block(site, w + 6, 1.8, 3, 0, 32, 0, BLUE_LOW)
	local f = -d / 2
	local front: Site = { Parent = site.Parent, At = at * CFrame.new(-6, 0, f + 2) }
	big(front, 13, 17, 8, 0, 2.5, -1, CREAM)
	gable(front, 13, 7, 12, 0, 19.5, 1, CREAM)
	slabs(front, 0, 13, 0, 27.4, 9, 17.6, 2, BLUE)
	window(front, 4.6, 5, 0, 13.4, -5, WHITE)
	window(front, 5, 4.6, 0, 5.2, -5, WHITE)
	flowerBox({ Parent = site.Parent, At = front.At * CFrame.new(0, 0, -4) * CFrame.new(0, -2, 1) }, 0, 3, Random.new(3))
	-- Porch
	block(site, 15, 1.6, 7, 8, 0.8, f - 3, PLANK)
	block(site, 7, 1, 2.4, 8, 0, f - 7, STONE)
	for _, x in { 2.4, 14 } do
		block(site, 1.5, 8, 1.5, x, 2.4, f - 5.6, WHITE)
	end
	block(site, 16, 1.6, 8.4, 8, 10.2, f - 3, BLUE_LOW, CFrame.Angles(-0.16, 0, 0))
	block(site, 6.4, 8, 0.8, 6, 2.4, f - 0.3, WHITE)
	block(site, 4.6, 7, 0.8, 6, 2.4, f - 0.8, RED)
	window(site, 3, 3.4, 11.6, 5, f, WHITE)
	window(site, 4.4, 4.4, 8.4, 13.4, f - 0.5, WHITE)
	for _, way in { -1, 1 } do
		local flank: Site = { Parent = site.Parent, At = at * CFrame.Angles(0, way * math.pi / 2, 0) }
		window(flank, 4, 5, 0, 13, -w / 2 - 0.5, WHITE)
	end
	-- Chimney
	big(site, 5, 17, 5, 11, 19, 3, RED_LOW)
	block(site, 6.4, 2, 6.4, 11, 35, 3, STONE)
	block(site, 3.6, 1.8, 3.6, 11, 37, 3, RED_LOW)
end

local function buildWaterTower(parent: Instance, at: CFrame)
	local site: Site = { Parent = persistent(parent, "WaterTower"), At = at }
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			block(site, 4.4, 2.6, 4.4, x * 8.4, -0.5, z * 8.4, STONE_LOW)
			beam(site, Vector3.new(x * 8.4, 1, z * 8.4), Vector3.new(x * 5.4, 24, z * 5.4), 2.4, WOOD)
		end
		beam(site, Vector3.new(x * 7.6, 5, -7.8), Vector3.new(-x * 6, 18, -6.4), 1.3, WOOD_LOW)
		beam(site, Vector3.new(-7.8, 5, x * 7.6), Vector3.new(-6.4, 18, -x * 6), 1.3, WOOD_LOW)
		beam(site, Vector3.new(7.8, 5, x * 7.6), Vector3.new(6.4, 18, -x * 6), 1.3, WOOD_LOW)
	end
	block(site, 19, 1.8, 19, 0, 23, 0, WOOD)
	drum(site, 18, 7, 0, 24.8, 0, BLUE_LOW)
	drum(site, 17.2, 8, 0, 31.8, 0, BLUE)
	drum(site, 18.6, 1.6, 0, 28, 0, YELLOW)
	drum(site, 18.6, 1.6, 0, 36.4, 0, YELLOW)
	drum(site, 21, 2.4, 0, 39.6, 0, RED_LOW)
	drum(site, 16, 2.8, 0, 41.8, 0, RED)
	drum(site, 10.4, 2.8, 0, 44.4, 0, RED)
	drum(site, 5, 2.8, 0, 47, 0, RED)
	block(site, 2.4, 11, 2.4, 0, 12, 0, IRON)
	block(site, 1.6, 1.6, 6, 0, 14, -4, IRON)
	ladder(site, 5.4, 1, 24, -8.6)
end

local function buildWindmill(parent: Instance, at: CFrame, scale: number)
	local model = persistent(parent, "Windmill")
	local sails: { BasePart } = {}
	for _, p in placeModel(model, style, "Windmill", at, scale) do
		if p.Name == "Sails" or p.Name == "SailsFrame" then
			table.insert(sails, p)
		end
	end
	-- The model looks along its -X; Spin turns a root round its own Z.
	group(model, at * CFrame.new(Vector3.new(-21.5, 56, 0) * scale) * CFrame.Angles(0, math.pi / 2, 0), sails, "Spin", { Speed = 0.5 })
end

local function buildField(parent: Instance, x: number, z: number)
	local site: Site = { Parent = parent, At = CFrame.new(x, PLATEAU_Y, z) }
	for index = -2, 2 do
		block(site, 40, 1.4, 4.4, 0, 0, index * 6.5, DIRT_LOW)
		block(site, 38, 2.4, 2.2, 0, 1, index * 6.5, if index % 2 == 0 then LEAF else LEAF_LOW)
		for spot = -1, 1 do
			block(site, 3.4, 2.8, 3.4, spot * 13 + index * 2, 1.6, index * 6.5, rgb(255, 140, 40), CFrame.Angles(0, index + spot, 0))
		end
	end
end

-- THE RAILWAY -----------------------------------------------------------------
local function buildMountain(parent: Instance, side: number, rng: Random)
	local model = persistent(parent, "Mountain")
	hill(model, side, 90, X1, MOUTH_Z + 7, 236, TOP_Y, 108, rng)
	hill(model, side, 97, X1, MOUTH_Z, 224, TOP_Y, 134, rng)
	hill(model, side, 101.5, X1, MOUTH_Z + 13, 212, 134, 147, rng)
	hill(model, side, 108, X1, MOUTH_Z + 26, 202, 147, 158, rng)
	blockFir(model, Vector3.new(116, 158, side * 188), 1.1, rng)
	blockFir(model, Vector3.new(105, 147, side * 170), 0.9, rng)
	blockFir(model, Vector3.new(119, 147, side * 170), 0.7, rng)

	-- The tunnel mouth: a dark panel the train drives through, in a stone arch
	local site: Site = { Parent = model, At = CFrame.lookAlong(Vector3.new(BRIDGE_X, DECK_Y, side * MOUTH_Z), Vector3.new(0, 0, -side)) }
	block(site, 16, 23, 0.6, 0, -1, -1.7, DARK, nil, SMOOTH)
	for _, way in { -1, 1 } do
		big(site, 5, 9, 6, way * 9.6, -5, -2, STONE_LOW)
		block(site, 4.2, 7.4, 5.2, way * 9.4, 4, -2, STONE_TOP)
		block(site, 5, 6.6, 5.8, way * 9.4, 11.4, -2, STONE)
		block(site, 6, 6, 5.4, way * 7.6, 17, -2, STONE_TOP, CFrame.Angles(0, 0, way * 0.6))
	end
	big(site, 11, 6, 6.6, 0, 20, -2.2, STONE)
	block(site, 4.6, 8, 7.8, 0, 19, -2.2, YELLOW)
	-- Red while the train waits, green while it runs
	local x = if side > 0 then 9 else -9
	block(site, 1.2, 10, 1.2, x, 0, -9, IRON)
	block(site, 3.2, 4, 2.6, x, 9, -9, IRON)
	move(block(site, 2.2, 2.2, 3.2, x, 9.9, -9, RED, nil, NEON), "Signal")
end

local function buildBridge(zone: Instance)
	local model = persistent(zone, "Bridge")
	local all: Site = { Parent = model, At = CFrame.new(BRIDGE_X, 0, 0) }
	-- One long deck: stone, a cream band and red kerbs
	local length = MOUTH_Z * 2 + 2
	big(all, 11.4, 4, length, 0, 99.2, 0, STONE_LOW)
	big(all, 13, 1.8, length, 0, DECK_Y - 1.8, 0, CREAM)
	for _, way in { -1, 1 } do
		block(all, 1.2, 1.3, length, way * 6.3, DECK_Y - 0.2, 0, RED)
		block(all, 0.8, 0.8, length, way * 2.6, DECK_Y + 0.7, 0, IRON)
	end
	for z = -MOUTH_Z + 4, MOUTH_Z - 4, 8.35 do
		block(all, 9, 0.8, 2.2, 0, DECK_Y, z, WOOD)
	end
	block(all, 14, 7.6, 5, 0, 96.8, 0, YELLOW) -- keystone

	for _, side in { -1, 1 } do
		-- Local -Z looks at the lane, so z grows toward the mountain.
		local site: Site = { Parent = model, At = CFrame.lookAlong(Vector3.new(BRIDGE_X, 0, 0), Vector3.new(0, 0, -side)) }
		-- The big shallow arch over the lane, in steps down to y 95
		for index, step in { { 17, 34, 98 }, { 34, 49, 96.6 }, { 49, 66, 95.1 } } do
			big(site, 12 + index * 0.5, 101.6 - step[3], step[2] - step[1], 0, step[3], (step[1] + step[2]) / 2, if index % 2 == 0 then STONE_LOW else STONE)
		end
		-- The pillar at the wall
		local z = PILLAR_Z
		big(site, 22, 9, 14.4, 0, LANE_Y - 0.5, z, STONE_LOW)
		big(site, 19, 13, 13.4, 0, 3.5, z, STONE)
		block(site, 20.4, 2.6, 14.2, 0, 16, z, CREAM)
		big(site, 16, 42, 12, 0, 18, z, STONE_LOW)
		block(site, 17.6, 2.6, 13.4, 0, 56, z, CREAM)
		big(site, 14, 28, 11, 0, 58, z, STONE)
		big(site, 15.6, 5, 12.4, 0, 84, z, STONE_LOW)
		big(site, 17.4, 15.8, 14.2, 0, 88.5, z, STONE)
		block(site, 18.4, 2.4, 14.6, 0, 101.6, z, CREAM)
		for _, stone in { { -7, 24, 5 }, { 6.6, 31, 6 }, { -6.4, 40, 6.4 }, { 6.8, 48, 4.6 }, { -5.6, 66, 5 }, { 5.4, 74, 5.4 } } do
			block(site, stone[3], 4, 13, stone[1], stone[2], z, if stone[2] > 57 then STONE_TOP else STONE)
		end
		for _, way in { -1, 1 } do
			-- Little towers with lamps beside the track
			local x = way * 8
			block(site, 3.6, 10, 4.6, x, 103.6, z, CREAM)
			block(site, 4.6, 1.4, 5.6, x, 112.6, z, RED_LOW)
			block(site, 2.6, 2.4, 3.4, x, 114, z, GLOW, nil, NEON)
			block(site, 5, 1.8, 6, x, 116.4, z, RED)
			block(site, 2.8, 1.8, 3.4, x, 118.2, z, RED)
		end
		-- A pier on the ridge, and round-ish arches on both sides of it
		big(site, 15, 6, 13, 0, 48, PIER_Z, STONE_LOW)
		big(site, 11.4, 40, 9, 0, 53, PIER_Z, STONE)
		block(site, 13, 2.4, 10.6, 0, 74, PIER_Z, CREAM)
		big(site, 12.6, 8, 11, 0, 92, PIER_Z, STONE_LOW)
		for _, span in { { 78.4, 106.5 }, { 117.5, MOUTH_Z } } do
			for index, step in { { 3.4, 80 }, { 7, 88 }, { 10.6, 94 } } do
				local inner = if index == 1 then 0 elseif index == 2 then 3.4 else 7
				for _, at in { span[1] + (inner + step[1]) / 2, span[2] - (inner + step[1]) / 2 } do
					block(site, 11.9 - index * 0.2, 101 - step[2], step[1] - inner, 0, step[2], at, if index == 2 then STONE_TOP else STONE)
				end
			end
		end
	end
end

local function buildFlag(site: Site, x: number, y: number, z: number, h: number, colors: { Color3 })
	block(site, 1, h, 1, x, y, z, WHITE)
	block(site, 1.8, 1.8, 1.8, x, y + h, z, YELLOW)
	for index = 1, 5 do
		local strip = block(site, 2.3, 6 - index * 0.5, 0.6, x + index * 2.1 - 0.4, y + h - 6.4 + index * 0.25, z, colors[index % 2 + 1])
		move(strip, "Wave", { Index = index })
	end
end

-- On a hill beside the track; its sign looks at the hub. It stands well short
-- of the tunnel, so the pens still see the train go in.
local function buildStation(zone: Instance, side: number, rng: Random)
	local model = persistent(zone, "Station")
	hill(model, side, 86, 104.6, 111.5, MOUTH_Z + 8, 49, DECK_Y, rng)
	-- Front along -X; local x runs along the platform
	local site: Site = { Parent = model, At = CFrame.lookAlong(Vector3.new(95, DECK_Y, side * 126.5), -Vector3.xAxis) }
	block(site, 28, 1.4, 17, 0, 0, 0.6, CREAM_LOW)
	block(site, 28, 0.5, 1.6, 0, 1.3, 8, YELLOW)
	big(site, 17, 8, 9, 0, 1.4, 0, WHITE)
	block(site, 18, 2.4, 10, 0, 1.4, 0, BLUE_LOW)
	local long: Site = { Parent = model, At = site.At * CFrame.Angles(0, math.pi / 2, 0) }
	gable(long, 10, 5, 17, 0, 9.4, 0, WHITE)
	slabs(long, 0, 21, 0, 15, 7.6, 8.2, 1.8, RED)
	block(site, 22, 1.4, 2.4, 0, 15.6, 0, RED_LOW)
	for _, x in { -5.4, 5.4 } do
		window(site, 3, 3, x, 5, -4.6, YELLOW)
	end
	block(site, 3.6, 6.4, 0.8, 0, 1.4, -5, RED)
	-- Sign above the roof
	for _, x in { -6, 6 } do
		block(site, 1.2, 8, 1.2, x, 11, -4, WOOD)
	end
	block(site, 23, 7, 1.2, 0, 14.4, -4.6, YELLOW)
	local board = block(site, 21, 5.4, 1, 0, 15.2, -5.2, BLUE_LOW, nil, SMOOTH)
	MapKit.signText(board, Enum.NormalId.Front, "MEADOW STOP", WHITE)
	buildFlag(site, 12, 1.4, -5, 21, { RED, YELLOW })
end

-- The hill on the other side holds a tree, low enough to show the tunnel.
local function buildLookout(zone: Instance, side: number, rng: Random)
	local model = persistent(zone, "Lookout")
	hill(model, side, 87.5, 104.6, 121, MOUTH_Z + 8, 59, 85.4, rng)
	blockOak(model, Vector3.new(95, 85, side * 132), 0.9, rng)
end

-- Every car is built around the origin on the rails, looking along +Z.
local function buildTrain(zone: Instance)
	local track = Vector3.new(BRIDGE_X, DECK_Y + 1.4, PARK_Z)
	local function car(name: string, behind: number, build: (site: Site) -> ())
		local model = persistent(zone, name)
		-- Built at its waiting place, so it never shows before MeadowLife runs.
		local at = CFrame.lookAlong(Vector3.new(track.X, track.Y, -PARK_Z), Vector3.zAxis)
		build({ Parent = model, At = at })
		group(model, at, getParts(model), "Train", { Behind = behind, Track = track })
	end
	local function wheels(site: Site, spots: { number }, size: number, color: Color3)
		for _, z in spots do
			for _, way in { -1, 1 } do
				block(site, 1.4, size, size * 0.62, way * 3.7, 0, z, color)
				block(site, 1.3, size * 0.62, size, way * 3.7, size * 0.19, z, color)
				block(site, 1.8, size * 0.36, size * 0.36, way * 3.7, size * 0.32, z, WHITE)
			end
		end
	end

	car("Engine", 0, function(site)
		wheels(site, { -7.5, -1.5 }, 4, RED)
		wheels(site, { 6 }, 5.4, RED)
		big(site, 8, 2, 23, 0, 2.4, 0, IRON)
		block(site, 9.6, 1.2, 20, 0, 4, 1, YELLOW)
		-- Plough
		wedge(site, 9.4, 4.4, 4.4, 0, 0.2, -13, RED, 0)
		block(site, 9.8, 1.8, 1.6, 0, 4, -11.6, WHITE)
		-- Boiler: a chunky eight-sided barrel lying down
		big(site, 7.6, 5, 14, 0, 6.2, -4, BLUE)
		block(site, 5, 7.6, 14.1, 0, 4.9, -4, BLUE)
		for _, z in { -9.4, -4.6, 0.2 } do
			block(site, 8.2, 5.4, 1.3, 0, 6, z, YELLOW)
			block(site, 5.4, 8.2, 1.3, 0, 4.6, z, YELLOW)
		end
		block(site, 5.6, 5.6, 1.4, 0, 5.9, -11.4, IRON)
		block(site, 3, 3, 1.2, 0, 7.2, -12.4, GLOW, nil, NEON)
		-- Stack that widens to the top, dome and whistle
		block(site, 2.8, 4.6, 2.8, 0, 12, -8.4, IRON)
		block(site, 4.2, 2, 4.2, 0, 15.6, -8.4, RED)
		block(site, 5.4, 1.6, 5.4, 0, 17.4, -8.4, YELLOW)
		block(site, 3.6, 2.6, 3.6, 0, 12, -2.6, YELLOW)
		block(site, 2.2, 1.2, 2.2, 0, 14.4, -2.6, RED)
		-- Cab
		big(site, 9, 7, 7.8, 0, 5, 7, RED)
		for _, x in { -1, 1 } do
			for _, z in { 3.8, 10.2 } do
				block(site, 1.4, 5, 1.4, x * 3.8, 12, z, RED_LOW)
			end
		end
		block(site, 7, 4.4, 6, 0, 12, 7, GLOW, nil, NEON)
		big(site, 11, 1.6, 11, 0, 16.6, 7, BLUE_LOW)
		block(site, 8, 1.4, 8.6, 0, 18, 7, BLUE)
	end)

	local tubs = { { YELLOW, YELLOW_LOW }, { rgb(86, 206, 110), rgb(40, 150, 84) }, { rgb(255, 120, 170), rgb(214, 70, 130) }, { rgb(160, 104, 240), rgb(112, 66, 190) } }
	for index, tone in tubs do
		car(`Wagon{index}`, 21.5 + (index - 1) * 18.5, function(site)
			wheels(site, { -4.6, 4.6 }, 4, IRON)
			big(site, 7.4, 1.8, 16, 0, 2.6, 0, IRON)
			block(site, 2, 1.2, 3.4, 0, 2.8, -9, IRON)
			big(site, 8.4, 3, 14.4, 0, 4.2, 0, tone[2])
			big(site, 9.2, 3, 15.2, 0, 7.2, 0, tone[1])
			block(site, 9.8, 1, 15.8, 0, 9.6, 0, WHITE)
			if index % 2 == 1 then
				-- One huge egg, in stepped layers
				local spots = tone[1]
				block(site, 7, 3, 7, 0, 9, 0, CREAM_LOW)
				big(site, 8.4, 4, 8.4, 0, 11.4, 0, WHITE)
				block(site, 7, 3, 7, 0, 15, 0, WHITE)
				block(site, 4.6, 2, 4.6, 0, 17.6, 0, WHITE)
				block(site, 8.8, 1.8, 2.4, 0, 12.4, -1.6, spots)
				block(site, 7.4, 1.6, 2, 0, 15.4, 1.6, spots)
			elseif index == 2 then
				-- Logs
				for _, log in { { -2.4, 9.4 }, { 2.4, 9.4 }, { 0, 13 } } do
					block(site, 4, 3.8, 14, log[1], log[2], 0, WOOD)
					block(site, 2.6, 2.4, 14.4, log[1], log[2] + 0.7, 0, PLANK)
				end
			else
				-- Hay and flowers
				block(site, 7.6, 4.4, 6.4, 0, 9.6, -3.4, YELLOW)
				block(site, 7.4, 3.6, 6, 0, 9.6, 3.6, YELLOW_LOW)
				block(site, 5.6, 3.4, 5.4, 0, 13.6, -2, YELLOW, CFrame.Angles(0, 0.3, 0))
			end
		end)
	end

	-- Smoke waits inside the mountain with the engine
	local smoke = persistent(zone, "Smoke")
	for index = 0, 9 do
		local puff = brick(smoke, "Puff", Vector3.one * 4, CFrame.new(track.X, track.Y + 6, -PARK_Z), if index % 3 == 2 then rgb(216, 226, 238) else WHITE)
		move(puff, "Puff", { Seed = index / 10, Track = track, Stack = Vector3.new(0, 19, 8.4) })
	end
end

-- FAR AWAY --------------------------------------------------------------------
-- Paler and bluer the farther they are.
local HAZE = rgb(176, 222, 236)
local function buildSkyline(zone: Instance, side: number, rng: Random)
	local model = persistent(zone, "Skyline")
	local function pale(color: Color3, amount: number): Color3
		return color:Lerp(HAZE, amount)
	end
	-- X, near z, width, depth, height above the plateau, haze
	local tops: { { X: number, Y: number, Z: number, Haze: number } } = {}
	for index, h in { { 6, 214, 56, 44, 30, 0.24 }, { 46, 228, 66, 46, 52, 0.3 }, { 81, 240, 72, 50, 80, 0.36 }, { 14, 270, 82, 54, 72, 0.44 }, { 62, 306, 118, 56, 104, 0.54 }, { 16, 340, 88, 44, 122, 0.62 } } do
		local x, z, w, d, tall, haze = h[1], h[2] + h[4] / 2, h[3], h[4], h[5], h[6]
		local y = PLATEAU_Y - 1
		for step = 1, 3 do
			local share = if step == 1 then 0.45 elseif step == 2 then 0.32 else 0.23
			local size = 1 - (step - 1) * 0.27
			local shift = (step - 1) * w * 0.06 * (if index % 2 == 0 then 1 else -1)
			local high = tall * share
			-- The farthest ones reach past the ground below, so they stand deeper.
			local foot = if step == 1 then LANE_Y - 1 else y
			box(model, "Hill", Vector3.new(x + shift - w * size / 2, foot, side * z - d * size / 2), Vector3.new(x + shift + w * size / 2, y + high - 4, side * z + d * size / 2), pale(if step == 1 then GRASS_LOW else LEAF_LOW, haze))
			box(model, "HillTop", Vector3.new(x + shift - w * size / 2 - 1, y + high - 7, side * z - d * size / 2 - 1), Vector3.new(x + shift + w * size / 2 + 1, y + high, side * z + d * size / 2 + 1), pale(if step == 3 then GRASS_TOP else GRASS, haze))
			y += high
			table.insert(tops, { X = x + shift + (if step == 3 then 0 else w * size * 0.4), Y = y, Z = side * (z - (if step == 3 then 0 else d * size * 0.4)), Haze = haze })
		end
	end
	for index, top in tops do
		local site: Site = { Parent = model, At = CFrame.new(top.X, top.Y, top.Z) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0) }
		if index == 6 or index == 15 then
			-- A toy windmill, facing the hub
			site.At = CFrame.lookAlong(Vector3.new(top.X, top.Y, top.Z), Vector3.new(-1, 0, -side * 0.6))
			block(site, 13, 10, 13, 0, 0, 0, pale(STONE, top.Haze))
			block(site, 10, 18, 10, 0, 9, 0, pale(CREAM, top.Haze * 0.7))
			block(site, 13, 5, 13, 0, 26, 0, pale(RED, top.Haze * 0.8))
			block(site, 8, 5, 9, 0, 31, 0, pale(RED, top.Haze * 0.8))
			local hub = site.At * CFrame.new(0, 27, -8.5)
			local sails: { BasePart } = {}
			for blade = 0, 3 do
				table.insert(sails, brick(model, "Sail", Vector3.new(5, 17, 1.4), hub * CFrame.Angles(0, 0, blade * math.pi / 2) * CFrame.new(1.4, 10, 0), pale(WHITE, top.Haze * 0.5)))
			end
			group(model, hub, sails, "Spin", { Speed = 0.35 })
		else
			local s = 1.4 + top.Haze
			block(site, 13 * s, 7 * s, 12 * s, 0, 0, 0, pale(LEAF_LOW, top.Haze))
			block(site, 9.4 * s, 6 * s, 9 * s, 0, 6.6 * s, 0, pale(LEAF, top.Haze))
			block(site, 5.4 * s, 5 * s, 5 * s, 0, 12.2 * s, 0, pale(LEAF_TOP, top.Haze))
		end
	end
end

-- SKY -------------------------------------------------------------------------
local function buildSky(zone: Instance, rng: Random)
	local model = persistent(zone, "Sky")
	for index = 0, 4 do
		local side = if index % 2 == 0 then -1 else 1
		local at = CFrame.new(-10 + index * 28, 128 + rng:NextNumber(0, 16), side * (100 + index * 26))
		local site: Site = { Parent = model, At = at }
		local puffs: { BasePart } = {
			block(site, 14, 5, 34, 0, 0, 0, WHITE), block(site, 12, 6, 18, 1, 4, -3, WHITE),
			block(site, 10, 5, 10, 0, 3, 11, WHITE), block(site, 17, 4, 18, 2, -1.4, 5, rgb(226, 240, 252)),
		}
		group(model, at, puffs, "Drift", { Seed = index * 1.3 })
	end
	-- Birds: a body and two wings each
	for index = 0, 6 do
		local at = CFrame.new(55, 140, 0)
		local site: Site = { Parent = model, At = at }
		local body: { BasePart } = {
			block(site, 2, 1.8, 5, 0, -0.9, 0, WHITE), block(site, 1.6, 1.6, 1.8, 0, -0.2, -3, WHITE),
			block(site, 0.8, 0.7, 1.4, 0, 0.1, -4.4, YELLOW_LOW), block(site, 2.8, 0.6, 2, 0, -0.2, 3.2, IRON),
		}
		group(model, at, body, "Bird", { Index = index })
		for _, side in { -1, 1 } do
			move(brick(model, "Wing", Vector3.new(6, 0.6, 2.8), at * CFrame.new(side * 3.6, 0.4, 0), if index % 2 == 0 then WHITE else rgb(206, 224, 244)), "Wing", { Index = index, Side = side })
		end
	end
end

-- parent is YeetMap; scenery holds the chunks BiomeView shows near the camera.
-- Returns the folder it built.
function MeadowBuilder.build(parent: Instance, scenery: Instance): Folder
	local rng = Random.new(Config.Seed + 1)
	local zone = Instance.new("Folder")
	zone.Name = `Biome1_{GameConfig.Biomes[1].Name}`
	local chunkAt: Chunks = BiomeBuilder.chunkMaker(scenery, 1, X0, X1)

	-- What you stand on
	local ground = persistent(zone, "Ground")
	BiomeBuilder.checkerboard(ground, EDGE, X1, WALL_Z, LANE_Y, style, style.Tile)
	solid(ground, "Floor", Vector3.new(EDGE, LANE_Y - 4, -WALL_Z - 1), Vector3.new(X1, LANE_Y, WALL_Z + 1))

	local left, right = -1, 1
	-- The left farmyard and the right one: X, room to keep free of trees, Z
	local clear: { [number]: { Vector3 } } = {
		[left] = { Vector3.new(FALL_X, 8, -82), Vector3.new(FALL_X, 10, -100), Vector3.new(-4, 9, -98), Vector3.new(10, 24, -122), Vector3.new(36, 9, -136), Vector3.new(68, 22, -120), Vector3.new(96, 12, -140), Vector3.new(112, 9, -71) },
		[right] = { Vector3.new(10, 22, 118), Vector3.new(2, 9, 97), Vector3.new(52, 15, 112), Vector3.new(96, 16, 137), Vector3.new(20, 22, 172), Vector3.new(112, 9, 71) },
	}
	for _, side in { left, right } do
		buildTerrain(zone, chunkAt, side, rng)
		buildMountain(zone, side, rng)
		buildSkyline(zone, side, rng)
		buildPlants(zone, chunkAt, side, clear[side], rng)
	end
	buildWalls(zone, chunkAt, rng)

	-- Fronts are turned to be seen from the pens and the launch pad.
	local function facing(x: number, z: number, targetX: number, targetZ: number): CFrame
		return CFrame.lookAt(Vector3.new(x, PLATEAU_Y, z), Vector3.new(targetX, PLATEAU_Y, targetZ))
	end
	buildBarn(zone, facing(10, -122, -60, -40))
	buildSilo(zone, facing(36, -136, -20, 0))
	buildWindmill(zone, CFrame.new(68, PLATEAU_Y - 1, -120) * CFrame.Angles(0, math.rad(28), 0), 0.8)
	buildHouse(zone, facing(10, 118, -40, 30))
	buildWaterTower(zone, facing(52, 112, -20, 0))
	buildField(chunkAt(20), 20, 172)

	buildBridge(zone)
	buildStation(zone, right, rng)
	buildLookout(zone, left, rng)
	buildTrain(zone)
	buildSky(zone, rng)
	zone.Parent = parent
	return zone
end

return MeadowBuilder
