--!strict
-- CosmicBuilder: biome 6, x 3500 to 5000, and the backdrop behind the finish, up
-- to x 5900. Map folder: YeetMap.Biome6_Cosmic. See docs/AGENTS.md.
--   left   (z < 0) explorers: moon base, rocket, crater, observatory, lost satellite
--   right  (z > 0) an old alien world: crystal forest, floating islands, temple
--          with a ring gate, crystal cavern, bones of a star whale
--   sky    planets with moons, a spaceship passing by, stars, nebulas
--   end    a black hole with turning rings, seen from the whole biome
-- X is given from the start of the biome ("offset") unless a comment says so.
-- Moving things are tagged "CosmicMover" and moved by CosmicLife on each client.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BiomeBuilder = require(script.Parent.BiomeBuilder)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)

local CosmicBuilder = {}

local brick, box, solid, persistent = BiomeBuilder.brick, BiomeBuilder.box, BiomeBuilder.solid, BiomeBuilder.persistent
local zRange, placeNamed = BiomeBuilder.zRange, BiomeBuilder.placeNamed

local INDEX = 6
local style = Config.getStyle(INDEX)
local rgb = Color3.fromRGB
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local WHITE = Color3.new(1, 1, 1)

-- Tones run from low (dark) to top (light)
type Tones = { Color3 }
local MAGENTA: Tones = { rgb(158, 40, 168), rgb(232, 76, 214), rgb(255, 168, 240) }
local CYAN: Tones = { rgb(36, 118, 196), rgb(66, 204, 240), rgb(184, 248, 255) }
local VIOLET: Tones = { rgb(100, 64, 204), rgb(154, 110, 250), rgb(214, 186, 255) }
local GOLD: Tones = { rgb(214, 126, 34), rgb(255, 194, 56), rgb(255, 236, 156) }
local CRYSTALS = { MAGENTA, CYAN, VIOLET, MAGENTA, CYAN }
local ROCK: Tones = { rgb(94, 80, 160), rgb(130, 114, 200), rgb(176, 162, 234) } -- moon rock, left
local STONE: Tones = { rgb(96, 56, 158), rgb(134, 82, 204), rgb(186, 132, 246) } -- alien rock, right
local HULL: Tones = { rgb(150, 152, 204), rgb(206, 210, 242), rgb(244, 246, 255) }
local COBALT: Tones = { rgb(42, 58, 168), rgb(64, 98, 232), rgb(120, 160, 255) }
local ORANGE: Tones = { rgb(206, 78, 34), rgb(255, 126, 48), rgb(255, 180, 90) }
local METAL, METAL_LOW = rgb(108, 108, 168), rgb(74, 72, 132)
local DARK = rgb(30, 20, 66) -- openings and nozzles
local LIT, BEAM, PINK = rgb(255, 214, 96), rgb(90, 240, 255), rgb(255, 80, 220) -- neon

-- LAYOUT (studs)
local BIOME = GameConfig.Biomes[INDEX]
local X0, X1 = BIOME.Start / GameConfig.MetersPerStud, BIOME.End / GameConfig.MetersPerStud
local LENGTH = X1 - X0
local LANE_Y = GameConfig.getGroundY(X0)
local WALL_Z = Config.LaneHalfWidth
local SHELF_Y = BiomeBuilder.terraceY(0)
local OUTER_Z = Config.HillOuterZ
local RIDGE_Z = 288 -- the jagged mountains that close the view
local PLATEAU_Y = 39

-- Terrain in stretches: where one ends, and its steps as { distance from the
-- lane's middle, height }. The first and last keep the profile all biomes share.
type Step = { number }
type Stretch = { To: number, Steps: { Step } }
local EDGE_STEPS: { Step } = {}
for step = 0, Config.TerraceSteps do
	EDGE_STEPS[step + 1] = { WALL_Z + step * Config.TerraceDepth, BiomeBuilder.terraceY(step) }
end
local STRETCHES: { [number]: { Stretch } } = {
	[-1] = {
		{ To = 45, Steps = EDGE_STEPS },
		{ To = 330, Steps = { { 75, 29 }, { 92, 39 }, { 216, 57 }, { 254, 76 } } },
		{ To = 450, Steps = { { 75, 29 }, { 89, 43 }, { 112, 56 }, { 152, 70 }, { 210, 86 } } },
		{ To = 690, Steps = { { 75, 29 }, { 96, 39 }, { 222, 58 }, { 258, 80 } } },
		{ To = 915, Steps = { { 75, 29 }, { 90, 39 }, { 226, 60 }, { 262, 82 } } },
		{ To = 1150, Steps = { { 75, 29 }, { 90, 42 }, { 108, 54 }, { 200, 68 }, { 250, 86 } } },
		{ To = 1450, Steps = { { 75, 29 }, { 94, 39 }, { 212, 58 }, { 256, 78 } } },
		{ To = 1500, Steps = EDGE_STEPS },
	},
	[1] = {
		{ To = 45, Steps = EDGE_STEPS },
		{ To = 330, Steps = { { 75, 29 }, { 91, 41 }, { 118, 52 }, { 170, 66 }, { 230, 84 } } },
		{ To = 600, Steps = { { 75, 29 }, { 98, 39 }, { 224, 58 }, { 260, 80 } } },
		{ To = 860, Steps = { { 75, 29 }, { 90, 39 }, { 218, 56 }, { 252, 78 } } },
		{ To = 1110, Steps = { { 75, 29 }, { 92, 39 }, { 214, 62 }, { 250, 84 } } },
		{ To = 1450, Steps = { { 75, 29 }, { 96, 39 }, { 210, 54 }, { 254, 74 } } },
		{ To = 1500, Steps = EDGE_STEPS },
	},
}

-- Room the landmarks need: { from, to, |z| from, |z| to }. Loose scenery stays out.
local CLEAR: { [number]: { { number } } } = {
	[-1] = { { 85, 325, 92, 212 }, { 470, 670, 96, 212 }, { 700, 910, 90, 222 }, { 965, 1120, 108, 210 }, { 1190, 1390, 94, 206 } },
	[1] = { { 350, 590, 100, 222 }, { 640, 850, 92, 214 }, { 880, 1106, 92, 250 }, { 1160, 1400, 98, 205 } },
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

-- A ball, given by its middle.
local function orb(site: Site, width: number, x: number, y: number, z: number, color: Color3, material: Enum.Material?): Part
	local p = brick(site.Parent, "Orb", Vector3.one * width, site.At * CFrame.new(x, y, z), color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

-- An upright cylinder; `turn` tips it over around its middle.
local function drum(site: Site, width: number, h: number, x: number, y: number, z: number, color: Color3, turn: CFrame?, material: Enum.Material?): Part
	local at = site.At * CFrame.new(x, y + h / 2, z) * (turn or CFrame.identity)
	local p = brick(site.Parent, "Drum", Vector3.new(h, width, width), at * CFrame.Angles(0, 0, math.pi / 2), color, material)
	p.Shape = Enum.PartType.Cylinder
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

-- A ring of blocks around the Y axis of `at`. Every other block is a little
-- bigger: that gives it teeth, so you see it turn, and nothing flickers.
local function ring(site: Site, at: CFrame, radius: number, wide: number, thick: number, count: number, colors: { Color3 }): { BasePart }
	local parts: { BasePart } = {}
	for index = 1, count do
		local odd = index % 2
		local long = 2 * (radius + wide / 2) * math.tan(math.pi / count)
		local size = Vector3.new(wide * (1 + odd * 0.14), thick * (1 + odd * 0.25), long)
		local place = site.At * at * CFrame.Angles(0, index / count * math.pi * 2, 0) * CFrame.new(radius, 0, 0)
		table.insert(parts, brick(site.Parent, "Ring", size, place, colors[(index - 1) % #colors + 1]))
	end
	return parts
end

-- A chunky crystal: dark foot, body, two-sided point and a light edge.
local function crystal(site: Site, w: number, h: number, x: number, y: number, z: number, tones: Tones, turn: CFrame?): { BasePart }
	local s = sub(site, x, y, z, turn)
	local body, tip = h * 0.68, h * 0.32
	local parts: { BasePart } = {
		big(s, w, body, w, 0, 0, 0, tones[2]),
		wedge(s, w, tip, w / 2, 0, body, -w / 4, tones[3]),
		wedge(s, w, tip, w / 2, 0, body, w / 4, tones[2], CFrame.Angles(0, math.pi, 0)),
	}
	if w >= 6 then -- too small to see on the others
		table.insert(parts, block(s, w * 1.22, h * 0.24, w * 1.22, 0, -h * 0.04, 0, tones[1]))
		table.insert(parts, block(s, w * 0.3, body * 0.84, w * 0.3, w * 0.42, body * 0.12, -w * 0.42, tones[3]))
	end
	return parts
end

-- MOVING THINGS ---------------------------------------------------------------
local function move(p: BasePart, motion: string, attributes: { [string]: any }?)
	p:SetAttribute("Motion", motion)
	for key, value in attributes or {} do
		p:SetAttribute(key, value)
	end
	CollectionService:AddTag(p, "CosmicMover")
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

-- A lamp that goes on and off
local function beacon(site: Site, size: number, x: number, y: number, z: number, color: Color3)
	CollectionService:AddTag(glow(site, size, size, size, x, y, z, color), "CosmicBlink")
end

-- A dish on a post that looks around the sky
local function dish(site: Site, width: number, high: number, x: number, y: number, z: number, seed: number)
	local w = width
	block(site, w * 0.5, w * 0.16, w * 0.5, x, y - 0.5, z, METAL_LOW)
	block(site, w * 0.2, high, w * 0.2, x, y, z, METAL)
	local head = sub(site, x, y + high, z, rad(-52, 0, 0))
	group(site, CFrame.new(x, y + high, z), {
		block(head, w * 0.3, w * 0.24, w * 0.3, 0, -w * 0.12, 0, METAL_LOW),
		drum(head, w * 0.66, w * 0.12, 0, w * 0.1, 0, HULL[1]),
		drum(head, w, w * 0.12, 0, w * 0.2, 0, HULL[3]),
		drum(head, w * 0.8, w * 0.06, 0, w * 0.28, 0, HULL[2]),
		block(head, w * 0.07, w * 0.42, w * 0.07, 0, w * 0.3, 0, METAL),
		glow(head, w * 0.14, w * 0.14, w * 0.14, 0, w * 0.7, 0, ORANGE[2]),
	}, "Look", { Seed = seed, Speed = 0.35, Reach = 0.9 })
end

-- TERRAIN ---------------------------------------------------------------------
-- Solid hills with broad tiles on top, and the wall along the lane.
local function buildTerrain(zone: Instance, side: number)
	local walls, terraces = persistent(zone, "Walls"), persistent(zone, "Terraces")
	local wide = table.clone(style)
	wide.Tile = 50
	-- Lighter than the shared tones: the wall must read clearly at night
	wide.WallA, wide.WallB = if side < 0 then rgb(112, 96, 196) else rgb(120, 78, 198), if side < 0 then rgb(92, 76, 176) else rgb(98, 60, 178)
	BiomeBuilder.buildCliff(walls, wide, Vector3.new((X0 + X1) / 2, LANE_Y, side * WALL_Z), Vector3.new(0, 0, -side), LENGTH)

	local rock = if side < 0 then ROCK else STONE
	local from = 0
	for _, stretch in STRETCHES[side] do
		local below = LANE_Y
		for index, step in stretch.Steps do
			local near, top = step[1], step[2]
			local following = stretch.Steps[index + 1]
			local far = if following then following[1] else RIDGE_Z + 14
			local z0, z1 = zRange(side, near + 0.5, OUTER_Z)
			solid(terraces, "Hill", Vector3.new(X0 + from + 0.5, LANE_Y - 1, z0), Vector3.new(X0 + stretch.To - 0.2, top - 0.5, z1), style.Hill).CastShadow = true

			local count = math.ceil((stretch.To - from) / (if index == 1 then 38 else 90))
			local rows = if far - near > 70 then 2 else 1
			local long, deep = (stretch.To - from) / count, (far - near) / rows
			for column = 1, count do
				for row = 1, rows do
					local even = (column + row + index) % 2 == 0
					local color = if index == 1 then (if even then style.GroundA else style.GroundB) else rock[if even then 1 else 2]:Lerp(style.GroundA, 0.45)
					z0, z1 = zRange(side, near + (row - 1) * deep, near + row * deep)
					local bottom = if index == 1 or row > 1 then top - 1 else below - 0.5
					local x = X0 + from + (column - 1) * long
					box(terraces, "Terrace", Vector3.new(x, bottom, z0), Vector3.new(x + long, top, z1), color)
				end
			end
			below = top
		end
		from = stretch.To
	end
end

-- Jagged peaks along the outer edge. Together they are one closed wall.
local function buildRidge(zone: Instance, side: number, rng: Random)
	local ridge = persistent(zone, "Ridge")
	local count = 21
	local wide = LENGTH / count
	for index = 1, count do
		local high = 104 + rng:NextNumber(0, 34) + (if index % 4 == 2 then 34 else 0)
		local peak = rng:NextNumber(26, 48)
		local deep = rng:NextNumber(38, 48)
		local site: Site = { Parent = ridge, At = CFrame.new(X0 + (index - 0.5) * wide, LANE_Y, side * (RIDGE_Z + 27)) * CFrame.Angles(0, if side < 0 then math.pi else 0, 0) }
		local tone = if index % 2 == 0 then rgb(112, 82, 196) else rgb(126, 94, 212)
		-- Every body is wider than its place, at its own depth, so none are level
		block(site, wide + 3, high, deep, 0, 0, 0, tone)
		wedge(site, deep, peak, wide * 0.5, -wide * 0.24, high - 0.3, 0, tone:Lerp(WHITE, 0.12), CFrame.Angles(0, -math.pi / 2, 0))
		wedge(site, deep, peak, wide * 0.5, wide * 0.24, high - 0.3, 0, tone:Lerp(WHITE, 0.24), CFrame.Angles(0, math.pi / 2, 0))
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
-- `far` holds what the skyline needs, `near` the details; both stand at the
-- same place, in front of them is the lane.
local function moonBase(far: Site, near: Site)
	local function dome(x: number, z: number, width: number, color: Color3, trim: Tones)
		drum(far, width * 1.1, 9, x, -0.5, z, METAL).CastShadow = true
		drum(far, width * 1.04, 3, x, 8.4, z, trim[2])
		orb(far, width, x, 11, z, color).CastShadow = true
		-- Two ribs over the top of the biggest
		for _, yaw in if width > 60 then { 35, -35 } else {} do
			local half = sub(near, x, 11, z, rad(0, yaw, 0))
			drum(half, width * 1.03, 2.6, 0, -1.3, 0, HULL[1], rad(90, 0, 0))
		end
		local reach = if width > 60 then 2 else 1
		for index = -reach, reach do
			local face = sub(near, x, 0, z, rad(0, index * 24, 0))
			glow(face, width * 0.1, 3.6, 0.8, 0, 3.2, -width * 0.55 - 0.7, LIT)
		end
	end
	dome(0, 18, 74, HULL[3], ORANGE)
	dome(-66, 0, 46, HULL[2], COBALT)
	dome(64, 6, 52, HULL[3], COBALT)
	-- Tubes between them
	for _, tube in { { -40, 12, 30 }, { 40, 12, 26 } } do
		big(far, tube[3], 11, 11, tube[1], 0, tube[2], HULL[2])
		block(near, 4, 13, 13, tube[1], 0, tube[2], ORANGE[2])
		glow(near, tube[3] * 0.7, 2, 0.6, tube[1], 6, tube[2] - 5.8, LIT)
	end
	-- Airlock at the front
	big(far, 20, 15, 12, 0, 0, -28, HULL[2])
	block(near, 23, 3, 14, 0, 14.6, -28, ORANGE[2])
	block(near, 12, 11, 1, 0, 0, -34.2, DARK)
	glow(near, 1.2, 11, 0.6, -7.4, 0.5, -34.2, BEAM)
	glow(near, 1.2, 11, 0.6, 7.4, 0.5, -34.2, BEAM)
	-- The big dish on its tower
	big(far, 16, 34, 16, 100, -1, 26, METAL_LOW)
	block(far, 20, 4, 20, 100, 33, 26, ORANGE[2])
	dish(far, 46, 14, 100, 37, 26, 0)
	-- Solar panels
	for index = 0, 2 do
		local x = -114 + index * 17
		block(near, 2.4, 9, 2.4, x, 0, -30, METAL)
		block(near, 13, 1.4, 17, x, 9, -30, HULL[1], rad(-28, 0, 0))
		block(near, 11, 1.2, 15, x, 9.7, -30.4, COBALT[2], rad(-28, 0, 0))
	end
	for index = 0, 2 do
		drum(near, 12, 17 - index * 3, 38 + index * 14, -0.5, -32, if index == 1 then ORANGE[2] else HULL[2])
	end
	block(far, 3, 26, 3, 0, 46, 18, METAL)
	beacon(far, 5, 0, 72, 18, ORANGE[2])
end

local function rocketSite(far: Site, near: Site)
	-- Launch pad
	drum(far, 92, 7, 0, -0.5, 0, METAL_LOW).CastShadow = true
	drum(far, 78, 3, 0, 6, 0, METAL)
	for index = 0, 7 do
		local s = sub(near, 0, 0, 0, rad(0, index * 45, 0))
		glow(s, 6, 1.6, 1.4, 0, 3, -46.2, if index % 2 == 0 then ORANGE[2] else BEAM)
	end
	-- The rocket
	drum(far, 26, 78, 0, 22, 0, HULL[3]).CastShadow = true
	drum(far, 27.2, 9, 0, 36, 0, COBALT[2])
	drum(far, 27.2, 5, 0, 78, 0, ORANGE[2])
	drum(far, 22, 12, 0, 100, 0, HULL[2])
	drum(far, 17, 10, 0, 112, 0, ORANGE[2])
	drum(far, 11, 9, 0, 122, 0, ORANGE[3])
	block(far, 4, 12, 4, 0, 131, 0, HULL[1])
	drum(far, 20, 10, 0, 12, 0, METAL_LOW)
	drum(near, 11, 2, 0, 64, -13, GOLD[2], rad(90, 0, 0))
	drum(near, 8, 2, 0, 65.5, -13.7, BEAM, rad(90, 0, 0), NEON)
	drum(near, 8, 2, 0, 51, -13, GOLD[2], rad(90, 0, 0))
	drum(near, 5.4, 2, 0, 52.3, -13.7, BEAM, rad(90, 0, 0), NEON)
	-- Boosters with fins
	for index = 0, 3 do
		local s = sub(far, 0, 0, 0, rad(0, 45 + index * 90, 0))
		drum(s, 13, 40, 0, 15, -19, HULL[2])
		drum(s, 13.8, 5, 0, 24, -19, ORANGE[2])
		drum(s, 9, 9, 0, 54.5, -19, ORANGE[2])
		drum(s, 9, 6, 0, 9.5, -19, DARK)
		wedge(s, 3, 26, 14, 0, 10, -31, COBALT[2])
	end
	-- Launch tower: two legs with crossed bars, arms to the rocket
	local x = 46
	for _, leg in { -8, 8 } do
		big(far, 5, 142, 5, x + leg, 0, 8, ORANGE[1])
	end
	for index = 0, 5 do
		local y = 8 + index * 23
		block(far, 23, 4, 8, x, y, 8, ORANGE[2])
		beam(near, Vector3.new(x - 8, y + 4, 8), Vector3.new(x + 8, y + 23, 8), 2.6, ORANGE[3])
	end
	block(far, 32, 5, 9, 26, 58, 5, METAL)
	block(far, 30, 5, 9, 24, 103, 5, METAL)
	big(far, 28, 8, 18, x, 141, 8, METAL_LOW)
	block(far, 40, 4, 5, x - 14, 149, 8, ORANGE[2])
	beacon(far, 6, x + 8, 149, 8, PINK)
	-- Control bunker
	big(near, 34, 13, 20, -66, 0, -8, HULL[2])
	block(near, 38, 3, 24, -66, 12.6, -8, COBALT[2])
	glow(near, 26, 4, 0.8, -66, 6, -18.2, LIT)
	for index = 0, 2 do
		drum(near, 13, 24, -92, -0.5, 14 - index * 15, if index == 1 then ORANGE[2] else HULL[2])
	end
	-- Fuel pipes along the pad
	beam(near, Vector3.new(-86, 5, 4), Vector3.new(-40, 5, 4), 3, GOLD[2])
end

local function crater(far: Site, near: Site, rng: Random)
	-- The rim is open toward the lane, so you look right in
	for index = 0, 12 do
		local turn = 60 + index * 20
		local s = sub(far, 0, 0, 0, rad(0, turn, 0))
		local back = math.abs(turn - 180) / 120
		local h = 46 - back * 26 + rng:NextNumber(-3, 5)
		big(s, 27, h, 22, 0, -1, -62, ROCK[index % 2 + 1], rad(16, 0, 0))
		block(sub(near, 0, 0, 0, rad(0, turn, 0)), 26, 6, 15, 0, h - 4.5, -67, ROCK[3], rad(16, rng:NextNumber(-8, 8), 0))
	end
	drum(far, 104, 2, 0, -0.9, 0, rgb(78, 50, 150))
	drum(far, 66, 2, 0, 0.3, 0, ORANGE[1])
	drum(far, 46, 2, 0, 1.2, 0, GOLD[2])
	-- The meteor, still hot
	local meteor = sub(far, 0, 27, 0, rad(18, 24, -14))
	big(meteor, 40, 28, 32, 0, -14, 0, STONE[1])
	big(meteor, 30, 40, 26, 0, -20, 0, STONE[2])
	big(meteor, 28, 30, 42, 0, -15, 0, STONE[1], rad(0, 10, 0))
	glow(meteor, 5, 31, 1, -5, -16, -21.4, ORANGE[2], rad(0, 10, 16))
	glow(meteor, 4, 18, 1, 8, -6, -21.2, ORANGE[2], rad(0, 10, -38))
	glow(meteor, 1, 20, 4, 20.3, -10, 2, ORANGE[2], rad(24, 0, 0))
	crystal(far, 9, 34, -13, 33, 2, GOLD, rad(0, 20, 22))
	crystal(far, 8, 28, 12, 35, 4, GOLD, rad(0, 40, -20))
	crystal(far, 12, 46, 0, 37, 4, GOLD, rad(6, 45, 0))
	-- Sparks that hang over it
	for index = 1, 4 do
		local angle = index * 1.6
		move(glow(near, 3, 3, 3, math.cos(angle) * 27, 48 + index * 7, math.sin(angle) * 20, LIT, rad(30, 40, 0)), "Bob", { Seed = index * 1.7, Speed = 0.8, Reach = 5 })
	end
	-- Researchers' tripods with lamps
	for _, x in { -40, 38 } do
		block(near, 3, 24, 3, x, 0, -34, METAL, rad(0, 0, if x < 0 then -8 else 8))
		block(near, 14, 7, 6, x * 0.95, 23, -34, GOLD[2], rad(18, if x < 0 then -40 else 40, 0))
		glow(near, 11, 4.6, 1, x * 0.95 - (if x < 0 then -2.2 else 2.2), 23, -36.8, LIT, rad(18, if x < 0 then -40 else 40, 0))
	end
end

local function observatory(far: Site, near: Site)
	-- Stepped rock with the building on top
	big(far, 112, 14, 84, 0, -1, 2, ROCK[1], rad(0, 4, 0))
	big(far, 90, 14, 70, 3, 12, 3, ROCK[2], rad(0, -5, 0))
	local s, d = sub(far, 0, 25.5, 4), sub(near, 0, 25.5, 4)
	drum(s, 66, 8, 0, 0, 0, COBALT[1])
	drum(s, 58, 26, 0, 7, 0, HULL[2]).CastShadow = true
	drum(s, 63, 4, 0, 32, 0, GOLD[2])
	for index = -2, 2 do
		local face = sub(d, 0, 0, 0, rad(0, index * 27, 0))
		block(face, 5, 23, 4, 0, 8, -29.5, HULL[3])
		if index < 2 then
			face = sub(d, 0, 0, 0, rad(0, index * 27 + 13.5, 0))
			glow(face, 6, 12, 0.8, 0, 13, -29.2, LIT)
		end
	end
	-- The dome turns with its telescope
	local top = sub(s, 0, 36, 0)
	local tube = sub(top, 0, 12, 0, rad(-48, 0, 0))
	group(s, CFrame.new(0, 36, 0), {
		orb(top, 58, 0, 0, 0, COBALT[2]),
		drum(top, 59.5, 5, 0, 0, 0, COBALT[3]),
		drum(top, 59.5, 4, 0, -2, 0, COBALT[1], rad(0, 0, 90)),
		block(top, 15, 25, 25, 0, 3, -16, DARK),
		block(top, 4, 30, 26, -9.5, 2, -16, GOLD[2]),
		block(top, 4, 30, 26, 9.5, 2, -16, GOLD[2]),
		drum(tube, 13, 46, 0, 0, 0, HULL[3]),
		drum(tube, 17, 7, 0, 44, 0, GOLD[2]),
		drum(tube, 13, 1.2, 0, 50.4, 0, BEAM, nil, NEON),
		drum(tube, 15, 5, 0, 22, 0, GOLD[1]),
	}, "Look", { Speed = 0.22, Reach = 0.7, Always = true })
	-- Stairs down to the shelf, and a small side dome
	for index = 0, 5 do
		block(near, 16, 5, 7, -24, 23 - index * 4.6, -34 - index * 4, if index % 2 == 0 then HULL[1] else HULL[2])
	end
	drum(d, 26, 14, 44, -2, -4, HULL[2])
	orb(d, 25, 44, 12, -4, COBALT[2])
	glow(d, 8, 5, 0.8, 44, 3, -17.2, LIT)
	dish(near, 20, 16, -50, 13, -6, 2.4)
end

local function lostSatellite(far: Site, near: Site, rng: Random)
	-- The furrow it ploughed
	for index = 0, 6 do
		for _, way in { -1, 1 } do
			big(near, 24, 9 + index * 1.4, 13, -96 + index * 20, -1, way * (22 + index * 1.5), ROCK[(index + way) % 2 + 1], rad(0, rng:NextNumber(-14, 14), way * 9))
		end
	end
	local s = sub(far, 24, 22, 0, rad(10, 24, -24))
	big(s, 34, 34, 34, 0, -17, 0, GOLD[1])
	block(s, 28, 36, 28, 0, -18, 0, GOLD[2])
	block(s, 36, 8, 36, 0, -4, 0, HULL[1])
	drum(s, 24, 12, 0, 17, 0, HULL[2])
	drum(s, 48, 5, 0, 29, 0, HULL[3])
	drum(s, 38, 4, 0, 31.4, 0, HULL[1])
	block(s, 4, 24, 4, 0, 31, 0, METAL)
	beacon(s, 6, 0, 54, 0, ORANGE[2])
	glow(s, 14, 5, 1, 0, 6, -17.4, BEAM)
	-- Solar wings: one whole and up in the sky, one snapped off in the ground
	local function wing(site: Site, count: number)
		for index = 1, count do
			local x = -8 - (index - 0.5) * 21
			block(site, 20, 38, 2.4, x, -19, 0, HULL[2])
			block(site, 16.5, 34.5, 3.4, x, -17.2, 0, COBALT[index % 2 + 1])
			block(site, 1.6, 35, 4.2, x, -17.4, 0, COBALT[3])
		end
	end
	big(s, 14, 6, 6, 22, -3, 0, METAL)
	wing(sub(s, 24, 0, 0, rad(-14, 180, 0)), 4)
	wing(sub(far, -62, 14, -18, rad(-24, 12, 22)), 2)
	-- Pieces that never came down
	for index = 1, 5 do
		local p = big(near, 7 - index * 0.6, 5, 6, -70 + index * 27, 62 + index % 3 * 9, -18 + index % 2 * 26, if index % 2 == 0 then GOLD[2] else HULL[2], rad(index * 20, index * 40, 10))
		move(p, "Bob", { Seed = index * 2.1, Speed = 0.6, Reach = 4 })
	end
end

-- LANDMARKS, RIGHT ------------------------------------------------------------
-- Giant crystals in one clump: { width, height, x, z, lean, tones }
local function crystalClump(site: Site, list: { { any } })
	for _, item in list do
		crystal(site, item[1], item[2], item[3], -1, item[4], item[6], rad(0, 0, item[5]) * rad(0, 38 + item[3] % 20, 0))
	end
end

local function crystalForest(far: Site, near: Site, rng: Random)
	crystalClump(far, {
		{ 25, 118, 0, 22, 4, MAGENTA }, { 18, 78, -26, 10, 17, VIOLET }, { 17, 84, 26, 16, -15, CYAN }, { 13, 48, 8, -8, -9, MAGENTA },
		{ 22, 96, -96, 24, -6, CYAN }, { 15, 60, -118, 10, 16, MAGENTA }, { 15, 54, -76, 6, -16, VIOLET },
		{ 23, 104, 92, 26, 7, VIOLET }, { 16, 66, 116, 10, -14, CYAN }, { 13, 46, 74, 2, 13, MAGENTA },
	})
	-- Trees between them, and pieces that float
	for index = 0, 3 do
		local x = -120 + index * 78 + rng:NextNumber(-5, 5)
		local at = near.At * CFrame.new(x, -11, -25) * CFrame.Angles(0, rng:NextNumber(-1, 1), 0)
		placeNamed(near.Parent, "GlitchVoidCrystalTree", at, rng:NextNumber(1.2, 1.7), { Glow = if index % 2 == 0 then PINK else BEAM })
	end
	for index = 0, 2 do
		local x, y = -90 + index * 84, 66 + index % 2 * 18
		group(near, CFrame.new(x, y, -12), crystal(near, 8, 26, x, y - 12, -12, CRYSTALS[index + 1], rad(0, 0, 12)), "Turn", { Seed = index, Speed = 0.5 })
	end
end

local function floatingIslands(far: Site, near: Site)
	-- { x, height, z, size }. Light falls from the first three into pools.
	for index, item in { { -72, 62, 6, 1 }, { 8, 92, 34, 1.35 }, { 82, 54, 0, 0.95 }, { -28, 126, 62, 0.7 } } do
		local s = item[4]
		local i, d = sub(far, item[1], item[2], item[3]), sub(near, item[1], item[2], item[3])
		big(i, 54 * s, 7 * s, 44 * s, 0, 0, 0, if index % 2 == 0 then CYAN[2]:Lerp(STONE[2], 0.25) else rgb(96, 226, 200))
		block(i, 46 * s, 7.4 * s, 50 * s, 2 * s, -0.7 * s, 0, rgb(62, 178, 186))
		big(i, 46 * s, 12 * s, 38 * s, 0, -11 * s, 0, STONE[3])
		block(i, 32 * s, 13 * s, 27 * s, 2 * s, -22 * s, 1, STONE[2])
		block(i, 18 * s, 13 * s, 16 * s, -1 * s, -33 * s, 0, STONE[1])
		crystal(i, 7 * s, 22 * s, -1 * s, -31 * s, 0, MAGENTA, rad(180, 40, 0))
		crystal(d, 8 * s, 30 * s, -15 * s, 6.5 * s, 4 * s, if index == 2 then GOLD else MAGENTA, rad(0, 40, 8))
		crystal(d, 6 * s, 20 * s, -7 * s, 6.5 * s, 9 * s, VIOLET, rad(0, 30, -12))
		placeNamed(near.Parent, "GlitchVoidCrystalTree", d.At * CFrame.new(14 * s, 6.8 * s, 6 * s), 1.4 * s, { Glow = BEAM })
		if index < 4 then
			-- The fall: a pale core between two shorter strands, with bright drops
			local top, z = item[2] + 5 * s, item[3] - 25 * s
			local x = item[1] + 3
			block(far, 9 * s, top + 1, 2.4, x, 0, z, CYAN[3])
			block(far, 5 * s, top * 0.72, 1.8, x - 7.4 * s, top * 0.28, z + 0.4, CYAN[2])
			block(far, 5 * s, top * 0.5, 1.8, x + 7.4 * s, top * 0.5, z + 0.4, CYAN[2])
			block(near, 20 * s, 5, 9, x, -0.4, z - 1, CYAN[3], rad(0, 12, 0))
			block(near, 12 * s, 9, 7, x + 2, -0.4, z - 1, WHITE:Lerp(CYAN[3], 0.4), rad(0, -14, 0))
			block(far, 16 * s, 4 * s, 9 * s, item[1] + 3, top - 1.2 * s, z + 3 * s, CYAN[3])
			drum(near, 42 * s, 1.4, item[1] + 3, -0.6, z - 3, CYAN[2])
			drum(far, 30 * s, 1.4, item[1] + 3, 0, z - 3, CYAN[3])
			for drop = 0, 2 do
				move(glow(near, 3.2, 8, 1, item[1] + 3 + (drop - 1) * 4 * s, top - 8, z - 1.5, WHITE:Lerp(BEAM, 0.35)), "Fall", { Seed = drop * 0.37, Speed = 0.42, Reach = top - 10 })
			end
		end
	end
	-- Stepping stones that bob between the islands
	for index = 0, 3 do
		local p = big(near, 13 - index % 2 * 3, 6, 11, -40 + index * 22, 58 + index % 3 * 13, -14 + index % 2 * 10, STONE[index % 2 + 2], rad(0, index * 25, 0))
		move(p, "Bob", { Seed = index * 1.3, Speed = 0.7, Reach = 4 })
	end
end

local function temple(far: Site, near: Site)
	-- Steps
	local pale, mid, low = rgb(206, 190, 250), rgb(168, 148, 232), rgb(126, 106, 204)
	for index = 0, 3 do
		big(far, 150 - index * 24, 9, 96 - index * 18, 0, index * 8.6 - 0.5, 14 + index * 4, if index % 2 == 0 then low else mid)
		block(far, 153 - index * 24, 2, 99 - index * 18, 0, index * 8.6 + 6.6, 14 + index * 4, pale)
	end
	for index = 0, 7 do
		block(near, 30, 4.4, 6, 0, index * 4.3 - 0.4, -44 + index * 5.4, if index % 2 == 0 then pale else mid)
	end
	-- The gate: a still ring in gold and stone, one that turns inside it, a light in the middle
	local middle = CFrame.new(0, 80, 16) * CFrame.Angles(math.pi / 2, 0, 0)
	ring(far, middle, 42, 12, 13, 16, { pale, mid })
	group(far, middle, ring(far, middle, 31.5, 6, 9, 14, { GOLD[2], GOLD[1], GOLD[2], BEAM }), "Turn", { Speed = 0.35, Always = true })
	drum(far, 58, 1.6, 0, 79.2, 18, MAGENTA[1], rad(90, 0, 0))
	group(far, middle, {
		block(far, 44, 9, 1, 0, 75.5, 16.4, MAGENTA[2], rad(0, 0, 20)),
		block(far, 44, 9, 1.4, 0, 75.5, 16.4, MAGENTA[2], rad(0, 0, 80)),
		block(far, 44, 9, 1.8, 0, 75.5, 16.4, MAGENTA[2], rad(0, 0, 140)),
		block(far, 24, 7, 2.4, 0, 76.5, 16.2, MAGENTA[3], rad(0, 0, 50)),
		block(far, 24, 7, 2.8, 0, 76.5, 16.2, MAGENTA[3], rad(0, 0, 110)),
		block(far, 24, 7, 3.2, 0, 76.5, 16.2, MAGENTA[3], rad(0, 0, 170)),
		glow(far, 10, 10, 4, 0, 75, 16, WHITE:Lerp(PINK, 0.3), rad(0, 0, 45)),
	}, "Turn", { Speed = -0.6, Always = true })
	for _, way in { -1, 1 } do
		-- Claws that hold the ring, and columns in front
		big(far, 16, 40, 22, way * 40, 30, 18, mid, rad(0, 0, way * -14))
		block(far, 18, 6, 25, way * 36, 66, 18, GOLD[2], rad(0, 0, way * -14))
		for index = 0, 2 do
			local x, z, h = way * (44 + index * 13), -22 + index * 12, 58 - index * 12
			local y = 7
			block(near, 13, 5, 13, x, y, z, low)
			big(far, 8.6, h, 8.6, x, y, z, pale)
			block(near, 12, 5, 12, x, y + h, z, GOLD[2])
			group(near, CFrame.new(x, y + h + 13, z), crystal(near, 6, 16, x, y + h + 7, z, if index % 2 == 0 then CYAN else MAGENTA), "Turn", { Seed = index + way, Speed = 0.8 })
		end
	end
end

local function cavern(far: Site, near: Site)
	-- A mountain in big steps around an open mouth
	local mouth = 62
	for _, way in { -1, 1 } do
		big(far, 46, 66, 86, way * (mouth / 2 + 23), -1, 34, STONE[1], rad(0, way * 5, 0))
		big(far, 32, 40, 80, way * (mouth / 2 + 56), -1, 38, STONE[2], rad(0, way * -8, 0))
		block(far, 48, 6, 88, way * (mouth / 2 + 23), 62.5, 34, STONE[3], rad(0, way * 5, 0))
		block(far, 34, 5, 82, way * (mouth / 2 + 56), 36.5, 38, STONE[3], rad(0, way * -8, 0))
		big(far, 20, 20, 20, way * (mouth / 2), 53, -4, STONE[3], rad(0, 0, way * 45))
		crystal(near, 13, 50, way * (mouth / 2 + 12), -1, -16, if way < 0 then MAGENTA else CYAN, rad(0, 0, way * -9) * rad(0, 40, 0))
		crystal(near, 9, 30, way * (mouth / 2 + 26), -1, -17, if way < 0 then VIOLET else MAGENTA, rad(0, 0, way * -20) * rad(0, 40, 0))
	end
	big(far, 124, 34, 78, 0, 61, 36, STONE[2])
	block(far, 127, 6, 82, 2, 92, 36, STONE[3])
	big(far, 82, 28, 58, 10, 96, 42, STONE[1], rad(0, 8, 0))
	block(far, 85, 6, 61, 10, 121, 42, STONE[3], rad(0, 8, 0))
	big(far, 40, 30, 36, 4, 124, 44, STONE[2], rad(0, -10, 0))
	wedge(far, 40, 24, 18, 4, 153, 35, STONE[3], rad(0, -10, 0))
	wedge(far, 40, 24, 18, 4, 153, 53, STONE[2], rad(0, 170, 0))
	block(far, mouth + 10, 66, 2, 0, -1, 40, rgb(170, 52, 190))
	block(far, 44, 52, 2, 0, -1, 38, rgb(250, 120, 226))
	-- Teeth over the mouth
	for index = -2, 2 do
		crystal(near, 6.4, 22 - math.abs(index) * 3, index * 11, 62, -1 + index % 2 * 3, if index % 2 == 0 then CYAN else VIOLET, rad(180, 40, 0))
	end
	-- The treasure inside
	crystalClump(far, { { 18, 58, 0, 18, 0, CYAN }, { 12, 42, -16, 12, 18, GOLD }, { 12, 44, 17, 14, -17, CYAN } })
	-- Crystals that broke through the outside
	crystalClump(sub(far, 0, 92, 0), { { 15, 46, -48, 26, 18, MAGENTA }, { 11, 32, -36, 14, 6, CYAN } })
	crystalClump(sub(far, 0, 66, 0), { { 11, 34, 50, 2, -16, CYAN }, { 10, 28, -52, 2, 18, VIOLET } })
	crystalClump(sub(far, 0, 38, 0), { { 14, 44, 92, 26, -14, CYAN }, { 11, 34, -92, 18, 14, VIOLET } })
	for index = 0, 3 do
		local x = -21 + index * 14
		move(glow(near, 2.4, 2.4, 2.4, x, 16 + index % 2 * 14, 2, if index % 2 == 0 then BEAM else PINK, rad(35, 45, 0)), "Bob", { Seed = index * 2, Speed = 0.9, Reach = 5 })
	end
end

-- The bones of something that once swam between the stars. Head toward the finish.
local function starWhale(far: Site, near: Site)
	local bone, shade, dark = rgb(236, 226, 255), rgb(196, 180, 240), rgb(146, 126, 210)
	for index = 0, 8 do
		local x = 72 - index * 20
		local s = 1 - math.abs(index - 3) * 0.11
		-- Spine
		block(far, 15, 9 * s + 3, 13 * s, x, 66 * s + 2, 12, if index % 2 == 0 then bone else shade)
		block(near, 6, 11 * s, 6, x, 75 * s + 2, 12, bone, rad(0, 0, 18))
		if index < 7 then
			for _, way in { -1, 1 } do
				-- Each rib has three bends: out, down, and in at the foot
				local a, b = Vector3.new(x, 70 * s, 12 + way * 5), Vector3.new(x - 3, 56 * s, 12 + way * 35 * s)
				local c, d = Vector3.new(x - 5, 24 * s, 12 + way * 42 * s), Vector3.new(x - 3, -2, 12 + way * 33 * s)
				beam(far, a, b, 7 * s, bone).CastShadow = true
				beam(far, b, c, 6.2 * s, shade).CastShadow = true
				beam(near, c, d, 5.4 * s, dark)
			end
		end
	end
	-- Skull
	local head = sub(far, 112, 40, 10, rad(0, 0, -12))
	big(head, 44, 30, 42, 0, -8, 0, bone)
	big(head, 34, 20, 34, 34, -10, 0, shade)
	block(head, 26, 12, 26, 60, -10, 0, bone)
	block(head, 66, 8, 30, 26, -22, 0, dark)
	block(head, 30, 7, 47, -2, 14, 0, shade)
	drum(head, 17, 4, 2, 2, -20.5, DARK, rad(90, 0, 0))
	orb(head, 8, 2, 4, -22, BEAM, NEON)
	for index = 0, 4 do
		block(near, 5, 9, 5, 142 + index % 2 * 3 - index * 12, 14 + index * 2.4, -8, bone)
	end
	-- What grows in it now
	crystalClump(far, { { 12, 46, 34, 14, 8, CYAN }, { 9, 30, 20, 6, 20, MAGENTA }, { 10, 36, -34, 16, -10, MAGENTA }, { 8, 26, -48, 6, 14, CYAN } })
end

-- GATEWAY ---------------------------------------------------------------------
-- Two pylons and a bridge of stars mark the way in. The bridge stays above the
-- egg's space; the biome's name hangs in front of it.
local function buildGateway(zone: Instance)
	local gate = persistent(zone, "Gateway")
	for _, side in { -1, 1 } do
		local rock = if side < 0 then ROCK else STONE
		local gem = if side < 0 then CYAN else MAGENTA
		-- Seen along the lane, so its front looks back toward the start
		local s: Site = { Parent = gate, At = CFrame.new(X0 + 26, LANE_Y, side * 78) * CFrame.Angles(0, -math.pi / 2, 0) }
		big(s, 25, 12, 30, 0, -0.5, 0, rock[1])
		big(s, 20, 44, 24, 0, 11, 0, rock[2])
		block(s, 24, 6, 28, 0, 40, 0, GOLD[2])
		big(s, 17, 40, 20, 0, 46, 0, rock[1])
		block(s, 21, 5, 24, 0, 76, 0, GOLD[2])
		big(s, 22, 26, 22, 0, 86, 0, rock[2])
		block(s, 7, 24, 1.4, 0, 14, -12.6, DARK)
		glow(s, 3.4, 20, 1, 0, 16, -13.4, if side < 0 then BEAM else PINK)
		glow(s, 3, 20, 1, 0, 52, -10.6, if side < 0 then BEAM else PINK)
		group(s, CFrame.new(0, 134, 0), crystal(s, 15, 40, 0, 114, 0, gem), "Turn", { Speed = 0.6, Always = true })
		-- Half of the bridge: it climbs toward the middle
		for index = 0, 3 do
			local z = side * (59 - index * 15.5)
			local across: Site = { Parent = gate, At = CFrame.new(X0 + 26, 97 + index * 1.6, z) }
			big(across, 15 - index, 11, 17, 0, 0, 0, rock[index % 2 + 1])
			block(across, 17 - index, 2.4, 17.6, 0, 10.6, 0, GOLD[2])
		end
	end
	local star = CFrame.new(X0 + 26, 152, 0)
	local s: Site = { Parent = gate, At = star }
	group(s, CFrame.identity, {
		block(s, 6, 20, 20, 0, -10, 0, GOLD[2]), block(s, 6.6, 20, 20, 0, -10, 0, GOLD[3], rad(45, 0, 0)),
		glow(s, 7.4, 8, 8, 0, -4, 0, WHITE:Lerp(LIT, 0.4)),
	}, "Turn", { Speed = 0.8, Always = true })
end

-- SKY -------------------------------------------------------------------------
type Planet = {
	X: number, Y: number, Z: number, Width: number, Tones: Tones, -- tones: ball, band, second band
	Bands: { number }?, Craters: number?, Ring: { Color3 }?, Moons: number?, Tilt: number,
}
local PLANETS: { Planet } = {
	{ X = 150, Y = 270, Z = 255, Width = 130, Tones = { rgb(255, 196, 96), rgb(240, 140, 66), rgb(255, 232, 170) }, Bands = { -0.42, -0.06, 0.3, 0.62 }, Ring = { rgb(255, 224, 170), rgb(226, 150, 200) }, Moons = 1, Tilt = 20 },
	{ X = 400, Y = 340, Z = -480, Width = 140, Tones = { rgb(96, 128, 240), rgb(140, 176, 255), rgb(66, 92, 204) }, Bands = { -0.3, 0.2, 0.55 }, Moons = 1, Tilt = -14 },
	{ X = 540, Y = 300, Z = 350, Width = 160, Tones = { rgb(214, 84, 196), rgb(150, 48, 160), rgb(255, 156, 226) }, Craters = 8, Moons = 2, Tilt = 10 },
	{ X = 730, Y = 275, Z = -290, Width = 120, Tones = { rgb(58, 200, 190), rgb(34, 150, 170), rgb(170, 255, 226) }, Bands = { -0.4, 0.02, 0.45 }, Ring = { rgb(150, 236, 255), rgb(120, 130, 244) }, Tilt = -24 },
	{ X = 930, Y = 330, Z = -60, Width = 80, Tones = { rgb(190, 232, 255), rgb(120, 180, 244), rgb(255, 255, 255) }, Craters = 6, Moons = 2, Tilt = 18 },
	{ X = 1090, Y = 340, Z = 390, Width = 130, Tones = { rgb(150, 116, 250), rgb(108, 76, 214), rgb(214, 190, 255) }, Craters = 6, Bands = { 0.1 }, Moons = 1, Tilt = -12 },
	{ X = 1270, Y = 280, Z = -290, Width = 150, Tones = { rgb(255, 120, 96), rgb(222, 70, 96), rgb(255, 188, 130) }, Bands = { -0.45, -0.1, 0.25, 0.58 }, Ring = { rgb(255, 206, 140), rgb(255, 130, 160) }, Moons = 1, Tilt = 22 },
}

local function buildPlanets(zone: Instance, rng: Random)
	local sky = persistent(zone, "Planets")
	for index, planet in PLANETS do
		local r, tones = planet.Width / 2, planet.Tones
		local s: Site = { Parent = sky, At = CFrame.new(X0 + planet.X, planet.Y, planet.Z) * rad(planet.Tilt * 0.6, 0, planet.Tilt) }
		orb(s, planet.Width, 0, 0, 0, tones[1])
		-- Bands stand out a little, like the steps of a toy globe
		for order, height in planet.Bands or {} do
			local thick = r * (if order % 2 == 0 then 0.14 else 0.2)
			drum(s, r * math.sqrt(1 - height * height) * 2.05, thick, 0, height * r - thick / 2, 0, tones[order % 2 + 2])
		end
		-- Craters look toward the lane and back along it, where the eggs come from
		for order = 1, planet.Craters or 0 do
			local spin = order * 2.4
			local open = 0.25 + (order % 4) * 0.24
			local toLane = CFrame.lookAt(Vector3.new(planet.X, planet.Y, planet.Z), Vector3.new(planet.X - 260, 20, 0))
			local out = toLane * CFrame.Angles(0, 0, spin) * CFrame.Angles(open, 0, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
			local wide = r * rng:NextNumber(0.3, 0.52)
			local face: Site = { Parent = sky, At = out + Vector3.new(X0, 0, 0) }
			drum(face, wide, r * 0.09, 0, r * 0.93, 0, tones[3])
			drum(face, wide * 0.72, r * 0.09, 0, r * 0.945, 0, tones[2])
		end
		if planet.Ring then
			local parts = ring(s, CFrame.identity, r * 1.62, r * 0.36, r * 0.07, 16, planet.Ring)
			group(s, CFrame.identity, parts, "Turn", { Speed = 0.1, Always = true })
		end
		for order = 1, planet.Moons or 0 do
			-- A moon hangs on an arm that turns around the planet
			local reach = r * (if planet.Ring then 2.15 else 1.3 + order * 0.32)
			local wide = 18 + (index + order) % 3 * 6
			local arm = sub(s, 0, 0, 0, rad(12 * order, 0, 14 - order * 16))
			local color = if (index + order) % 2 == 0 then rgb(232, 224, 255) else rgb(255, 212, 160)
			group(arm, CFrame.identity, {
				orb(arm, wide, reach, 0, 0, color),
				drum(arm, wide * 0.42, wide * 0.1, reach + wide * 0.47, -wide * 0.05, 0, color:Lerp(tones[2], 0.4), rad(0, 0, 90)),
			}, "Turn", { Seed = index * 1.3 + order * 3.1, Speed = 0.34 / order, Always = true })
		end
	end
end

-- Big soft steps of light behind the ridges: { x, y, z, size, tones }
local function nebula(site: Site, s: number, low: Color3, high: Color3)
	for index, item in {
		{ 0, 0, 170, 60 }, { -90, -34, 120, 46 }, { 96, 30, 130, 48 }, { 40, 58, 86, 34 }, { -50, 46, 70, 30 }, { 160, 62, 64, 28 },
	} do
		block(site, item[3] * s, item[4] * s, 14 + index * 2, item[1] * s, item[2] * s, index % 3 * 6, low:Lerp(high, index / 7))
	end
end

local function buildSky(zone: Instance, rng: Random)
	local sky = persistent(zone, "Stars")
	for index, item in {
		{ 330, 250, 620, 1.1 }, { 860, 300, 660, 1.3 }, { 1330, 260, 640, 1.1 }, { 230, 260, -640, 1.1 }, { 640, 300, -660, 1.2 }, { 1080, 270, -640, 1.1 },
	} do
		local s: Site = { Parent = sky, At = CFrame.new(X0 + item[1], item[2], item[3]) * CFrame.Angles(0, if item[3] < 0 then math.pi else 0, 0) }
		if index % 2 == 0 then
			nebula(s, item[4], rgb(116, 58, 186), rgb(214, 110, 220))
		else
			nebula(s, item[4], rgb(66, 74, 196), rgb(110, 176, 240))
		end
	end
	local colors = { WHITE, rgb(190, 240, 255), rgb(255, 224, 160), rgb(255, 190, 245) }
	for index = 1, 50 do
		local side = if index % 2 == 0 then 1 else -1
		local z = side * rng:NextNumber(90, 560)
		local at = Vector3.new(X0 + 40 + (index - 0.5) / 50 * 2000, rng:NextNumber(330, 560), z)
		local size = rng:NextNumber(3, 6.5)
		brick(sky, "Star", Vector3.one * size, CFrame.new(at) * CFrame.Angles(0.6, 0.8, 0), colors[index % 4 + 1], NEON)
	end
	-- Shooting stars
	for index = 0, 5 do
		local side = if index % 2 == 0 then 1 else -1
		local from = Vector3.new(X0 + 330 + index * 250, 400, side * 90)
		local p = brick(sky, "Meteor", Vector3.new(2.4, 2.4, 54), CFrame.lookAlong(from, Vector3.new(-1, -0.42, side * 0.45)), if index % 3 == 0 then rgb(255, 236, 170) else rgb(190, 244, 255), NEON)
		move(p, "Meteor", { Seed = index * 0.29, Period = 7 + index % 3, Reach = 420, Always = true })
	end
	-- Satellites on their rounds, low enough to see
	for index = 0, 4 do
		local side = if index % 2 == 0 then -1 else 1
		local s: Site = { Parent = sky, At = CFrame.new(X0 + 230 + index * 255, 150 + index % 3 * 14, side * 190) }
		group(s, CFrame.identity, {
			block(s, 8, 8, 12, 46, -4, 0, GOLD[2]), block(s, 18, 1.2, 8, 33, -0.6, 0, COBALT[2]), block(s, 18, 1.2, 8, 59, -0.6, 0, COBALT[2]),
			drum(s, 9, 2, 46, 4.4, 0, HULL[3]), glow(s, 2.4, 2.4, 2.4, 46, -6.4, 0, PINK),
		}, "Turn", { Seed = index * 1.9, Speed = 0.2 })
	end
end

-- SPACESHIP -------------------------------------------------------------------
-- An old star freighter, 118 studs long, flying along -Z. It is parked at the
-- beginning of its route, behind the ridge; CosmicLife flies it.
local function buildShip(zone: Instance)
	local ship = persistent(zone, "Spaceship")
	local s: Site = { Parent = ship, At = CFrame.new(X0 + 60, 0, -480) }
	local parts: { BasePart } = {}
	local function add(p: BasePart)
		table.insert(parts, p)
	end
	-- Hull: dark keel, light body, blue back
	add(block(s, 18, 7, 74, 0, -13, 4, METAL_LOW))
	add(big(s, 27, 13, 70, 0, -7, 2, HULL[2]))
	add(block(s, 28.4, 3, 71.5, 0, -2, 2, ORANGE[2]))
	add(block(s, 21, 7, 52, 0, 5.6, 6, HULL[3]))
	add(block(s, 12, 5, 38, 0, 12, 10, COBALT[2]))
	-- Nose
	add(wedge(s, 25, 12, 22, 0, -7, -43.6, HULL[3]))
	add(wedge(s, 17, 6.4, 20, 0, -13, -42, METAL_LOW, rad(0, 0, 180)))
	add(wedge(s, 15, 8, 16, 0, 5.2, -26, CYAN[2]))
	add(block(s, 15.6, 8.6, 3, 0, 5, -17, COBALT[1]))
	add(glow(s, 11, 1.2, 0.8, 0, -4.8, -51.6, LIT))
	-- Lit windows in two rows
	for _, way in { -1, 1 } do
		for index = 0, 6 do
			add(glow(s, 0.8, 3, 4.4, way * 13.8, 1.8, -24 + index * 8, LIT))
			if index < 5 then
				add(glow(s, 0.8, 2.4, 3.4, way * 10.8, 8.4, -10 + index * 8, LIT))
			end
		end
		-- Swept wings with pods at the tips
		add(big(s, 26, 4, 28, way * 24, -5, 17, COBALT[2], rad(0, way * -16, 0)))
		add(block(s, 26.4, 1.4, 8, way * 25, -1.4, 8, ORANGE[2], rad(0, way * -16, 0)))
		add(block(s, 9, 9, 38, way * 39, -7.5, 20, HULL[3]))
		add(wedge(s, 9, 9, 12, way * 39, -7.5, -4.8, ORANGE[2]))
		add(glow(s, 10, 2, 12, way * 39, -4, 16, if way < 0 then PINK else BEAM))
		-- Tail fins lean outward
		add(wedge(s, 3.4, 25, 24, way * 12, 11, 30, ORANGE[2], rad(0, 0, way * -20)))
		add(block(s, 4, 4, 14, way * 16.4, 33, 36, HULL[3], rad(0, 0, way * -20)))
		-- Engines
		add(drum(s, 17, 34, way * 15, -18, 34, METAL, rad(90, 0, 0)))
		add(drum(s, 19, 6, way * 15, -4, 24, ORANGE[2], rad(90, 0, 0)))
		add(drum(s, 19, 6, way * 15, -4, 46, HULL[2], rad(90, 0, 0)))
		add(drum(s, 14, 2, way * 15, -2, 51.4, DARK, rad(90, 0, 0)))
		-- Panels along the side
		add(block(s, 1.4, 6, 14, way * 13.6, -8.4, -18, HULL[1]))
		add(block(s, 1.4, 6, 16, way * 13.6, -8.4, 6, COBALT[2]))
	end
	add(drum(s, 19, 26, 0, -9, 38, METAL_LOW, rad(90, 0, 0)))
	add(drum(s, 21, 6, 0, 1, 49, GOLD[2], rad(90, 0, 0)))
	add(drum(s, 15, 2, 0, 3, 52.4, DARK, rad(90, 0, 0)))
	-- Belly lamp and a dish on the back
	add(drum(s, 13, 3, 0, -15.4, -14, HULL[1]))
	add(drum(s, 9, 2, 0, -16.6, -14, BEAM, nil, NEON))
	add(block(s, 3, 6, 3, 0, 17, 0, METAL))
	add(drum(s, 14, 2.4, 0, 23, -1, HULL[3], rad(-35, 0, 0)))
	group(s, CFrame.identity, parts, "Ship", { Lag = 0, Offset = Vector3.zero, Always = true })
	-- Flames: a wide blue one with a white heart, sliding in and out
	for index, x in { -15, 0, 15 } do
		local offset = Vector3.new(x, if x == 0 then 4 else -1, 53)
		local at = CFrame.new(offset)
		local flame = sub(s, offset.X, offset.Y, offset.Z)
		group(s, at, {
			block(flame, 9.6, 9.6, 14, 0, -4.8, 4, BEAM, rad(0, 0, 45), NEON),
			block(flame, 6, 6, 24, 0, -3, 5, WHITE:Lerp(BEAM, 0.3), nil, NEON),
		}, "Flame", { Seed = index * 2, Lag = 0, Offset = offset, Reach = 7, Always = true })
	end
	-- Two small escorts, a little behind and to the sides
	for _, way in { -1, 1 } do
		local at = Vector3.new(way * 40, 22 + way * 6, 0)
		local e: Site = { Parent = ship, At = CFrame.new(X0 + 60, 0, -480 - way * 60) }
		group(e, CFrame.identity, {
			big(e, 9, 7, 24, 0, -3.5, 2, HULL[3]), wedge(e, 8, 6.4, 13, 0, -3.4, -16, ORANGE[2]), wedge(e, 5.6, 4, 8, 0, 3.2, -4, CYAN[2]),
			block(e, 32, 2, 11, 0, -1.6, 7, COBALT[2]), block(e, 3, 7, 16, -15, -3, 5, ORANGE[2]), block(e, 3, 7, 16, 15, -3, 5, ORANGE[2]),
			wedge(e, 2, 9, 9, 0, 3, 9, ORANGE[2]), block(e, 7, 5, 4, 0, -2.6, 15, DARK), glow(e, 5, 3.4, 9, 0, -1.8, 18, PINK),
		}, "Ship", { Lag = if way < 0 then 0.9 else 1.5, Offset = at, Always = true })
	end
end

-- BACKDROP --------------------------------------------------------------------
-- Behind the finish wall. X here is from the end of the biome.
local function buildBackdrop(zone: Instance, rng: Random)
	local far = persistent(zone, "Backdrop")
	-- The ground rises in steps, so there is no hole behind the wall
	local steps = { { 34, 250, 28 }, { 150, 400, 37 }, { 320, 895, 48 } }
	for index, step in steps do
		box(far, "Ground", Vector3.new(X1 + step[1], LANE_Y - 1, -640), Vector3.new(X1 + step[2], step[3], 640), if index % 2 == 0 then rgb(98, 74, 186) else rgb(82, 60, 164))
	end
	-- Mountains form a funnel toward the hole; the last row closes the horizon
	for _, side in { -1, 1 } do
		for index = 0, 9 do
			local x, z = 48 + index * 84, 116 + (9 - index) * 16 + rng:NextNumber(-12, 12)
			local wide, high = rng:NextNumber(96, 124), rng:NextNumber(74, 116) + index * 3
			local s: Site = { Parent = far, At = CFrame.new(X1 + x, 20, side * (z + wide / 2)) * CFrame.Angles(0, if side < 0 then math.pi else 0, 0) }
			local tone = if index % 2 == 0 then rgb(118, 82, 204) else rgb(140, 98, 224)
			block(s, 86, high, wide, 0, 0, 0, tone)
			wedge(s, wide, high * 0.5, 43, -21, high - 0.4, 0, tone:Lerp(WHITE, 0.16), CFrame.Angles(0, -math.pi / 2, 0))
			wedge(s, wide, high * 0.5, 43, 21, high - 0.4, 0, tone:Lerp(WHITE, 0.3), CFrame.Angles(0, math.pi / 2, 0))
		end
		for index = 0, 5 do
			local high = 96 + index * 16 + rng:NextNumber(0, 20)
			block({ Parent = far, At = CFrame.new(X1 + 850 - index % 2 * 9, 40, side * (32 + index * 66)) }, 60, high, 72, 0, 0, 0, if index % 2 == 0 then rgb(112, 78, 200) else rgb(132, 94, 218))
		end
	end
	-- Giant crystals beside the finish, leaning toward the light
	for _, side in { -1, 1 } do
		local s: Site = { Parent = far, At = CFrame.new(X1 + 66, 24, side * 104) }
		crystal(s, 24, 116, 0, 0, side * 8, if side < 0 then CYAN else MAGENTA, rad(side * 8, 45, 0))
		crystal(s, 17, 76, -14, 0, side * -10, if side < 0 then VIOLET else GOLD, rad(side * -14, 45, 0))
	end

	-- The black hole. The core stays dark; everything around it is bright.
	local at = CFrame.new(X1 + 520, 325, 0)
	local s: Site = { Parent = far, At = at }
	orb(s, 236, 0, 0, 0, rgb(18, 8, 44))
	local facing = CFrame.Angles(0, 0, math.pi / 2) -- rings that look down the lane
	for _, p in ring(s, facing * CFrame.new(0, 4, 0), 120, 7, 6, 26, { rgb(255, 240, 190) }) do
		p.Material = NEON
	end
	local rings: { { any } } = {
		{ 146, 34, 16, 24, 0.07, -26, GOLD[3], rgb(255, 196, 92), rgb(255, 222, 130) },
		{ 188, 36, 14, 24, -0.05, -40, rgb(255, 140, 120), rgb(244, 96, 150), rgb(255, 120, 190) },
		{ 232, 34, 12, 26, 0.035, -54, rgb(206, 96, 226), rgb(150, 92, 240), rgb(178, 120, 255) },
	}
	for _, item in rings do
		-- Each lies a little farther back than the one inside it
		local place = facing * CFrame.new(0, item[6], 0)
		local parts = ring(s, place, item[1], item[2], item[3], item[4], { item[7], item[8], item[9], item[8] })
		group(s, place, parts, "Turn", { Speed = item[5], Always = true })
	end
	-- Loose pieces falling in
	local outer = facing * CFrame.new(0, -30, 0)
	local loose: { BasePart } = {}
	for index = 1, 10 do
		local place = s.At * outer * CFrame.Angles(0, index * 0.628, 0) * CFrame.new(270 + index % 3 * 16, 0, 0) * rad(index * 30, index * 50, 0)
		table.insert(loose, brick(far, "Loose", Vector3.new(16, 11, 26) * (0.7 + index % 3 * 0.3), place, if index % 2 == 0 then VIOLET[2] else CYAN[2]))
	end
	group(s, outer, loose, "Turn", { Speed = 0.09, Always = true })
	-- The disc crosses in front of the core
	local tilt = CFrame.Angles(0.2, 0, 0) * CFrame.Angles(0, 0, 0.5)
	local inner = ring(s, tilt, 178, 40, 10, 26, { GOLD[3], rgb(255, 206, 104) })
	for _, p in ring(s, tilt, 154, 6, 5, 20, { rgb(255, 236, 170) }) do
		p.Material = NEON
		table.insert(inner, p)
	end
	group(s, tilt, inner, "Turn", { Speed = 0.16, Always = true })
	local wide = ring(s, tilt, 232, 62, 6, 26, { rgb(255, 164, 84), rgb(255, 118, 128), rgb(255, 184, 100), rgb(240, 96, 164) })
	group(s, tilt, wide, "Turn", { Speed = 0.1, Always = true })

	-- Pale clouds behind it all
	for index, item in { { -330, 330, 1.7 }, { 340, 360, 1.7 }, { -120, 560, 1.4 }, { 180, 590, 1.3 } } do
		local cloud: Site = { Parent = far, At = CFrame.new(X1 + 850, item[2], item[1]) * CFrame.Angles(0, -math.pi / 2, 0) }
		nebula(cloud, item[3], rgb(92, 70, 200), if index % 2 == 0 then rgb(196, 104, 224) else rgb(104, 150, 240))
	end
end

-- NEAR SCENERY ----------------------------------------------------------------
-- Small things at the foot of the wall. z = 0 is the wall, -12 the closest to
-- the lane they may come.
type Small = (site: Site, rng: Random) -> ()

local function smallCrystals(s: Site, rng: Random)
	local tones = CRYSTALS[rng:NextInteger(1, #CRYSTALS)]
	block(s, 13, 3, 8, 0, -0.5, -4, STONE[1], rad(0, 12, 0))
	crystal(s, 4, 15, 0, 1, -4, tones, rad(0, 0, 4) * rad(0, 40, 0))
	crystal(s, 2.8, 9, -4.4, 1, -5, tones, rad(0, 0, 20) * rad(0, 40, 0))
	crystal(s, 2.8, 8, 4.6, 1, -4.6, tones, rad(0, 0, -18) * rad(0, 40, 0))
end

local LEFT_FOOT: { Small } = {
	function(s) -- a hatch into the rock
		block(s, 18, 17, 3, 0, 0, -1, METAL)
		block(s, 12, 13, 1, 0, 0, -2.6, DARK)
		block(s, 21, 3.4, 5, 0, 16.6, -1.6, ORANGE[2])
		glow(s, 7, 1.4, 1, 0, 14.2, -2.9, LIT)
		glow(s, 1, 11, 0.6, -7.4, 1, -2.7, BEAM)
		glow(s, 1, 11, 0.6, 7.4, 1, -2.7, BEAM)
		block(s, 14, 1.2, 7, 0, -0.1, -5, HULL[1])
	end,
	function(s, rng) -- moon rocks
		block(s, 11, 8, 8, -2, -0.5, -4, ROCK[2], rad(4, rng:NextNumber(0, 40), 8))
		block(s, 7, 5, 7, 5.5, -0.5, -5.4, ROCK[1], rad(0, 30, -6))
		block(s, 6, 4, 5, -3, 7, -3.6, ROCK[3], rad(0, 25, 10))
	end,
	function(s) -- pipes with a valve
		block(s, 30, 3, 3, 0, 5, -2, HULL[1])
		block(s, 30, 3, 3, 0, 11, -2, ORANGE[2])
		block(s, 7, 14, 5.4, 0, 2, -2.4, METAL)
		block(s, 4, 8, 4, -13, -0.2, -2, METAL_LOW)
		block(s, 4, 8, 4, 13, -0.2, -2, METAL_LOW)
		glow(s, 3.4, 3.4, 1, 0, 8, -5.4, BEAM)
	end,
	function(s) -- crates
		block(s, 8, 7, 7, -4, 0, -5, GOLD[1])
		block(s, 8.6, 1.4, 7.6, -4, 5.6, -5, GOLD[2])
		block(s, 7, 6, 6, 4.6, 0, -5.6, COBALT[2], rad(0, 14, 0))
		block(s, 7.6, 1.3, 6.6, 4.6, 4.8, -5.6, COBALT[3], rad(0, 14, 0))
		block(s, 6, 5, 5.6, -3, 7, -5, HULL[2], rad(0, -12, 0))
	end,
	function(s) -- a generator with a cable up the wall
		block(s, 15, 9, 8, 0, 0, -5, HULL[2])
		block(s, 16, 2, 9, 0, 8.8, -5, COBALT[2])
		glow(s, 8, 3, 0.6, -2, 3.4, -9.2, BEAM)
		drum(s, 5, 6, 4, 10.4, -5, METAL)
		block(s, 2, 25, 2, 10, 2, -0.8, DARK)
		block(s, 4, 2, 3, 10, 14, -1, ORANGE[2])
		block(s, 5, 2, 2, 8, 1.8, -3, DARK)
	end,
}

local RIGHT_FOOT: { Small } = {
	smallCrystals,
	function(s, rng) -- a glowing plant with three lamps
		for index, item in { { 0, 14, 0 }, { -4, 9, 16 }, { 4.4, 10, -15 } } do
			local stem = sub(s, item[1] :: number, 0, -5, rad(0, 0, item[3] :: number))
			block(stem, 1.8, item[2] :: number, 1.8, 0, -0.5, 0, rgb(48, 150, 160))
			block(stem, 6.4, 2.4, 6.4, 0, item[2] :: number, 0, rgb(70, 214, 190), rad(0, 20, 0))
			glow(stem, 3.4, 2.6, 3.4, 0, (item[2] :: number) - 2, 0, if index == 1 then PINK else BEAM, rad(0, 40, 0))
		end
		block(s, 10, 2, 7, 0, -0.4, -5, STONE[1], rad(0, rng:NextNumber(-20, 20), 0))
	end,
	function(s) -- an old standing stone with bars of light
		block(s, 12, 3, 8, 0, -0.4, -4.4, STONE[1])
		local lean = sub(s, 0, 2, -4.4, rad(0, 0, 6))
		block(lean, 8, 17, 5, 0, 0, 0, rgb(168, 148, 232))
		block(lean, 9.4, 3, 6.4, 0, 16, 0, GOLD[2])
		glow(lean, 3.6, 3.6, 0.6, 0, 10, -2.6, BEAM, rad(0, 0, 45))
		glow(lean, 5, 1.2, 0.6, 0, 6.4, -2.6, BEAM)
		glow(lean, 3, 1.2, 0.6, 0, 3.8, -2.6, BEAM)
	end,
	function(s) -- a small cave with a light in it
		block(s, 15, 16, 1.4, 0, 0, -0.6, DARK)
		block(s, 6, 17, 6, -8.6, -0.5, -2, STONE[2], rad(0, 10, -5))
		block(s, 6, 16, 6, 8.6, -0.5, -2, STONE[1], rad(0, -8, 6))
		block(s, 24, 6, 7, 0, 14.6, -2, STONE[3], rad(0, 0, 3))
		crystal(s, 4, 11, 1, -0.2, -3, CYAN, rad(0, 40, -6))
	end,
	function(s) -- shelf mushrooms up the wall
		for index = 0, 2 do
			local x, y = -5 + index * 5, 5 + index * 7
			block(s, 13 - index * 2, 2.4, 9 - index, x, y, -3.6, if index % 2 == 0 then MAGENTA[2] else VIOLET[2])
			block(s, 9 - index * 2, 1.6, 7 - index, x, y + 2.2, -3, if index % 2 == 0 then MAGENTA[3] else VIOLET[3])
			glow(s, 8 - index, 0.8, 5, x, y - 0.7, -3, PINK)
		end
	end,
}

-- Things on top of the wall, in the first 14 studs behind the edge
local LEFT_TOP: { Small } = {
	function(s, rng)
		dish(s, 13, 9, 0, 0, 0, rng:NextNumber(0, 6))
	end,
	function(s, rng) -- boulder
		block(s, 13, 9, 10, 0, -0.5, 0, ROCK[2], rad(0, rng:NextNumber(-30, 30), 6))
		block(s, 8, 5, 7, -3, 8, 0, ROCK[3], rad(0, 20, -4))
		block(s, 7, 5, 7, 8, -0.5, -1, ROCK[1], rad(0, 35, 0))
	end,
	function(s) -- mast with lamps
		block(s, 7, 3, 7, 0, -0.5, 0, METAL_LOW)
		block(s, 2.6, 26, 2.6, 0, 2, 0, METAL)
		block(s, 12, 2, 2, 0, 20, 0, ORANGE[2])
		block(s, 8, 2, 2, 0, 14, 0, ORANGE[2])
		beacon(s, 3.4, 0, 28, 0, ORANGE[2])
	end,
	function(s) -- solar panel
		block(s, 3, 9, 3, 0, 0, 1, METAL)
		block(s, 17, 1.6, 12, 0, 9, 0, HULL[2], rad(-34, 0, 0))
		block(s, 15, 1.4, 10, 0, 9.9, -0.6, COBALT[2], rad(-34, 0, 0))
	end,
	function(s) -- small dome
		drum(s, 14, 4, 0, -0.5, 0, COBALT[2])
		orb(s, 12.4, 0, 3.4, 0, HULL[3])
		glow(s, 4, 2.4, 1, 0, 0.8, -6.8, LIT)
	end,
}

local RIGHT_TOP: { Small } = {
	function(s, rng)
		placeNamed(s.Parent, "GlitchVoidCrystalTree", s.At * CFrame.Angles(0, rng:NextNumber(-1, 1), 0), rng:NextNumber(1, 1.4), { Glow = PINK })
	end,
	function(s) -- a big glowing mushroom that sways
		local stem = block(s, 4.6, 15, 4.6, 0, -0.5, 0, rgb(206, 196, 250))
		group(s, CFrame.identity, {
			stem, block(s, 19, 4, 19, 0, 13, 0, CYAN[1]), block(s, 15, 4, 15, 0, 16.4, 0, CYAN[2], rad(0, 20, 0)), block(s, 8, 3, 8, 0, 20, 0, CYAN[3]),
			glow(s, 11, 1, 11, 0, 12.4, 0, BEAM),
		}, "Sway", { Seed = s.At.X })
	end,
	function(s, rng)
		local tones = CRYSTALS[rng:NextInteger(1, #CRYSTALS)]
		crystal(s, 6, 25, 0, -1, 0, tones, rad(0, 0, 7) * rad(0, 40, 0))
		crystal(s, 4.4, 15, -6, -1, -1, tones, rad(0, 0, 20) * rad(0, 40, 0))
	end,
	function(s, rng) -- a rock that never fell
		local x = s.At.X
		block(s, 10, 3, 9, 0, -0.5, 0, STONE[1])
		group(s, CFrame.new(0, 13, 0), {
			block(s, 10, 6, 9, 0, 9, 0, STONE[2]), block(s, 11, 3, 10, 0, 14.6, 0, rgb(96, 226, 200)), block(s, 6, 4, 5, 0, 5.4, 0, STONE[1]),
			glow(s, 3, 2, 3, 0, 3.8, 0, PINK),
		}, "Bob", { Seed = x + rng:NextNumber(0, 6), Speed = 0.8, Reach = 1.8 })
	end,
}

local function buildNear(chunkAt: Chunks, side: number, rng: Random)
	local rock = if side < 0 then ROCK else STONE
	local yaw = CFrame.Angles(0, if side < 0 then math.pi else 0, 0)
	local function siteAt(offset: number, y: number, z: number): Site
		return { Parent = chunkAt(X0 + offset), At = CFrame.new(X0 + offset, y, side * z) * yaw }
	end

	-- A pale kerb and landing lights show where the lane ends
	for offset = 25, LENGTH - 24, 50 do
		block(siteAt(offset, LANE_Y, WALL_Z), 49, 1.6, 2.4, 0, -0.2, -1.2, rock[3])
	end
	for offset = 25, LENGTH - 20, 25 do
		local s = siteAt(offset, LANE_Y, WALL_Z)
		block(s, 4, 3, 3.4, 0, -0.2, -1.8, METAL_LOW)
		glow(s, 2.4, 1.2, 2, 0, 2.8, -1.8, if side < 0 then BEAM else PINK)
	end
	-- Uneven bricks on the wall
	for offset = 9, LENGTH - 9, 21 do
		local high = rng:NextInteger(0, 3) * 7
		block(siteAt(offset, LANE_Y, WALL_Z), rng:NextNumber(9, 17), rng:NextNumber(5, 9), 2, rng:NextNumber(-3, 3), high + 1, -0.2, rock[rng:NextInteger(1, 3)]:Lerp(style.WallA, 0.3))
	end
	-- The edge of the wall: a thick pale crust with longer darker pieces under it
	local count = 126
	local wide = LENGTH / count
	for index = 1, count do
		local s = siteAt((index - 0.5) * wide, SHELF_Y, WALL_Z)
		if index % 2 == 0 then
			local h = rng:NextNumber(3, 5)
			block(s, wide + 1, h, 4, 0, 0.3 - h, -0.4, rock[3])
		elseif side < 0 or index % 3 ~= 0 then
			local h = rng:NextNumber(5.5, 10)
			block(s, wide + 0.4, h, 3, 0, 0.15 - h, -0.2, rock[2])
		else
			-- Crystal hangs out of the rock on the alien side
			block(s, wide + 0.4, 6, 3, 0, -5.85, -0.2, rock[2])
			crystal(s, 4.4, rng:NextNumber(12, 17), 0, -4, -1, if index % 2 == 1 and index % 9 == 0 then CYAN else MAGENTA, rad(180, 40, 0))
		end
	end

	local foot, top = if side < 0 then LEFT_FOOT else RIGHT_FOOT, if side < 0 then LEFT_TOP else RIGHT_TOP
	local function pickOther(last: number, count: number): number -- never the same twice in a row
		return (last + rng:NextInteger(1, count - 1) - 1) % count + 1
	end
	local low, high = 1, 1
	for offset = 58, LENGTH - 16, 33 do
		low, high = pickOther(low, #foot), pickOther(high, #top)
		foot[low](siteAt(offset + rng:NextNumber(-3, 3), LANE_Y, WALL_Z), rng)
		local x = offset + 15
		if not (side > 0 and math.abs(x - 992) < 34) and not (side < 0 and math.abs(x - 805) < 30) then -- keeps the cavern and the crater in view
			top[high](siteAt(offset + 15 + rng:NextNumber(-3, 3), SHELF_Y, WALL_Z + 9), rng)
		end
	end

	-- Big loose things on the hills wherever no landmark stands
	local function getGround(offset: number, z: number): number
		for _, stretch in STRETCHES[side] do
			if offset <= stretch.To then
				local y = SHELF_Y
				for _, step in stretch.Steps do
					if z >= step[1] then
						y = step[2]
					end
				end
				return y
			end
		end
		return SHELF_Y
	end
	for _, row in { { 112, 39, 0.9 }, { 152, 44, 1.25 }, { 196, 50, 1.6 }, { 238, 54, 2.1 }, { 270, 62, 2.6 } } do
		local z, gap, s = row[1], row[2], row[3]
		for offset = 44 + z % 17, LENGTH - 14, gap do
			local x, deep = offset + rng:NextNumber(-6, 6), z + rng:NextNumber(-5, 5)
			local free = true
			for _, area in CLEAR[side] do
				if x > area[1] - 6 and x < area[2] + 6 and deep > area[3] - 6 and deep < area[4] + 8 then
					free = false
				end
			end
			if free then
				local site = siteAt(x, getGround(x, deep), deep)
				local pick = rng:NextInteger(1, 5)
				if side > 0 and pick < 5 then
					local tones = CRYSTALS[rng:NextInteger(1, #CRYSTALS)]
					crystal(site, 8 * s, 27 * s * rng:NextNumber(0.8, 1.2), 0, -1, 0, tones, rad(0, 0, rng:NextNumber(-12, 12)) * rad(0, 40, 0))
				elseif side < 0 and pick == 1 and gap >= 50 then
					block(site, 4 * s, 34 * s, 4 * s, 0, -1, 0, METAL)
					block(site, 16 * s, 3 * s, 3 * s, 0, 24 * s, 0, ORANGE[2])
					block(site, 10 * s, 3 * s, 3 * s, 0, 17 * s, 0, HULL[2])
					glow(site, 4 * s, 3 * s, 4 * s, 0, 33 * s, 0, if x % 2 < 1 then PINK else BEAM)
				elseif side < 0 and pick == 2 then
					drum(site, 25 * s, 6 * s, 0, -1, 0, if gap > 45 then ORANGE[2] else COBALT[2])
					orb(site, 22 * s, 0, 5 * s, 0, HULL[2])
					glow(site, 7 * s, 4 * s, 2, 0, 6 * s, -11 * s, LIT)
				else
					block(site, 20 * s, 13 * s, 16 * s, 0, -1, 0, rock[2], rad(0, rng:NextNumber(-30, 30), 5))
					block(site, 13 * s, 8 * s, 11 * s, -2 * s, 11 * s, 0, rock[3], rad(0, rng:NextNumber(-30, 30), -4))
					block(site, 10 * s, 9 * s, 10 * s, 12 * s, -1, -2, rock[1], rad(0, 30, 0))
				end
			end
		end
	end
end

-- BIOME -----------------------------------------------------------------------
function CosmicBuilder.build(parent: Instance, scenery: Instance): Folder
	local zone = Instance.new("Folder")
	zone.Name = `Biome{INDEX}_{BIOME.Name}`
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
	local function landmark(name: string, offset: number, y: number, z: number): (Site, Site)
		local at = CFrame.new(X0 + offset, y, z) * CFrame.Angles(0, if z < 0 then math.pi else 0, 0)
		return { Parent = persistent(zone, name), At = at }, { Parent = details, At = at }
	end
	local far, near = landmark("MoonBase", 200, PLATEAU_Y, -148)
	moonBase(far, near)
	far, near = landmark("Rocket", 575, PLATEAU_Y, -152)
	rocketSite(far, near)
	far, near = landmark("Crater", 805, PLATEAU_Y, -156)
	crater(far, near, rng)
	far, near = landmark("Observatory", 1042, 54, -156)
	observatory(far, near)
	far, near = landmark("LostSatellite", 1290, PLATEAU_Y, -148)
	lostSatellite(far, near, rng)

	far, near = landmark("CrystalForest", 190, 52, 138)
	crystalForest(far, near, rng)
	far, near = landmark("FloatingIslands", 470, PLATEAU_Y, 158)
	floatingIslands(far, near)
	far, near = landmark("Temple", 745, PLATEAU_Y, 146)
	temple(far, near)
	far, near = landmark("Cavern", 992, PLATEAU_Y, 134)
	cavern(far, near)
	far, near = landmark("StarWhale", 1268, PLATEAU_Y, 146)
	starWhale(far, near)
	spread(details, chunkAt)

	buildGateway(zone)
	buildPlanets(zone, rng)
	buildSky(zone, rng)
	buildShip(zone)
	buildBackdrop(zone, rng)
	zone.Parent = parent
	return zone
end

return CosmicBuilder
