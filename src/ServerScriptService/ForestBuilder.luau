--!strict
-- ForestBuilder: biome 2, x 125 to 500. Map folder: YeetMap.Biome2_Forest.
-- See docs/AGENTS.md. The two sides tell different stories:
--   left   a river comes down from the falls at the far end toward the launch
--          pad, over three weirs, past a sawmill and a watermill with a big wheel
--   right  a treehouse village round a giant hollow tree, a clearing with
--          house-sized mushrooms, then mossy ruins and a ranger's tower
-- Two giant trees make the gateway; a fallen giant lies high over the lane.
-- The first and last studs keep BiomeBuilder's terraces, so the seams close.
-- Things that move are tagged "ForestMover"; ForestLife moves them on each
-- client. A thing made of several parts is welded to one anchored root.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BiomeBuilder = require(script.Parent.BiomeBuilder)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)

local ForestBuilder = {}

local brick, box, solid, persistent = BiomeBuilder.brick, BiomeBuilder.box, BiomeBuilder.solid, BiomeBuilder.persistent
local zRange, gridCells, placeNamed, terraceY = BiomeBuilder.zRange, BiomeBuilder.gridCells, BiomeBuilder.placeNamed, BiomeBuilder.terraceY

local INDEX = 2
local style = Config.getStyle(INDEX)
local rgb = Color3.fromRGB
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon

local GRASS, GRASS_LOW = style.GroundA, style.GroundB
local MOSS, MOSS_LOW, MOSS_TOP = rgb(72, 164, 62), rgb(36, 112, 50), rgb(122, 200, 74)
local DIRT, DIRT_LOW = style.WallA, style.WallB
local STONE, STONE_LOW, STONE_TOP = rgb(116, 144, 146), rgb(78, 106, 118), rgb(158, 184, 174)
local BARK, BARK_LOW, BARK_TOP = rgb(124, 80, 52), rgb(86, 54, 42), rgb(160, 108, 68)
local PLANK, PLANK_LOW = rgb(220, 160, 88), rgb(172, 112, 60)
local CREAM, CREAM_LOW = rgb(252, 234, 196), rgb(228, 198, 150)
local ROOF, ROOF_LOW = rgb(236, 112, 52), rgb(184, 72, 44)
local RED, RED_LOW = rgb(228, 60, 52), rgb(168, 36, 46)
local TEAL, TEAL_LOW = rgb(44, 178, 178), rgb(26, 124, 138)
local PLUM, PLUM_LOW = rgb(160, 96, 206), rgb(108, 60, 154)
local GOLD, IRON, DARK = rgb(255, 200, 60), rgb(58, 62, 84), rgb(16, 18, 32)
local WHITE, GLOW, FLY = rgb(250, 250, 250), rgb(255, 214, 96), rgb(214, 255, 110)
local WATER, WATER_LOW, WATER_TOP = rgb(70, 190, 232), rgb(38, 146, 212), rgb(160, 228, 250)
local HAZE = rgb(164, 216, 222)

-- Leaves: dark, middle, light
type Palette = { Color3 }
local PINE: Palette = { rgb(26, 116, 92), rgb(42, 148, 104), rgb(92, 190, 122) }
local FRESH: Palette = { rgb(36, 124, 54), rgb(62, 162, 60), rgb(130, 208, 78) }
local OLIVE: Palette = { rgb(62, 120, 44), rgb(100, 160, 48), rgb(172, 208, 72) }

-- LAYOUT (studs)
local X0 = GameConfig.Biomes[INDEX].Start / GameConfig.MetersPerStud
local X1 = GameConfig.Biomes[INDEX].End / GameConfig.MetersPerStud
local LANE_Y = GameConfig.getGroundY(X0 + 1)
local WALL_Z, OUTER_Z = Config.LaneHalfWidth, Config.HillOuterZ
local SHELF_Y, TOP_Y = terraceY(0), terraceY(Config.TerraceSteps)
local LEFT, RIGHT = -1, 1

local LAND_X0, LAND_X1 = X0 + 25, X1 - 15 -- between these the hills are our own
local RIVER_X0, RIVER_X1 = X0 + 38, X1 - 36
local BANK_Z, BACK_Z = 68, 92 -- the river runs between these on the left
-- Stretches of river, from the falls down to the tunnel. Water flows toward -X.
type Reach = { From: number, To: number, Y: number }
local REACHES: { Reach } = {
	{ From = RIVER_X1, To = 402, Y = 20 },
	{ From = 402, To = 338, Y = 12 },
	{ From = 338, To = 214, Y = 4 },
	{ From = 214, To = RIVER_X0, Y = -2 },
}
local WHEEL_X, WHEEL_R = 282, 19
local CLEARING_X0, CLEARING_X1, CLEARING_Z = 318, 394, 112 -- the mushrooms' bay on the right
local GATE_X, TRUNK_X = 150, 415
local FLOW = 11 -- river speed, studs a second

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

local function beam(site: Site, from: Vector3, to: Vector3, width: number, color: Color3): Part
	return brick(site.Parent, "Beam", Vector3.new(width, width, (to - from).Magnitude), site.At * CFrame.lookAt((from + to) / 2, to), color)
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

-- Fills the triangle under a roof whose ridge runs along Z.
local function gable(site: Site, width: number, rise: number, depth: number, x: number, y: number, z: number, color: Color3)
	wedge(site, depth, rise, width / 2, x + width / 4, y, z, color, -90)
	wedge(site, depth, rise, width / 2, x - width / 4, y, z, color, 90)
end

-- Two mirrored roof slabs round x, from the ridge at `top` to the eaves.
local function slabs(site: Site, x: number, z: number, depth: number, top: number, outer: number, bottom: number, thick: number, color: Color3)
	local angle = math.atan2(top - bottom, outer)
	local length = math.sqrt((top - bottom) ^ 2 + outer ^ 2)
	for _, way in { -1, 1 } do
		local at = CFrame.new(x + way * outer / 2, (top + bottom) / 2, z) * CFrame.Angles(0, 0, -way * angle)
		brick(site.Parent, "Roof", Vector3.new(length, thick, depth), site.At * at * CFrame.new(0, thick / 2, 0), color).CastShadow = true
	end
end

-- Eight-sided drum out of four crossed blocks. Slightly different heights keep
-- their tops from flickering.
local function drum(site: Site, width: number, h: number, x: number, y: number, z: number, color: Color3)
	for index = 0, 3 do
		block(site, width, h - index * 0.12, width * 0.414, x, y + index * 0.05, z, color, CFrame.Angles(0, index * math.pi / 4, 0)).CastShadow = index == 0
	end
end

-- A gnarled round of tree: two crossed blocks.
local function bole(site: Site, width: number, h: number, x: number, y: number, z: number, color: Color3, other: Color3?)
	big(site, width * 0.8, h, width * 0.8, x, y, z, color)
	block(site, width * 0.78, h - 0.3, width * 0.78, x, y + 0.1, z, other or color, CFrame.Angles(0, math.pi / 4, 0))
end

local function glow(site: Site, w: number, h: number, d: number, x: number, y: number, z: number): Part
	return block(site, w, h, d, x, y, z, GLOW, nil, NEON)
end

-- A window on a front wall at z: frame, warm glass, crossbar, sill.
local function window(site: Site, w: number, h: number, x: number, y: number, z: number, frame: Color3)
	block(site, w + 1.8, h + 1.8, 0.9, x, y - 0.9, z - 0.2, frame)
	glow(site, w, h, 0.4, x, y, z - 0.6)
	block(site, 0.7, h, 0.5, x, y, z - 0.8, frame)
	block(site, w + 2.6, 1, 2, x, y - 1.4, z - 0.8, frame)
end

-- A block given by the span it fills on one side of the lane.
local function span(parent: Instance, side: number, x0: number, x1: number, near: number, far: number, y0: number, y1: number, color: Color3, material: Enum.Material?): Part
	local z0, z1 = zRange(side, near, far)
	return box(parent, "Block", Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1), color, material)
end

-- A site at a point beside the lane that looks at the lane. Its local x runs
-- along +X on the right and along -X on the left.
local function facing(parent: Instance, side: number, x: number, y: number, z: number): Site
	return { Parent = parent, At = CFrame.lookAlong(Vector3.new(x, y, side * z), Vector3.new(0, 0, -side)) }
end

-- MOVING THINGS ---------------------------------------------------------------
type Attributes = { [string]: any }
local function move(p: BasePart, motion: string, attributes: Attributes)
	p:SetAttribute("Motion", motion)
	for key, value in attributes do
		p:SetAttribute(key, value)
	end
	CollectionService:AddTag(p, "ForestMover")
end

-- Welds parts to one invisible anchored root, so moving the root moves them all.
local function group(parent: Instance, at: CFrame, parts: { BasePart }, motion: string, attributes: Attributes)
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

-- A lamp on a rope, swinging from the point it hangs on.
local function hangingLamp(site: Site, x: number, y: number, z: number, rope: number, seed: number)
	local at = site.At * CFrame.new(x, y, z)
	group(site.Parent, at, {
		block(site, 0.6, rope, 0.6, x, y - rope, z, BARK_LOW),
		block(site, 3, 0.9, 3, x, y - rope - 0.8, z, IRON),
		glow(site, 2.2, 2.6, 2.2, x, y - rope - 3.4, z),
		block(site, 2.8, 0.7, 2.8, x, y - rope - 4, z, IRON),
	}, "Swing", { Seed = seed })
end

local function lantern(site: Site, x: number, y: number, z: number)
	block(site, 2.2, 0.7, 2.2, x, y, z, IRON)
	glow(site, 1.6, 2, 1.6, x, y + 0.7, z)
	block(site, 2.6, 0.9, 2.6, x, y + 2.7, z, IRON)
end

-- TERRAIN ---------------------------------------------------------------------
-- Uneven courses of mossy rock and earth over a cliff. `frame` stands at the
-- middle of its foot and looks outward.
local function bricks(parent: Instance, frame: CFrame, length: number, height: number, cell: number, rng: Random)
	local columns = math.max(math.floor(length / cell + 0.5), 1)
	local width = length / columns
	for column = 1, columns do
		local x = -length / 2 + (column - 0.5) * width
		local rows = math.max(math.floor(height / (cell * 0.85) + 0.5), 1)
		-- A wandering first course keeps the joints from lining up
		local first = if rows > 1 then height / rows * rng:NextNumber(0.75, 1.25) else height
		local rest = if rows > 1 then (height - first) / (rows - 1) else 0
		local y = 0
		for row = 1, rows do
			local tall = if row == 1 then first else rest
			local low = row == 1 and rows > 1
			local out = rng:NextNumber(0.1, 0.9) + (if low then 0.4 else 0)
			local tone = rng:NextInteger(1, 10)
			-- Rock below, earth under the grass
			local color
			if row == rows and rows > 1 then
				color = if tone <= 6 then DIRT else DIRT_LOW
			elseif row == 1 then
				color = if tone <= 6 then STONE_LOW else STONE
			else
				color = if tone <= 5 then STONE elseif tone <= 7 then STONE_TOP else STONE_LOW
			end
			brick(parent, "Wall", Vector3.new(width, tall, out + 1), frame * CFrame.new(x, y + tall / 2, (1 - out) / 2), color)
			y += tall
		end
	end
end

-- Moss hanging over an edge: short light pieces over long dark ones.
local function lip(parent: Instance, from: Vector3, to: Vector3, out: Vector3, scale: number, rng: Random)
	local length = (to - from).Magnitude
	local count = math.max(math.floor(length / (8.5 * scale) + 0.5), 1)
	local width = length / count
	for index = 1, count do
		local long = index % 2 == 0
		local h = (if long then rng:NextNumber(5, 9.5) else rng:NextNumber(2.6, 4.4)) * scale
		local thick = if long then 1.6 else 2.3
		local at = from:Lerp(to, (index - 0.5) / count) + out * (thick / 2 - 0.3) - Vector3.new(0, h / 2 - (if long then -0.15 else 0.12), 0)
		brick(parent, "Lip", Vector3.new(width + (if long then 0 else 0.8), h, thick), CFrame.lookAlong(at, out), if long then MOSS_LOW else MOSS)
	end
end

-- A step of hill: solid body, checkered top, rock face and moss.
local function land(parent: Instance, side: number, x0: number, x1: number, near: number, far: number, bottom: number, top: number, cell: number, rng: Random)
	local upper = bottom > LANE_Y -- mostly behind trees: bigger bricks will do
	local z0, z1 = zRange(side, near + 0.5, far)
	solid(parent, "Hill", Vector3.new(x0 - 0.5, LANE_Y - 1, z0), Vector3.new(x1 + 0.5, top - 0.6, z1), style.Hill).CastShadow = true
	for _, column in gridCells(x0, x1, if upper then 60 else 30) do
		span(parent, side, column.Low, column.High, near - 0.4, math.min(far, near + 30), top - 1.2, top, if (column.Index + math.floor(top / 10)) % 2 == 0 then GRASS else GRASS_LOW)
	end
	local inward, middle = Vector3.new(0, 0, -side), (x0 + x1) / 2
	bricks(parent, CFrame.lookAlong(Vector3.new(middle, bottom, side * near), inward), x1 - x0, top - bottom - 1, cell, rng)
	lip(parent, Vector3.new(x0, top, side * near), Vector3.new(x1, top, side * near), inward, if upper then 2 else 1.3, rng)
end

-- The standard terraces at an end, with rock on the flank that faces our land.
local function buildEnd(parent: Instance, side: number, x0: number, x1: number, rng: Random)
	BiomeBuilder.buildTerraces(parent, style, side, x0, x1, false)
	local inward = Vector3.new(0, 0, -side)
	bricks(parent, CFrame.lookAlong(Vector3.new((x0 + x1) / 2, LANE_Y, side * WALL_Z), inward), x1 - x0 - 0.3, Config.WallHeight - 1, 12, rng)
	lip(parent, Vector3.new(x0, SHELF_Y, side * WALL_Z), Vector3.new(x1, SHELF_Y, side * WALL_Z), inward, 1.1, rng)
	local first = x0 == X0
	local flank, out = if first then x1 else x0, if first then Vector3.xAxis else -Vector3.xAxis
	for step = 0, Config.TerraceSteps do
		local near, foot = WALL_Z + step * Config.TerraceDepth, if step < 2 then LANE_Y else SHELF_Y - 1
		bricks(parent, CFrame.lookAlong(Vector3.new(flank, foot, side * (near + Config.TerraceDepth / 2)), out), Config.TerraceDepth - 0.4, terraceY(step) - foot - 1.2, 18, rng)
		if step > 0 then
			bricks(parent, CFrame.lookAlong(Vector3.new((x0 + x1) / 2, terraceY(step - 1), side * near), inward), x1 - x0 - 0.3, 8.8, 25, rng)
			lip(parent, Vector3.new(x0 + 0.6, terraceY(step), side * near), Vector3.new(x1 - 0.6, terraceY(step), side * near), inward, 1.5, rng)
		end
	end
end

local function buildTerrain(zone: Instance, rng: Random)
	local hills = persistent(zone, "Hills")
	for _, side in { LEFT, RIGHT } do
		buildEnd(hills, side, X0, LAND_X0, rng)
		buildEnd(hills, side, LAND_X1, X1, rng)
	end
	-- Left: the river's gorge, then two high steps
	land(hills, LEFT, LAND_X0, LAND_X1, BACK_Z, 118, LANE_Y, SHELF_Y, 14, rng)
	land(hills, LEFT, LAND_X0, LAND_X1, 114, 142, SHELF_Y, 49, 24, rng)
	land(hills, LEFT, LAND_X0, LAND_X1, 138, OUTER_Z, 49, TOP_Y, 26, rng)
	-- Right: a wall with a bay in it, a low step and a high one
	land(hills, RIGHT, LAND_X0, CLEARING_X0, WALL_Z, 114, LANE_Y, SHELF_Y, 13, rng)
	land(hills, RIGHT, CLEARING_X1, LAND_X1, WALL_Z, 114, LANE_Y, SHELF_Y, 13, rng)
	land(hills, RIGHT, LAND_X0, CLEARING_X0, 110, 140, SHELF_Y, 44, 22, rng)
	land(hills, RIGHT, CLEARING_X1, LAND_X1, 110, 140, SHELF_Y, 44, 22, rng)
	land(hills, RIGHT, CLEARING_X0, CLEARING_X1, CLEARING_Z, 140, LANE_Y, 44, 14, rng)
	land(hills, RIGHT, LAND_X0, LAND_X1, 136, OUTER_Z, 44, TOP_Y, 26, rng)
	-- The bay's floor and its two flanks
	for _, column in gridCells(CLEARING_X0, CLEARING_X1, 15) do
		for row = 0, 2 do
			local near = WALL_Z + row * 13
			span(hills, RIGHT, column.Low, column.High, near, near + 13, LANE_Y - 1, LANE_Y, if (column.Index + row) % 2 == 0 then MOSS else GRASS)
		end
	end
	solid(hills, "Floor", Vector3.new(CLEARING_X0, LANE_Y - 4, WALL_Z), Vector3.new(CLEARING_X1, LANE_Y, CLEARING_Z + 1))
	for _, flank in { { CLEARING_X0, 1 }, { CLEARING_X1, -1 } } do
		local x, out = flank[1], Vector3.new(flank[2], 0, 0)
		bricks(hills, CFrame.lookAlong(Vector3.new(x, LANE_Y, (WALL_Z + CLEARING_Z) / 2), out), CLEARING_Z - WALL_Z, Config.WallHeight - 1, 12.5, rng)
		lip(hills, Vector3.new(x, SHELF_Y, WALL_Z), Vector3.new(x, SHELF_Y, CLEARING_Z), out, 1.1, rng)
	end
end

-- TREES -----------------------------------------------------------------------
local function treeSite(parent: Instance, x: number, y: number, z: number, rng: Random): Site
	return { Parent = parent, At = CFrame.new(x, y, z) * CFrame.Angles(0, rng:NextNumber(-0.6, 0.6), 0) }
end

-- A tall forest pine, about 56 high at scale 1.
local function pine(site: Site, s: number, leaf: Palette, rng: Random)
	big(site, 4.4 * s, 24 * s, 4.2 * s, 0, -0.5, 0, BARK)
	for index, tier in { { 19, 7.5, 1 }, { 16, 8, 2 }, { 12.5, 8, 1 }, { 9, 8, 2 }, { 5, 8, 3 } } do
		local w, h = tier[1] * s, tier[2] * s
		local p = block(site, w, h, w * 0.94, rng:NextNumber(-0.6, 0.6) * s, (14 + (index - 1) * 8.2) * s, rng:NextNumber(-0.6, 0.6) * s, leaf[tier[3]], CFrame.Angles(0, index * 0.32, rng:NextNumber(-0.05, 0.05)))
		p.CastShadow = index <= 2
	end
end

-- The same for the back rows: fewer parts.
local function backPine(site: Site, s: number, leaf: Palette, trunk: boolean)
	if trunk then
		block(site, 4.6 * s, 18 * s, 4.4 * s, 0, -0.5, 0, BARK_LOW)
	end
	big(site, 18 * s, 11 * s, 17 * s, 0, 12 * s, 0, leaf[1])
	block(site, 12.4 * s, 11 * s, 12 * s, 0, 22 * s, 0, leaf[2], CFrame.Angles(0, 0.4, 0))
	block(site, 6 * s, 13 * s, 6 * s, 0, 32 * s, 0, leaf[3], CFrame.Angles(0, 0.9, 0))
end

-- Leaves of a big broad tree, `w` wide, standing on y.
local function crown(site: Site, w: number, y: number, leaf: Palette): { BasePart }
	return {
		big(site, w, w * 0.3, w * 0.86, 0, y, 0, leaf[1]),
		big(site, w * 0.8, w * 0.3, w * 0.76, w * 0.03, y + w * 0.2, 0, leaf[2], CFrame.Angles(0, 0.35, 0)),
		block(site, w * 0.46, w * 0.26, w * 0.44, -w * 0.3, y + w * 0.1, -w * 0.2, leaf[2], CFrame.Angles(0, 0.6, 0.06)),
		block(site, w * 0.42, w * 0.24, w * 0.42, w * 0.32, y + w * 0.12, w * 0.14, leaf[2], CFrame.Angles(0, 0.2, -0.06)),
		block(site, w * 0.54, w * 0.22, w * 0.5, w * 0.02, y + w * 0.42, 0, leaf[3], CFrame.Angles(0, 0.15, 0)),
	} :: { BasePart }
end

-- A broad old tree, about 48 high at scale 1. Its crown sways when asked.
local function oak(site: Site, s: number, leaf: Palette, swaySeed: number?)
	big(site, 5.6 * s, 25 * s, 5.2 * s, 0, -0.5, 0, BARK)
	beam(site, Vector3.new(0, 15 * s, 0), Vector3.new(7 * s, 25 * s, -2 * s), 2.6 * s, BARK)
	local leaves = crown(site, 24 * s, 23 * s, leaf)
	if swaySeed then
		group(site.Parent, site.At * CFrame.new(0, 20 * s, 0), leaves, "Sway", { Seed = swaySeed })
	end
end

-- A leaf that drifts out of a crown and ends below the ground or the water.
local function fallingLeaf(parent: Instance, side: number, x: number, y: number, z: number, toward: number, seed: number)
	local colors = { OLIVE[3], GOLD, FRESH[3], ROOF }
	local leaf = brick(parent, "Leaf", Vector3.new(2.4, 0.4, 1.7), CFrame.new(x, y, side * z), colors[math.floor(seed) % #colors + 1], SMOOTH)
	move(leaf, "Leaf", { Seed = seed * 0.37 % 1, Rate = 5 / y, Drop = y - LANE_Y + 3, Toward = -side * toward })
end

local function buildTrees(chunkAt: Chunks, clear: { Vector3 }, rng: Random)
	local function isFree(x: number, z: number): boolean
		for _, mark in clear do -- Y holds how much room it needs
			if math.sqrt((x - mark.X) ^ 2 + (z - mark.Z) ^ 2) < mark.Y then
				return false
			end
		end
		return true
	end
	local palettes = { PINE, FRESH, PINE, OLIVE, PINE, FRESH }
	-- Side, distance, height, gap, scale, kind: 1 front, 2 back
	local rows = {
		{ LEFT, 105, SHELF_Y, 27, 1, 1 }, { LEFT, 126, 49, 31, 1.05, 1 }, { LEFT, 152, TOP_Y, 33, 1.35, 2 }, { LEFT, 176, TOP_Y, 40, 1.7, 2 },
		{ RIGHT, 95, SHELF_Y, 25, 0.95, 1 }, { RIGHT, 123, 44, 31, 1.05, 1 }, { RIGHT, 150, TOP_Y, 33, 1.35, 2 }, { RIGHT, 175, TOP_Y, 40, 1.7, 2 },
	}
	for index, row in rows do
		local side, z, y, gap = row[1], row[2], row[3], row[4]
		local count = math.floor((X1 - X0 - 16) / gap)
		for spot = 0, count do
			local x = X0 + 10 + (spot + rng:NextNumber(-0.2, 0.2)) * (X1 - X0 - 20) / count
			x = math.clamp(x, X0 + 9, X1 - 9)
			local away = side * (z + rng:NextNumber(-3, 3))
			if isFree(x, away) then
				-- The standard terraces at both ends have their own heights
				local ground = y
				if x < LAND_X0 or x > LAND_X1 then
					ground = terraceY(math.clamp(math.floor((math.abs(away) - WALL_Z) / Config.TerraceDepth), 0, Config.TerraceSteps))
				end
				local leaf = palettes[(spot + index) % #palettes + 1]
				local site = treeSite(chunkAt(x), x, ground - 0.4, away, rng)
				local scale = row[5] * rng:NextNumber(0.85, 1.18)
				if row[6] == 2 then
					backPine(site, scale, leaf, index % 4 == 3)
				elseif leaf == PINE then
					pine(site, scale, leaf, rng)
				else
					oak(site, scale, leaf, if index % 4 == 1 and spot % 4 == 0 then spot else nil)
				end
				if index == 1 and spot % 2 == 1 and x > RIVER_X0 then
					fallingLeaf(site.Parent, side, x, ground + 30 * scale, z, 30, spot)
				end
			end
		end
	end
end

-- THE GATEWAY -----------------------------------------------------------------
-- A giant tree on each side leans in; their crowns meet high over the lane.
local function buildGateway(zone: Instance)
	local model = persistent(zone, "Gateway")
	for _, side in { LEFT, RIGHT } do
		local site = facing(model, side, GATE_X, LANE_Y, 0)
		local z = 76.5
		drum(site, 25, 5, 0, -0.4, z, STONE_LOW)
		drum(site, 22, 3, 0, 4.4, z, MOSS)
		bole(site, 19, 26, 0, 6, z, BARK, BARK_LOW)
		bole(site, 16, 32, 0, 30, z - 0.5, BARK_LOW, BARK)
		bole(site, 13.5, 42, 0, 60, z - 2, BARK, BARK_LOW)
		block(site, 17.6, 3, 17.6, 0, 29, z, MOSS, CFrame.Angles(0, 0.2, 0.08))
		block(site, 14.8, 3, 14.8, 0, 60, z - 1, MOSS, CFrame.Angles(0, 0.3, -0.08))
		-- Roots grip the stone
		for _, way in { -1, 1 } do
			beam(site, Vector3.new(way * 6, 14, z - 4), Vector3.new(way * 15, -1, z - 7), 4.6, BARK)
			beam(site, Vector3.new(way * 7, 18, z + 2), Vector3.new(way * 18, 0, z + 1), 4.4, BARK_LOW)
			-- A bough with a lamp, along the wall
			beam(site, Vector3.new(way * 3, 44, z - 3), Vector3.new(way * 17, 54, z - 6), 4, BARK)
			block(site, 13, 6, 9, way * 18, 53, z - 7, FRESH[1], CFrame.Angles(0, 0.3 * way, 0))
			block(site, 9, 4, 6.6, way * 18, 58, z - 7, FRESH[3], CFrame.Angles(0, 0.5 * way, 0))
		end
		hangingLamp(site, -14, 50, z - 6, 7, side)
		-- Carved face of the gate: a glowing hollow
		block(site, 9.4, 13, 3, 0, 11, z - 9.6, BARK_TOP)
		block(site, 6.4, 10, 1, 0, 12.4, z - 10.8, DARK, nil, SMOOTH)
		glow(site, 2.6, 3.4, 0.8, 0, 15, z - 11.2)
		-- Boughs over the lane and the crown they carry
		beam(site, Vector3.new(0, 103.4, z - 2), Vector3.new(0, 110, 40), 6.4, BARK)
		local y = 98.5
		big(site, 34, 12, 38, 0, y, 82, FRESH[1])
		big(site, 28, 12, 34, 2, y + 9, 74, FRESH[2], CFrame.Angles(0, 0.25, 0))
		big(site, 24, 10, 30, -3, 100.2, 50, FRESH[1], CFrame.Angles(0, 0.12, 0))
		big(site, 20, 9, 26, 3, 107, 44, FRESH[2], CFrame.Angles(0, -0.2, 0))
		block(site, 19, 7, 24, 0, y + 19, 74, FRESH[3], CFrame.Angles(0, 0.1, 0))
		big(site, 16, 8, 21, side * 2, 104, 21 + side, FRESH[1], CFrame.Angles(0, side * 0.2, 0))
		block(site, 13, 6, 17, side * 2, 110.4, 20, FRESH[2], CFrame.Angles(0, side * 0.4, 0))
	end
end

-- THE RIVER -------------------------------------------------------------------
local function buildRiver(zone: Instance, rng: Random)
	local model = persistent(zone, "River")
	local function water(x0: number, x1: number, near: number, far: number, y0: number, y1: number, color: Color3): Part
		return span(model, LEFT, x0, x1, near, far, y0, y1, color, SMOOTH)
	end
	local inward = Vector3.new(0, 0, 1)
	for index, reach in REACHES do
		local from, to, y = reach.From, reach.To, reach.Y
		local after = REACHES[index + 1]
		local below = if after then after.Y else y
		-- Bed, water with lighter lanes, and the bank toward the lane
		span(model, LEFT, to, from, BANK_Z + 0.5, BACK_Z + 0.4, LANE_Y - 1, y - 0.8, STONE_LOW).CastShadow = true
		water(to - 0.3, from, BANK_Z + 2, BACK_Z, y - 1, y, WATER)
		water(to, from, 74, 77, y - 0.9, y + 0.12, WATER_TOP)
		water(to, from, 85, 89, y - 0.9, y + 0.12, WATER_LOW)
		bricks(model, CFrame.lookAlong(Vector3.new((from + to) / 2, LANE_Y, -BANK_Z), inward), from - to - 0.3, y - LANE_Y + 0.45, 11.5, rng)
		for _, cell in gridCells(to, from, 22) do
			local high = rng:NextNumber(0.6, 1.3)
			span(model, LEFT, cell.Low, cell.High, BANK_Z - 1.2 - high * 0.2, BANK_Z + 2.2 + high * 0.3, y - 0.6, y + high, if cell.Index % 3 == 0 then STONE_TOP elseif cell.Index % 3 == 1 then MOSS else STONE)
		end
		-- Foam rides down this stretch and over its weir
		local run = from - to - 1
		for lane = 1, 4 do
			local foam = brick(model, "Foam", Vector3.new(5, 0.9, 2.2), CFrame.new(from - 1, y + 0.1, -({ 72.4, 79.5, 83, 90 })[lane]), WHITE, SMOOTH)
			move(foam, "Flow", { Run = run, Drop = math.max(y - below, 1), Speed = FLOW, Seed = lane * 0.29 + index * 0.13, Sink = 0 })
		end
		if after then
			-- The weir: a curtain that looks back at the launch pad, between rocks
			water(to - 1.3, to + 0.5, BANK_Z + 2.4, BACK_Z - 0.4, below - 0.6, y + 0.25, WATER_LOW)
			for _, z in { 73, 78.6, 84, 89 } do
				water(to - 1.8, to + 1, z - 1, z + 0.8, below - 0.6, y + 0.4, WATER_TOP)
			end
			local site = facing(model, LEFT, to, below, 0)
			big(site, 7, y - below + 4, 5, 0, -2, BANK_Z + 1.2, STONE, CFrame.Angles(0, 0.2, 0))
			big(site, 6, y - below + 3.4, 4.4, 1, -2, BACK_Z - 1, STONE_LOW, CFrame.Angles(0, -0.2, 0))
			for churn = 0, 1 do
				local puff = block(site, 3.6, 2, 8, 2.6, -0.8, 76 + churn * 9, WHITE, CFrame.Angles(0, churn * 0.5, 0), SMOOTH)
				move(puff, "Churn", { Seed = churn * 2 + index })
			end
		end
	end

	-- Logs for the sawmill
	for index = 0, 1 do
		local y = REACHES[1 + index].Y
		local site: Site = { Parent = model, At = CFrame.new(REACHES[1 + index].From - 8, y, -80.5) }
		local at = site.At
		group(model, at, {
			block(site, 13, 2.6, 2.6, 0, -1.2, 0, BARK), block(site, 13.1, 2.5, 2.5, 0, -1.1, 0, BARK_LOW, CFrame.Angles(math.pi / 4, 0, 0)),
			block(site, 13.4, 1.8, 1.8, 0, -0.8, 0, PLANK),
		}, "Flow", { Run = 48, Drop = 0.01, Speed = 8, Seed = index * 0.4, Sink = 4.4 })
	end

	-- Spills through the bank, down to the foot of the wall
	for index, spill in { { 440, 20 }, { 366, 12 } } do
		local site = facing(model, LEFT, spill[1], LANE_Y, 0)
		local high = spill[2] - LANE_Y
		block(site, 9, high + 0.2, 1.5, 0, 0, BANK_Z - 1.6, WATER, nil, SMOOTH)
		block(site, 2.4, high + 0.8, 1.3, -2.2, 0, BANK_Z - 2, WATER_TOP, nil, SMOOTH)
		block(site, 9.2, 0.7, 7, 0, high - 0.1, BANK_Z + 0.6, WATER, nil, SMOOTH)
		block(site, 13, 0.6, 5, 0, 0, BANK_Z - 3.4, WATER, nil, SMOOTH)
		for _, way in { -1, 1 } do
			block(site, 4, high + 2.6, 4, way * 6.6, 0, BANK_Z - 0.6, STONE_LOW, CFrame.Angles(0, way * 0.2, 0))
			block(site, 4.4, 3.4, 4, way * 7, -0.3, BANK_Z - 3.4, STONE)
		end
		for drop = 0, 2 do
			local foam = block(site, 2.6, 1.8, 0.9, drop * 2.7 - 2.7, high - 1.6, BANK_Z - 2.5, WHITE, nil, SMOOTH)
			move(foam, "Fall", { Rate = 16 / high, Drop = high, Seed = drop / 3 + index * 0.1 })
		end
	end

	-- Where it leaves: a rock with a tunnel, at the start
	local rock = facing(model, LEFT, 0, LANE_Y, 0)
	big(rock, 13, 18, 27, -(RIVER_X0 - 7), 0, 81.4, STONE_LOW)
	block(rock, 14, 2, 28, -(RIVER_X0 - 7), 17.6, 81.4, MOSS)
	block(rock, 9, 7, 16, -(RIVER_X0 - 8), 19, 84, STONE, CFrame.Angles(0, 0.2, 0))
	block(rock, 10, 1.6, 17, -(RIVER_X0 - 8), 25.6, 84, MOSS_TOP, CFrame.Angles(0, 0.2, 0))
	span(model, LEFT, RIVER_X0 - 0.8, RIVER_X0 + 0.4, 73, 89, -3, 8, DARK, SMOOTH)
	for _, z in { 71.4, 90 } do
		span(model, LEFT, RIVER_X0 - 2, RIVER_X0 + 2.4, z - 2, z + 2, -4, 8, STONE)
	end
	span(model, LEFT, RIVER_X0 - 2, RIVER_X0 + 2.8, 70, 91, 7.6, 11.6, STONE_TOP)
end

-- The source: two tall falls that look down the lane toward the launch pad.
local function buildFalls(zone: Instance, rng: Random)
	local model = persistent(zone, "Falls")
	-- Local -Z looks along -X; local x runs from the lane (+) to the hill (-).
	local site: Site = { Parent = model, At = CFrame.lookAlong(Vector3.new(RIVER_X1, 0, -80), -Vector3.xAxis) }
	local side = -1 -- the sign of local x on the lane's side
	local y0, y1, y2 = REACHES[1].Y, 45, 72
	-- Two steps of rock
	big(site, 27, y1 - LANE_Y - 1.4, 14, side * -0.4, LANE_Y, 7.6, STONE_LOW)
	big(site, 27, y2 - y1 - 1.4, 9, side * -0.4, y1 - 1, 16, STONE_LOW)
	for _, face in { { Vector3.new(RIVER_X1, LANE_Y, -80), -Vector3.xAxis, 27, y1 - LANE_Y - 1 }, { Vector3.new(RIVER_X1 + 11.4, y1, -80), -Vector3.xAxis, 27, y2 - y1 - 1 }, { Vector3.new(RIVER_X1 + 10.5, LANE_Y, -66.6), Vector3.zAxis, 21, y1 - LANE_Y - 1.2 }, { Vector3.new(RIVER_X1 + 16, y1 - 1, -66.6), Vector3.zAxis, 10, y2 - y1 - 1 } } :: { { any } } do
		bricks(model, CFrame.lookAlong(face[1], face[2]), face[3], face[4], 13, rng)
	end
	block(site, 28.6, 1.6, 12, 0.4, y2 - 1.7, 16.4, MOSS)
	-- Water: pond, upper fall, shelf, lower fall
	block(site, 15, 1, 9.4, 0, y2 - 0.7, 15.4, WATER, nil, SMOOTH)
	block(site, 15, y2 - y1 + 0.2, 1.8, 0, y1, 9.8, WATER, nil, SMOOTH)
	block(site, 18, 1, 11.4, 0, y1 - 0.8, 4.4, WATER, nil, SMOOTH)
	block(site, 18, y1 - y0 + 0.5, 1.8, 0, y0 - 0.2, -1.5, WATER, nil, SMOOTH)
	for _, stripe in { { -5.4, 2.6, WATER_TOP }, { -0.6, 3.2, WATER_LOW }, { 4.6, 2.2, WATER_TOP } } :: { { any } } do
		block(site, stripe[2], y2 - y1 + 0.5, 1.6, stripe[1] * 0.85, y1, 9.2, stripe[3], nil, SMOOTH)
		block(site, stripe[2], y1 - y0 + 0.9, 1.6, stripe[1], y0 - 0.2, -2.1, stripe[3], nil, SMOOTH)
	end
	for _, way in { -1, 1 } do
		big(site, 5, 10, 6, way * 10.8, y2 - 5, 13, STONE, CFrame.Angles(0, way * 0.2, 0))
		block(site, 4.4, 14, 5, way * 10.2, y1 - 2, 8.6, STONE_TOP, CFrame.Angles(0, way * 0.3, 0))
		block(site, 5, 9, 5, way * 11.8, y1 - 6, -0.6, STONE, CFrame.Angles(0, way * 0.2, 0))
		block(site, 4.4, 10, 5, way * 11.4, y0 - 2, -2.6, STONE_TOP, CFrame.Angles(0, way * 0.4, 0))
	end
	for index = 0, 2 do
		local x = index * 5.4 - 5.4
		move(block(site, 2.8, 2.2, 1, x * 0.9, y2 - 2.4, 8, WHITE, nil, SMOOTH), "Fall", { Rate = 0.75, Drop = y2 - y1 - 1, Seed = index * 0.4, Always = true })
		move(block(site, 3.2, 2.4, 1, x, y1 - 2.4, -3.2, WHITE, nil, SMOOTH), "Fall", { Rate = 0.8, Drop = y1 - y0, Seed = index * 0.29 + 0.1, Always = true })
	end
	for index = 0, 2 do
		move(block(site, 6.4, 3, 4, index * 6 - 6, y0 - 1, -4, WHITE, CFrame.Angles(0, index * 0.6, 0), SMOOTH), "Churn", { Seed = index * 2 })
	end
	block(site, 13, 1.8, 2.6, 0, y1 - 0.4, 7.6, WHITE, nil, SMOOTH)
	for _, spot in { { -10, 0.62 }, { 10.6, 0.5 } } do
		pine({ Parent = model, At = site.At * CFrame.new(spot[1], y2 - 0.6, 18) }, spot[2], PINE, rng)
	end
end

-- A water wheel round the point `hub`, seen from the lane. Its foot moves with
-- the river, so its top turns away from the launch pad.
local function wheel(parent: Instance, hub: Vector3, radius: number, wide: number, speed: number, count: number, paddleColor: Color3)
	local s = radius / 19
	local at = CFrame.new(hub)
	local parts: { BasePart } = {}
	local function add(size: Vector3, frame: CFrame, color: Color3)
		local p = brick(parent, "Wheel", size, at * frame, color)
		p.CastShadow = true
		table.insert(parts, p)
	end
	for index = 0, count - 1 do
		local turn = CFrame.Angles(0, 0, index * math.pi * 2 / count)
		local rim = radius - 2.2 * s
		for _, way in { -1, 1 } do
			local shift = if index % 2 == 0 then 0 else 0.15
			add(Vector3.new((rim + 0.4 * s) * 2 * math.tan(math.pi / count), 3 * s, 1.5 * s), turn * CFrame.new(0, rim - 1.5 * s, way * (wide / 2 - 0.8 * s + shift)), if index % 2 == 0 then PLANK else rgb(204, 142, 76))
		end
		-- Buckets stick out past the rims; one in three is painted, so the turning shows
		add(Vector3.new(1.5 * s, 5.8 * s, wide - 2.3 * s), turn * CFrame.Angles(0, 0, math.pi / count) * CFrame.new(0, radius - 2.9 * s, 0), if index % 3 == 0 then paddleColor else BARK)
	end
	for index = 0, 3 do
		for _, way in { -1, 1 } do
			add(Vector3.new(2.2 * s, (radius - 4 * s) * 2, 1.3 * s), CFrame.Angles(0, 0, index * math.pi / 4) * CFrame.new(0, 0, way * (wide / 2 - 1.4 * s - index * 0.05)), if index % 2 == 0 then CREAM_LOW else PLANK_LOW)
		end
	end
	for index = 0, 1 do
		add(Vector3.new(7 * s, 7 * s, wide + 0.8 * s + index * 0.2), CFrame.Angles(0, 0, index * math.pi / 4), ROOF)
	end
	add(Vector3.new(3.4 * s, 3.4 * s, wide + 2.6 * s), CFrame.identity, IRON)
	group(parent, at, parts, "Spin", { Speed = speed, Always = true })
end

local function buildMill(zone: Instance)
	local model = persistent(zone, "Watermill")
	local riverY = REACHES[3].Y
	-- Local x is backwards here: the wheel stands at local -17.
	local ox = WHEEL_X - 17
	local site = facing(model, LEFT, ox, 0, 82)
	wheel(model, Vector3.new(WHEEL_X, riverY + WHEEL_R - 1, -75.6), WHEEL_R, 8.6, -0.5, 12, RED)

	-- Stone foot, standing in the water
	big(site, 58, 21, 30, 1.6, -4, 15, STONE_LOW)
	for _, stone in { { 27, -4, 8 }, { 14, 3, 9 }, { 22, 9, 8 }, { 7, -3, 7 }, { 5, 8, 6 }, { -24, 4, 7 }, { -10, 0, 8 } } do
		block(site, stone[3], 5.4, 1.4, stone[1], stone[2], -0.3, if stone[1] % 2 == 0 then STONE else STONE_TOP)
	end
	block(site, 60, 2, 32, 1.6, 16.6, 15, BARK)

	-- The miller's house: cream walls, dark timbers, a warm roof
	big(site, 27, 19, 27, 17, 18.4, 14.6, CREAM)
	gable(site, 27, 17, 27, 17, 37.4, 14.6, CREAM)
	slabs(site, 17, 14, 35, 55.4, 18, 33.4, 3, ROOF)
	slabs(site, 17, 14, 36.4, 58.6, 6, 51, 2, ROOF_LOW)
	block(site, 27.8, 2, 1.8, 17, 36, 1, BARK)
	for _, x in { 4.4, 29.6 } do
		block(site, 2.4, 19.3, 2.4, x, 18.4, 1.4, BARK)
	end
	for _, way in { -1, 1 } do
		beam(site, Vector3.new(17 + way * 12, 37.4, 0.6), Vector3.new(17, 53, 0.6), 1.8, BARK)
	end
	window(site, 5.6, 6, 17, 40, 1, BARK)
	window(site, 5, 6, 9.6, 25.4, 1, BARK)
	block(site, 7, 12, 1, 22.6, 18.4, 0.8, BARK)
	block(site, 5.2, 10.6, 1, 22.6, 18.4, 0.3, TEAL)
	-- Balcony over the water
	big(site, 25, 1.6, 7, 18, 16.8, -3.4, PLANK)
	for _, x in { 6.4, 14, 22, 29.8 } do
		block(site, 1.4, 5, 1.4, x, 18.4, -6, BARK)
	end
	block(site, 24.4, 1.2, 1, 18, 22.4, -6, PLANK_LOW)
	for _, x in { 9, 27 } do
		beam(site, Vector3.new(x, 16.8, -6), Vector3.new(x, 9, 0), 2, BARK)
	end
	lantern(site, 29.8, 23.6, -6)

	-- The wheel house: a stone tower with a stepped roof
	big(site, 29, 27, 26, -13, 18.4, 14.4, STONE)
	for _, stone in { { -24, 24, 6 }, { -4, 30, 7 }, { -20, 38, 7 }, { -7, 40, 6 } } do
		block(site, stone[3], 4.6, 1.2, stone[1], stone[2], 1.2, STONE_TOP)
	end
	big(site, 31, 12, 28, -13, 45, 14.4, CREAM)
	block(site, 32, 2, 29, -13, 44.4, 14.4, BARK)
	block(site, 32, 2, 29, -13, 56, 14.4, BARK)
	for _, x in { -21.5, -13, -4.5 } do
		window(site, 4.4, 5.6, x, 49, 0.4, BARK)
	end
	for index, step in { { 38, 4 }, { 31, 5.4 }, { 23, 5.4 }, { 15, 5.4 }, { 7, 6 } } do
		big(site, step[1], step[2], step[1] - 3, -13, 57.4 + (if index == 1 then 0 else 3.6 + (index - 2) * 5), 14.4, if index % 2 == 1 then ROOF_LOW else ROOF)
	end
	block(site, 1.4, 6, 1.4, -13, 80, 14.4, IRON)
	block(site, 7, 2.6, 1, -11, 82.8, 14.4, GOLD)
	-- Chimney, mossy
	big(site, 5.6, 20, 5.6, 27, 38, 20, STONE_LOW)
	block(site, 7, 2, 7, 27, 57, 20, STONE)
	-- Axle bearing in front of the wheel
	for _, way in { -1, 1 } do
		beam(site, Vector3.new(-17 + way * 7, riverY - 4, -12), Vector3.new(-17, riverY + WHEEL_R - 1, -12), 2.2, BARK_LOW)
	end
	block(site, 5.4, 4.4, 2.6, -17, riverY + WHEEL_R - 3.2, -12.1, IRON)

	-- The flume brings water from the hill to the top of the wheel
	local trough, top = 41.4, 44
	local z = -6.4 -- |z| 75.6
	local function wx(x: number): number -- world x to local x
		return ox - x
	end
	local from, to = 346, WHEEL_X + 11
	local middle, length = wx((from + to) / 2), from - to
	big(site, length, 1.2, 8.4, middle, trough - 1.2, z, PLANK_LOW)
	block(site, length - 0.4, 1.4, 6, middle, trough, z, WATER, nil, SMOOTH)
	for _, way in { -1, 1 } do
		block(site, length + 0.6, 3.6, 1.2, middle, trough - 1, z + way * 3.8, PLANK)
	end
	for _, x in { from - 3, from - 20, to + 8 } do
		for _, way in { -1, 1 } do
			beam(site, Vector3.new(wx(x), riverY - 6, z + way * 5.4), Vector3.new(wx(x), trough - 1, z + way * 3), 2.2, BARK)
		end
		block(site, 2.6, 2, 11.4, wx(x), trough - 3, z, BARK_LOW)
		block(site, 1.8, 1.6, 10.6, wx(x), 21, z, BARK_LOW)
	end
	-- The part that crosses from the hill
	big(site, 8.4, 1.2, 40, wx(from), trough - 0.9, 13.4, PLANK_LOW)
	block(site, 6, 1.4, 40.4, wx(from), trough + 0.2, 13.2, WATER, nil, SMOOTH)
	for _, way in { -1, 1 } do
		block(site, 1.2, 3.6, 40, wx(from) + way * 3.7, trough - 0.8, 13.4, PLANK)
	end
	block(site, 13, 12, 4, wx(from), trough - 4, 32.4, STONE_LOW)
	block(site, 7.6, 6, 1, wx(from), trough, 30, DARK, nil, SMOOTH)
	for index = 0, 2 do
		local foam = brick(model, "Foam", Vector3.new(4, 0.8, 1.8), CFrame.new(from - 1, trough + 1.4, -75.6 + (index - 1) * 1.8), WHITE, SMOOTH)
		move(foam, "Flow", { Run = length, Drop = 9, Speed = FLOW, Seed = index / 3, Sink = 0 })
	end
	-- The pour, onto the buckets that are going down
	local pour = wx(to - 1)
	block(site, 1.6, top - 33, 6.2, pour, 33.4, z, WATER, nil, SMOOTH)
	block(site, 1.4, top - 32.6, 2, pour + 0.3, 33.2, z - 2, WATER_TOP, nil, SMOOTH)
	for index = 0, 3 do
		local foam = block(site, 2.4, 2.2, 2.4, wx(WHEEL_X + 15 + index * 1.4), 34, z + index * 1.6 - 4.8, WHITE, CFrame.Angles(0, index, 0.3), SMOOTH)
		move(foam, "Fall", { Rate = 0.7, Drop = 31, Seed = index / 4 })
	end
	for index = 0, 2 do
		local puff = block(site, 6, 2.4, 3.6, -17 + index * 7 - 4, riverY - 1, z - 2 + index, WHITE, CFrame.Angles(0, index * 0.7, 0), SMOOTH)
		move(puff, "Churn", { Seed = index * 2.2 })
	end
end

-- A smaller wheel just under the second weir, and logs waiting for the saw.
local function buildSawmill(parent: Instance)
	local x, riverY = 386, REACHES[2].Y
	wheel(parent, Vector3.new(x, riverY + 10.6, -74.4), 11.4, 6, -0.8, 8, GOLD)
	local site = facing(parent, LEFT, x, 0, 80)
	big(site, 30, 20, 20, 0, 10, 12, STONE_LOW)
	big(site, 27, 17, 19, 0, 29, 12, PLANK_LOW)
	for index = 0, 1 do
		block(site, 27.6, 1.4, 19.6, 0, 33.4 + index * 7, 12, PLANK)
	end
	slabs(site, 0, 12, 25, 60, 18, 44, 2.6, TEAL)
	gable(site, 27, 12, 18.6, 0, 46, 12, PLANK_LOW)
	window(site, 5, 5, -7, 35, 2.4, BARK)
	window(site, 5, 5, 7, 35, 2.4, BARK)
	block(site, 6, 5, 0.8, 0, 48, 2.6, BARK_LOW)
	for index, log in { { 21, 29 }, { 26.4, 29 }, { 23.8, 33.4 } } do
		block(site, 4.8, 4.6, 17 + index, log[1], log[2], 21, BARK)
		block(site, 3.2, 3, 17.6 + index, log[1], log[2] + 0.8, 21, PLANK)
	end
end

-- THE FALLEN GIANT --------------------------------------------------------------
local function buildFallenGiant(zone: Instance, rng: Random)
	local model = persistent(zone, "FallenGiant")
	local y, w = 104.8, 18 -- the underside stays above 95
	local site: Site = { Parent = model, At = CFrame.new(TRUNK_X, 0, 0) }
	local function length(z0: number, z1: number, width: number, color: Color3, other: Color3)
		for index = 0, 3 do
			local p = brick(model, "Trunk", Vector3.new(width, width * 0.414, z1 - z0 - index * 0.2), site.At * CFrame.new(0, y, (z0 + z1) / 2) * CFrame.Angles(0, 0, index * math.pi / 4), if index % 2 == 0 then color else other)
			p.CastShadow = index == 0
		end
	end
	length(-124, -42, w - 2.4, BARK, BARK_LOW)
	length(-42, 40, w - 1, BARK_LOW, BARK)
	length(40, 118, w + 0.6, BARK, BARK_LOW)
	for _, ring in { { -41, w - 0.2 }, { 41, w + 1.2 } } do
		length(ring[1] - 2, ring[1] + 2, ring[2], MOSS_LOW, MOSS_LOW)
	end
	-- Moss lies along the top, with small trees growing from it
	for index, moss in { { -96, 30 }, { -58, 26 }, { -12, 34 }, { 26, 22 }, { 66, 34 }, { 98, 22 } } do
		block(site, 11 - index % 2 * 2, 2.6, moss[2], index % 2 * 1.6 - 0.8, y + w / 2 - 1.6, moss[1], if index % 2 == 0 then MOSS else MOSS_TOP, CFrame.Angles(0, 0.04, 0))
	end
	pine({ Parent = model, At = CFrame.new(TRUNK_X + 1, y + w / 2 - 1, -22) }, 0.42, FRESH, rng)
	pine({ Parent = model, At = CFrame.new(TRUNK_X - 2, y + w / 2 - 1, 24) }, 0.34, PINE, rng)
	-- Broken boughs, and shelf mushrooms on the side the egg comes from
	beam(site, Vector3.new(-4, y + 4, -66), Vector3.new(-14, y + 19, -74), 5, BARK)
	block(site, 13, 8, 13, -15, y + 17, -75, FRESH[1], CFrame.Angles(0, 0.4, 0))
	block(site, 9, 5, 9, -15, y + 23, -75, FRESH[3], CFrame.Angles(0, 0.7, 0))
	beam(site, Vector3.new(-3, y + 4, 50), Vector3.new(-13, y + 15, 57), 4.4, BARK)
	for index, shelf in { { -30, 0 }, { -24, 4 }, { 20, 1 } } do
		block(site, 6, 1.8, 7.4 - index % 2 * 1.6, -9.6, y + shelf[2] - 1, shelf[1], if index % 2 == 0 then GOLD else ROOF)
		block(site, 4.6, 1.2, 5.6 - index % 2 * 1.6, -9.4, y + shelf[2] - 2, shelf[1], CREAM_LOW)
	end
	-- What holds it: a crag on the left, on the right the stump it broke from
	local crag = facing(model, LEFT, TRUNK_X, 0, 104)
	for index, step in { { 27, 26, 25 }, { 22.5, 24, 21 }, { 18, 24, 18 } } do
		local foot = SHELF_Y - 1 + (index - 1) * 23.5
		big(crag, step[1], step[2], step[3], index - 2, foot, 0, if index % 2 == 1 then STONE_LOW else STONE, CFrame.Angles(0, index * 0.12, 0))
		block(crag, step[1] * 0.44, step[2] * 0.24, 1.6, -step[1] * 0.2, foot + 3, -step[3] / 2 - 0.4, STONE_TOP, CFrame.Angles(0, index * 0.12, 0))
		block(crag, step[1] * 0.4, step[2] * 0.26, 1.8, step[1] * 0.2, foot + 13, -step[3] / 2 - 0.2, if index == 2 then STONE_LOW else STONE, CFrame.Angles(0, index * 0.12, 0))
		block(crag, step[1] + 1.4, 2, step[3] + 1.4, index - 2, foot + step[2] - 1.2, 0, if index == 2 then MOSS else MOSS_LOW, CFrame.Angles(0, index * 0.12, 0))
	end
	local stump = facing(model, RIGHT, TRUNK_X, 0, 96)
	bole(stump, 27, 26, 0, SHELF_Y - 1, 0, BARK_LOW, BARK)
	bole(stump, 23, 24, 0, 53, 0, BARK, BARK_LOW)
	bole(stump, 20, 23, 0, 76, 0, BARK_LOW, BARK)
	block(stump, 21, 3, 21, 0, 52, 0, MOSS, CFrame.Angles(0, 0.3, 0.08))
	for _, way in { -1, 1 } do
		beam(stump, Vector3.new(way * 8, 44, -6), Vector3.new(way * 17, 27, -12), 5.4, BARK)
		beam(stump, Vector3.new(way * 4, 40, -9), Vector3.new(way * 5, 20, -22.4), 5, BARK_LOW)
		-- Splinters round the break
		beam(stump, Vector3.new(way * 7, 96, 2), Vector3.new(way * 10.5, 120, 4), 4.6, BARK_TOP)
	end
	window(stump, 4, 5.4, 0, 60, -9.6, BARK_LOW)
	hangingLamp(stump, 0, y - 8, -26, 9, 2)
	hangingLamp(crag, 0, y - 8, -33, 9, 3)
end

-- THE TREEHOUSE VILLAGE ---------------------------------------------------------
-- A hut on a round deck, `y` above the site's ground.
local function treehouse(site: Site, y: number, roof: Color3, roofLow: Color3)
	drum(site, 21, 2, 0, y, 0, PLANK)
	drum(site, 15, 2.4, 0, y - 2.2, 0, BARK_LOW)
	for _, way in { -1, 1 } do
		beam(site, Vector3.new(way * 8, y - 0.4, -3), Vector3.new(way * 4, y - 13, 0), 2.2, BARK_LOW)
		block(site, 1.2, 4.6, 1.2, way * 8.4, y + 2, -5.6, BARK)
	end
	block(site, 16, 1, 1, 0, y + 5.6, -8.4, PLANK_LOW)
	block(site, 1.2, 4.4, 1.2, 0, y + 1.8, -8.4, BARK)
	big(site, 14, 11, 12, 0, y + 2, 0.4, CREAM)
	block(site, 15, 2, 13, 0, y + 1.8, 0.4, BARK)
	window(site, 4, 4.4, 3, y + 6, -5.6, BARK)
	block(site, 4.4, 8, 0.8, -3.6, y + 2, -5.8, TEAL_LOW)
	gable(site, 14, 7.6, 11.4, 0, y + 13, 0.4, CREAM)
	slabs(site, 0, 0.4, 17, y + 21.6, 10.6, y + 10.6, 2.2, roof)
	slabs(site, 0, 0.4, 18, y + 23.8, 4, y + 19.6, 1.6, roofLow)
end

-- Planks on two sagging ropes, from one deck to the next.
local function ropeBridge(site: Site, from: Vector3, to: Vector3, sag: number)
	local count = 7
	local last = from
	for index = 1, count do
		local t = index / count
		local at = from:Lerp(to, t) - Vector3.new(0, math.sin(t * math.pi) * sag, 0)
		local frame = CFrame.lookAt((last + at) / 2, at)
		brick(site.Parent, "Plank", Vector3.new(5.4, 0.9, (at - last).Magnitude * 0.82), site.At * frame, if index % 2 == 0 then PLANK else PLANK_LOW)
		if index % 2 == 0 or index == count then
			for _, way in { -1, 1 } do
				local step = if index % 2 == 0 then 2 else 1
				local back = from:Lerp(to, (index - step) / count) - Vector3.new(0, math.sin((index - step) / count * math.pi) * sag, 0)
				local up = Vector3.new(0, 3.6, way * 2.8)
				beam(site, back + up, at + up, 0.8, CREAM_LOW)
			end
		end
		last = at
	end
end

local function buildVillage(zone: Instance)
	local model = persistent(zone, "Village")
	local hollowX = 238
	-- The hollow tree stands at the foot of the wall, so its door is on the lane
	local site = facing(model, RIGHT, hollowX, LANE_Y, 81)
	drum(site, 30, 13, 0, -0.4, 0.6, BARK_LOW)
	drum(site, 26.5, 24, 0, 11, 0, BARK)
	drum(site, 23.5, 24, 0, 34, 0, BARK_LOW)
	drum(site, 21, 34, 0, 57, 0, BARK)
	for _, ring in { { 28, 10.6 }, { 25, 33 }, { 22.6, 56 } } do
		block(site, ring[1], 2.6, ring[1] * 0.42, 0, ring[2], 0, MOSS, CFrame.Angles(0, 0, 0.05))
		block(site, ring[1], 2.6, ring[1] * 0.42, 0, ring[2] + 0.2, 0, MOSS, CFrame.Angles(0, math.pi / 2, 0))
	end
	for _, way in { -1, 1 } do
		beam(site, Vector3.new(way * 10, 15, -8), Vector3.new(way * 17.6, 4.6, -10), 8, BARK)
		beam(site, Vector3.new(way * 16, 5, -10), Vector3.new(way * 27, -1.4, -11.4), 6, BARK_LOW)
		beam(site, Vector3.new(way * 7, 74, 0), Vector3.new(way * 23, 90, 2), 6, BARK)
	end
	-- Door with steps, then little lit windows all the way up
	block(site, 12, 16.4, 2, 0, 0, -14, BARK_TOP)
	block(site, 9, 13.4, 2, 0, 1, -14.6, RED_LOW)
	block(site, 6.4, 11, 2, 0, 1.4, -14.9, RED)
	glow(site, 2.6, 2.6, 1, 0, 8.6, -15.6)
	block(site, 1.2, 1.2, 1, 2, 5, -16, GOLD)
	block(site, 14, 1.8, 3.2, 0, -0.2, -16.2, STONE)
	block(site, 17, 4, 5, 0, 16, -14.2, ROOF_LOW, CFrame.Angles(-0.25, 0, 0))
	block(site, 13, 2.6, 4, 0, 19, -13.6, ROOF, CFrame.Angles(-0.25, 0, 0))
	for _, spot in { { -5, 25, 4 }, { 4.6, 36, 4.4 }, { -4, 45, 3.6 }, { 3.6, 62, 4 }, { -3.6, 72, 3.4 } } do
		window(site, spot[3], spot[3] + 1.2, spot[1], spot[2], if spot[2] < 35 then -13.2 elseif spot[2] < 57 then -11.6 else -10.4, BARK_TOP)
	end
	-- A balcony where the rope bridges land
	drum(site, 33, 2, 0, 52.4, 0, PLANK)
	for index = -2, 2 do
		block(site, 1.2, 4.6, 1.2, index * 4.4, 54.4, if index % 2 == 0 and index ~= 0 then -14 else -15.4, BARK)
	end
	block(site, 19, 1.1, 1, 0, 58.4, -15.7, PLANK_LOW)
	local leaves = facing(model, RIGHT, hollowX, LANE_Y, 87)
	crown(leaves, 48, 84, OLIVE)
	block(leaves, 20, 12, 18, -22, 78, 2, OLIVE[1], CFrame.Angles(0, 0.4, 0))
	block(leaves, 20, 12, 18, 23, 80, 2, OLIVE[2], CFrame.Angles(0, -0.4, 0))

	-- Its neighbours
	for index, home in { { 190, 45, 30, 1 }, { 288, 49, 34, 2 } } do
		local x, y = home[1], home[2]
		local tree = facing(model, RIGHT, x, 0, 95)
		bole(tree, 15, 30.4, 0, SHELF_Y - 1, 0, BARK_LOW, BARK)
		bole(tree, 12, 34, 0, 57, 0, BARK, BARK_LOW)
		for _, way in { -1, 1 } do
			beam(tree, Vector3.new(way * 4, 39, -3), Vector3.new(way * 13, 28, -8), 4, BARK)
			beam(tree, Vector3.new(way * 3, 76, 0), Vector3.new(way * 13, 88, 0), 4, BARK)
		end
		crown(tree, 38, 85, if index == 1 then FRESH else PINE)
		local hut = facing(model, RIGHT, x, 0, 83)
		treehouse(hut, y, if index == 1 then PLUM else GOLD, if index == 1 then PLUM_LOW else ROOF)
		hangingLamp(hut, if index == 1 then -8 else 8, y, -6, 5, index * 2)
	end
	local rope = facing(model, RIGHT, hollowX, 0, 80)
	ropeBridge(rope, Vector3.new(-37.6, 47, 1), Vector3.new(-15, 49.4, 0), 3)
	ropeBridge(rope, Vector3.new(15, 49.4, 0), Vector3.new(39.8, 51, 1), 3)
end

-- THE MUSHROOM CLEARING -----------------------------------------------------------
-- `w` is the width of the cap, `h` the height of the stem.
local function giantMushroom(site: Site, w: number, h: number, cap: Color3, capLow: Color3, home: boolean)
	bole(site, w * 0.5, h * 0.26, 0, -0.5, 0, CREAM_LOW)
	bole(site, w * 0.4, h, 0, 0, 0, CREAM)
	bole(site, w * 0.54, 1.8, 0, h * 0.74, 0, CREAM_LOW)
	bole(site, w * 0.9, 2, 0, h - 1.6, 0, CREAM_LOW) -- gills
	drum(site, w, w * 0.15, 0, h, 0, capLow)
	drum(site, w * 0.9, w * 0.15, 0, h + w * 0.13, 0, cap)
	bole(site, w * 0.72, w * 0.13, 0, h + w * 0.26, 0, cap)
	block(site, w * 0.36, w * 0.1, w * 0.36, 0, h + w * 0.37, 0, cap, CFrame.Angles(0, 0.3, 0))
	for _, spot in { { -0.24, 0.15, 0.16 }, { 0.2, 0.17, 0.12 }, { 0.02, 0.14, 0.1 } } do
		block(site, w * spot[3], w * spot[3] * 0.7, 1.4, w * spot[1], h + w * spot[2], -w * 0.45, WHITE)
	end
	block(site, w * 0.15, w * 0.1, 1.4, w * 0.08, h + w * 0.28, -w * 0.33, WHITE)
	if home then
		local z = -w * 0.27 -- clear of the stem's corners
		block(site, 7.4, 10.4, 1.6, 0, 0, z - 0.6, BARK)
		block(site, 5.4, 9, 1.4, 0, 0.4, z - 1, PLANK_LOW)
		window(site, 3.4, 3.8, 0, h * 0.52, -w * 0.215, BARK)
	end
end

local function buildClearing(zone: Instance, chunkAt: Chunks)
	local model = persistent(zone, "Mushrooms")
	for index, spot in { { 337, 88, 38, 34 }, { 372, 91, 32, 23 }, { 357, 104, 29, 45 }, { 388, 103, 21, 34 }, { 324, 104, 19, 25 } } do
		local site = facing(if index == 5 then chunkAt(spot[1]) else model, RIGHT, spot[1], LANE_Y, spot[2])
		local cap = if index % 3 == 1 then RED elseif index % 3 == 2 then TEAL else PLUM
		local low = if index % 3 == 1 then RED_LOW elseif index % 3 == 2 then TEAL_LOW else PLUM_LOW
		giantMushroom(site, spot[3], spot[4], cap, low, index <= 2)
	end
end

-- THE RUINS AND THE RANGER ----------------------------------------------------------
local function buildRuins(zone: Instance)
	local model = persistent(zone, "Ruins")
	local site = facing(model, RIGHT, 450, LANE_Y, WALL_Z)
	-- A temple front set into the wall
	big(site, 42, 3, 11, 0, 0, -5.4, STONE_LOW)
	big(site, 36, 3, 8.4, 0, 2.8, -4.2, STONE)
	block(site, 16, 1.6, 12.2, 0, 0, -6, STONE_TOP)
	block(site, 15, 23, 1.2, 0, 5.6, -1.6, DARK, nil, SMOOTH)
	for _, x in { -14.5, -7.8, 7.8, 14.5 } do
		local broken = x == 14.5
		block(site, 6.4, 3, 6.4, x, 5.4, -4, STONE_LOW)
		drum(site, 5, if broken then 11 else 21, x, 8, -4, if x < 0 then STONE else STONE_TOP)
		if not broken then
			block(site, 6.6, 2.6, 6.6, x, 28, -4, STONE_LOW)
		end
	end
	big(site, 30, 5.4, 7.6, -3.4, 30.4, -3.6, STONE)
	block(site, 22, 5, 6.6, -5, 35.6, -3.2, STONE_LOW, CFrame.Angles(0, 0, 0.03))
	block(site, 12, 4, 5.6, -6, 40.4, -3, STONE_TOP, CFrame.Angles(0, 0, 0.05))
	block(site, 24, 1.6, 8, -5, 35.2, -4, MOSS)
	block(site, 6, 6, 1, -5, 30.2, -7.8, TEAL_LOW)
	block(site, 3, 3, 1, -5, 31.7, -8.1, rgb(120, 255, 220), CFrame.Angles(0, 0, math.pi / 4), NEON)
	block(site, 9, 5, 5, 15.4, 2.8, -7.4, STONE_TOP, CFrame.Angles(0.2, 0.5, 0.35))
	-- An old guardian's head watches from the doorway
	block(site, 10, 11, 5, 0, 5.4, -4, STONE)
	block(site, 11, 3, 6, 0, 13, -4.2, STONE_LOW)
	block(site, 12, 2, 6.6, 0, 16, -4, MOSS)
	block(site, 3, 5, 2, 0, 9, -6.8, STONE_TOP)
	for _, way in { -1, 1 } do
		block(site, 2.4, 1.8, 0.8, way * 3, 11, -6.6, rgb(120, 255, 220), nil, NEON)
	end
	block(site, 6, 1.4, 1, 0, 6.8, -6.8, STONE_LOW)
	-- Standing stones on the terrace, some leaning
	local upper = facing(model, RIGHT, 446, SHELF_Y, 90)
	for index, stone in { { -9, 17, 0.05 }, { 1, 21, -0.04 } } do
		big(upper, 6, stone[2], 5, stone[1], -0.5, index * 2, if index % 2 == 0 then STONE else STONE_LOW, CFrame.Angles(0, 0.2, stone[3]))
	end
	big(upper, 19, 4.6, 6, -4, 16.6, 3, STONE_TOP, CFrame.Angles(0, 0.1, 0.16))
	block(upper, 14, 1.4, 6.6, -4, 21, 3, MOSS, CFrame.Angles(0, 0.1, 0.16))
end

local function buildTower(zone: Instance)
	local model = persistent(zone, "RangerTower")
	local site = facing(model, RIGHT, 471, SHELF_Y - 1, 90)
	local h = 40
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			block(site, 5, 3, 5, x * 9.4, 0, z * 9.4, STONE_LOW)
			beam(site, Vector3.new(x * 9.4, 1, z * 9.4), Vector3.new(x * 6, h, z * 6), 2.8, BARK)
		end
		beam(site, Vector3.new(x * 8.6, 5, -8.8), Vector3.new(-x * 6.6, h - 8, -6.8), 1.7, PLANK_LOW)
		beam(site, Vector3.new(-8.8, 5, x * 8.6), Vector3.new(-6.8, h - 8, -x * 6.6), 1.7, PLANK_LOW)
	end
	big(site, 23, 2, 23, 0, h, 0, PLANK)
	block(site, 24, 1.4, 24, 0, h - 1.2, 0, BARK_LOW)
	big(site, 16, 11, 16, 0, h + 2, 0, RED_LOW)
	for index = 0, 1 do
		block(site, 16.6, 1.4, 16.6, 0, h + 4.4 + index * 6.4, 0, CREAM)
	end
	local flank: Site = { Parent = model, At = site.At * CFrame.Angles(0, math.pi / 2, 0) }
	window(site, 8, 4, 0, h + 6, -8, CREAM)
	window(flank, 8, 4, 0, h + 6, -8, CREAM)
	for index, step in { { 23, 2.6 }, { 17, 3.6 }, { 10, 3.6 } } do
		big(site, step[1], step[2], step[1], 0, h + 13 + (index - 1) * 2.8, 0, if index % 2 == 1 then TEAL_LOW else TEAL)
	end
	block(site, 1.2, 12, 1.2, 0, h + 21, 0, WHITE)
	block(site, 8, 5, 0.8, 4.4, h + 27, 0, ROOF)
	for _, z in { -11, 11 } do
		block(site, 23, 1.2, 1, 0, h + 6, z, BARK)
	end
	for _, x in { -1, 1 } do
		block(site, 1.2, 4.6, 1.2, x * 10.8, h + 1.8, -10.8, BARK)
		block(site, 1, h, 1, x * 2.2, 1, -10, BARK_LOW)
	end
	for rung = 1, 7 do
		block(site, 4, 1, 0.8, 0, rung * 5.4 - 2, -10.2, PLANK)
	end
end

-- SMALL THINGS ------------------------------------------------------------------
local function fern(site: Site, s: number, x: number, y: number, z: number)
	for index = 0, 3 do
		local yaw = CFrame.Angles(0, index * math.pi / 2 + 0.6, 0)
		local at = site.At * CFrame.new(x, y, z) * yaw * CFrame.Angles(0.75, 0, 0) * CFrame.new(0, 0.4 * s, -2.6 * s)
		brick(site.Parent, "Fern", Vector3.new(1.8 * s, 0.7 * s, 5.4 * s), at, if index % 2 == 0 then MOSS else MOSS_TOP)
	end
end

local function toadstool(site: Site, s: number, x: number, z: number, lean: number, cap: Color3, low: Color3)
	local tilt = CFrame.Angles(0, lean * 2, lean)
	block(site, 2.2 * s, 5.6 * s, 2.2 * s, x, -0.3, z, CREAM, tilt)
	block(site, 7 * s, 1.6 * s, 6.6 * s, x, 5 * s, z, low, tilt)
	block(site, 6 * s, 2.2 * s, 5.6 * s, x, 6.3 * s, z, cap, tilt)
	block(site, 1.6 * s, 1.2 * s, 0.6 * s, x - 1.2 * s, 6.6 * s, z - 2.9 * s, WHITE, tilt)
end

local function log(site: Site, l: number, w: number, x: number, z: number, yaw: number)
	local turn = CFrame.Angles(0, yaw, 0)
	block(site, l, w, w, x, -0.4, z, BARK, turn)
	block(site, l + 0.6, w * 0.66, w * 0.66, x, w * 0.1, z, PLANK, turn)
	block(site, l * 0.6, 0.9, w + 0.6, x, w - 0.8, z, MOSS, turn)
end

-- A thick root that comes over the wall and digs into the floor.
local function root(site: Site, x: number, way: number, y: number, w: number)
	beam(site, Vector3.new(x - way * 2, y + 1.6, 5), Vector3.new(x + way * 0.6, y - 3, -2.4), w * 1.1, BARK)
	beam(site, Vector3.new(x + way * 0.6, y - 1, -2), Vector3.new(x - way * 1.6, 15, -2.8), w, BARK_LOW)
	beam(site, Vector3.new(x - way * 2, 17, -2.8), Vector3.new(x + way * 4.6, 6, -4.4), w * 0.9, BARK)
	beam(site, Vector3.new(x + way * 3.6, 7, -4.2), Vector3.new(x + way * 13, -1.6, -7.4), w * 0.78, BARK_LOW)
end

local ROCK = { RockLow = STONE_LOW, Rock = STONE }
local BUSH = { LeavesLow = FRESH[1], LeavesTop = FRESH[2] }

local function buildSmallThings(chunkAt: Chunks, rng: Random)
	-- Along the foot of the walls. The left has only a strip before its bank.
	local function foot(side: number, x: number): Site
		return facing(chunkAt(x), side, x, LANE_Y, if side == RIGHT then WALL_Z else BANK_Z)
	end
	for _, spot in { { 172, 1 }, { 266, 3 }, { 276, 1 }, { 300, 2 }, { 308, 4 }, { 410, 1 }, { 424, 2 }, { 480, 4 }, { 133, 3 } } do
		local x, kind = spot[1], spot[2]
		local site = foot(RIGHT, x)
		if kind == 1 then
			fern(site, 1.3, 0, 0, -5.4)
			toadstool(site, 0.7, 5, -6, 0.1, GOLD, ROOF)
		elseif kind == 2 then
			log(site, 12, 4.6, 0, -6, 0.12)
			toadstool(site, 0.8, 7.4, -7.6, -0.12, RED, RED_LOW)
		elseif kind == 3 then
			placeNamed(site.Parent, "MeadowRock", site.At * CFrame.new(0, -0.3, -5), 1.7, ROCK)
			fern(site, 1, 6.4, 0, -6)
		else
			toadstool(site, 1.5, 0, -6, 0.08, RED, RED_LOW)
			toadstool(site, 0.9, 6, -7, -0.14, TEAL, TEAL_LOW)
		end
	end
	for index = 0, 10 do
		local x = 176 + index * 27
		local site = foot(LEFT, x)
		if index % 3 == 0 then
			placeNamed(site.Parent, "MeadowRock", site.At * CFrame.new(0, -0.3, -2.2), 1, ROCK)
			fern(site, 0.75, 6, 0, -2.6)
		elseif index % 3 == 1 then
			fern(site, 0.8, 0, 0, -2.5)
			toadstool(site, 0.6, 5, -3, 0.1, RED, RED_LOW)
		else
			toadstool(site, 0.72, 0, -3, -0.1, TEAL, TEAL_LOW)
			placeNamed(site.Parent, "MeadowBush", site.At * CFrame.new(6, -0.2, -2.6), 0.9, BUSH)
		end
	end
	-- Roots over the right wall
	for _, spot in { { 168, 1, 5 }, { 206, -1, 4.6 }, { 278, 1, 5 }, { 404, 1, 5 } } do
		root(foot(RIGHT, spot[1]), 0, spot[2], SHELF_Y - LANE_Y, spot[3])
	end
	-- Caves with lit eyes of lamps in the right wall
	for _, x in { 183, 295 } do
		local site = foot(RIGHT, x)
		block(site, 11, 13, 0.6, 0, 0, -2, DARK, nil, SMOOTH)
		placeNamed(site.Parent, "MeadowCaveArch", site.At * CFrame.new(0, 0, -1.8), 1.15, { ArchLow = STONE_LOW, Arch = STONE_TOP })
		lantern(site, 0, 0, -4)
	end
	-- Rocks in the river, bushes and stones on the walls' edges
	for index, spot in { { 442, 20, 82 }, { 424, 20, 88 }, { 362, 12, 87 }, { 350, 12, 74 }, { 322, 4, 86 }, { 240, 4, 73 }, { 228, 4, 87 }, { 196, -2, 77 }, { 180, -2, 87 } } do
		placeNamed(chunkAt(spot[1]), "MeadowRock", CFrame.new(spot[1], spot[2] - 1.4, -spot[3]) * CFrame.Angles(0, index, 0), 1.3, ROCK)
	end
	for index = 0, 22 do
		local side = if index % 2 == 0 then LEFT else RIGHT
		local x = LAND_X0 + 12 + index * 14 + rng:NextNumber(-3, 3)
		local bay = side == RIGHT and x > CLEARING_X0 - 6 and x < CLEARING_X1 + 6
		local mill = side == LEFT and x > 226 and x < 302
		if not bay and not mill and x < LAND_X1 - 16 then
			local z = if side == LEFT then BACK_Z + 4 else WALL_Z + 4
			local at = CFrame.new(x, SHELF_Y - 0.2, side * z) * CFrame.Angles(0, index * 1.3, 0)
			if index % 5 < 3 then
				placeNamed(chunkAt(x), "MeadowBush", at, rng:NextNumber(1.3, 1.9), BUSH)
			else
				placeNamed(chunkAt(x), "MeadowRock", at, rng:NextNumber(1.2, 1.6), ROCK)
			end
		end
	end
	-- A plank bridge over the lowest water
	local x = 200
	local site = facing(chunkAt(x), LEFT, x, 0, 80)
	for index = -3, 3 do
		block(site, 9, 1.4, 3.6, 0, 6.6 - index * index * 0.55, index * 3.7, if index % 2 == 0 then PLANK else PLANK_LOW, CFrame.Angles(-index * 0.17, 0, 0))
	end
	for _, way in { -1, 1 } do
		beam(site, Vector3.new(way * 4.2, 5, -12), Vector3.new(way * 4.2, 11, 0), 1.2, BARK)
		beam(site, Vector3.new(way * 4.2, 11, 0), Vector3.new(way * 4.2, 5, 12), 1.2, BARK)
		block(site, 1.6, 12, 1.6, way * 4.2, -5, 0, BARK_LOW)
	end
end

local function buildAnimals(chunkAt: Chunks)
	local fur, furLow = rgb(196, 122, 64), rgb(150, 86, 48)
	-- Deer along the edges, looking down the lane
	for index, spot in { { 220, 99, SHELF_Y, RIGHT }, { 328, 90, SHELF_Y, LEFT }, { 402, 81, SHELF_Y, RIGHT } } do
		local at = CFrame.lookAlong(Vector3.new(spot[1], spot[3], spot[4] * (if spot[4] == LEFT then 95.5 else spot[2])), -Vector3.xAxis)
		local site: Site = { Parent = chunkAt(spot[1]), At = at }
		local parts: { BasePart } = {
			big(site, 4, 4.4, 8, 0, 4.4, 0, fur), block(site, 3, 2, 6, 0, 3.8, 0, CREAM), block(site, 2.4, 6, 2.6, 0, 7, -4, fur, CFrame.Angles(-0.3, 0, 0)),
			block(site, 2.8, 2.8, 4.6, 0, 11.6, -5.8, fur), block(site, 1.6, 1.4, 1, 0, 11.6, -8.3, DARK), block(site, 2, 2.2, 1, 0, 7.2, 4.3, WHITE),
		}
		for _, way in { -1, 1 } do
			table.insert(parts, block(site, 1.3, 4.8, 1.4, way * 1.3, 0, -2.9, furLow))
			table.insert(parts, block(site, 1.3, 4.8, 1.4, way * 1.3, 0, 2.9, furLow))
			table.insert(parts, block(site, 0.8, 4.6, 0.9, way * 1.6, 14, -4.8, CREAM_LOW, CFrame.Angles(0, 0, -way * 0.35)))
			table.insert(parts, block(site, 2.6, 0.8, 0.9, way * 3, 16, -4.8, CREAM_LOW, CFrame.Angles(0, 0, way * 0.5)))
		end
		group(site.Parent, at, parts, "Hop", { Run = 12, Hops = 3, Height = 3.4, Period = 9, Seed = index * 0.31 })
	end
	-- Squirrels at the foot of the walls
	for index, spot in { { 262, RIGHT, 67, LANE_Y }, { 426, RIGHT, 67, LANE_Y }, { 330, LEFT, 69, 4.8 }, { 200, RIGHT, 67, LANE_Y } } do
		local at = CFrame.lookAlong(Vector3.new(spot[1], spot[4], spot[2] * spot[3]), -Vector3.xAxis)
		local site: Site = { Parent = chunkAt(spot[1]), At = at }
		group(site.Parent, at, {
			block(site, 1.7, 2, 3, 0, 0.3, 0, ROOF), block(site, 1.6, 1.6, 1.8, 0, 1.9, -1.6, ROOF), block(site, 1.2, 1.3, 1.2, 0, 0.5, -1.4, CREAM),
			block(site, 1.5, 3.4, 1.5, 0, 0.8, 2, ROOF_LOW, CFrame.Angles(0.25, 0, 0)), block(site, 1.6, 1.5, 2, 0, 3.8, 2.6, ROOF),
		}, "Hop", { Run = 16, Hops = 7, Height = 1.7, Period = 6, Seed = index * 0.27 })
	end
end

local function buildAir(zone: Instance, chunkAt: Chunks)
	for index, spot in { { 150, 104, 76, LEFT }, { 154, 104, 76, RIGHT }, { 186, 89, 84, RIGHT }, { 228, 88, 84, RIGHT }, { 251, 90, 84, RIGHT }, { 292, 89, 84, RIGHT }, { 413, 104, 76, RIGHT }, { 417, 104, 76, LEFT } } do
		fallingLeaf(chunkAt(spot[1]), spot[4], spot[1], spot[2], spot[3], spot[3] - 66, index)
	end
	for index, spot in { { 172, 8, 69, RIGHT }, { 212, 14, 82, LEFT }, { 262, 10, 68, RIGHT }, { 326, 12, 72, RIGHT }, { 366, 9, 72, RIGHT }, { 392, 26, 80, LEFT }, { 428, 12, 69, RIGHT } } do
		local fly = brick(chunkAt(spot[1]), "Firefly", Vector3.one * 0.9, CFrame.new(spot[1], spot[2] + LANE_Y, spot[4] * spot[3]), FLY, NEON)
		move(fly, "Firefly", { Seed = index * 1.7 })
	end
	local model = persistent(zone, "Birds")
	for index = 0, 3 do
		local flock = index % 2
		local at = CFrame.new(if flock == 0 then 230 else 390, 136 + flock * 8, 0)
		local site: Site = { Parent = model, At = at }
		local flight: Attributes = { Index = index, Seed = flock * 2.5, Wide = 80, Deep = 96, Always = true }
		group(model, at, {
			block(site, 2, 1.8, 5, 0, -0.9, 0, if flock == 0 then WHITE else TEAL), block(site, 1.7, 1.6, 1.8, 0, -0.2, -3, if flock == 0 then WHITE else TEAL),
			block(site, 0.8, 0.7, 1.4, 0, 0.1, -4.4, GOLD), block(site, 2.8, 0.6, 2, 0, -0.2, 3.2, IRON),
		}, "Bird", flight)
		for _, side in { -1, 1 } do
			local wing = brick(model, "Wing", Vector3.new(6, 0.6, 2.8), at, if flock == 0 then rgb(214, 230, 240) else TEAL_LOW)
			move(wing, "Wing", { Index = index, Seed = flock * 2.5, Wide = 80, Deep = 96, Side = side, Always = true })
		end
	end
end

-- FAR AWAY ------------------------------------------------------------------------
-- Three ridges of pines, paler and bluer the farther they are.
local function buildSkyline(zone: Instance, side: number, rng: Random)
	local model = persistent(zone, "Skyline")
	for index, ridge in { { 206, 40, 5, 0.34, 2.3 }, { 254, 72, 4, 0.54, 3.1 }, { 308, 108, 4, 0.72, 3.9 } } do
		local z, high, count, haze, tree = ridge[1], ridge[2], ridge[3], ridge[4], ridge[5]
		local width = (X1 - X0) / count
		for spot = 1, count do
			local x = X0 + (spot - 0.5) * width
			local h = high * (if (spot + index + side) % 2 == 0 then 1.1 else 0.78) + rng:NextNumber(-4, 4)
			local depth = 40 + index * 0.6 + spot % 2
			local low, middle = GRASS_LOW:Lerp(HAZE, haze), PINE[2]:Lerp(HAZE, haze)
			span(model, side, x - width / 2 - (if spot % 2 == 0 then 1 else 0), x + width / 2, z - depth / 2, z + depth / 2, TOP_Y - 2, TOP_Y + h * 0.7, low)
			span(model, side, x - width * 0.32, x + width * 0.3, z - depth * 0.36, z + depth * 0.36, TOP_Y + h * 0.7 - 1, TOP_Y + h, middle)
			for index2 = -1, 1 do
				local top = if index2 == 0 then h else h * 0.7
				local s = tree * rng:NextNumber(0.85, 1.15)
				local site = treeSite(model, x + index2 * width * 0.36, TOP_Y + top - 1, side * (z - depth * (if index2 == 0 then 0.1 else 0.3)), rng)
				block(site, 8.6 * s, 9 * s, 8.4 * s, 0, 0, 0, PINE[1]:Lerp(HAZE, haze))
				block(site, 4.4 * s, 9.6 * s, 4.4 * s, 0, 8 * s, 0, PINE[3]:Lerp(HAZE, haze), CFrame.Angles(0, 0.5, 0))
			end
		end
	end
end

-- parent is YeetMap; scenery holds the chunks BiomeView shows near the camera.
-- Returns the folder it built.
function ForestBuilder.build(parent: Instance, scenery: Instance): Folder
	local rng = Random.new(Config.Seed + INDEX)
	local zone = Instance.new("Folder")
	zone.Name = `Biome{INDEX}_{GameConfig.Biomes[INDEX].Name}`
	local chunkAt: Chunks = BiomeBuilder.chunkMaker(scenery, INDEX, X0, X1)

	-- What the egg lands on
	local ground = persistent(zone, "Ground")
	BiomeBuilder.checkerboard(ground, X0, X1, WALL_Z, LANE_Y, style, style.Tile)
	solid(ground, "Floor", Vector3.new(X0, LANE_Y - 4, -WALL_Z - 1), Vector3.new(X1, LANE_Y, WALL_Z + 1))
	BiomeBuilder.buildSeam(ground, Config.getStyle(INDEX - 1), style, X0)

	buildTerrain(zone, rng)
	buildGateway(zone)
	buildRiver(zone, rng)
	buildFalls(zone, rng)
	buildMill(zone)
	buildSawmill(chunkAt(386))
	buildFallenGiant(zone, rng)
	buildVillage(zone)
	buildClearing(zone, chunkAt)
	buildRuins(zone)
	buildTower(zone)
	for _, side in { LEFT, RIGHT } do
		buildSkyline(zone, side, rng)
	end

	-- X, room to keep free of trees, Z
	buildTrees(chunkAt, {
		Vector3.new(GATE_X, 18, -80), Vector3.new(GATE_X, 18, 80),
		Vector3.new(250, 26, -98), Vector3.new(276, 26, -98), Vector3.new(346, 11, -108), Vector3.new(386, 24, -96), Vector3.new(TRUNK_X, 24, -108), Vector3.new(474, 24, -86),
		Vector3.new(190, 24, 90), Vector3.new(238, 32, 88), Vector3.new(288, 24, 90),
		Vector3.new(337, 28, 88), Vector3.new(357, 24, 100), Vector3.new(380, 24, 95), Vector3.new(TRUNK_X, 28, 100), Vector3.new(446, 18, 92), Vector3.new(471, 20, 90),
	}, rng)
	buildSmallThings(chunkAt, rng)
	buildAnimals(chunkAt)
	buildAir(zone, chunkAt)
	zone.Parent = parent
	return zone
end

return ForestBuilder
