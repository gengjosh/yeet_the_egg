--!strict
-- Surroundings: the hub's ground, the launch edge, the lawn behind the pens and
-- everything around them. Map folder: YeetMap.Surroundings. See docs/AGENTS.md.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)
local Bricks = require(script.Parent.BiomeBuilder)

local box, solid, persistent, zRange = Bricks.box, Bricks.solid, Bricks.persistent, Bricks.zRange
local gridCells, checkerboard, placeModel = Bricks.gridCells, Bricks.checkerboard, Bricks.placeModel
local WHITE, NEON = Color3.new(1, 1, 1), Enum.Material.Neon
local EDGE = GameConfig.PlatformEdge
local PLATFORM_Y, LANE_Y = GameConfig.getGroundY(EDGE), GameConfig.getGroundY(EDGE + 1)
local WALL_Z = Config.LaneHalfWidth

local Surroundings = {}

function Surroundings.build(parent: Instance)
	local P = Config.Platform
	local style = Config.getStyle(1)
	local root = Instance.new("Folder")
	root.Name = "Surroundings"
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

return Surroundings
