--!strict
-- VolcanoBuilder: biome 7, x 5000 to 6500.
-- Map folder: YeetMap.Biome7_Volcano. See docs/AGENTS.md.
--   both sides  a low rim, a lava river behind it, cliffs of basalt columns with lavafalls
--   left   (z < 0) dragon skull, obsidian crown, giants' forge, ember tree, dragon nest
--   right  (z > 0) basalt tower, lava aqueduct, lava pools, THE volcano, stone guardian
-- X is given from the start of the biome ("offset") unless a comment says so.
-- Moving things are tagged "VolcanoMover" and moved by VolcanoLife on each client.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BiomeBuilder = require(script.Parent.BiomeBuilder)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)

local VolcanoBuilder = {}

local brick, box, solid, persistent = BiomeBuilder.brick, BiomeBuilder.box, BiomeBuilder.solid, BiomeBuilder.persistent
local zRange = BiomeBuilder.zRange

local INDEX = 7
local style = Config.getStyle(INDEX)
local rgb = Color3.fromRGB
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local WHITE = Color3.new(1, 1, 1)

-- Tones run from low (dark) to top (light)
type Tones = { Color3 }
local BASALT: Tones = { rgb(50, 36, 66), rgb(74, 54, 92), rgb(112, 86, 132) }
local BURNT: Tones = { rgb(72, 36, 58), rgb(104, 52, 72), rgb(150, 80, 88) } -- redder rock near the fire
local GLASS: Tones = { rgb(48, 24, 84), rgb(92, 48, 150), rgb(190, 132, 244) } -- obsidian
local LAVA: Tones = { rgb(222, 48, 14), rgb(255, 100, 14), rgb(255, 172, 36) }
local BONE: Tones = { rgb(196, 146, 128), rgb(236, 200, 168), rgb(255, 234, 204) }
local STONE: Tones = { rgb(112, 74, 102), rgb(152, 104, 126), rgb(200, 148, 156) } -- cut by hand: forge, aqueduct, guardian
local BRASS: Tones = { rgb(186, 96, 30), rgb(240, 158, 46), rgb(255, 212, 110) }
local SMOKE: Tones = { rgb(108, 74, 104), rgb(146, 106, 134), rgb(190, 150, 168) }
local CHAR = rgb(44, 28, 46)
local DARK = rgb(26, 14, 32) -- openings
local HOT, FIRE = rgb(255, 214, 84), rgb(255, 122, 24) -- neon

-- LAYOUT (studs)
local BIOME = GameConfig.Biomes[INDEX]
local X0, X1 = BIOME.Start / GameConfig.MetersPerStud, BIOME.End / GameConfig.MetersPerStud
local LENGTH = X1 - X0
local LANE_Y = GameConfig.getGroundY(X0)
local WALL_Z = Config.LaneHalfWidth
local OUTER_Z = Config.HillOuterZ
local RIDGE_Z = 292
local JOIN = 45 -- at both ends the walls keep the profile all biomes share
local RIVER_Y, CLIFF_Z = 0.6, 104 -- lava lies between the rim and the cliff
local SEGMENT = 94 -- the river runs from one weir to the next
local STEP = SEGMENT / 3 -- what drifts on it repeats this often

-- Terrain behind the river: where a stretch ends, and its steps as { distance
-- from the lane's middle, height }.
type Step = { number }
type Stretch = { To: number, Steps: { Step } }
local EDGE_STEPS: { Step } = {}
for step = 0, Config.TerraceSteps do
	EDGE_STEPS[step + 1] = { WALL_Z + step * Config.TerraceDepth, BiomeBuilder.terraceY(step) }
end
local STRETCHES: { [number]: { Stretch } } = {
	[-1] = {
		{ To = JOIN, Steps = EDGE_STEPS },
		{ To = 320, Steps = { { CLIFF_Z, 36 }, { 214, 56 }, { 254, 78 } } },
		{ To = 550, Steps = { { CLIFF_Z, 30 }, { 128, 42 }, { 212, 62 }, { 250, 82 } } },
		{ To = 820, Steps = { { CLIFF_Z, 38 }, { 218, 58 }, { 256, 76 } } },
		{ To = 1100, Steps = { { CLIFF_Z, 28 }, { 222, 60 }, { 258, 84 } } },
		{ To = LENGTH - JOIN, Steps = { { CLIFF_Z, 36 }, { 212, 56 }, { 252, 78 } } },
		{ To = LENGTH, Steps = EDGE_STEPS },
	},
	[1] = {
		{ To = JOIN, Steps = EDGE_STEPS },
		{ To = 310, Steps = { { CLIFF_Z, 34 }, { 216, 58 }, { 254, 80 } } },
		{ To = 560, Steps = { { CLIFF_Z, 38 }, { 190, 52 }, { 236, 74 } } },
		{ To = 840, Steps = { { CLIFF_Z, 32 }, { 214, 56 }, { 252, 78 } } },
		{ To = 1160, Steps = { { CLIFF_Z, 30 } } },
		{ To = LENGTH - JOIN, Steps = { { CLIFF_Z, 36 }, { 212, 58 }, { 254, 80 } } },
		{ To = LENGTH, Steps = EDGE_STEPS },
	},
}

-- Room the landmarks need: { from, to, |z| from, |z| to }. Loose scenery stays out.
local CLEAR: { [number]: { { number } } } = {
	[-1] = { { 110, 320, 100, 206 }, { 350, 520, 100, 206 }, { 580, 800, 100, 210 }, { 870, 1040, 100, 214 }, { 1200, 1390, 100, 206 } },
	[1] = { { 120, 270, 100, 208 }, { 320, 560, 100, 186 }, { 580, 790, 100, 208 }, { 850, 1150, 100, 400 }, { 1220, 1400, 100, 206 } },
}

-- Lavafalls from the cliff into the river: { offset, width }
local FALLS: { [number]: { { number } } } = {
	[-1] = { { 82, 12 }, { 194, 17 }, { 334, 13 }, { 436, 10 }, { 548, 15 }, { 634, 12 }, { 826, 12 }, { 954, 14 }, { 1104, 12 }, { 1184, 15 }, { 1292, 11 }, { 1410, 14 } },
	[1] = { { 96, 14 }, { 196, 14 }, { 300, 11 }, { 452, 12 }, { 566, 15 }, { 684, 24 }, { 790, 14 }, { 1000, 26 }, { 1186, 13 }, { 1310, 20 }, { 1416, 11 } },
}
-- Where the river spills over its rim onto the edge of the lane
local SPILLS: { [number]: { number } } = {
	[-1] = { 128, 292, 478, 648, 862, 1040, 1240, 1376 },
	[1] = { 148, 366, 520, 736, 910, 1090, 1270, 1430 },
}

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

local function glow(site: Site, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, turn: CFrame?): Part
	return block(site, w, h, d, x, y, z, color, turn, NEON)
end

-- Low at its front, tall at its back.
local function wedge(site: Site, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, turn: CFrame?): BasePart
	local p = Instance.new("WedgePart")
	p.Name = "Wedge"
	p.Size = Vector3.new(w, h, d)
	p.CFrame = site.At * CFrame.new(x, y + h / 2, z) * (turn or CFrame.identity)
	p.Color = color
	p.Material = SMOOTH
	p.MaterialVariant = Config.StudVariant
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Parent = site.Parent
	BiomeBuilder.breathe()
	return p
end

local function beam(site: Site, from: Vector3, to: Vector3, width: number, color: Color3, material: Enum.Material?): Part
	return brick(site.Parent, "Beam", Vector3.new(width, width, (to - from).Magnitude), site.At * CFrame.lookAt((from + to) / 2, to), color, material)
end

-- A smaller place inside another one.
local function sub(site: Site, x: number, y: number, z: number, turn: CFrame?): Site
	return { Parent = site.Parent, At = site.At * CFrame.new(x, y, z) * (turn or CFrame.identity) }
end

local function rad(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- A six-sided prism, `w` from flat side to flat side: three crossed blocks, a
-- hair different in height so that their tops don't flicker.
local function hex(site: Site, w: number, h: number, x: number, y: number, z: number, color: Color3, turn: CFrame?, material: Enum.Material?): { BasePart }
	local s = sub(site, x, y, z, turn)
	local parts: { BasePart } = {}
	for index = 0, 2 do
		table.insert(parts, block(s, w, h - index * 0.12, w * 0.577, 0, index * 0.04, 0, color, rad(0, index * 60, 0), material))
	end
	return parts
end

-- One basalt column with a lighter worn top
local function column(site: Site, w: number, h: number, x: number, y: number, z: number, tones: Tones, tone: number, turn: CFrame?)
	local s = sub(site, x, y, z, turn)
	for _, p in hex(s, w, h, 0, 0, 0, tones[tone]) do
		p.CastShadow = true
	end
	hex(s, w * 1.1, math.min(w * 0.28, 5), 0, h - 0.4, 0, tones[math.min(tone + 1, 3)], rad(0, 9, 0))
end

-- The same for smaller ones: a turned block and its top
local function stub(site: Site, w: number, h: number, x: number, y: number, z: number, tones: Tones, tone: number, turn: CFrame?)
	local s = sub(site, x, y, z, turn)
	block(s, w, h, w, 0, 0, 0, tones[tone]).CastShadow = w > 9
	block(s, w * 1.1, math.min(w * 0.24, 4), w * 1.1, 0, h - 0.4, 0, tones[math.min(tone + 1, 3)])
end

-- A chunky shard: body, two-sided point and a light edge.
local function shard(site: Site, w: number, h: number, x: number, y: number, z: number, tones: Tones, turn: CFrame?): { BasePart }
	local s = sub(site, x, y, z, turn)
	local body, tip = h * 0.64, h * 0.36
	local parts: { BasePart } = {
		big(s, w, body, w, 0, 0, 0, tones[2]),
		wedge(s, w, tip, w / 2, 0, body, -w / 4, tones[3]),
		wedge(s, w, tip, w / 2, 0, body, w / 4, tones[1], CFrame.Angles(0, math.pi, 0)),
	}
	if w >= 6 then -- too small to see on the others
		table.insert(parts, block(s, w * 1.22, h * 0.22, w * 1.22, 0, -h * 0.04, 0, tones[1]))
		table.insert(parts, block(s, w * 0.3, body * 0.84, w * 0.3, w * 0.42, body * 0.1, -w * 0.42, tones[3]))
	end
	return parts
end

-- MOVING THINGS ---------------------------------------------------------------
local function move(p: BasePart, motion: string, attributes: { [string]: any }?)
	p:SetAttribute("Motion", motion)
	for key, value in attributes or {} do
		p:SetAttribute(key, value)
	end
	CollectionService:AddTag(p, "VolcanoMover")
end

-- Welds parts to one invisible anchored root, so moving the root moves them all.
local function group(site: Site, at: CFrame, parts: { BasePart }, motion: string, attributes: { [string]: any }?)
	local place = site.At * at
	local folder = Instance.new("Folder") -- so that they stay together
	folder.Name = "Moving"
	folder.Parent = site.Parent
	local root = brick(folder, "Root", Vector3.one, place, WHITE, SMOOTH)
	root.Transparency = 1
	for _, p in parts do
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = root, p
		weld.C0 = place:ToObjectSpace(p.CFrame)
		weld.Parent = p
		p.Parent = folder
		p.Massless = true
		p.Anchored = false
	end
	move(root, motion, attributes)
end

-- LAVA ------------------------------------------------------------------------
-- Hot streaks that slide down a fall of height `h`. They repeat every `gap`, so
-- jumping back by one gap can't be seen; lip and pool hide the first and last.
local function streaks(site: Site, w: number, h: number, z: number, gap: number, speed: number, seed: number, always: boolean?)
	local parts: { BasePart } = {}
	for index = 0, math.ceil(h / gap) do
		local y = h - index * gap
		table.insert(parts, glow(site, w * 0.13, gap * 0.42, 0.8, w * 0.17, y - gap * 0.42, z, HOT))
		table.insert(parts, block(site, w * 0.2, gap * 0.34, 0.8, -w * 0.24, y - gap * 0.9, z, LAVA[3]))
	end
	group(site, CFrame.identity, parts, "Flow", { Way = Vector3.new(0, -1, 0), Gap = gap, Speed = speed, Seed = seed, Always = always })
end

-- A fall down a cliff whose face is at z = 0, from y = h to y = 0. `behind` is
-- how far the stream that feeds it reaches back over the ground above.
local function lavafall(site: Site, w: number, h: number, behind: number, seed: number)
	big(site, w, h + 1, 3, 0, 0, -8, LAVA[2])
	block(site, w * 1.24, h * 0.72, 2.6, 0, 0, -7.4, LAVA[1])
	block(site, w * 0.34, h, 3, w * 0.05, 0.4, -8.8, LAVA[3])
	-- The lip it runs over, thick enough to hide where the streaks begin
	block(site, w * 1.1, 6, 12, 0, h - 3.6, -4.4, LAVA[2])
	block(site, w * 0.5, 2, 12.6, w * 0.05, h + 0.8, -4.4, LAVA[3])
	if behind > 0 then
		block(site, w * 0.9, 1.4, behind, 0, h - 0.6, behind / 2, LAVA[2])
		block(site, w * 0.36, 0.6, behind, w * 0.05, h + 0.7, behind / 2, LAVA[3])
		for index, x in { -w * 0.62, w * 0.62 } do
			block(site, 6, 5, math.min(behind, 14), x, h - 1, 5, BASALT[index + 1], rad(0, if index == 1 then 8 else -10, 4))
		end
	end
	streaks(site, w, h - 0.5, -10.4, 20, 9, seed)
	-- Splash
	block(site, w * 0.8, 3, 5, 0, 0.2, -10.8, LAVA[3], rad(0, 14, 5))
	move(glow(site, w * 0.2, w * 0.2, w * 0.2, w * 0.3, 1, -12.6, HOT, rad(30, 40, 0)), "Bob", { Seed = seed, Speed = 3, Reach = 1.6 })
end

-- TERRAIN ---------------------------------------------------------------------
local function getSteps(side: number, offset: number): { Step }
	for _, stretch in STRETCHES[side] do
		if offset <= stretch.To then
			return stretch.Steps
		end
	end
	return EDGE_STEPS
end

local function getGround(side: number, offset: number, z: number): number
	local y = RIVER_Y
	for _, step in getSteps(side, offset) do
		if z >= step[1] then
			y = step[2]
		end
	end
	return y
end

local function buildTerrain(zone: Instance, side: number)
	local walls, terraces = persistent(zone, "Walls"), persistent(zone, "Terraces")
	local inward = Vector3.new(0, 0, -side)
	for _, x in { X0 + JOIN / 2, X1 - JOIN / 2 } do
		BiomeBuilder.buildCliff(walls, style, Vector3.new(x, LANE_Y, side * WALL_Z), inward, JOIN)
	end

	-- The bed of the river, its lava, and a rim nobody can climb
	local a, b = X0 + JOIN, X1 - JOIN
	local z0, z1 = zRange(side, WALL_Z + 0.5, OUTER_Z)
	solid(terraces, "Hill", Vector3.new(a, LANE_Y - 1, z0), Vector3.new(b, -0.5, z1), BASALT[1])
	z0, z1 = zRange(side, WALL_Z + 0.2, WALL_Z + 2)
	solid(terraces, "Hill", Vector3.new(a, LANE_Y - 1, z0), Vector3.new(b, 14, z1))
	z0, z1 = zRange(side, WALL_Z + 3, CLIFF_Z + 1)
	for index = 0, 14 do
		box(terraces, "Lava", Vector3.new(a + index * SEGMENT, -1, z0), Vector3.new(a + (index + 1) * SEGMENT, RIVER_Y, z1), if index % 2 == 0 then LAVA[2] else LAVA[2]:Lerp(LAVA[1], 0.18))
	end

	local from = 0
	for _, stretch in STRETCHES[side] do
		local edge = stretch.Steps == EDGE_STEPS
		local below = if edge then LANE_Y else 0
		for index, step in stretch.Steps do
			local near, top = step[1], step[2]
			local following = stretch.Steps[index + 1]
			local far = if following then following[1] else RIDGE_Z + 14
			z0, z1 = zRange(side, near + 0.5, OUTER_Z)
			solid(terraces, "Hill", Vector3.new(X0 + from + 0.5, LANE_Y - 1, z0), Vector3.new(X0 + stretch.To - 0.2, top - 0.5, z1), BASALT[1]).CastShadow = true

			local count = math.ceil((stretch.To - from) / 80)
			local rows = if far - near > 70 then 2 else 1
			local long, deep = (stretch.To - from) / count, (far - near) / rows
			for column_ = 1, count do
				for row = 1, rows do
					local even = (column_ + row + index) % 2 == 0
					local color = if edge then (if even then style.GroundA else style.GroundB) else BASALT[2]:Lerp(BURNT[2], if even then 0.1 else 0.45)
					z0, z1 = zRange(side, near + (row - 1) * deep, near + row * deep)
					local bottom = if (edge and index == 1) or row > 1 then top - 1 else below - 0.5
					local x = X0 + from + (column_ - 1) * long
					box(terraces, "Terrace", Vector3.new(x, bottom, z0), Vector3.new(x + long, top, z1), color)
				end
			end
			below = top
		end
		from = stretch.To
	end
end

-- Far peaks along the outer edge, one closed wall. Every fourth is a small
-- volcano of its own with a glowing top.
local function buildRidge(zone: Instance, side: number, rng: Random)
	local ridge = persistent(zone, "Ridge")
	local count = 19
	local wide = LENGTH / count
	for index = 1, count do
		local s: Site = { Parent = ridge, At = CFrame.new(X0 + (index - 0.5) * wide, LANE_Y, side * (RIDGE_Z + 27)) * CFrame.Angles(0, if side < 0 then math.pi else 0, 0) }
		local tone = if index % 2 == 0 then rgb(124, 70, 104) else rgb(142, 80, 108)
		local light = tone:Lerp(rgb(255, 170, 130), 0.22)
		local deep = rng:NextNumber(36, 46)
		if index % 4 == 2 then
			local high = rng:NextNumber(96, 112)
			block(s, wide + 3, high, deep, 0, 0, 0, tone)
			-- A cone in three steps
			block(s, wide * 0.94, 26, deep * 0.9, 0, high - 1, 0, light)
			block(s, wide * 0.7, 26, deep * 0.8, 0, high + 24, 0, tone)
			block(s, wide * 0.5, 22, deep * 0.7, 0, high + 49, 0, light)
			block(s, wide * 0.36, 5, deep * 0.74, 0, high + 69, 0, LAVA[2])
			block(s, 7, 62, 2, 6, high + 10, -deep * 0.46, LAVA[2], rad(12, 0, 5))
			for puff = 0, 2 do
				block(s, 24 + puff * 9, 18 + puff * 5, 22 + puff * 6, puff * 11, high + 84 + puff * 21, 2, SMOKE[2]:Lerp(rgb(255, 176, 140), 0.2 + puff * 0.12), rad(puff * 14, 20 + puff * 30, 10))
			end
		else
			local high = 100 + rng:NextNumber(0, 30)
			local peak = rng:NextNumber(24, 50)
			block(s, wide + 3, high, deep, 0, 0, 0, tone)
			wedge(s, deep, peak, wide * 0.5, -wide * 0.24, high - 0.3, 0, tone, CFrame.Angles(0, -math.pi / 2, 0))
			wedge(s, deep, peak, wide * 0.5, wide * 0.24, high - 0.3, 0, light, CFrame.Angles(0, math.pi / 2, 0))
		end
	end
end

-- Moves what was built in `made` to the chunks where each thing stands.
local function spread(made: Instance, chunkAt: Chunks)
	for _, item in made:GetChildren() do
		local mark = if item:IsA("BasePart") then item else item:FindFirstChild("Root") :: BasePart
		item.Parent = chunkAt(mark.CFrame.X)
	end
	made:Destroy()
end

-- LANDMARKS, LEFT -------------------------------------------------------------
-- `far` holds what the skyline needs, `near` the details; both stand at the same
-- place, in front of them is the lane.

-- A dragon's skull at the edge of the cliff; the river's lava runs out of its jaws.
local function dragonSkull(far: Site, near: Site)
	local s = sub(far, 0, 2, -20, rad(-7, 0, 0))
	big(s, 44, 26, 34, 0, 20, 10, BONE[2])
	big(s, 34, 15, 34, 0, 17, -15, BONE[2])
	block(s, 26, 10, 14, 0, 18, -34, BONE[3], rad(-10, 0, 0))
	block(s, 14, 7, 40, 0, 31, -9, BONE[3], rad(14, 0, 0))
	-- Brows, eyes, nostrils
	for _, way in { -1, 1 } do
		big(s, 17, 8, 22, way * 15, 35, -4, BONE[3], rad(-12, way * 14, way * -14))
		block(s, 12, 11, 8, way * 15.4, 24, -5, DARK, rad(0, way * 12, 0))
		glow(s, 5.4, 5.4, 3, way * 15.6, 26.5, -8.4, HOT, rad(0, way * 12, 45))
		block(s, 4, 4, 3, way * 6, 21, -41, DARK, rad(-10, 0, 45))
		-- Horns sweep back in three pieces
		beam(s, Vector3.new(way * 18, 42, 14), Vector3.new(way * 34, 60, 28), 12, BONE[2]).CastShadow = true
		beam(s, Vector3.new(way * 33, 58, 27), Vector3.new(way * 41, 80, 26), 8.6, BONE[3])
		beam(s, Vector3.new(way * 40.6, 78, 26), Vector3.new(way * 36, 96, 16), 5, BONE[3])
		block(s, 9, 13, 9, way * 25, 23, 18, BONE[1], rad(0, 0, way * 20))
		-- Jaw
		big(s, 8, 8, 52, way * 17, -2, -10, BONE[1], rad(-4, way * -9, 0))
		for index = 0, 3 do
			wedge(s, 5, 10 - index, 5, way * (16.6 - index * 1.8), 8.4, -8 - index * 8, BONE[3], rad(180, 0, 0))
			wedge(near, 4, 6.4, 4, way * (17.5 - index * 1.4), 4, -24 - index * 7, BONE[3])
		end
	end
	block(s, 30, 7, 9, 0, -3, -35, BONE[1])
	-- Its throat is full of lava
	block(s, 26, 11, 30, 0, 3, 0, LAVA[1])
	block(s, 20, 5, 42, 0, 1.5, -14, LAVA[2])
	glow(s, 9, 1, 40, 0, 6.2, -14, HOT)
	-- Neck and ribs lie along the plateau
	for index = 0, 8 do
		local x = 30 + index * 13.5
		local v = sub(far, x, 18 - index * 1.6 + math.sin(index) * 2, 26 + math.sin(index * 0.5) * 12, rad(0, index * 5, 4))
		big(v, 11, 12 - index * 0.5, 12, 0, 0, 0, BONE[index % 2 + 1])
		wedge(v, 6, 12, 9, 0, 11, 0, BONE[3], rad(0, 90, 0))
		if index >= 2 and index <= 6 then
			local tall = 40 - math.abs(index - 4) * 5
			for _, way in { -1, 1 } do
				beam(v, Vector3.new(0, 6, way * 4), Vector3.new(1, tall * 0.55, way * 25), 5, BONE[2])
				beam(v, Vector3.new(1, tall * 0.5, way * 24.6), Vector3.new(3, -4, way * 30), 4.4, BONE[1])
			end
		end
	end
	-- A claw that never let go of the rock
	for index = -1, 1 do
		beam(near, Vector3.new(-46 + index * 9, 5, -8), Vector3.new(-48 + index * 11, 9, -26), 6, BONE[2])
		beam(near, Vector3.new(-48 + index * 11, 9, -25), Vector3.new(-49 + index * 12, -4, -36), 4.4, BONE[3])
	end
	block(near, 30, 9, 14, -46, 0, -2, BONE[1], rad(6, 0, 0))
end

-- Leaning shards of black glass in a ring, with a burning heart
local function obsidianCrown(far: Site, near: Site)
	hex(far, 96, 9, 0, -0.5, 6, BASALT[1])
	hex(far, 82, 6, 0, 8, 6, BASALT[2], rad(0, 14, 0))
	hex(far, 46, 3, 0, 12.6, 6, LAVA[2], rad(0, 30, 0))
	hex(near, 24, 1.4, 0, 15.2, 6, LAVA[3])
	for index = 0, 8 do
		local angle = index * 40
		local tall = 62 + (index * 37 % 5) * 11 + (if math.abs(angle - 180) < 70 then 26 else 0)
		if index < 2 or index == 8 then
			tall *= 0.45 -- low in front, so that you see into the ring
		end
		local s = sub(far, 0, 9, 6, rad(0, angle, 0))
		shard(s, 14 + index % 3 * 2.4, tall, 0, 0, -31, GLASS, rad(-15, 38, 0))
		glow(sub(near, 0, 9, 6, rad(0, angle + 20, 0)), 2.2, 16, 2.2, 0, 0, -31, FIRE, rad(-12, 45, 0))
	end
	-- The great one in the middle floats
	local parts = shard(far, 17, 66, 0, 40, 6, GLASS)
	table.insert(parts, wedge(far, 17, 22, 8.5, 0, 18, 1.75, GLASS[1], rad(0, 180, 180)))
	table.insert(parts, wedge(far, 17, 22, 8.5, 0, 18, 10.25, GLASS[2], rad(0, 0, 180)))
	table.insert(parts, glow(far, 3, 38, 18, 0, 44, 6, FIRE))
	group(far, CFrame.new(0, 40, 6), parts, "Turn", { Speed = 0.35, Always = true })
	for index = 0, 3 do
		local x, y, z = math.cos(index * 1.6) * 52, 78 + index * 9, 6 + math.sin(index * 1.6) * 34
		group(near, CFrame.new(x, y, z), shard(near, 5, 13, x, y, z, GLASS, rad(20, 30, 16)), "Bob", { Seed = index * 1.7, Speed = 0.9, Reach = 4 })
	end
end

-- The giants' forge: a hammer that still falls on the anvil by itself
local function forge(far: Site, near: Site)
	big(far, 176, 8, 84, 0, -0.5, 6, STONE[1])
	block(far, 180, 2.4, 88, 0, 5.4, 6, STONE[2])
	for index = 0, 6 do
		block(near, 22, 2.6, 5, -72 + index * 24, 7.4, -36, if index % 2 == 0 then STONE[3] else STONE[2])
	end
	-- Anvil with a glowing blade on it
	local a = sub(far, -30, 7, -10)
	big(a, 40, 8, 28, 0, 0, 0, BASALT[1])
	big(a, 25, 12, 18, 0, 7, 0, BASALT[2])
	big(a, 52, 12, 26, 0, 18, 0, BASALT[2])
	block(a, 54, 3, 28, 0, 29, 0, BASALT[3])
	wedge(a, 18, 11, 26, -38, 18, 0, BASALT[3], rad(180, 90, 0))
	glow(a, 46, 2.4, 6, 4, 32, 0, FIRE)
	block(a, 5, 4, 17, -20, 31.6, 0, BRASS[2])
	-- Two pillars and a beam carry the hammer
	for _, way in { -1, 1 } do
		local x = -30 + way * 42
		big(far, 20, 12, 22, x, 7, 6, STONE[1])
		big(far, 14, 84, 15, x, 18, 6, STONE[2])
		block(far, 18, 6, 19, x, 46, 6, BRASS[2])
		big(far, 21, 11, 22, x, 100, 6, STONE[3])
		glow(near, 5, 14, 1, x, 60, -2, FIRE)
	end
	big(far, 118, 11, 14, -30, 108, 6, STONE[2])
	block(far, 40, 14, 18, -30, 110, 6, BRASS[1])
	local h = sub(far, -30, 0, -8)
	group(h, CFrame.identity, {
		big(h, 44, 20, 22, 0, 41, 0, BASALT[2]), big(h, 10, 24, 26, -20, 39, 0, BRASS[2]), big(h, 10, 24, 26, 20, 39, 0, BRASS[2]),
		block(h, 9, 46, 9, 0, 60, 0, rgb(150, 74, 60)), block(h, 12, 5, 12, 0, 66, 0, BRASS[1]), glow(h, 14, 5, 23, 0, 49, 0, FIRE),
	}, "Hammer", { Reach = 26, Always = true })
	-- Furnace with a burning mouth and two chimneys
	local f = sub(far, 56, 7, 12)
	big(f, 62, 44, 46, 0, 0, 0, STONE[1])
	big(f, 52, 16, 38, 0, 43, 0, STONE[2])
	block(f, 66, 5, 50, 0, 40, 0, STONE[3])
	block(f, 34, 27, 4, 0, 2, -23, DARK)
	block(f, 28, 19, 4, 0, 2, -24, LAVA[2])
	glow(f, 14, 12, 4, 0, 2, -24.8, HOT)
	block(f, 42, 7, 6, 0, 27, -24, STONE[3])
	for _, way in { -1, 1 } do
		block(f, 6, 28, 6, way * 19, 0, -24, STONE[3])
		big(f, 15, 46, 15, way * 15, 56, 6, STONE[1])
		block(f, 19, 6, 19, way * 15, 98, 6, BRASS[1])
		block(f, 10, 3, 10, way * 15, 103, 6, LAVA[2])
	end
	for index = 0, 2 do
		block(near, 16 + index * 5, 12 + index * 3, 16 + index * 4, 41 + index * 6, 118 + index * 17, 18, SMOKE[index + 1], rad(index * 12, 24 + index * 26, 8))
		block(near, 14 + index * 5, 11 + index * 3, 14 + index * 4, 72 + index * 7, 121 + index * 15, 20, SMOKE[3 - index], rad(8, 10 + index * 30, -8))
	end
	-- Channel from the furnace over the edge, swords and ingots
	block(far, 11, 2, 40, 56, 7.6, -30, LAVA[2])
	glow(near, 3, 0.6, 38, 56, 9.5, -31, HOT)
	for index = 0, 2 do
		local s = sub(near, -92 + index * 11, 6, -24 + index * 9, rad(0, index * 20, -8 + index * 9))
		block(s, 6, 30, 2.4, 0, 0, 0, SMOKE[3])
		block(s, 17, 3.4, 4, 0, 29, 0, BRASS[2])
		block(s, 3.4, 11, 3.4, 0, 32, 0, BURNT[1])
		block(near, 15, 5, 8, 16 + index % 2 * 4, 7.6 + index * 5, -26, if index == 1 then BRASS[3] else BRASS[2], rad(0, index * 12, 0))
	end
end

-- Pools of lava in steps, each spilling into the next, under a broken arch
local function lavaPools(far: Site, near: Site)
	local pools = { { 0, 0, -14, 58 }, { -40, 13, 14, 52 }, { 34, 25, 26, 50 }, { -8, 40, 48, 54 } }
	for index, item in pools do
		local x, y, z, w = item[1], item[2], item[3], item[4]
		hex(far, w, y + 10, x, -1, z, BASALT[1], rad(0, index * 11, 0))
		hex(far, w * 1.05, 4, x, y + 6, z, BURNT[2], rad(0, index * 11, 0))
		hex(far, w * 0.86, 3, x, y + 7.8, z, LAVA[2], rad(0, index * 11, 0))
		hex(near, w * 0.5, 1.2, x + 3, y + 10.2, z, LAVA[3], rad(0, index * 17, 0))
		for order = 0, 4 do -- crust stones on the brim
			local angle = order * 1.26 + index
			block(near, 9, 7, 7, x + math.cos(angle) * w * 0.5, y + 6, z + math.sin(angle) * w * 0.5, BASALT[order % 2 + 2], rad(0, order * 40, 8))
		end
		if index > 1 then
			local fall = sub(far, x + (if index == 3 then -10 else 6), 0, z - w * 0.5 - 2, rad(0, if index == 2 then -28 else 14, 0))
			block(fall, 15, y + 9.4, 4, 0, 1, 0, LAVA[2])
			block(fall, 6, y + 9.8, 4, 1, 1, -0.8, LAVA[3])
		end
		move(block(near, 9, 9, 9, x - w * 0.18, y + 3, z - 4, LAVA[3], rad(35, 45, 0)), "Bubble", { Seed = index * 0.31, Period = 3.4 + index * 0.5, Reach = 6 })
		move(glow(near, 3.4, 3.4, 3.4, x + w * 0.14, y + 4, z + 3, HOT, rad(35, 45, 0)), "Spurt", { Seed = index * 0.43, Period = 5, Reach = 26 })
	end
	-- The arch: two feet, a span with a gap where it broke
	for _, way in { -1, 1 } do
		big(far, 30, 46, 34, way * 88, -1, 34, BASALT[1], rad(0, way * 8, way * 4))
		big(far, 25, 32, 28, way * 83, 42, 34, BASALT[2], rad(0, way * -6, way * 14))
		big(far, 24, 40, 25, way * 70, 64, 34, BASALT[2], rad(0, 0, way * 42))
		block(far, 27, 8, 31, way * 86, 40, 34, BASALT[3], rad(0, way * 5, way * 6))
	end
	big(far, 46, 21, 23, -37, 86, 34, BASALT[3], rad(0, 0, 10))
	big(far, 24, 19, 21, 42, 88, 34, BASALT[3], rad(0, 0, -14))
	for index = 0, 2 do
		move(big(far, 13 - index * 2, 11 - index, 13, 4 + index * 9, 83 + index * 8, 34 - index * 5, BASALT[3 - index], rad(20, index * 40, 15)), "Bob", { Seed = index * 2, Speed = 0.7, Reach = 3, Always = true })
	end
end

-- A dragon's egg as high as a house
local function dragonEgg(s: Site, w: number, x: number, z: number, lean: number, tones: Tones)
	local e = sub(s, x, 0, z, rad(0, 0, lean))
	local y = 0
	for index, row in { { 0.78, 0.26 }, { 1, 0.34 }, { 0.94, 0.28 }, { 0.72, 0.24 }, { 0.42, 0.16 } } do
		for _, p in hex(e, w * row[1], w * row[2] + 0.6, 0, y, 0, tones[if index < 2 then 1 elseif index < 4 then 2 else 3], rad(0, index * 13, 0)) do
			p.CastShadow = true
		end
		y += w * row[2]
	end
	for index = -1, 1 do
		glow(e, w * 0.2, w * 0.2, 1.4, index * w * 0.26, w * (0.44 + (index + 1) % 2 * 0.24), -w * 0.5, HOT, rad(0, index * -24, 45))
	end
end

local function dragonNest(far: Site, near: Site)
	-- A crag of columns, higher toward the back
	for index = 0, 13 do
		local ringed = index < 8
		local angle = index * (if ringed then 0.785 else 1.05)
		local r = if ringed then 42 else 22
		local z = math.sin(angle) * r
		stub(far, 23, 34 + index * 5 % 13 + z * 0.35, math.cos(angle) * r, -1, 8 + z, BASALT, index % 2 + 1, rad(0, index * 17, math.cos(angle) * -4))
	end
	hex(far, 62, 10, 0, 40, 8, BASALT[2])
	-- Branches woven into a bowl
	for index = 0, 15 do
		local s = sub(if index % 2 == 0 then far else near, 0, 51, 8, rad(0, index * 22.5, 0))
		beam(s, Vector3.new(-16, -3 + index % 3 * 3, -36), Vector3.new(17, 2 + index % 2 * 5, -38), 6.6, if index % 3 == 0 then BURNT[3] else BURNT[index % 2 + 1])
		if index % 4 == 1 then
			beam(s, Vector3.new(0, 2, -36), Vector3.new(6, 19, -47), 3.8, CHAR)
		end
	end
	hex(far, 64, 4, 0, 50, 8, LAVA[1])
	local top = sub(far, 0, 53, 8)
	dragonEgg(top, 35, -19, -4, 9, { LAVA[1], rgb(255, 74, 40), LAVA[3] })
	dragonEgg(top, 40, 17, 4, -8, GLASS)
	dragonEgg(top, 32, -3, 22, 0, { BRASS[1], BRASS[2], BRASS[3] })
	-- Bits of an old shell and bones of a feast
	for index = 0, 3 do
		wedge(near, 9, 12 - index, 3, -40 + index * 24, 0, -34, if index % 2 == 0 then rgb(255, 120, 70) else LAVA[3], rad(-14, index * 34, index * 16))
		block(near, 14, 4, 4, -28 + index * 21, 0, -39, BONE[2], rad(0, 30 - index * 25, 6))
	end
end

-- LANDMARKS, RIGHT ------------------------------------------------------------
-- A tower of giant columns with lava running down its front
local function basaltTower(far: Site, near: Site, rng: Random)
	for order, row in { { 12, 48, 24, 40 }, { 9, 32, 21, 86 }, { 5, 13, 19, 128 } } do
		for index = 1, row[1] do
			local angle = index / row[1] * 360 + order * 10
			local s = sub(far, 0, -1, 6, rad(0, angle, 0))
			-- Lower toward the lane
			local h = row[4] + rng:NextNumber(-9, 9) - math.cos(math.rad(angle)) * 13
			local build = if order == 1 then stub else column
			build(s, row[3] * (if order == 1 then 0.9 else 1), h, 0, 0, -row[2], if order == 2 then BURNT else BASALT, if order == 3 then 2 else index % 2 + 1, rad(4 - order, rng:NextNumber(20, 60), 0))
		end
	end
	-- Three falls, one below the other
	local fall = sub(far, 0, 0, 6)
	block(fall, 14, 3, 30, 0, 124, -10, LAVA[2])
	block(fall, 12, 50, 5, 0, 76, -25, LAVA[2])
	block(fall, 5, 50, 5, 1, 76, -25.8, LAVA[3])
	block(fall, 19, 8, 22, 0, 72, -34, LAVA[2])
	block(fall, 15, 46, 5, 0, 30, -45.6, LAVA[2])
	block(fall, 6, 46, 5, 1, 30, -46.4, LAVA[3])
	block(fall, 23, 8, 20, 0, 27, -53, LAVA[2])
	block(fall, 18, 30, 5, 0, 0, -62, LAVA[2])
	block(fall, 7, 30, 5, 1, 0, -62.8, LAVA[3])
	streaks(sub(near, 0, 78, 6), 12, 44, -28.8, 11, 8, 0.4)
	streaks(sub(near, 0, 33, 6), 15, 40, -49.4, 11, 8, 0.8)
	-- Broken pieces around it
	for index = 0, 5 do
		local x = -78 + index * 31
		if math.abs(x) > 16 then
			stub(near, 13, 17 + index * 7 % 11, x, -2, -28 - index % 2 * 8, BASALT, index % 2 + 1, rad(index * 9 - 20, index * 20, 14 - index * 6))
		end
	end
end

-- Arches that once carried lava to a city; the last one is broken
local function aqueduct(far: Site, near: Site)
	local TOP = 62
	for index = 0, 4 do
		local x = -96 + index * 46
		big(far, 24, 10, 28, x, -0.5, 0, STONE[1])
		big(far, 16, 40, 20, x, 9, 0, STONE[2])
		block(far, 21, 5, 25, x, 46, 0, STONE[3])
		block(near, 6, 24, 1.4, x, 17, -10.6, STONE[1])
		glow(near, 4, 4, 1, x, 32, -11.2, FIRE, rad(0, 0, 45))
		if index < 4 then
			-- Two leaning stones and a keystone make an arch
			big(far, 9, 21, 17, x + 11, 43, 0, STONE[1], rad(0, 0, -38))
			big(far, 9, 21, 17, x + 35, 43, 0, STONE[2], rad(0, 0, 38))
			block(far, 12, 14, 22, x + 23, 51, 0, STONE[3])
			big(far, 46.4, 9, 21, x + 23, TOP, 0, if index % 2 == 0 then STONE[2] else STONE[1])
			for _, way in { -1, 1 } do
				block(far, 47, 9, 4, x + 23, TOP + 6 + (way + 1) * 0.1, way * 10, STONE[3])
				block(near, 6, 5, 5.4, x + 10, TOP + 14, way * 10, STONE[2])
				block(near, 6, 5, 5.4, x + 36, TOP + 14, way * 10, STONE[2])
			end
		end
	end
	block(far, 192, 4, 15, -8, TOP + 8, 0, LAVA[2])
	block(far, 192, 1, 5, -8, TOP + 11.8, 1, LAVA[3])
	-- It pours out of the broken end into a pool
	local x = 92
	big(far, 20, 9, 20, x + 1, TOP - 1, 0, STONE[1], rad(0, 6, -9))
	block(far, 8, 6, 14, x + 11, TOP + 5, 0, LAVA[2])
	block(far, 5, TOP + 7, 13, x + 14, 2, 0, LAVA[2])
	block(far, 5.6, TOP + 6, 5, x + 14, 2, 1, LAVA[3])
	streaks(sub(near, x + 14, 2, 0, rad(0, -90, 0)), 13, TOP + 3, -3.4, 13, 11, 0)
	streaks(sub(near, x + 14, 2, 0), 5, TOP + 3, -7, 13, 11, 0)
	hex(far, 50, 6, x + 14, -0.5, 0, BASALT[1])
	hex(far, 43, 5, x + 14, 1.4, 0, LAVA[2])
	hex(near, 22, 1, x + 14, 6, 0, LAVA[3])
	-- The piece that fell
	big(near, 32, 11, 21, 66, -2, -32, STONE[2], rad(8, 34, 12))
	block(near, 12, 13, 14, 38, -1, -34, STONE[3], rad(0, 20, -9))
	block(near, 9, 8, 10, -48, -0.5, -30, STONE[1], rad(0, 40, 7))
	block(near, 13, 10, 12, -76, -0.5, -29, STONE[3], rad(0, 12, -7))
	-- Gate houses at the head of it
	big(far, 32, 30, 32, -118, TOP - 14, 0, STONE[1])
	big(far, 26, TOP, 26, -118, -1, 0, STONE[2])
	block(far, 36, 6, 36, -118, TOP + 15, 0, STONE[3])
	wedge(far, 32, 17, 16, -118, TOP + 20.6, -8, BURNT[3])
	wedge(far, 32, 17, 16, -118, TOP + 20.6, 8, BURNT[2], rad(0, 180, 0))
	block(near, 15, 15, 1.4, -118, TOP - 9, -16.4, DARK)
	glow(near, 9, 9, 1.4, -118, TOP - 6, -16.9, FIRE)
end

-- The last tree: burnt black, but its crown still glows
local function emberTree(far: Site, near: Site, rng: Random)
	local bark, pale = rgb(62, 38, 60), rgb(98, 62, 82)
	for index = 0, 6 do
		local s = sub(far, 0, 0, 0, rad(0, index * 51 + 12, 0))
		beam(s, Vector3.new(0, 16, -8), Vector3.new(2, 3, -30), 12, if index % 2 == 0 then bark else pale).CastShadow = true
		beam(s, Vector3.new(2, 4, -28), Vector3.new(-3, -3, -47), 7.6, bark)
	end
	big(far, 32, 36, 30, 0, -1, 0, bark, rad(0, 15, 3))
	big(far, 25, 36, 24, 3, 30, 1, pale, rad(0, 40, 7))
	big(far, 20, 32, 20, 0, 60, 1, bark, rad(0, 20, -9))
	glow(far, 5, 26, 2, -3, 10, -16.4, FIRE, rad(0, 0, 9))
	glow(far, 3.6, 20, 2, 5, 33, -13.4, FIRE, rad(0, 0, -10))
	block(far, 15, 19, 4, -1, 4, -15.4, DARK, rad(0, 0, 9))
	-- Boughs, each with a cloud of embers at its end
	for index, item in { { -46, 84, -10, 1 }, { 44, 78, -14, 0.95 }, { -26, 112, 12, 1.15 }, { 26, 116, 4, 1.2 }, { 0, 100, -30, 0.85 }, { -62, 58, 14, 0.7 }, { 64, 104, 18, 0.8 }, { 2, 134, 12, 0.95 } } do
		local to = Vector3.new(item[1], item[2], item[3])
		local from = Vector3.new(item[1] * 0.08, math.min(48 + index * 6, 86), 0)
		local knee = from:Lerp(to, 0.55) - Vector3.new(0, 9, 0)
		beam(far, from, knee, 9.6 * item[4], bark)
		beam(far, knee - (knee - from).Unit * 2, to, 7 * item[4], pale)
		local c = sub(far, to.X, to.Y, to.Z, rad(0, rng:NextNumber(0, 60), 0))
		local k = item[4]
		big(c, 40 * k, 13 * k, 34 * k, 0, -7 * k, 0, LAVA[1])
		big(c, 32 * k, 14 * k, 36 * k, 2 * k, 2 * k, 0, LAVA[2], rad(0, 24, 5))
		block(c, 21 * k, 11 * k, 22 * k, -2 * k, 13 * k, 0, LAVA[3], rad(0, 12, -6))
		block(c, 17 * k, 11 * k, 17 * k, 17 * k, -11 * k, -10 * k, LAVA[2], rad(0, 34, 0))
		if index < 6 then
			move(glow(near, 3, 3, 3, to.X + 8, to.Y - 12, to.Z - 12, HOT, rad(30, 40, 10)), "Fall", { Seed = index * 0.37, Speed = 0.12, Reach = to.Y - 14 })
		end
	end
end

-- A giant of cut stone who holds up a bowl of lava
local function guardian(far: Site, near: Site)
	big(far, 116, 9, 74, 0, -0.5, 6, STONE[1])
	block(far, 104, 6, 64, 0, 8, 6, STONE[2])
	-- Legs crossed in front, body in steps
	for _, way in { -1, 1 } do
		big(far, 46, 21, 27, way * 26, 13, -8, STONE[1], rad(0, way * 16, 0))
		big(far, 25, 13, 22, way * 11, 12, -24, STONE[2], rad(0, way * -14, 0))
		-- Arms reach down and forward to the bowl
		big(far, 27, 26, 30, way * 38, 64, 14, STONE[3], rad(0, 0, way * -8))
		block(far, 21, 31, 23, way * 43, 38, 8, STONE[1], rad(-22, 0, way * 5))
		beam(far, Vector3.new(way * 42, 42, 0), Vector3.new(way * 25, 48, -26), 18, STONE[2]).CastShadow = true
		block(far, 13, 15, 16, way * 23, 41, -30, STONE[3], rad(0, way * 24, 0))
		block(near, 29, 5, 32, way * 38, 74, 14, BRASS[2], rad(0, 0, way * -8))
		-- Face
		glow(near, 9, 4.6, 2, way * 9, 106, -8.6, HOT, rad(0, 0, way * 10))
		block(near, 15, 5, 6, way * 9.6, 111, -7.8, STONE[3], rad(0, 0, way * 13))
		-- Horn-like columns on the head
		column(far, 9, 26, way * 13, 123, 12, BASALT, 2, rad(0, 0, way * -10))
		column(far, 8, 18, way * 22, 114, 14, BASALT, 1, rad(0, 0, way * -26))
		-- Fires on either side
		big(near, 13, 25, 13, way * 72, -1, -22, STONE[2])
		block(near, 18, 5, 18, way * 72, 23, -22, BRASS[1])
		block(near, 12, 4, 12, way * 72, 27, -22, LAVA[2])
		group(near, CFrame.new(way * 72, 29, -22), {
			block(near, 8, 11, 8, way * 72, 29, -22, LAVA[2], rad(0, 45, 0)), glow(near, 4.6, 15, 4.6, way * 72, 29, -22, HOT, rad(0, 20, 0)),
		}, "Flame", { Seed = way * 1.3 })
	end
	big(far, 60, 36, 40, 0, 30, 14, STONE[2])
	big(far, 70, 26, 44, 0, 62, 14, STONE[1])
	block(far, 34, 24, 6, 0, 40, -7, STONE[3])
	glow(near, 11, 11, 3, 0, 62, -10, FIRE, rad(0, 0, 45))
	block(near, 18, 18, 2, 0, 58.5, -8.8, BRASS[2], rad(0, 0, 45))
	big(far, 40, 38, 34, 0, 87, 10, STONE[2])
	block(far, 24, 11, 10, 0, 88, -8, STONE[3])
	block(near, 15, 3, 3, 0, 93, -13.2, STONE[1])
	block(near, 7, 12, 8, 0, 99, -8.6, STONE[3], rad(8, 0, 0))
	block(far, 44, 7, 38, 0, 120, 10, BRASS[2])
	column(far, 13, 32, 0, 126, 12, BASALT, 2)
	-- The bowl runs over and feeds the fall at the cliff
	hex(far, 38, 7, 0, 47, -34, BRASS[1])
	hex(far, 48, 6, 0, 53, -34, BRASS[2])
	hex(far, 41, 3, 0, 56.6, -34, LAVA[2])
	hex(near, 20, 1.2, 0, 59.2, -34, LAVA[3])
	block(far, 14, 56, 4, 0, 2, -59.4, LAVA[2])
	block(far, 14.4, 5, 14, 0, 55, -55, LAVA[2])
	block(far, 5, 55, 4, 1, 3, -60, LAVA[3])
	block(far, 20, 2.4, 34, 0, 0, -56, LAVA[2])
	streaks(sub(near, 0, 2, 0), 14, 52, -62.4, 13, 10, 0.3)
	move(glow(near, 4, 4, 4, 5, 52, -34, HOT, rad(35, 45, 0)), "Spurt", { Seed = 0.5, Period = 4, Reach = 24 })
end

-- THE VOLCANO -----------------------------------------------------------------
-- { radius, height } of each ledge, from the foot up: steeper toward the top
local CONE = { { 131, 0 }, { 106, 40 }, { 84, 88 }, { 64, 142 }, { 47, 202 }, { 37, 256 } }
local FACES = { 16, 14, 12, 11, 10 }

local function volcano(far: Site, rng: Random)
	local function getTier(index: number): (number, number, number, number, number)
		local low, high = CONE[index], CONE[index + 1]
		local rise, run = high[2] - low[2], low[1] - high[1]
		-- middle radius, foot, rise, length of the slope, lean in degrees
		return (low[1] + high[1]) / 2, low[2], rise, math.sqrt(rise * rise + run * run), math.deg(math.atan2(run, rise))
	end
	for tier, count in FACES do
		local r, foot, rise, long, lean = getTier(tier)
		local tones = if tier >= 4 then BURNT else BASALT
		for index = 1, count do
			local s = sub(far, 0, foot, 0, rad(0, (index + tier % 2 * 0.5) / count * 360, 0))
			local wide = 2 * CONE[tier][1] * math.tan(math.pi / count) * 1.03
			local proud = if index % 2 == 0 then 2.6 else -1.4
			local color = tones[index % 2 + 1]:Lerp(BURNT[2], tier * 0.1)
			big(s, wide, long * 1.05, 24, 0, rise / 2 - long * 0.525, 9.5 - r - proud, color, rad(lean, 0, 0))
			-- Chunks on the ledge, a rib down some faces
			if index % 2 == 1 then
				block(s, wide * rng:NextNumber(0.5, 0.8), 11, 16, rng:NextNumber(-5, 5), rise - 6, 1 - CONE[tier + 1][1], tones[3]:Lerp(BASALT[2], 0.25), rad(rng:NextNumber(-6, 10), rng:NextNumber(-12, 12), rng:NextNumber(-7, 7)))
			elseif tier < 4 then
				block(s, wide * 0.3, long * 0.7, 10, rng:NextNumber(-6, 6), rise * 0.42 - long * 0.35, -r - 3, tones[1], rad(lean, 0, rng:NextNumber(-7, 7)))
			end
		end
	end
	-- Lava in steps: a slab down each slope and a pool on each ledge
	for index, stream in { { 2, 1, 22 }, { 52, 2, 15 }, { -40, 2, 15 }, { 96, 3, 13 }, { -88, 3, 13 } } do
		for tier = stream[2], #FACES do
			local r, foot, rise, long, lean = getTier(tier)
			local wide = stream[3] * (1.12 - tier * 0.11)
			local s = sub(far, 0, foot, 0, rad(0, stream[1] + math.sin(tier * 2.1) * 4, 0))
			block(s, wide, long * 1.04, 7, 0, rise / 2 - long * 0.52, -r - 6.4, LAVA[2], rad(lean, 0, 0))
			block(s, wide * 0.36, long * 1.02, 7, wide * 0.05, rise / 2 - long * 0.51, -r - 7.4, LAVA[3], rad(lean, 0, 0))
			block(s, wide * 1.5, 11, 17, 0, -5, -CONE[tier][1] - 5, LAVA[2], rad(0, index * 9, 0))
			block(s, wide * 0.8, 3, 13, 0, 5, -CONE[tier][1] - 6, LAVA[3], rad(0, 10 - index * 9, 0))
			if index == 1 or (index == 2 and tier > 2) then
				local slope = sub(s, 0, rise / 2, -r - 11.6, rad(lean, 0, 0))
				streaks(sub(slope, 0, -long / 2, 0), wide, long, 0, long / 3, 8, index * 0.3, true)
			end
		end
	end
	-- The crater: broken teeth, open toward the lane, and the lava in it
	local rim = CONE[#CONE]
	for index = 1, 11 do
		local s = sub(far, 0, rim[2], 0, rad(0, 18 + index * 27, 0))
		local h = rng:NextNumber(15, 30)
		big(s, 23, h, 15, 0, -5, -rim[1] + 2, BURNT[index % 2 + 1], rad(-7, 0, rng:NextNumber(-8, 8)))
		block(s, 17, 5, 12, 0, h - 7, -rim[1] + 1, BURNT[3], rad(-7, 12, 0))
	end
	hex(far, 66, 8, 0, rim[2] - 6, 0, LAVA[2])
	for _, p in hex(far, 44, 3, 0, rim[2] + 1, 0, LAVA[3]) do
		CollectionService:AddTag(p, "VolcanoGlow")
	end

	-- What it throws. Every rock waits inside the crater; VolcanoLife knows when.
	local mouth = CFrame.new(0, rim[2] - 18, 0)
	for index = 0, 13 do
		local size = rng:NextNumber(12, 19)
		local s = sub(far, 0, rim[2] - 18, 0)
		local angle, out = index * 2.4, 13 + index * 5 % 14
		group(far, mouth, {
			big(s, size, size * 0.9, size, 0, -size / 2, 0, BURNT[1], rad(20, 15, 10)), block(s, size * 0.84, size * 1.24, size * 0.84, 0, -size * 0.62, 0, LAVA[2], rad(-25, 40, 35)),
			glow(s, size * 1.16, size * 0.44, size * 0.56, 0, -size * 0.2, 0, FIRE, rad(10, -35, -30)),
		}, "Bomb", { Delay = 0.4 + index * 0.42, Velocity = Vector3.new(math.cos(angle) * out, 80 + index * 11 % 34, math.sin(angle) * out), Seed = index, Always = true })
	end
	for index = 0, 3 do
		move(glow(far, 6, 6, 6, index * 9 - 13, rim[2] - 12, -4 + index % 2 * 10, HOT, rad(35, 45, 0)), "Spurt", { Seed = index * 0.27, Period = 2.6, Reach = 46, Always = true })
	end
	-- A fountain that rises only during an eruption
	local jet = sub(far, 0, rim[2] - 62, 0)
	group(far, CFrame.new(0, rim[2] - 62, 0), {
		block(jet, 25, 54, 25, 0, 0, 0, LAVA[1]), block(jet, 18, 66, 18, 0, 0, 0, LAVA[2], rad(0, 30, 0)), glow(jet, 10, 78, 10, 0, 0, 0, HOT, rad(0, 10, 0)),
		block(jet, 13, 20, 13, 12, 42, 5, LAVA[2], rad(20, 0, -24)), block(jet, 13, 22, 13, -12, 40, -4, LAVA[3], rad(-14, 0, 24)),
	}, "Jet", { Reach = 74, Always = true })
	-- Smoke: puffs that always rise, and bigger ones for an eruption
	for index = 0, 15 do
		local always = index < 10
		local size = if always then 36 + index % 3 * 9 else 58 + index % 3 * 12
		local s = sub(far, 0, rim[2] - 40, 0)
		local tone = index % 3 + 1
		local parts = {
			big(s, size, size * 0.72, size * 0.9, 0, -size * 0.36, 0, SMOKE[tone], rad(8, 0, 6)),
			block(s, size * 0.7, size * 0.6, size * 0.7, size * 0.32, -size * 0.1, size * 0.1, SMOKE[tone % 3 + 1], rad(20, 35, 0)),
			block(s, size * 0.62, size * 0.5, size * 0.66, -size * 0.34, -size * 0.36, -size * 0.12, SMOKE[tone]:Lerp(LAVA[2], if always then 0.12 else 0.4), rad(-10, 50, 14)),
		}
		local data = { Seed = if always then index / 10 else index * 0.7, Delay = if always then -1 else 0.3 + (index - 10) * 1.1, Always = true }
		for _, p in parts do -- they fade at the top
			p:SetAttribute("Seed", data.Seed)
			p:SetAttribute("Delay", data.Delay)
			CollectionService:AddTag(p, "VolcanoSmoke")
		end
		group(far, CFrame.new(0, rim[2] - 40, 0), parts, "Puff", data)
	end
end

-- GATEWAY AND SKY -------------------------------------------------------------
-- Two towers of columns with horns that bend over the lane. All of a horn that
-- is over the lane stays above the egg's space; the biome's name hangs between.
local function buildGateway(zone: Instance)
	local gate = persistent(zone, "Gateway")
	for _, side in { -1, 1 } do
		local s: Site = { Parent = gate, At = CFrame.new(X0 + 26, LANE_Y, side * 82) * CFrame.Angles(0, if side < 0 then math.pi else 0, 0) }
		for index, item in { { 0, 0, 96, 17 }, { -15, 3, 74, 16 }, { 15, 4, 70, 16 }, { -9, -10, 48, 13 }, { 9, -10, 56, 13 }, { 0, 16, 84, 17 }, { 23, -6, 34, 12 }, { -23, -6, 40, 12 } } do
			column(s, item[4], item[3], item[1], -0.5, item[2], BASALT, index % 2 + 1, rad(0, index * 11, 0))
		end
		-- Lava runs between the columns into a bowl
		block(s, 7, 88, 3, 0, 2, -8.6, LAVA[2])
		glow(s, 2.4, 86, 3, 0.4, 2, -9.2, HOT)
		block(s, 20, 4, 9, 0, -0.4, -13, BASALT[3])
		block(s, 15, 3, 7, 0, 1.6, -13, LAVA[2])
		-- The horn, thinner toward its tip
		local points = { Vector3.new(0, 92, 2), Vector3.new(0, 116, -6), Vector3.new(0, 138, -18), Vector3.new(0, 156, -36), Vector3.new(0, 164, -55) }
		for index = 1, #points - 1 do
			beam(s, points[index], points[index + 1] + (points[index + 1] - points[index]).Unit * 3, 21 - index * 4, BONE[if index == 1 then 1 elseif index < 4 then 2 else 3]).CastShadow = true
		end
		block(s, 24, 8, 24, 0, 93, 1, BRASS[2], rad(8, 0, 0))
		for _, x in { -20, 20 } do
			beam(s, Vector3.new(x * 0.8, 70, 2), Vector3.new(x * 1.5, 92, -4), 8, BONE[1])
			beam(s, Vector3.new(x * 1.48, 90, -4), Vector3.new(x * 1.4, 110, -12), 5, BONE[3])
		end
	end
end

-- Heavy clouds of ash, lit from below by the lava
local function buildSky(zone: Instance, rng: Random)
	local sky = persistent(zone, "Ash")
	for index = 0, 9 do
		local side = if index % 2 == 0 then -1 else 1
		local s: Site = { Parent = sky, At = CFrame.new(X0 + 130 + index * 137, rng:NextNumber(235, 300), side * rng:NextNumber(290, 430)) * rad(0, rng:NextNumber(-20, 20), 0) }
		local k = rng:NextNumber(1, 1.5)
		for _, item in { { 84, 22, 56, 0, 0, 1 }, { 52, 26, 50, -48, 5, 2 }, { 62, 26, 46, 18, 12, 2 }, { 44, 24, 42, 52, 3, 1 }, { 40, 22, 36, -14, 24, 3 } } do
			block(s, item[1] * k, item[2] * k, item[3] * k, item[4] * k, item[5] * k, 0, SMOKE[item[6]], rad(0, item[4] * 0.2, 0))
		end
		block(s, 72 * k, 6 * k, 44 * k, 0, -3.4 * k, 0, rgb(222, 104, 84))
	end
end

-- NEAR SCENERY ----------------------------------------------------------------
type Small = (site: Site, rng: Random) -> ()

-- Burnt trunk with a few embers left in its twigs
local function charredTree(s: Site, k: number, rng: Random)
	local t = sub(s, 0, 0, 0, rad(0, rng:NextNumber(0, 360), rng:NextNumber(-7, 7)))
	block(t, 4.6 * k, 15 * k, 4.6 * k, 0, 0, 0, CHAR, rad(0, 10, 5))
	block(t, 3.6 * k, 13 * k, 3.6 * k, -0.6 * k, 13 * k, 0, rgb(74, 48, 68), rad(0, 30, -8))
	glow(t, 1.2 * k, 7 * k, 0.8, 0, 4 * k, -2.5 * k, FIRE, rad(0, 0, 8))
	for index, item in { { -9, 23, 3 }, { 8, 21, -4 }, { 1, 32, 1 } } do
		local tip = Vector3.new(item[1], item[2], item[3]) * k
		beam(t, Vector3.new(0, 11 + index * 3.4, 0) * k, tip, 2.4 * k, CHAR)
		block(t, 6.4 * k, 4.4 * k, 6 * k, tip.X, tip.Y - 1, tip.Z, LAVA[index % 2 + 1], rad(10, index * 30, 8))
		if index == 3 then
			block(t, 3.8 * k, 3 * k, 3.8 * k, tip.X + 1, tip.Y + 2.8 * k, tip.Z, LAVA[3], rad(0, 20, 12))
		end
	end
end

local function glassShards(s: Site, k: number)
	shard(s, 5 * k, 17 * k, 0, -1, 0, GLASS, rad(0, 0, 5) * rad(0, 40, 0))
	shard(s, 3.6 * k, 11 * k, -5 * k, -1, -1, GLASS, rad(0, 0, 21) * rad(0, 34, 0))
end

local function stumps(s: Site, k: number, rng: Random)
	for index, item in { { 0, 0, 1 }, { -6.4, 1.4, 0.6 } } do
		stub(s, 7 * k, 13 * k * item[3] * rng:NextNumber(0.8, 1.2), item[1] * k, -1, item[2] * k, BASALT, index % 2 + 1, rad(0, 20 + index * 24, 0))
	end
end

local function boulder(s: Site, k: number, rng: Random)
	block(s, 12 * k, 8 * k, 9 * k, 0, -0.6, 0, BASALT[2], rad(0, rng:NextNumber(-30, 30), 6))
	block(s, 7 * k, 5 * k, 6.4 * k, -2 * k, 6.6 * k, 0, BASALT[3], rad(0, 24, -5))
	block(s, 6 * k, 5 * k, 6 * k, 7 * k, -0.6, -1, BURNT[2], rad(0, 35, 0))
	glow(s, 7 * k, 1, 1, -1 * k, 3.4 * k, -4.8 * k, FIRE, rad(0, 0, 14))
end

-- Between the lane and the rim: at most 11 studs deep, and low
local FOOT: { Small } = {
	function(s, rng) -- a small bubbling pool
		block(s, 11, 2.2, 9, 0, -0.4, -6, BASALT[1], rad(0, 12, 0))
		block(s, 9, 2.6, 11, 0, -0.4, -6, BASALT[2], rad(0, 30, 0))
		block(s, 8, 2, 7.4, 0, 0.6, -6, LAVA[2], rad(0, 18, 0))
		block(s, 5, 4, 4, -5, -0.4, -3, BASALT[3], rad(0, 30, 6))
		move(block(s, 3.6, 3.6, 3.6, 1, 0, -6, LAVA[3], rad(35, 45, 0)), "Bubble", { Seed = rng:NextNumber(0, 1), Period = 2.6, Reach = 2.4 })
	end,
	function(s)
		glassShards(sub(s, 0, 0, -5), 0.75)
	end,
	function(s, rng)
		stumps(sub(s, 0, 0, -4.6), 0.75, rng)
	end,
	function(s, rng)
		boulder(sub(s, 0, 0, -5), 0.7, rng)
	end,
	function(s) -- ribs of something that didn't make it
		for index = 0, 2 do
			local x, tall = index * 5 - 5, 11 - index * 2
			beam(s, Vector3.new(x, -0.4, -3), Vector3.new(x + 1, tall * 0.6, -2.4), 2.4, BONE[1])
			beam(s, Vector3.new(x + 1, tall * 0.5, -2.2), Vector3.new(x + 2, tall, -7), 1.9, BONE[2])
		end
	end,
	function(s, rng) -- a steaming vent
		block(s, 9, 3.4, 8, 0, -0.4, -6, BASALT[1], rad(0, 10, 0))
		block(s, 6.4, 4.4, 6.4, 0, 2.4, -6, BASALT[2], rad(0, 40, 0))
		block(s, 4, 1, 4, 0, 6.2, -6, LAVA[2], rad(0, 40, 0))
		for index = 0, 1 do
			move(block(s, 4 + index * 1.6, 3.4 + index, 4 + index, index * 1.4, 9 + index * 5, -6, SMOKE[index + 2], rad(10, index * 40, 12)), "Bob", { Seed = rng:NextNumber(0, 6), Speed = 1.4, Reach = 1.2 })
		end
	end,
}

-- At the edge of the cliff and on the hills behind it
local HIGH: { (site: Site, k: number, rng: Random) -> () } = {
	charredTree,
	function(s, k)
		glassShards(s, k)
	end,
	stumps,
	charredTree,
	boulder,
	function(s, k) -- a bent spire of rock
		block(s, 13 * k, 9 * k, 12 * k, 0, -1, 0, BASALT[1], rad(0, 15, 0))
		block(s, 9.4 * k, 15 * k, 9 * k, 0.6 * k, 5 * k, 0, BASALT[2], rad(0, 30, 6))
		block(s, 7 * k, 14 * k, 6.6 * k, 1.4 * k, 17 * k, 0, BASALT[2], rad(0, 10, -7))
		wedge(s, 5 * k, 10 * k, 5 * k, 0.4 * k, 29 * k, 0, BASALT[3], rad(0, 40, -10))
		glow(s, 1.2 * k, 10 * k, 1, 0, 7 * k, -4.8 * k, FIRE, rad(0, 0, -9))
	end,
}

local function crag(s: Site, k: number, rng: Random)
	local turn = rng:NextNumber(-30, 30)
	block(s, 15 * k, 11 * k, 13 * k, 0, -1, 0, BASALT[1], rad(0, turn, 5))
	block(s, 9.4 * k, 12 * k, 9 * k, 1.5 * k, 7 * k, 0, BURNT[2], rad(0, turn + 25, -7))
	wedge(s, 7 * k, 12 * k, 7 * k, 0.6 * k, 17 * k, 0, BASALT[3], rad(0, turn, -10))
end

local function isNear(list: { any }, offset: number, room: number): boolean
	for _, item in list do
		local at = if type(item) == "number" then item else item[1]
		if math.abs(at - offset) < room then
			return true
		end
	end
	return false
end

local function buildRiver(rng: Random, siteAt: (number, number, number) -> Site)
	for index = 0, 14 do
		-- z = 0 is the middle of the river
		local s = siteAt(JOIN + (index + 0.5) * SEGMENT, RIVER_Y, 92.5)
		local parts: { BasePart } = {}
		for part = 0, 2 do
			local x, way = (part - 1) * STEP, if (part + index) % 2 == 0 then 1 else -1
			-- A brighter current that winds between black banks
			block(s, STEP * 1.16, 0.7, 7.4, x, -0.3, way * 1.2, LAVA[3]:Lerp(LAVA[2], 0.3), rad(0, way * 9, 0))
			if part ~= 1 then
				block(s, rng:NextNumber(12, 18), rng:NextNumber(2, 4.4), 5.6, x + rng:NextNumber(-3, 3), -1, way * -10.4, BASALT[part % 2 + 1], rad(0, rng:NextNumber(-16, 16), rng:NextNumber(-5, 5)))
			end
			local at = -SEGMENT / 2 + part * STEP
			table.insert(parts, block(s, 7.6, 1.6, 4.4, at, -0.4, -2, CHAR, rad(0, 14, 0)))
			table.insert(parts, glow(s, 8, 0.5, 1.1, at, 0.3, 2.6, HOT, rad(0, -6, 0)))
		end
		group(s, CFrame.identity, parts, "Flow", { Way = Vector3.xAxis, Gap = STEP, Speed = 5, Seed = 0 })
	end
	for index = 0, 15 do
		-- Weirs hide where the drifting things begin and end; every other one has a bridge
		local s = siteAt(JOIN + index * SEGMENT, RIVER_Y, 92.5)
		for _, part in { -1, 1 } do
			block(s, 14 + part, 3.6 + part * 0.4, 13.4, part * 0.8, -1, part * 6, BASALT[(part + index) % 2 + 1], rad(0, part * 7, 0))
		end
		if index % 3 == 1 then
			for _, way in { -1, 1 } do
				block(s, 12, 16, 6, 0, -1, way * 11.6, STONE[1])
				block(s, 14, 5, 13, 0, 13, way * 6.6, STONE[2], rad(way * 12, 0, 0))
				block(s, 14.6, 4.4, 5, 0, 17, way * 11, STONE[3])
			end
			block(s, 13, 5, 6, 0, 14.6, 0, STONE[3])
			glow(s, 4, 4, 1, 0, 15, -13.4, HOT, rad(0, 0, 45))
		end
	end
end

local function buildNear(chunkAt: Chunks, side: number, rng: Random)
	local yaw = CFrame.Angles(0, if side < 0 then math.pi else 0, 0)
	local function siteAt(offset: number, y: number, z: number): Site
		return { Parent = chunkAt(X0 + offset), At = CFrame.new(X0 + offset, y, side * z) * yaw }
	end
	local first, last = JOIN, LENGTH - JOIN
	local falls, spills = FALLS[side], SPILLS[side]

	buildRiver(rng, siteAt)
	for index, item in falls do
		local offset, w = item[1], item[2]
		local steps = getSteps(side, offset)
		local behind = if isNear({ 194, 196, 684, 1000, 1310 }, offset, 1) then 10 elseif w > 12 then 34 else 12
		lavafall(siteAt(offset, 0, CLIFF_Z), w, steps[1][2], behind, index * 0.37)
	end

	-- The rim along the lane: uneven blocks with a pale edge, open at the spills
	local count = 74
	local wide = (last - first) / count
	for index = 1, count do
		local offset = first + (index - 0.5) * wide
		local s = siteAt(offset, LANE_Y, WALL_Z)
		if isNear(spills, offset, 7) then
			block(s, wide + 0.4, 5, 5, 0, -0.5, 2.6, BASALT[1])
		else
			local h = 6.8 + rng:NextNumber(0, 1.8)
			block(s, wide + 0.3, h, 5.6 + index % 3 * 0.6, 0, -0.5, 2.6, BASALT[index % 2 + 1])
			if index % 5 < 2 then
				block(s, wide + 1.2, 1.8, 7, 0, h - 1, 2.6, BASALT[3], rad(0, 0, rng:NextNumber(-3, 3)))
			end
		end
	end
	for index, offset in spills do
		local s = siteAt(offset, LANE_Y, WALL_Z)
		block(s, 11, 2, 9, 0, 4.4, 2.4, LAVA[2])
		block(s, 11, 6, 2, 0, -0.2, -1.4, LAVA[2])
		block(s, 4, 6.6, 2.4, 0.6, -0.2, -1.6, LAVA[3])
		streaks(s, 11, 5.6, -3, 6, 4, index * 0.4)
		block(s, 17, 1.5, 9, 0, -0.7, -5.2, LAVA[2], rad(0, 6, 0))
		block(s, 9, 0.6, 5, 0, 0.7, -5.2, LAVA[3], rad(0, -8, 0))
		for _, way in { -1, 1 } do
			block(s, 5, 10, 6, way * 8.4, -0.5, 0.4, BASALT[2], rad(0, way * 20, way * -6))
		end
	end

	-- The cliff: columns shoulder to shoulder, some in front standing in the lava
	for index = 0, math.floor((last - first) / 14.1) - 1 do
		local offset = first + 7 + index * 14.1
		local top = getSteps(side, offset)[1][2]
		local free = true
		for _, item in falls do
			free = free and math.abs(item[1] - offset) > item[2] / 2 + 5
		end
		if free then
			local s = siteAt(offset, -0.5, CLIFF_Z)
			local h = top + rng:NextNumber(-8, 7)
			local turn = rad(0, rng:NextNumber(25, 65), 0)
			block(s, 12.4, h, 12.4, 0, 0, -1, BASALT[index % 2 + 1], turn).CastShadow = true
			block(s, 13.2, 2.8, 13.2, 0, h - 0.4, -1, BASALT[3], turn)
			if index % 4 == 1 then
				h = rng:NextNumber(8, top * 0.7)
				turn = rad(0, rng:NextNumber(25, 65), 0)
				block(s, 8.6, h, 8.6, 5, 0, -7, if index % 2 == 0 then BURNT[1] else BASALT[2], turn)
				block(s, 9.3, 2, 9.3, 5, h - 0.4, -7, BURNT[3], turn)
			end
		end
	end
	-- Taller columns dress the corners where the shared profile ends
	for _, item in { { first, 1 }, { last, -1 } } do
		for index = 0, 5 do
			local s = siteAt(item[1] + item[2] * (2 + index % 2 * 4), -4, WALL_Z + 5 + index * 9)
			stub(s, 12, 40 + index * 6 + index % 2 * 5, 0, 0, 0, BASALT, index % 2 + 1, rad(0, 30 + index * 13, 0))
		end
	end
	-- Crust over the walls at both ends
	for _, item in { { 0, first }, { last, LENGTH } } do
		for offset = item[1] + 5, item[2] - 4, 9 do
			local h = rng:NextNumber(4, 9)
			block(siteAt(offset, BiomeBuilder.terraceY(0), WALL_Z), 9.4, h, 3.4, 0, 0.3 - h, -0.3, BASALT[2 + math.floor(offset / 9) % 2])
		end
	end

	local low, high = 1, 1
	local function pickOther(before: number, many: number): number -- never the same twice in a row
		return (before + rng:NextInteger(1, many - 1) - 1) % many + 1
	end
	for offset = first + 12, LENGTH - 14, 34 do
		if not isNear(spills, offset, 19) then
			low = pickOther(low, #FOOT)
			FOOT[low](siteAt(offset + rng:NextNumber(-2, 2), LANE_Y, WALL_Z), rng)
		end
	end
	for _, row in { { 117, 37, 1 }, { 148, 52, 1.5 }, { 186, 62, 2 }, { 232, 74, 2.5 }, { 270, 90, 3.2 } } do
		local z, gap, k = row[1], row[2], row[3]
		for offset = 24 + z % 17, LENGTH - 20, gap do
			local x, deep = offset + rng:NextNumber(-6, 6), z + rng:NextNumber(-4, 4)
			local free = not (z < 120 and isNear(falls, x, 15))
			for _, area in CLEAR[side] do
				if x > area[1] - 6 and x < area[2] + 6 and deep > area[3] - 6 and deep < area[4] + 8 then
					free = false
				end
			end
			if free then
				high = pickOther(high, #HIGH)
				local build = if z > 200 then crag else HIGH[high] -- far away only simple big shapes
				build(siteAt(x, getGround(side, x, deep), deep), k * rng:NextNumber(0.85, 1.15), rng)
			end
		end
	end
end

-- BIOME -----------------------------------------------------------------------
function VolcanoBuilder.build(parent: Instance, scenery: Instance): Folder
	local zone = Instance.new("Folder")
	zone.Name = `Biome{INDEX}_{BIOME.Key}`
	local rng = Random.new(Config.Seed + INDEX)
	local chunkAt = BiomeBuilder.chunkMaker(scenery, INDEX, X0, X1)

	local ground = persistent(zone, "Ground")
	BiomeBuilder.checkerboard(ground, X0, X1, WALL_Z, LANE_Y, style, style.Tile)
	solid(ground, "Floor", Vector3.new(X0, LANE_Y - 4, -WALL_Z - 1), Vector3.new(X1, LANE_Y, WALL_Z + 1))
	BiomeBuilder.buildSeam(ground, Config.getStyle(INDEX - 1), style, X0)
	for _, side in { -1, 1 } do
		buildTerrain(zone, side)
		buildRidge(zone, side, rng)
		buildNear(chunkAt, side, rng)
	end

	-- A landmark's skyline is always there; its details come with the chunks.
	local details = Instance.new("Folder")
	local function landmark(name: string, offset: number, z: number): (Site, Site)
		local y = getGround(if z < 0 then -1 else 1, offset, math.abs(z))
		local at = CFrame.new(X0 + offset, y, z) * CFrame.Angles(0, if z < 0 then math.pi else 0, 0)
		return { Parent = persistent(zone, name), At = at }, { Parent = details, At = at }
	end
	local far, near = landmark("DragonSkull", 194, -146)
	dragonSkull(far, near)
	far, near = landmark("ObsidianCrown", 436, -166)
	obsidianCrown(far, near)
	far, near = landmark("Forge", 690, -156)
	forge(far, near)
	far, near = landmark("LavaPools", 684, 146)
	lavaPools(far, near)
	far, near = landmark("DragonNest", 1292, -154)
	dragonNest(far, near)

	far, near = landmark("BasaltTower", 196, 166)
	basaltTower(far, near, rng)
	far, near = landmark("Aqueduct", 440, 146)
	aqueduct(far, near)
	far, near = landmark("EmberTree", 954, -160)
	emberTree(far, near, rng)
	far = landmark("Volcano", 1000, 236)
	volcano(far, rng)
	far, near = landmark("Guardian", 1310, 164)
	guardian(far, near)
	spread(details, chunkAt)

	buildGateway(zone)
	buildSky(zone, rng)
	zone.Parent = parent
	return zone
end

return VolcanoBuilder
