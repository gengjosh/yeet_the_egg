--!strict
-- SunkenKingdomBuilder: biome 8, x 6500 to 8000. A bright sea floor.
-- Map folder: YeetMap.Biome8_SunkenKingdom. See docs/AGENTS.md.
--   left   (z < 0) the old kingdom: shipwreck, leaning king, palace, aqueduct, round temple
--   right  (z > 0) the wild reef: giant coral, kelp forest, clams, vents, nautilus
--   above  rock arches over the lane, a whale with her calf, shoals, sunbeams,
--          and the water's surface with boats on it
-- X is given from the start of the biome ("offset") unless a comment says so.
-- Moving things are tagged "SunkenKingdomMover" and moved by SunkenKingdomLife.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BiomeBuilder = require(script.Parent.BiomeBuilder)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)

local SunkenKingdomBuilder = {}

local brick, box, solid, persistent = BiomeBuilder.brick, BiomeBuilder.box, BiomeBuilder.solid, BiomeBuilder.persistent
local zRange, placeNamed = BiomeBuilder.zRange, BiomeBuilder.placeNamed

local INDEX = 8
local style = Config.getStyle(INDEX)
local rgb = Color3.fromRGB
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local WHITE = Color3.new(1, 1, 1)

-- Tones run from low (dark) to top (light)
type Tones = { Color3 }
local PINK: Tones = { rgb(206, 44, 116), rgb(255, 92, 152), rgb(255, 172, 200) }
local ORANGE: Tones = { rgb(214, 78, 30), rgb(255, 128, 48), rgb(255, 190, 104) }
local YELLOW: Tones = { rgb(226, 146, 24), rgb(255, 204, 54), rgb(255, 236, 142) }
local VIOLET: Tones = { rgb(106, 56, 190), rgb(158, 96, 244), rgb(212, 170, 255) }
local RED: Tones = { rgb(176, 32, 60), rgb(240, 66, 78), rgb(255, 144, 132) }
local CORALS = { PINK, ORANGE, VIOLET, YELLOW, RED, PINK, VIOLET }
local ROCK: Tones = { rgb(34, 96, 134), rgb(50, 134, 162), rgb(92, 182, 190) }
local SAND: Tones = { rgb(198, 170, 116), rgb(230, 208, 150), rgb(250, 236, 190) }
local STONE: Tones = { rgb(110, 164, 180), rgb(168, 212, 212), rgb(228, 246, 236) } -- the kingdom's marble
local GOLD: Tones = { rgb(212, 128, 30), rgb(255, 192, 50), rgb(255, 232, 140) }
local DOME: Tones = { rgb(20, 120, 150), rgb(30, 178, 186), rgb(120, 232, 218) }
local WOOD: Tones = { rgb(96, 58, 50), rgb(140, 88, 62), rgb(184, 126, 82) }
local KELP: Tones = { rgb(24, 116, 84), rgb(48, 164, 92), rgb(130, 210, 96) }
local WHALE: Tones = { rgb(38, 66, 146), rgb(62, 106, 200), rgb(112, 164, 238) }
local BELLY: Tones = { rgb(168, 204, 230), rgb(214, 236, 246), rgb(244, 252, 255) }
local DARK = rgb(16, 40, 74) -- openings
local METAL_ANCHOR = rgb(70, 92, 124)
local LIT, AQUA = rgb(255, 224, 120), rgb(110, 255, 232) -- neon
local BUBBLE = rgb(214, 248, 255)

-- LAYOUT (studs)
local BIOME = GameConfig.Biomes[INDEX]
local X0, X1 = BIOME.Start / GameConfig.MetersPerStud, BIOME.End / GameConfig.MetersPerStud
local LENGTH = X1 - X0
local LANE_Y = GameConfig.getGroundY(X0)
local WALL_Z = Config.LaneHalfWidth
local SHELF_Y = BiomeBuilder.terraceY(0)
local OUTER_Z = Config.HillOuterZ
local RIDGE_Z = 288 -- the reef that closes the view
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
		{ To = 320, Steps = { { 75, 29 }, { 94, 39 }, { 214, 60 }, { 252, 78 } } },
		{ To = 585, Steps = { { 75, 29 }, { 90, 39 }, { 206, 54 }, { 246, 84 } } },
		{ To = 960, Steps = { { 75, 29 }, { 92, 39 }, { 236, 58 }, { 264, 72 } } },
		{ To = 1215, Steps = { { 75, 29 }, { 88, 42 }, { 122, 54 }, { 200, 70 }, { 250, 90 } } },
		{ To = 1450, Steps = { { 75, 29 }, { 94, 39 }, { 212, 56 }, { 252, 76 } } },
		{ To = 1500, Steps = EDGE_STEPS },
	},
	[1] = {
		{ To = 45, Steps = EDGE_STEPS },
		{ To = 310, Steps = { { 75, 29 }, { 92, 39 }, { 200, 58 }, { 246, 82 } } },
		{ To = 600, Steps = { { 75, 29 }, { 90, 41 }, { 130, 52 }, { 186, 66 }, { 240, 86 } } },
		{ To = 900, Steps = { { 75, 29 }, { 96, 39 }, { 216, 56 }, { 254, 78 } } },
		{ To = 1180, Steps = { { 75, 29 }, { 90, 42 }, { 116, 52 }, { 196, 68 }, { 244, 88 } } },
		{ To = 1450, Steps = { { 75, 29 }, { 94, 39 }, { 214, 58 }, { 256, 74 } } },
		{ To = 1500, Steps = EDGE_STEPS },
	},
}

-- Room the landmarks need: { from, to, |z| from, |z| to }. Loose scenery stays out.
local CLEAR: { [number]: { { number } } } = {
	[-1] = { { 100, 310, 92, 196 }, { 410, 550, 90, 190 }, { 665, 945, 90, 236 }, { 1000, 1200, 120, 196 }, { 1262, 1412, 92, 214 } },
	[1] = { { 85, 300, 92, 200 }, { 385, 575, 92, 186 }, { 650, 880, 94, 214 }, { 950, 1140, 92, 194 }, { 1230, 1400, 94, 212 } },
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

local function beam(site: Site, from: Vector3, to: Vector3, width: number, color: Color3): Part
	return brick(site.Parent, "Beam", Vector3.new(width, width, (to - from).Magnitude), site.At * CFrame.lookAt((from + to) / 2, to), color)
end

-- A smaller place inside another one.
local function sub(site: Site, x: number, y: number, z: number, turn: CFrame?): Site
	return { Parent = site.Parent, At = site.At * CFrame.new(x, y, z) * (turn or CFrame.identity) }
end

local function rad(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- MOVING THINGS ---------------------------------------------------------------
local function move(p: BasePart, motion: string, attributes: { [string]: any }?)
	p:SetAttribute("Motion", motion)
	for key, value in attributes or {} do
		p:SetAttribute(key, value)
	end
	CollectionService:AddTag(p, "SunkenKingdomMover")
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

-- A column of rising bubbles, all alike and evenly spaced: sliding it up by one
-- gap looks endless. Each bubble sits a bit further round, so it also winds.
local WIND = 1.1 -- radians from one bubble to the next; SunkenKingdomLife turns it by the same
local function bubbles(site: Site, size: number, count: number, gap: number, x: number, y: number, z: number, speed: number)
	local parts: { BasePart } = {}
	for index = 1, count do
		local angle = index * WIND
		local ball = orb(site, size, x + math.cos(angle) * size * 0.8, y + (index - 1.6) * gap, z - math.sin(angle) * size * 0.8, BUBBLE, SMOOTH)
		ball.Transparency = 0.35
		table.insert(parts, ball)
	end
	group(site, CFrame.new(x, y, z), parts, "Rise", { Seed = (x * 0.37 + z * 0.11) % 1, Speed = speed / gap, Gap = gap, Wind = WIND })
end

-- One fish, nose along -Z, `s` studs long. Returns its parts.
local function fish(site: Site, s: number, x: number, y: number, z: number, tones: Tones, parts: { BasePart })
	table.insert(parts, block(site, s * 0.24, s * 0.46, s * 0.56, x, y - s * 0.23, z - s * 0.08, tones[2]))
	if s > 8 then
		table.insert(parts, block(site, s * 0.3, s * 0.28, s * 0.26, x, y - s * 0.16, z - s * 0.36, tones[3]))
	end
	table.insert(parts, wedge(site, s * 0.12, s * 0.46, s * 0.34, x, y - s * 0.23, z + s * 0.34, tones[1]))
end

-- A shoal: two small groups that swim the same ellipse a moment apart.
-- Low ones must stay behind |z| 64, the others above y 95.
local SHOAL = { { 0, 0, 0 }, { 0.8, 0.5, 0.9 }, { -0.9, -0.3, 1 } }
local function shoal(site: Site, s: number, x: number, y: number, z: number, wide: number, deep: number, speed: number, tones: Tones, always: boolean?)
	for index = 0, 1 do
		local parts: { BasePart } = {}
		for slot = 1, 3 do
			local item = SHOAL[slot]
			fish(site, s * (1 - slot * 0.06), x + item[1] * s * (if index == 1 then -1 else 1), y + item[2] * s, z + item[3] * s, if slot == 3 then { tones[1], tones[3], tones[3] } else tones, parts)
		end
		group(site, CFrame.new(x, y, z), parts, "Swim", { Seed = site.At.X % 6 - index * 1.9 * s / math.max(wide, deep) * math.sign(speed), Wide = wide, Deep = deep, Speed = speed, Always = always })
	end
end

-- CORAL -----------------------------------------------------------------------
-- Every kind is about `s` studs tall and stands on y = 0. Below LARGE it is made
-- of about half the parts: there are hundreds of those.
local LARGE = 40
local function branchCoral(site: Site, s: number, tones: Tones)
	local fork = Vector3.new(0, s * 0.34, 0)
	beam(site, Vector3.new(0, -s * 0.05, 0), fork, s * 0.21, tones[1]).CastShadow = s > 25
	for index, item in { { -0.34, 0.68, 0.06, 0.16 }, { 0.32, 0.76, -0.1, 0.16 }, { 0.02, 0.9, 0.14, 0.14 } } do
		local elbow = Vector3.new(item[1], item[2], item[3]) * s
		beam(site, fork - Vector3.new(0, s * 0.05, 0), elbow, item[4] * s, tones[if s < 16 and index == 2 then 3 else 2])
		if s < 16 then
			continue
		elseif s < LARGE then
			block(site, s * 0.17, s * 0.2, s * 0.17, elbow.X * 1.06, elbow.Y - s * 0.05, elbow.Z, tones[3], rad(0, 30 * index, item[1] * -40))
			continue
		end
		for way = -1, 1, 2 do
			local tip = elbow + Vector3.new(way * 0.13 + item[1] * 0.4, 0.2 + index * 0.02 - way * 0.05, way * item[3] * 0.8) * s
			beam(site, elbow - Vector3.new(0, s * 0.03, 0), tip, s * 0.1, tones[if way > 0 then 3 else 2])
			block(site, s * 0.13, s * 0.09, s * 0.13, tip.X, tip.Y - s * 0.04, tip.Z, tones[3], rad(0, 30 * index, 10 * way))
		end
	end
end

local function fanCoral(site: Site, s: number, tones: Tones)
	if s < LARGE then
		-- Five broad ribs like an open hand fan, every other one in front and paler
		for index = -2, 2 do
			local even = index % 2 == 0
			block(sub(site, 0, -s * 0.05, 0, rad(0, 0, index * -27)), s * (if even then 0.3 else 0.36), s * (if even then 1.05 else 0.92), s * (if even then 0.13 else 0.08) - math.abs(index) * s * 0.012 + index * s * 0.002, 0, 0, 0, tones[if index == 0 then 3 elseif even then 2 else 1])
		end
		return
	end
	block(site, s * 0.18, s * 0.3, s * 0.17, 0, -s * 0.05, 0, tones[1])
	for index = -3, 3 do
		local rib = sub(site, 0, s * 0.12, 0, rad(0, 0, index * -19))
		local long = s * (0.84 - math.abs(index) * 0.07)
		local even = index % 2 == 0
		block(rib, s * 0.24, long, s * (if even then 0.09 else 0.065), 0, 0, 0, tones[2])
		block(rib, s * 0.29, s * 0.12, s * (if even then 0.12 else 0.1), 0, long * 0.94, 0, tones[3])
	end
	for index = -2, 2 do -- the darker web across the ribs
		block(sub(site, 0, s * 0.12, 0, rad(0, 0, index * -24)), s * 0.24, s * 0.07, s * 0.14, 0, s * 0.42, 0, tones[1])
	end
end

local function tubeCoral(site: Site, s: number, tones: Tones)
	for index, item in { { 0, 0.04, 1, 0.25, 3 }, { -0.24, -0.06, 0.7, 0.23, 11 }, { 0.24, -0.06, 0.52, 0.22, -9 }, { 0.12, 0.22, 0.82, 0.2, -5 }, { -0.12, 0.2, 0.56, 0.18, 8 } } do
		local tube = sub(site, item[1] * s, -s * 0.05, item[2] * s, rad(0, 0, item[5]))
		if s >= LARGE or index <= 3 then
			drum(tube, item[4] * s, item[3] * s, 0, 0, 0, tones[if index % 2 == 0 then 1 else 2])
			drum(tube, item[4] * s * 1.28, s * 0.09, 0, item[3] * s - s * 0.06, 0, tones[3])
		end
		if s >= LARGE then
			drum(tube, item[4] * s * 0.8, s * 0.04, 0, item[3] * s + s * 0.01, 0, DARK, nil, SMOOTH)
		end
	end
end

-- A dome with winding ridges; wider than tall.
local function brainCoral(site: Site, s: number, tones: Tones)
	if s < 20 then -- a sculpted clump, 6 wide and 4 high
		placeNamed(site.Parent, "MeadowBush", site.At, s * 0.27, { LeavesLow = tones[1], LeavesTop = tones[2]:Lerp(tones[3], 0.35) })
		return
	end
	orb(site, s * 1.5, 0, s * 0.2, 0, tones[2]).CastShadow = s > 15
	for index = 0, 3 do
		drum(site, s * 1.56, s * 0.13, 0, s * 0.135, 0, tones[if index % 2 == 0 then 3 else 1], rad(90, index * 45 + 12, 0))
	end
end

local function tableCoral(site: Site, s: number, tones: Tones)
	if s < LARGE then -- sculpted shelves, 15 wide and high
		placeNamed(site.Parent, "LavaCanyonFlatTree", site.At * CFrame.new(0, -s * 0.03, 0), s / 15, { Trunk = tones[1], CanopyLow = tones[2], Canopy = tones[3] })
		return
	end
	block(site, s * 0.26, s * 0.62, s * 0.26, 0, -s * 0.04, 0, tones[1], rad(0, 20, 4))
	block(site, s * 1.24, s * 0.13, s * 0.94, 0, s * 0.54, 0, tones[2], rad(0, 12, 3))
	block(site, s * 0.72, s * 0.1, s * 0.62, s * 0.08, s * 0.66, 0, tones[3], rad(0, 48, 3))
	block(site, s * 0.94, s * 0.14, s * 1.2, 0, s * 0.535, 0, tones[2], rad(0, 30, 3))
	block(site, s * 0.6, s * 0.1, s * 0.52, -s * 0.24, s * 0.86, s * 0.04, tones[3], rad(0, 15, -4))
	block(site, s * 0.16, s * 0.24, s * 0.16, -s * 0.22, s * 0.66, s * 0.04, tones[1])
end

-- A stubby foot with a crown of soft arms that sway together.
local function anemone(site: Site, s: number, tones: Tones, still: boolean?)
	drum(site, s * 0.8, s * 0.42, 0, -s * 0.05, 0, VIOLET[2])
	local parts: { BasePart } = {}
	for index = 0, 6 do
		-- Six lean outward, one stands in the middle
		local arm = sub(site, 0, s * 0.36, 0, if index < 6 then rad(0, index * 60, 0) * rad(34, 0, 0) else CFrame.identity)
		table.insert(parts, block(arm, s * 0.17, s * (if index % 2 == 0 then 0.68 else 0.56), s * 0.17, 0, -s * 0.05, if index < 6 then s * 0.2 else 0, tones[index % 2 + 2]))
	end
	if not still then
		group(site, CFrame.new(0, s * 0.36, 0), parts, "Sway", { Seed = site.At.X, Reach = 0.09 })
	end
end

-- A lumpy sponge, sculpted: 11 wide and 18 high
local function spongeCoral(site: Site, s: number, tones: Tones)
	placeNamed(site.Parent, "LavaCanyonHoodoo", site.At * CFrame.new(0, -s * 0.03, 0), s / 18, { RockLow = tones[1], Rock = tones[2], RockTop = tones[3] })
end

type Coral = (site: Site, s: number, tones: Tones) -> ()
local KINDS: { Coral } = { branchCoral, brainCoral, fanCoral, tubeCoral, tableCoral, spongeCoral }
local SHARE = { 1, 0.6, 1, 0.9, 0.9, 1 } -- their size next to a branch coral

local function starfish(site: Site, s: number, color: Color3)
	for index = 0, 4 do
		block(sub(site, 0, 0, 0, rad(0, 0, index * 72)), s * 0.3, s * 0.56, s * (0.2 + index * 0.01), 0, 0, 0, color)
	end
end

local function rocks(site: Site, s: number, turn: number)
	if s < LARGE then -- sculpted, 6 wide
		placeNamed(site.Parent, "LavaCanyonRock", site.At * CFrame.new(0, -s * 0.04, 0) * rad(0, turn, 0), s / 5, { RockLow = ROCK[1], Rock = ROCK[2]:Lerp(ROCK[3], 0.5) })
		return
	end
	big(site, s, s * 0.62, s * 0.8, 0, -s * 0.05, 0, ROCK[2], rad(4, turn, 5))
	block(site, s * 0.62, s * 0.4, s * 0.52, -s * 0.1, s * 0.5, 0, ROCK[3], rad(0, turn + 25, -5))
	block(site, s * 0.52, s * 0.42, s * 0.52, s * 0.58, -s * 0.05, -s * 0.1, ROCK[1], rad(0, 30 - turn, 0))
end

-- KELP: a stalk of three joints with broad leaves. Each joint is one moving
-- group that bends on top of the one below it.
local function kelp(site: Site, high: number, x: number, y: number, z: number, seed: number)
	local foot = sub(site, x, y, z, rad(0, seed * 77, 0))
	local long, w = high / 3, high * 0.045 + 1
	for level = 0, 2 do
		local s = sub(foot, 0, level * long, 0)
		local slim = 1 - level * 0.2
		local parts: { BasePart } = { block(s, w * slim, long + w * 0.4, w * slim, 0, -w * 0.2, 0, KELP[1]) }
		for leaf = 0, 2 do
			local way = if (leaf + level) % 2 == 0 then 1 else -1
			local at = sub(s, 0, long * (0.12 + leaf * 0.3), 0, rad(0, leaf * 55, 0) * rad(0, 0, way * -46))
			table.insert(parts, block(at, w * 2.2 * slim, long * 0.52, w * 0.5, 0, w * 0.3, 0, KELP[2 + leaf % 2]))
		end
		if level == 2 then
			table.insert(parts, block(s, w * 1.9, long * 0.3, w * 0.8, 0, long * 0.92, 0, KELP[3], rad(0, 20, 8)))
		end
		group(foot, CFrame.new(0, level * long, 0), parts, "Kelp", { Seed = seed, Level = level, Long = long, Foot = foot.At })
	end
end

-- RUINS ------------------------------------------------------------------------
-- A column of the old kingdom. share < 1 is broken off at that height.
local function column(site: Site, w: number, h: number, share: number)
	block(site, w * 1.6, w * 0.6, w * 1.6, 0, -0.5, 0, STONE[1])
	local top = h * share
	drum(site, w, top, 0, 0, 0, STONE[2]).CastShadow = w > 5
	drum(site, w * 1.16, w * 0.34, 0, top * 0.36, 0, GOLD[2])
	if share >= 1 then
		block(site, w * 1.7, w * 0.6, w * 1.7, 0, h - w * 0.55, 0, STONE[3])
	else
		wedge(site, w * 0.62, w * 0.9, w * 0.7, 0, top - 0.3, 0, STONE[3], rad(0, 50, 0))
	end
end

-- A ribbed scallop shell, standing up with its hinge at the bottom.
local function scallop(site: Site, s: number, tones: Tones, parts: { BasePart }?)
	local list = parts or {}
	table.insert(list, block(site, s * 0.5, s * 0.16, s * 0.2, 0, -s * 0.02, 0, tones[1]))
	for index = -2, 2 do
		local rib = sub(site, 0, 0, 0, rad(0, 0, index * -31))
		local long, even = s * (0.92 - math.abs(index) * 0.06), index % 2 == 0
		table.insert(list, block(rib, s * 0.42, long, s * (if even then 0.15 else 0.11), 0, 0, 0, tones[if even then 2 else 1]))
		table.insert(list, block(rib, s * 0.47, s * 0.1, s * (if even then 0.19 else 0.14), 0, long * 0.95, 0, tones[3]))
	end
end

local function chest(site: Site, s: number)
	block(site, s, s * 0.5, s * 0.66, 0, -0.2, 0, WOOD[2])
	block(site, s * 0.2, s * 0.56, s * 0.72, 0, -0.3, 0, GOLD[2])
	block(site, s * 0.84, s * 0.22, s * 0.54, 0, s * 0.42, 0, GOLD[3], rad(5, 8, 0))
	glow(site, s * 0.16, s * 0.16, s * 0.16, -s * 0.12, s * 0.6, -s * 0.1, PINK[2], rad(30, 40, 0))
	block(site, s * 1.02, s * 0.22, s * 0.66, 0, s * 0.62, s * 0.42, WOOD[3], rad(-62, 0, 0))
end

local function trident(site: Site, h: number, tones: Tones)
	local w = h * 0.045
	block(site, w, h * 0.8, w, 0, 0, 0, tones[2])
	block(site, w * 6.4, w * 1.5, w * 1.5, 0, h * 0.72, 0, tones[2])
	for index = -1, 1 do
		local tall = if index == 0 then h * 0.24 else h * 0.18
		block(site, w * 1.2, tall, w * 1.2, index * w * 2.6, h * 0.74, 0, tones[3])
		block(site, w * 2.2, w * 1.6, w * 1.3, index * w * 2.6, h * 0.74 + tall - w * 0.4, 0, tones[3], rad(0, 0, 45))
	end
end

-- TERRAIN ---------------------------------------------------------------------
-- Solid hills with broad tiles on top, and the wall along the lane.
local function buildTerrain(zone: Instance, side: number)
	local walls, terraces = persistent(zone, "Walls"), persistent(zone, "Terraces")
	local wide = table.clone(style)
	wide.Tile = 50
	BiomeBuilder.buildCliff(walls, wide, Vector3.new((X0 + X1) / 2, LANE_Y, side * WALL_Z), Vector3.new(0, 0, -side), LENGTH)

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
					-- Sand on the low shelves, sea-green rock higher up
					local color = if index <= 2 then (if even then style.GroundA else style.GroundB) else ROCK[if even then 2 else 3]:Lerp(SAND[2], 0.18)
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

-- The outer reef: stacks with overhanging caps, some with a giant coral on top.
-- Together they are one closed wall.
local function buildRidge(zone: Instance, side: number, rng: Random)
	local ridge = persistent(zone, "Ridge")
	local count = 19
	local wide = LENGTH / count
	for index = 1, count do
		local high = 98 + rng:NextNumber(0, 26) + (if index % 3 == 1 then 38 else 0)
		local deep = rng:NextNumber(38, 48)
		local site: Site = { Parent = ridge, At = CFrame.new(X0 + (index - 0.5) * wide, LANE_Y, side * (RIDGE_Z + 27)) * CFrame.Angles(0, if side < 0 then math.pi else 0, 0) }
		local tone = if index % 2 == 0 then rgb(46, 126, 168) else rgb(58, 144, 180)
		block(site, wide + 3, high, deep, 0, 0, 0, tone)
		local shift = rng:NextNumber(-7, 7)
		block(site, wide * 0.92, 13, deep + 12, shift, high - 5, 0, tone:Lerp(WHITE, 0.14))
		if index % 3 == 1 then
			block(site, wide * 0.5, 24, deep * 0.7, shift, high + 7, 0, tone)
			block(site, wide * 0.8, 9, deep, shift + 3, high + 29, 0, tone:Lerp(WHITE, 0.24))
		elseif index % 3 == 2 then
			-- Far away, so pale and simple
			local tones = CORALS[rng:NextInteger(1, #CORALS)]
			local pale = tones[2]:Lerp(tone, 0.45)
			for way = -1, 1 do
				local arm = sub(site, shift, high + 6, 0, rad(0, 0, way * -30 + 4))
				block(arm, 9, 40 - math.abs(way) * 9, 9, 0, 0, 0, pale)
				block(arm, 13, 8, 12, 0, 36 - math.abs(way) * 9, 0, pale:Lerp(WHITE, 0.25))
			end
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
-- `far` holds what the skyline needs, `near` the details; both stand at the
-- same place, in front of them is the lane.
local HULL = { { -66, 9, 27 }, { -48, 21, 19 }, { -28, 28, 15 }, { -6, 31, 14 }, { 16, 30, 15 }, { 38, 26, 19 }, { 58, 22, 25 } } -- { x, half width at the rail, height added to it }
local function shipwreck(far: Site, near: Site)
	-- She lies on her side with the deck to the lane, broken in two
	local function getShip(x: number, site: Site): Site
		if x < -14 then
			return sub(site, -8, 1, 6, rad(-24, 9, 9))
		end
		return sub(site, 6, 0, 0, rad(-19, -5, -6))
	end
	for index = 1, #HULL - 1 do
		local a, b = HULL[index], HULL[index + 1]
		if index ~= 3 then -- the break
			local s = getShip((a[1] + b[1]) / 2, far)
			local long = b[1] - a[1]
			for _, way in { -1, 1 } do
				for row = 0, 3 do
					local share = 0.42 + row * 0.2
					local yaw = math.atan2((b[2] - a[2]) * share * way, long)
					local y = row * 8.4 + (a[3] + b[3]) / 2 * row / 3 * 0.35
					if not (way < 0 and row == 1 and index == 5) then -- a hole
						big(s, long * 1.06, 9.6, 3.4, (a[1] + b[1]) / 2, y, way * (a[2] + b[2]) / 2 * share, WOOD[(row + index) % 3 + 1], CFrame.Angles(0, -yaw, 0) * rad(way * -14, 0, 0))
					end
				end
				-- Rail
				block(s, long * 1.04, 3, 5, (a[1] + b[1]) / 2, 33 + (a[3] + b[3]) / 2 * 0.36, way * (a[2] + b[2]) / 2 * 1.06, GOLD[1], CFrame.Angles(0, -math.atan2((b[2] - a[2]) * way, long), 0))
			end
			block(s, long * 1.05, 5, (a[2] + b[2]) * 0.4, (a[1] + b[1]) / 2, -1, 0, WOOD[1])
			block(s, long * 1.02, 2.6, (a[2] + b[2]) * 0.86, (a[1] + b[1]) / 2, 25.6, 0, WOOD[3])
		end
	end
	-- Ribs stick out where she broke
	for _, x in { -27, -4 } do
		local s = getShip(x, near)
		for _, way in { -1, 1 } do
			block(s, 3.4, 37, 3.4, x, 0, way * 19, WOOD[1], rad(way * 20, 0, if x < -10 then -12 else 14))
		end
	end
	-- Stern castle with lit windows
	local s, d = getShip(50, far), getShip(50, near)
	big(s, 30, 22, 46, 46, 27, 0, WOOD[2])
	block(s, 34, 4, 50, 46, 48, 0, GOLD[2])
	block(s, 20, 14, 40, 52, 51, 0, WOOD[1])
	block(s, 24, 4, 44, 52, 64, 0, GOLD[2])
	for index = 0, 2 do
		glow(d, 6, 9, 1, 37 + index * 9, 33, -23.4, LIT)
		block(d, 7.6, 1.6, 2, 37 + index * 9, 42, -23.6, GOLD[2])
	end
	-- Bow: figurehead and bowsprit
	s, d = getShip(-60, far), getShip(-60, near)
	big(s, 16, 44, 9, -66, -1, 0, WOOD[1], rad(0, 0, 18))
	beam(s, Vector3.new(-70, 40, 0), Vector3.new(-104, 58, 0), 5, WOOD[3])
	block(d, 10, 14, 9, -80, 26, 0, GOLD[2], rad(0, 0, 32))
	orb(d, 10, -86, 41, 0, GOLD[3])
	-- Masts, one snapped, with ragged sails
	s = getShip(20, far)
	big(s, 6, 92, 6, 12, 26, 0, WOOD[2])
	block(s, 11, 6, 11, 12, 90, 0, GOLD[1])
	for index, item in { { 48, 74, 26 }, { 82, 50, 18 } } do
		block(s, 4, 4, item[2] + 6, 12, item[1] + item[3], 0, WOOD[1])
		for strip = -2, 2 do
			local long = item[3] - math.abs((strip * 7 + index * 3) % 5) * 2.6
			block(s, 2.6 - math.abs(strip) % 2 * 0.6, long, item[2] / 5 + 0.4, 9 + strip % 2, item[1] + item[3] - long, strip * item[2] / 5, if strip % 2 == 0 then rgb(255, 246, 220) else RED[2])
		end
	end
	s = getShip(-40, far)
	big(s, 6, 42, 6, -38, 26, 0, WOOD[2])
	wedge(s, 5, 8, 5, -38, 67, 0, WOOD[3])
	-- Its top lies on the sand in front
	beam(near, Vector3.new(-64, 5, -26), Vector3.new(-14, 3, -38), 5, WOOD[2])
	block(near, 5, 5, 26, -40, 2, -31, WOOD[1], rad(0, 12, 0))
	-- Treasure from the hole, an anchor, and coral that moved in
	chest(sub(near, 6, 0, -40, rad(0, 16, -5)), 13)
	chest(sub(near, 36, 0, -42, rad(0, -20, 4)), 10)
	for index = 0, 2 do
		block(near, 15 - index * 2, 3 + index % 2 * 2, 9, 2 + index * 11, -0.5, -31 - index % 2 * 4, GOLD[index % 2 + 2], rad(0, index * 33, 3))
	end
	block(near, 4, 25, 4, 78, 0, -30, METAL_ANCHOR, rad(0, 0, -20))
	block(near, 22, 4.4, 4.4, 74, 1, -30, METAL_ANCHOR, rad(0, 0, -20))
	block(near, 14, 3.4, 3.4, 81, 18, -30, METAL_ANCHOR, rad(0, 0, -20))
	branchCoral(sub(near, -88, 0, -30), 26, PINK)
	fanCoral(sub(near, 92, 0, 4), 34, VIOLET)
	spongeCoral(sub(near, -100, 0, 14), 32, ORANGE)
	branchCoral(sub(getShip(30, near), 30, 28, 4), 20, YELLOW)
	bubbles(near, 4.4, 6, 17, 20, 8, -30, 11)
end

local function leaningKing(far: Site, near: Site)
	-- Sunk to his knees, still holding his trident up
	block(far, 92, 12, 60, 0, -1, 4, STONE[1], rad(0, 5, 2))
	block(far, 74, 9, 50, 3, 10, 4, STONE[2], rad(0, -4, -3))
	local s, d = sub(far, 0, 10, 4, rad(6, 8, 13)), sub(near, 0, 10, 4, rad(6, 8, 13))
	-- Robe, chest, shoulders
	big(s, 42, 34, 32, 0, 0, 0, STONE[1])
	block(s, 34, 35, 37, 0, 0, 0, STONE[2])
	for index = -2, 2 do
		block(s, 5, 32, 4, index * 7.6, 0, -19 + math.abs(index) * 0.7, STONE[if index % 2 == 0 then 3 else 1])
	end
	block(s, 45, 6, 38, 0, 33, 0, GOLD[2])
	big(s, 40, 30, 28, 0, 38, 0, STONE[2])
	block(s, 33, 24, 33, 0, 42, -1, STONE[3])
	block(s, 12, 12, 3, 0, 47, -18.4, GOLD[2], rad(0, 0, 45))
	glow(s, 6, 6, 2, 0, 50, -20, AQUA, rad(0, 0, 45))
	big(s, 58, 11, 26, 0, 62, 0, STONE[1])
	-- Head with a chunky beard and a crown
	big(s, 24, 26, 23, 0, 72, -2, STONE[3])
	block(s, 27, 10, 26, 0, 72, -3, STONE[1])
	for index = -2, 2 do
		block(s, 5.4, 22 - math.abs(index) * 4, 5, index * 5, 58 + math.abs(index) * 4, -16.5 + math.abs(index) * 0.6, STONE[if index % 2 == 0 then 2 else 1])
	end
	for _, way in { -1, 1 } do
		block(s, 6, 4, 2, way * 6, 85, -14, DARK, nil, SMOOTH)
		glow(s, 3, 2, 1, way * 6, 86, -15, AQUA)
		block(s, 9, 3, 3.4, way * 6, 89, -14.4, STONE[2], rad(0, 0, way * 14))
	end
	block(s, 5, 9, 5, 0, 80, -15, STONE[2])
	block(s, 28, 6, 27, 0, 96, -2, GOLD[2])
	for index = 0, 5 do
		local spike = sub(s, 0, 101, -2, rad(0, index * 60, 0))
		block(spike, 6, if index % 2 == 0 then 16 else 10, 4, 0, 0, -11.5, GOLD[3], rad(-8, 0, 0))
	end
	-- Right arm raised with the trident, left one broken off
	big(s, 13, 30, 14, 33, 44, -6, STONE[2], rad(26, 0, 14))
	big(s, 12, 28, 12, 38, 56, -20, STONE[3], rad(-62, 0, 0))
	trident(sub(s, 38, -6, -36), 138, GOLD)
	block(s, 13, 12, 13, 38, 61, -36, STONE[2])
	block(s, 14, 15, 15, -33, 56, 0, STONE[1], rad(0, 0, -18))
	block(near, 13, 38, 12, -52, -9, -34, STONE[2], rad(0, 24, 84))
	-- Growing on him
	fanCoral(sub(d, -22, 72, -2, rad(0, 0, 12)), 20, PINK)
	brainCoral(sub(d, 20, 72, 2), 11, ORANGE)
	spongeCoral(sub(near, 46, 8, -20), 28, VIOLET)
	brainCoral(sub(near, -46, 8, 0), 16, YELLOW)
	spongeCoral(sub(near, 58, 0, 8), 28, RED)
	column(sub(near, 66, 0, -36), 9, 50, 0.6)
end

-- One tower of the palace: drum, bands, windows and an onion dome (or a broken top).
local function tower(far: Site, near: Site, w: number, h: number, x: number, z: number, tones: Tones, broken: boolean?)
	local s, d = sub(far, x, 0, z), sub(near, x, 0, z)
	drum(s, w * 1.3, 12, 0, -1, 0, STONE[1])
	drum(s, w, h, 0, 8, 0, STONE[2]).CastShadow = true
	for index = 1, 2 do
		drum(s, w * 1.12, 4, 0, h * index * 0.36, 0, if index == 1 then STONE[3] else GOLD[2])
	end
	for index = -1, 1 do
		local face = sub(d, 0, 0, 0, rad(0, index * 42, 0))
		glow(face, w * 0.16, h * 0.13, 1, 0, h * 0.5, -w * 0.5, LIT)
		block(face, w * 0.26, 2.4, 3, 0, h * 0.63, -w * 0.5, STONE[3])
	end
	if broken then
		wedge(s, w * 0.7, 15, w * 0.66, 0, h + 7, 0, STONE[1], rad(0, 60, 0))
		block(s, w * 0.4, 21, w * 0.3, -w * 0.26, h + 4, w * 0.2, STONE[3], rad(0, 25, 0))
		block(s, w * 0.3, 12, w * 0.34, w * 0.28, h + 5, -w * 0.16, STONE[2], rad(0, 10, 4))
		return
	end
	drum(s, w * 1.34, 5, 0, h + 7, 0, GOLD[2])
	drum(s, w * 1.1, 4, 0, h + 12, 0, STONE[3])
	orb(s, w * 1.3, 0, h + 15 + w * 0.45, 0, tones[2])
	drum(s, w * 0.7, w * 0.3, 0, h + 14 + w, 0, tones[3])
	drum(s, w * 0.36, w * 0.4, 0, h + 14 + w * 1.28, 0, tones[2])
	block(s, w * 0.12, w * 0.7, w * 0.12, 0, h + 14 + w * 1.6, 0, GOLD[2])
	orb(s, w * 0.28, 0, h + 14 + w * 2.3, 0, GOLD[3])
end

local function palace(far: Site, near: Site)
	-- Three broad steps up to the gate
	for index = 0, 2 do
		block(far, 236 - index * 22, 8, 104 - index * 12, 0, -2 + index * 6, 22 + index * 5, STONE[index % 2 + 1])
	end
	for index = 0, 3 do
		block(far, 62 - index * 6, 5, 10, 0, -1 + index * 4.6, -36 + index * 6, STONE[if index % 2 == 0 then 3 else 2])
	end
	local s, d = sub(far, 0, 17, 26), sub(near, 0, 17, 26)
	-- Great hall
	big(s, 124, 52, 56, 0, 0, 10, STONE[2])
	block(s, 130, 6, 62, 0, 50, 10, GOLD[2])
	big(s, 92, 26, 46, 0, 54, 12, STONE[2])
	block(s, 98, 5, 52, 0, 78, 12, STONE[3])
	for _, way in { -1, 1 } do
		for index = 0, 2 do
			block(s, 6, 48, 7, way * (30 + index * 13), 0, -20, STONE[if index % 2 == 0 then 3 else 1])
			if index < 2 then
				glow(s, 5, 20, 1, way * (36.5 + index * 13), 13, -18.4, LIT)
				block(s, 7, 3, 3, way * (36.5 + index * 13), 33, -18.8, GOLD[2])
			end
		end
	end
	-- The gate: a huge arch with one leaf of its door still in place, light inside
	big(s, 60, 60, 16, 0, 0, -22, STONE[3])
	block(s, 40, 44, 2, 0, 0, -30, DARK, nil, SMOOTH)
	block(s, 30, 9, 2.4, 0, 42, -30, DARK, nil, SMOOTH)
	glow(s, 3, 45, 1, -20.6, 0, -31.4, AQUA)
	glow(s, 3, 45, 1, 20.6, 0, -31.4, AQUA)
	glow(s, 9, 3, 1, -17, 44.6, -31.4, AQUA, rad(0, 0, 40))
	glow(s, 9, 3, 1, 17, 44.6, -31.4, AQUA, rad(0, 0, -40))
	glow(s, 26, 3, 1, 0, 48.6, -31.4, AQUA)
	block(s, 19, 43, 3.4, 24, 0, -39, GOLD[1], rad(0, -58, 0))
	for index = 0, 2 do
		block(s, 14, 9, 4.4, 24, 3 + index * 13, -39, GOLD[2], rad(0, -58, 0))
	end
	block(near, 34, 5, 20, -36, -0.5, -20, GOLD[1], rad(0, 22, 6)) -- the other leaf lies in the sand
	scallop(sub(s, 0, 58, -22, rad(-6, 0, 0)), 42, PINK)
	orb(s, 13, 0, 66, -30, WHITE)
	column(sub(far, -38, 16, -8), 13, 74, 1)
	column(sub(far, 38, 16, -8), 13, 74, 1)
	-- Central dome with gold ribs and a trident on top
	drum(s, 72, 16, 0, 80, 12, STONE[2]).CastShadow = true
	drum(s, 77, 5, 0, 94, 12, GOLD[2])
	orb(s, 74, 0, 98, 12, DOME[2]).CastShadow = true
	for index = 0, 3 do
		drum(s, 76, 3.4, 0, 96.3, 12, GOLD[2], rad(90, index * 45 + 22, 0))
	end
	drum(s, 24, 5, 0, 133, 12, GOLD[2])
	drum(s, 15, 10, 0, 137, 12, STONE[3])
	trident(sub(s, 0, 142, 12), 46, GOLD)
	for index = -2, 2 do
		glow(sub(d, 0, 0, 12, rad(0, index * 26, 0)), 6, 9, 1, 0, 83.5, -36, LIT)
	end
	-- Towers
	tower(far, near, 26, 92, -88, 20, DOME)
	tower(far, near, 26, 66, 88, 20, DOME, true)
	tower(far, near, 20, 128, -52, 62, PINK)
	tower(far, near, 20, 112, 54, 64, VIOLET)
	tower(far, near, 15, 46, -118, 40, VIOLET)
	-- The top of the broken tower, fallen on its side
	local fallen = sub(near, 118, 4, -12, rad(0, 28, 74))
	drum(fallen, 24, 26, 0, -8, 0, STONE[2])
	drum(fallen, 28, 5, 0, 17, 0, GOLD[2])
	orb(fallen, 30, 0, 28, 0, DOME[2])
	drum(fallen, 12, 14, 0, 38, 0, DOME[3])
	-- The reef is taking it back
	branchCoral(sub(near, -104, 0, -24), 36, PINK)
	fanCoral(sub(near, 78, 4, -26, rad(0, -14, 0)), 34, ORANGE)
	tubeCoral(sub(near, -62, 4, -28), 26, YELLOW)
	brainCoral(sub(near, 60, 4, -34), 14, VIOLET)
	tableCoral(sub(d, -52, 54, -8), 18, ORANGE)
	branchCoral(sub(d, 44, 56, -8), 18, RED)
	anemone(sub(near, -80, 4, -36), 14, PINK)
	kelp(near, 70, -132, 0, -6, 1)
	kelp(near, 58, 134, 0, 26, 2)
	bubbles(near, 4, 6, 16, 10, 24, -26, 10)
	-- Its little guard of fish circles the dome
	shoal(near, 9, 0, 118, 38, 62, 50, 0.28, YELLOW)
end

local function aqueduct(far: Site, near: Site)
	-- Five arches; the fourth fell down
	for index = 0, 5 do
		local x = -90 + index * 36
		local h = if index == 4 then 48 elseif index == 3 then 62 else 72
		big(far, 13, h, 20, x, -1, 0, STONE[2], rad(0, 0, if index == 5 then 3 else 0))
		block(far, 17, 9, 24, x, -1, 0, STONE[1])
		if index ~= 4 then
			block(far, 18, 6, 25, x, h - 8, 0, STONE[3])
		else
			wedge(far, 12, 12, 18, x, h - 2, 0, STONE[1], rad(0, 90, 0))
		end
	end
	for index = 1, 3 do
		local x = -108 + index * 36
		block(far, 12, 9, 17, x - 11, 62, 0, STONE[1], rad(0, 0, 38))
		block(far, 12, 9, 17, x + 11, 62, 0, STONE[1], rad(0, 0, -38))
		if index < 3 then
			big(far, 37, 12, 22, x, 70, 0, STONE[2])
			block(far, 37.4, 4, 26, x, 81, 0, STONE[3])
			glow(near, 24, 1.6, 1, x, 75, -11.4, AQUA)
		else
			block(far, 26, 12, 22, x - 6, 70, 0, STONE[2])
			wedge(far, 22, 11, 16, x + 13, 70, 0, STONE[1], rad(0, -90, 0))
		end
	end
	-- Fallen blocks
	for index, item in { { 34, -16, 17 }, { 52, -22, 13 }, { 44, -34, 10 }, { 22, -26, 9 }, { 64, 4, 14 } } do
		block(near, item[3] * 1.3, item[3], item[3], item[1], -1.5, item[2], STONE[index % 3 + 1], rad(index * 9, index * 37, index * -7))
	end
	-- An upper row of the first two, with a watch tower
	for index = 0, 2 do
		block(far, 7, 26, 12, -90 + index * 18, 84, 2, STONE[2])
	end
	block(far, 46, 6, 16, -72, 109, 2, GOLD[2])
	drum(far, 19, 30, -90, 112, 2, STONE[3])
	drum(far, 25, 5, -90, 140, 2, GOLD[2])
	orb(far, 23, -90, 147, 2, PINK[2])
	glow(near, 5, 9, 1, -90, 122, -7.4, LIT)
	kelp(near, 62, 10, 0, -24, 3)
	branchCoral(sub(near, -72, 0, -24), 28, ORANGE)
	fanCoral(sub(near, -36, 0, -26, rad(0, 10, 0)), 26, PINK)
	brainCoral(sub(near, -8, 0, -30), 13, YELLOW)
	tubeCoral(sub(near, -54, 84, 0), 14, VIOLET)
end

local function roundTemple(far: Site, near: Site)
	drum(far, 124, 7, 0, -1, 10, STONE[1]).CastShadow = true
	drum(far, 108, 6, 0, 5, 10, STONE[2])
	-- A ring of columns, open toward the lane; the roof ring holds at the back only
	for index = 0, 8 do
		local turn = 36 + index * 36
		local at = sub(far, 0, 11, 10, rad(0, turn, 0))
		local whole = index >= 2 and index <= 6
		column(sub(at, 0, 0, -44), 8, 62, if whole then 1 else 0.34 + index % 3 * 0.18)
		if whole and index < 6 then
			local lintel = sub(far, 0, 11, 10, rad(0, turn + 18, 0))
			big(lintel, 32, 9, 13, 0, 61, -42, STONE[if index % 2 == 0 then 3 else 2])
			block(lintel, 31, 4, 16, 0, 70, -42, GOLD[2])
			-- What is left of the dome
			block(lintel, 27, 28, 6, 0, 70, -34, DOME[index % 2 + 1], rad(34, 0, 0))
		end
	end
	-- In the middle a pearl held by three stone waves
	drum(near, 34, 8, 0, 10, 10, STONE[3])
	for index = 0, 2 do
		local wave = sub(near, 0, 17, 10, rad(0, index * 120, 0))
		block(wave, 9, 20, 6, 0, 0, -13, DOME[2], rad(-14, 0, 0))
		block(wave, 8, 10, 6, 0, 18, -12, DOME[3], rad(30, 0, 0))
	end
	local pearl = orb(near, 21, 0, 34, 10, WHITE)
	move(pearl, "Bob", { Seed = 1, Speed = 0.9, Reach = 2.4 })
	for index = 0, 5 do
		local ray = sub(near, 0, 34, 10, rad(0, index * 60, 20))
		glow(ray, 2, 2, 7, 0, -1, -16, AQUA)
	end
	-- Two columns down in the sand
	local down = sub(near, -58, 4, -26, rad(0, 26, 88))
	column(down, 8, 44, 0.9)
	down = sub(near, 74, 4, -22, rad(0, 156, 86))
	column(down, 8, 36, 0.9)
	branchCoral(sub(near, 56, 0, -34), 27, VIOLET)
	tableCoral(sub(near, -76, 0, 4), 26, PINK)
	tubeCoral(sub(near, 82, 0, 12), 28, ORANGE)
	brainCoral(sub(near, -32, 0, -38), 13, YELLOW)
	anemone(sub(near, 30, 0, -40), 13, RED)
end

-- LANDMARKS, RIGHT ------------------------------------------------------------
local function giantReef(far: Site, near: Site)
	rocks(sub(far, 0, 0, 24), 70, 10)
	branchCoral(sub(far, -6, 30, 18), 104, PINK)
	fanCoral(sub(far, 70, 0, 24, rad(0, -12, 0)), 88, VIOLET)
	tubeCoral(sub(far, -72, 0, 20), 84, ORANGE)
	brainCoral(sub(far, 34, 0, -10), 26, YELLOW)
	tableCoral(sub(far, -34, 0, -8), 42, DOME)
	-- Smaller ones at their feet
	brainCoral(sub(near, -92, 0, -20), 15, RED)
	fanCoral(sub(near, -58, 0, -26, rad(0, 12, 0)), 28, PINK)
	brainCoral(sub(near, 62, 0, -22), 16, ORANGE)
	tableCoral(sub(near, 98, 0, -12), 28, PINK)
	anemone(sub(near, 4, 0, -30), 16, YELLOW)
	branchCoral(sub(near, 100, 0, 22), 34, YELLOW)
	bubbles(near, 5, 6, 18, -70, 78, 18, 12)
	shoal(near, 8, 10, 84, 6, 70, 26, -0.34, ORANGE)
end

local function kelpForest(far: Site, near: Site)
	for index, item in { { -78, 10, 110 }, { -52, -14, 84 }, { -26, 14, 128 }, { 0, -12, 92 }, { 24, 12, 118 }, { 48, -10, 78 }, { 74, 8, 104 } } do
		kelp(if index % 2 == 0 or index == 3 or index == 5 then far else near, item[3], item[1], -1, item[2], index)
	end
	-- Standing stones between them, carved with glowing waves
	for index, item in { { -64, 30, 58 }, { 12, 38, 76 }, { 62, 34, 52 } } do
		local s = sub(far, item[1], 0, item[2], rad(4, index * 9 - 18, index * 6 - 12))
		big(s, 26, item[3], 17, 0, -3, 0, ROCK[1])
		block(s, 20, item[3] + 7, 13, 1, -3, 0, ROCK[2])
		block(s, 22, 6, 15, 1, item[3] + 2, 0, SAND[2])
		for row = 0, 2 do
			glow(s, 9 - row, 2, 1, -3 + row * 2, item[3] * 0.4 + row * 8, -8.8, AQUA, rad(0, 0, if row % 2 == 0 then 24 else -24))
		end
	end
	rocks(sub(near, -88, 0, -22), 16, 20)
	brainCoral(sub(near, -38, 0, -28), 11, PINK)
end

-- A clam as wide as `s`. The lid is one moving group on its hinge at the back.
local function clam(far: Site, near: Site, s: number, seed: number, tones: Tones, pearl: Color3)
	for index = -3, 3 do
		local rib = sub(far, 0, s * 0.06, s * 0.36, rad(0, index * -20, 0))
		local long, even = s * (0.8 - math.abs(index) * 0.03), index % 2 == 0
		block(rib, s * 0.25, s * (if even then 0.24 else 0.2), long, 0, 0, -long / 2, tones[if even then 2 else 1], rad(9, 0, 0))
		block(rib, s * 0.27, s * 0.13, s * 0.12, 0, s * 0.17, -long, tones[3], rad(9, 0, 0))
	end
	drum(far, s * 0.74, s * 0.06, 0, s * 0.24, s * 0.04, PINK[3])
	drum(near, s * 0.52, s * 0.05, 0, s * 0.28, s * 0.04, PINK[2])
	orb(far, s * 0.3, 0, s * 0.44, 0, pearl)
	glow(near, s * 0.05, s * 0.05, s * 0.05, -s * 0.07, s * 0.5, -s * 0.12, WHITE)
	local parts: { BasePart } = {}
	for index = -3, 3 do
		local rib = sub(far, 0, s * 0.3, s * 0.36, rad(0, index * -20, 0))
		local long, even = s * (0.8 - math.abs(index) * 0.03), index % 2 == 0
		table.insert(parts, block(rib, s * 0.25, s * (if even then 0.16 else 0.12), long, 0, 0, -long / 2, tones[if even then 2 else 1], rad(-7, 0, 0)))
		table.insert(parts, block(rib, s * 0.27, s * 0.13, s * 0.12, 0, -s * 0.09, -long, tones[3], rad(-7, 0, 0)))
	end
	table.insert(parts, drum(far, s * 0.7, s * 0.04, 0, s * 0.27, s * 0.04, PINK[3]))
	group(far, CFrame.new(0, s * 0.3, s * 0.4), parts, "Clam", { Seed = seed, Reach = 0.62, Rest = 0.34 })
end

local function clamGarden(far: Site, near: Site)
	local function at(site: Site, x: number, y: number, z: number, yaw: number): Site
		return sub(site, x, y, z, rad(0, yaw, 0))
	end
	drum(far, 86, 12, 0, -1, 24, SAND[1]).CastShadow = true
	drum(far, 74, 9, 0, 9, 24, SAND[3])
	clam(at(far, 0, 17, 20, 0), at(near, 0, 17, 20, 0), 74, 0, VIOLET, WHITE)
	clam(at(far, -78, 0, 2, 14), at(near, -78, 0, 2, 14), 46, 2.4, ORANGE, rgb(255, 214, 236))
	clam(at(far, 78, 0, 4, -14), at(near, 78, 0, 4, -14), 50, 4.6, DOME, rgb(255, 240, 200))
	-- A mountain of gold behind the big one
	big(far, 70, 30, 34, 0, 0, 62, GOLD[1], rad(0, 8, 5))
	block(far, 50, 26, 30, -8, 24, 62, GOLD[2], rad(0, -12, -7))
	block(far, 28, 18, 24, 6, 46, 62, GOLD[3], rad(0, 24, 8))
	trident(sub(far, 16, 30, 54, rad(8, 0, -16)), 74, GOLD)
	block(near, 14, 9, 12, -22, 47, 50, PINK[2], rad(30, 20, 40))
	block(near, 11, 9, 10, 24, 34, 46, DOME[3], rad(20, 45, 30))
	chest(sub(near, -36, 0, -28, rad(0, 18, 0)), 15)
	chest(sub(near, 40, 0, -30, rad(0, -22, 0)), 12)
	branchCoral(sub(near, 106, 0, -20), 28, PINK)
	tubeCoral(sub(near, -110, 0, -6), 32, YELLOW)
	fanCoral(sub(near, -50, 0, 36, rad(0, 8, 0)), 44, RED)
	tableCoral(sub(near, 54, 0, 40), 38, PINK)
	bubbles(near, 5, 5, 17, -26, 30, -10, 10)
end

local function vents(far: Site, near: Site)
	-- Chimneys that breathe out bubbles
	for index, item in { { -62, 14, 78, 30 }, { -18, 26, 116, 38 }, { 30, 12, 88, 32 }, { 70, 24, 62, 28 } } do
		local s, d = sub(far, item[1], 0, item[2]), sub(near, item[1], 0, item[2])
		local h, w = item[3], item[4]
		for level = 0, 3 do
			local wide = w * (1.15 - level * 0.21)
			big(s, wide, h * 0.29, wide * 0.92, math.sin(level * 2.2 + index) * 3, level * h * 0.25 - 1, 0, ROCK[(level + index) % 2 + 1], rad(0, level * 27 + index * 11, 0))
			block(s, wide * 1.12, 5, wide * 1.06, math.sin(level * 2.2 + index) * 3, level * h * 0.25 + h * 0.2, 0, ROCK[3], rad(0, level * 31 + 10, 0))
			glow(d, 2.4, h * 0.13, 1.4, math.sin(level * 2.2 + index) * 3 + 2 - level, level * h * 0.25 + 4, -wide * 0.62, AQUA, rad(0, 0, 14 - level * 9))
		end
		drum(s, w * 0.62, 5, math.sin(6.6 + index) * 3, h * 0.96, 0, ORANGE[2])
		drum(s, w * 0.4, 1, math.sin(6.6 + index) * 3, h * 0.96 + 4.6, 0, AQUA, nil, NEON)
		bubbles(s, w * 0.18, 6, w * 0.66, 0, h, 0, 15)
	end
	tubeCoral(sub(near, -88, 0, -8), 26, RED)
	spongeCoral(sub(near, 4, 0, -14), 24, YELLOW)
	anemone(sub(near, -40, 0, -16), 15, ORANGE)
	tableCoral(sub(near, 90, 0, -10), 28, PINK)
end

local function nautilus(far: Site, near: Site)
	-- An empty shell as big as a house. Its rings follow a spiral that widens.
	local middle = sub(far, 8, 50, 26, rad(-8, 14, -8))
	local cream = rgb(255, 238, 208)
	for index = 0, 21 do
		local angle = index * 0.42
		local radius = 7 * 1.092 ^ index
		local thick = 7 + radius * 0.72
		local s = { Parent = far.Parent, At = middle.At * CFrame.Angles(0, 0, angle) } :: Site
		local x = radius * 1.05
		big(s, thick, radius * 0.56 + 4, 12 + radius * 0.76, x, -(radius * 0.56 + 4) / 2, 0, if index % 3 == 0 then RED[2] elseif index % 3 == 1 then cream else ORANGE[3])
		if index > 13 then
			block(s, thick * 0.34, radius * 0.56 + 5, 8 + radius * 0.52, x + thick * 0.42, -(radius * 0.56 + 5) / 2, 0, if index % 3 == 0 then RED[1] else ORANGE[2])
		end
	end
	drum(sub(far, 8, 50, 26, rad(-8, 14, -8)), 17, 30, 0, -15, 0, GOLD[2], rad(90, 0, 0))
	-- The mouth: a gold lip, dark inside, and somebody is home
	local last = 21.7 * 0.42
	local mouth = { Parent = far.Parent, At = middle.At * CFrame.Angles(0, 0, last) } :: Site
	block(mouth, 47, 7, 48, 47, 7, 0, GOLD[2])
	block(mouth, 37, 3, 38, 47, 12.4, 0, DARK, nil, SMOOTH)
	local eyes = { Parent = near.Parent, At = mouth.At } :: Site
	for _, way in { -1, 1 } do
		glow(eyes, 6, 1.4, 8, 52, 14.8, way * 9, LIT)
	end
	-- Rocks that hold it, and what grows there
	rocks(sub(near, -54, 0, 10), 34, 20)
	rocks(sub(near, 62, 0, 2), 30, -20)
	branchCoral(sub(near, -40, 0, -26), 34, VIOLET)
	fanCoral(sub(near, 38, 0, -28, rad(0, -8, 0)), 30, YELLOW)
	tableCoral(sub(near, 82, 0, -22), 25, PINK)
	brainCoral(sub(near, -78, 0, -22), 15, ORANGE)
	anemone(sub(near, 0, 0, -32), 15, PINK)
	kelp(near, 66, -82, 0, 22, 6)
	kelp(near, 74, 84, 0, 24, 7)
	bubbles(near, 4.4, 6, 16, 20, 20, -14, 10)
end

-- OVER THE LANE ----------------------------------------------------------------
-- The gate to the kingdom: two pillars with scallops, and half an arch on each.
local function buildGateway(zone: Instance)
	local gate = persistent(zone, "Gateway")
	for _, side in { -1, 1 } do
		-- Its front looks back down the lane, toward the egg
		local s: Site = { Parent = gate, At = CFrame.new(X0 + 27, LANE_Y, side * 80) * CFrame.Angles(0, math.pi / 2, 0) }
		local inward = side -- the lane lies this way along the local X
		big(s, 30, 14, 34, 0, -0.5, 0, STONE[1])
		big(s, 23, 80, 24, 0, 12, 0, STONE[2])
		block(s, 27, 6, 28, 0, 34, 0, GOLD[2])
		block(s, 27, 6, 28, 0, 86, 0, GOLD[2])
		for index = -1, 1 do
			block(s, 4.6, 44, 3, index * 7, 41, -12.8, STONE[if index == 0 then 3 else 1])
		end
		big(s, 32, 20, 32, 0, 91, 0, STONE[3])
		scallop(sub(s, 0, 110, -4, rad(-4, 0, 0)), 40, if side < 0 then PINK else ORANGE)
		orb(s, 12, 0, 117, -12, WHITE)
		-- The arch reaches over the lane and is broken off
		for index = 0, 3 do
			big(s, 17, 13 - index, 22 - index * 2, inward * (20 + index * 12), 110 + index * 5 - index * index * 0.9, 0, STONE[index % 2 + 2], rad(0, 0, inward * (20 - index * 6)))
		end
		glow(s, 3, 28, 1, 0, 48, -14.8, AQUA)
		branchCoral(sub(s, inward * 2, 14, -14), 20, if side < 0 then ORANGE else VIOLET)
		tubeCoral(sub(s, inward * -4, 13, -14), 15, if side < 0 then YELLOW else PINK)
	end
end

-- Natural arches of rock with coral on top: { offset, tones }. Nothing is lower than y 96.
local function buildArches(zone: Instance)
	local arches = persistent(zone, "ReefArches")
	for number, item in { { 348, 0 }, { 618, 9 }, { 1222, -7 } } do
		local s: Site = { Parent = arches, At = CFrame.new(X0 + item[1], 0, 0) * rad(0, item[2] * 0.25, 0) }
		for _, side in { -1, 1 } do
			big(s, 36, 40, 34, 0, 24, side * 96, ROCK[1])
			big(s, 30, 38, 26, 3, 60, side * 94, ROCK[2], rad(0, 9, 0))
			block(s, 39, 7, 36, 0, 60, side * 96, SAND[2], rad(0, 4, 0))
			big(s, 27, 21, 40, 0, 97, side * 79, ROCK[1])
			block(s, 31, 6, 36, 1, 116, side * 80, SAND[3], rad(0, 5, 0))
		end
		big(s, 23, 15, 126, 1, 104, 0, ROCK[2])
		block(s, 27, 5, 74, -1, 117, 6, SAND[2], rad(0, 3, 0))
		block(s, 18, 9, 46, 2, 97.5, 26, ROCK[3], rad(0, 4, 0))
		block(s, 16, 7, 30, -2, 99, -30, ROCK[1])
		branchCoral(sub(s, 0, 119, -44, rad(0, 80, 0)), 30, CORALS[number])
		fanCoral(sub(s, 0, 120, 14, rad(0, 90, 0)), 25, CORALS[number + 2])
		tableCoral(sub(s, 0, 119, 70), 24, CORALS[number + 1])
	end
end

-- Sunbeams, far outside the lane, and the surface with three boats, seen from below.
local function buildLight(zone: Instance, rng: Random)
	local light = persistent(zone, "Light")
	for index = 1, 10 do
		local side = if index % 2 == 0 then 1 else -1
		local s: Site = { Parent = light, At = CFrame.new(X0 + index * 140 - 20 + rng:NextNumber(-14, 14), 40, side * rng:NextNumber(150, 232)) * rad(0, 0, -21) }
		for core = 0, 1 do
			local ray = block(s, 32 - core * 18, 300, 13 - core * 6, core * 4, -4, 0, rgb(220, 255, 246), nil, NEON)
			ray.Transparency = 0.9
		end
	end
	for index = 1, 19 do
		local x, z = X0 + 30 + index * 74, ((index * 5) % 9 - 4) * 62
		local turn = rad(0, index * 40, 0)
		local pale = block({ Parent = light, At = CFrame.new(x, 322 + index % 3 * 9, z) }, 74 - index % 4 * 11, 2.4, 20 + index % 3 * 9, 0, 0, 0, rgb(190, 250, 255), turn, NEON)
		pale.Transparency = 0.45
		move(pale, "Drift", { Seed = index * 1.7, Always = true })
	end
	for index, item in { { 300, 60, 40 }, { 820, -80, -60 }, { 1270, 70, 110 } } do
		local s: Site = { Parent = light, At = CFrame.new(X0 + item[1], 306, item[2]) * rad(0, item[3], 0) }
		group(s, CFrame.identity, {
			block(s, 26, 14, 70, 0, 3, 0, WOOD[2]), block(s, 17, 10, 82, 0, -2, 0, WOOD[1]), block(s, 4, 6, 88, 0, -5, 0, WOOD[3]),
			wedge(s, 24, 13, 18, 0, 4, -43, WOOD[2], rad(0, 180, 180)), block(s, 30, 3, 76, 0, 15, 0, CORALS[index][2]), block(s, 2, 34, 2, 9, -36, -20, rgb(240, 226, 190)),
			block(s, 14, 3, 3, 9, -38, -20, METAL_ANCHOR), block(s, 3, 12, 3, 9, -38, -20, METAL_ANCHOR),
		}, "Boat", { Seed = index * 2, Always = true })
	end
end

-- THE WHALE ---------------------------------------------------------------------
-- Her nose points along -Z. Five groups move: body, tail, fluke and two flippers;
-- where they join is written in SunkenKingdomLife (JOINTS) at the same numbers.
local function buildWhale(zone: Instance, name: string, k: number, lag: number, offset: Vector3, tones: Tones, garden: boolean)
	local model = persistent(zone, name)
	-- She waits below the hills, where her route begins
	local s: Site = { Parent = model, At = CFrame.new(X0 + 80, 0, -480) }
	-- Three crossed blocks make one chunky, eight-sided slice
	local function slice(parts: { BasePart }, w: number, h: number, d: number, y: number, z: number, low: Color3, high: Color3)
		table.insert(parts, big(s, w * k, h * 0.5 * k, d * k, 0, (y - h * 0.25) * k, z * k, high))
		table.insert(parts, block(s, w * 0.84 * k, h * 0.8 * k, (d - 1) * k, 0, (y - h * 0.4) * k, z * k, high))
		table.insert(parts, block(s, w * 0.54 * k, h * k, (d - 2) * k, 0, (y - h * 0.5) * k, z * k, low))
	end
	local function add(parts: { BasePart }, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, turn: CFrame?): BasePart
		local p = block(s, w * k, h * k, d * k, x * k, y * k, z * k, color, turn)
		table.insert(parts, p)
		return p
	end
	local function join(part: number, at: Vector3, parts: { BasePart })
		group(s, CFrame.new(at * k), parts, "Whale", { Part = part, Lag = lag, Offset = offset, Scale = k, Always = true })
	end

	local body: { BasePart } = {}
	slice(body, 27, 21, 14, -1, -60, tones[2], tones[2])
	slice(body, 38, 31, 24, 0, -42, tones[1], tones[2])
	slice(body, 44, 36, 34, 1, -14, tones[1], tones[2])
	slice(body, 37, 31, 22, 2, 13, tones[1], tones[2])
	-- Light plates over the brow and along the back
	table.insert(body, wedge(s, 25 * k, 9 * k, 20 * k, 0, 8 * k, -59 * k, tones[3]))
	add(body, 24, 5, 26, 0, 15, -36, tones[3], rad(-3, 0, 0))
	add(body, 19, 4, 26, 0, 17.4, -10, tones[3])
	add(body, 7, 10, 12, 0, 16, 14, tones[1], rad(-24, 0, 0))
	-- Pale lower jaw and the pleats of her throat
	add(body, 31, 7, 14, 0, -14, -61, BELLY[1])
	add(body, 41, 8, 24, 0, -15.6, -42, BELLY[1])
	for index = -2, 2 do
		add(body, 5.4, 4, 74, index * 7, -19.6 + math.abs(index) * 0.8, -26, BELLY[if index % 2 == 0 then 3 else 2])
	end
	add(body, 28, 5, 26, 0, -15.5, 12, BELLY[2])
	for _, way in { -1, 1 } do
		-- A smile, and a kind eye
		add(body, 1.6, 2, 24, way * 19.2, -7.4, -44, DARK, rad(-5, 0, 0))
		add(body, 2, 2, 8, way * 19.4, -5.2, -29, DARK, rad(-32, 0, 0))
		add(body, 2.6, 8.4, 8.4, way * 18.8, -3.6, -36, tones[3])
		add(body, 3, 6, 6, way * 19, -2.4, -36, DARK)
		add(body, 3.4, 2.4, 2.4, way * 19.1, 0.6, -37.4, WHITE)
		add(body, 3, 5, 5, way * 21, 5, -20, tones[3], rad(45, 0, 0))
		add(body, 3, 4, 4, way * 21, 2, -8, tones[3], rad(30, 0, 0))
	end
	if garden then
		-- Moss, coral and one old column travel on her back
		local made = Instance.new("Folder")
		local top: Site = { Parent = made, At = s.At * CFrame.new(0, 20.5, 0) }
		block(top, 15, 3, 34, 0, 0, -13, KELP[2])
		block(top, 11, 3, 14, 2, 1.6, -18, KELP[3], rad(0, 20, 0))
		branchCoral(sub(top, -2, 2, -23), 15, PINK)
		brainCoral(sub(top, 3, 2, -9), 6, ORANGE)
		fanCoral(sub(top, -1, 2, 0, rad(0, 70, 0)), 12, VIOLET)
		column(sub(top, 3, 2, -17, rad(0, 0, -9)), 3.6, 17, 1)
		for _, item in made:GetChildren() do
			table.insert(body, item :: BasePart)
		end
		for _, item in { { -14, 11, -56 }, { 12, 13, -52 }, { 16, 9, -34 } } do -- barnacles
			add(body, 5, 4, 5, item[1], item[2], item[3], BELLY[2], rad(0, item[1] * 3, item[1]))
		end
		join(0, Vector3.zero, body)
		made:Destroy()
	else
		join(0, Vector3.zero, body)
	end

	local tail: { BasePart } = {}
	slice(tail, 29, 24, 20, 2.5, 30, tones[1], tones[2])
	slice(tail, 20, 17, 18, 3, 46, tones[1], tones[2])
	add(tail, 11, 3, 28, 0, 13, 32, tones[3], rad(5, 0, 0))
	add(tail, 17, 4, 24, 0, -9.6, 33, BELLY[1], rad(-6, 0, 0))
	join(1, Vector3.new(0, 2, 22), tail)
	local fluke: { BasePart } = {}
	slice(fluke, 13, 11, 18, 3, 61, tones[1], tones[2])
	for _, way in { -1, 1 } do
		add(fluke, 24, 4.4, 15, way * 11, 0.8, 72, tones[2], rad(0, way * -24, 0))
		add(fluke, 20, 3.6, 10, way * 25, 1.2, 80, tones[1], rad(0, way * -38, 0))
		add(fluke, 20, 2, 6, way * 13, 4.2, 68, tones[3], rad(0, way * -24, 0))
	end
	join(2, Vector3.new(0, 3, 54), fluke)
	for part, way in { [3] = -1, [4] = 1 } do
		local flipper: { BasePart } = {}
		add(flipper, 26, 5.4, 17, way * 31, -12, -18, tones[2], rad(0, way * -20, 0))
		add(flipper, 25, 4.2, 13, way * 50, -11.4, -9, tones[1], rad(0, way * -32, 0))
		add(flipper, 38, 2.4, 9, way * 38, -13.4, -12, BELLY[2], rad(0, way * -26, 0))
		add(flipper, 24, 2, 6, way * 33, -7.4, -20, tones[3], rad(0, way * -20, 0))
		join(part, Vector3.new(way * 18, -10, -18), flipper)
	end
end

-- NEAR SCENERY ----------------------------------------------------------------
-- Small things at the foot of the wall. z = 0 is the wall, -12 the closest to
-- the lane they may come.
type Small = (site: Site, rng: Random) -> ()

local function pickTones(rng: Random): Tones
	return CORALS[rng:NextInteger(1, #CORALS)]
end

-- Two or three different corals on a sandy mound
local function coralPatch(s: Site, rng: Random)
	block(s, 17, 3, 9, 0, -0.6, -4.5, SAND[1], rad(0, rng:NextNumber(-8, 8), 0))
	branchCoral(sub(s, -4, 1.6, -5), rng:NextNumber(11, 15), pickTones(rng))
	brainCoral(sub(s, 5, 1.4, -5.6), rng:NextNumber(5, 6.5), pickTones(rng))
end

local LEFT_FOOT: { Small } = {
	coralPatch,
	function(s) -- broken columns of a colonnade against the wall
		column(sub(s, -8, 0, -5), 5, 26, 1)
		column(sub(s, 7, 0, -5), 5, 26, 0.5)
		block(s, 7, 5, 6, 0, -0.5, -6.6, STONE[1], rad(20, 30, 8))
	end,
	function(s, rng) -- jars, one tipped over
		for index, item in { { -5, 0, 9 }, { 5, -1, 7 } } do
			local jar = sub(s, item[1], 0, -5 + item[2], if index == 2 then rad(0, 20, 0) else rad(0, 0, 4))
			local h = item[3]
			drum(jar, h * 0.9, h * 0.75, 0, -0.2, 0, ORANGE[2])
			drum(jar, h * 0.44, h * 0.3, 0, h * 0.7, 0, ORANGE[1])
			drum(jar, h * 0.64, h * 0.12, 0, h * 0.96, 0, SAND[3])
		end
		starfish(sub(s, 0, 12 + rng:NextNumber(0, 5), -1), 7, YELLOW[2])
	end,
	function(s, rng) -- treasure
		chest(sub(s, 0, 0, -5.4, rad(0, rng:NextNumber(-10, 10), 0)), 10)
		block(s, 7, 2.4, 6, -7, -0.4, -5, GOLD[1], rad(0, 30, 0))
		fanCoral(sub(s, 8, 0, -3), 11, pickTones(rng))
	end,
	function(s) -- a sunken doorway, still lit
		block(s, 13, 18, 1.6, 0, 0, -0.7, DARK, nil, SMOOTH)
		block(s, 4, 19, 5, -7.6, -0.5, -2, STONE[2])
		block(s, 4, 19, 5, 7.6, -0.5, -2, STONE[1])
		block(s, 22, 4.4, 6.4, 0, 18, -2.4, STONE[3])
		block(s, 9, 3.4, 5, 0, 22, -2, GOLD[2])
		glow(s, 1, 14, 0.6, -4.8, 1, -1.8, AQUA)
		glow(s, 1, 14, 0.6, 4.8, 1, -1.8, AQUA)
		block(s, 16, 2.4, 6, 0, -0.5, -5, SAND[1], rad(0, 4, 0))
	end,
	function(s, rng) -- table coral with rocks
		tableCoral(sub(s, -2, 0, -5.4), 9.5, pickTones(rng))
		rocks(sub(s, 7, 0, -5), 6, 20)
	end,
}

local RIGHT_FOOT: { Small } = {
	coralPatch,
	function(s, rng) -- tubes and a starfish
		tubeCoral(sub(s, 0, 0, -5), rng:NextNumber(13, 17), pickTones(rng))
		starfish(sub(s, -9, 11, -1), 7, pickTones(rng)[2])
	end,
	function(s, rng) -- anemone between stones
		rocks(sub(s, 6, 0, -5), 6, 10)
		anemone(sub(s, -3, 0, -5.4), 9.4, pickTones(rng), true)
	end,
	function(s, rng) -- a fan and a brain
		fanCoral(sub(s, -3, 0, -4), rng:NextNumber(14, 17), pickTones(rng))
		brainCoral(sub(s, 7, 0, -5.4), 5.6, pickTones(rng))
	end,
	function(s, rng) -- a cave with someone in it
		block(s, 16, 14, 1.6, 0, 0, -0.7, DARK, nil, SMOOTH)
		block(s, 6, 15, 6, -9, -0.5, -2.4, ROCK[3], rad(0, 10, -5))
		block(s, 6, 14, 6, 9, -0.5, -2.4, ROCK[1], rad(0, -8, 6))
		block(s, 25, 6, 7, 0, 12.6, -2.6, SAND[2], rad(0, 0, 3))
		for _, way in { -1, 1 } do
			glow(s, 2.4, 3.4, 0.6, way * 2.6, 4.6, -1.8, LIT)
		end
		branchCoral(sub(s, 8, 17, -2.6), 8, pickTones(rng))
	end,
	function(s, rng)
		tableCoral(sub(s, 2, 0, -5.4), 9.5, pickTones(rng))
		branchCoral(sub(s, -8, 0, -5), 10, pickTones(rng))
	end,
}

-- Things on top of the wall, in the first 14 studs behind the edge
local LEFT_TOP: { Small } = {
	function(s, rng)
		column(s, 5, 30, if rng:NextNumber() < 0.5 then 1 else 0.6)
		brainCoral(sub(s, 8, 0, 0), 5, pickTones(rng))
	end,
	function(s, rng)
		branchCoral(s, rng:NextNumber(17, 22), pickTones(rng))
	end,
	function(s, rng) -- a lamp post of the old road, grown over
		block(s, 8, 3, 8, 0, -0.5, 0, STONE[1])
		block(s, 3.4, 20, 3.4, 0, 2, 0, STONE[2], rad(0, 0, 4))
		block(s, 7, 2.4, 7, -0.8, 21, 0, GOLD[2], rad(0, 45, 0))
		glow(s, 4, 4.6, 4, -0.8, 23, 0, AQUA, rad(0, 45, 0))
		block(s, 6, 2, 6, -0.8, 27.4, 0, GOLD[2], rad(0, 45, 0))
		fanCoral(sub(s, 7, 0, 1), 11, pickTones(rng))
	end,
	function(s, rng)
		kelp(s, rng:NextNumber(30, 38), 0, -0.5, 0, s.At.X % 7)
		rocks(sub(s, 6, 0, 0), 6, 30)
	end,
	function(s, rng)
		tableCoral(s, rng:NextNumber(13, 16), pickTones(rng))
	end,
}

local RIGHT_TOP: { Small } = {
	function(s, rng)
		fanCoral(s, rng:NextNumber(18, 23), pickTones(rng))
	end,
	function(s, rng)
		tubeCoral(s, rng:NextNumber(16, 21), pickTones(rng))
	end,
	function(s, rng)
		anemone(s, rng:NextNumber(11, 14), pickTones(rng))
	end,
	function(s, rng)
		branchCoral(sub(s, -2, 0, 0), rng:NextNumber(18, 23), pickTones(rng))
		brainCoral(sub(s, 8, 0, -1), 5.4, pickTones(rng))
	end,
	function(s, rng)
		kelp(s, rng:NextNumber(32, 42), 0, -0.5, 0, s.At.X % 7)
		tableCoral(sub(s, 8, 0, 0), 8, pickTones(rng))
	end,
}

-- A crab that hurries along the top of the wall
local function crab(site: Site, x: number, seed: number)
	local s = sub(site, x, 0, -4)
	local parts: { BasePart } = {
		block(s, 7, 3.4, 5, 0, 1.6, 0, RED[2]), block(s, 5.4, 1.4, 4, 0, 4.8, 0, RED[3]),
	}
	for _, way in { -1, 1 } do
		table.insert(parts, block(s, 1.7, 2.6, 1.7, way * 1.6, 5.8, -1.4, WHITE))
		table.insert(parts, block(s, 3.4, 3.4, 2.6, way * 5.4, 3.4, -2.6, RED[3], rad(0, 0, way * 24)))
		table.insert(parts, block(s, 1.2, 2.8, 5, way * 4.2, -0.1, 0.6, RED[1], rad(0, 0, way * 26)))
	end
	group(site, CFrame.new(x, 0, -4), parts, "Crab", { Seed = seed, Reach = 10 })
end

-- A jellyfish: a bell in two tones over soft arms
local function jelly(site: Site, s: number, x: number, y: number, z: number, tones: Tones, seed: number)
	local at = sub(site, x, y, z)
	local parts: { BasePart } = {
		block(at, s, s * 0.34, s, 0, 0, 0, tones[2]), block(at, s * 0.7, s * 0.26, s * 0.7, 0, s * 0.3, 0, tones[3], rad(0, 22, 0)), 
	}
	for index = 0, 2 do
		local arm = sub(at, 0, 0, 0, rad(0, index * 120 + 20, 0))
		table.insert(parts, block(arm, s * 0.13, s * (0.9 + index % 2 * 0.4), s * 0.09, 0, -s * (0.9 + index % 2 * 0.4), s * 0.28, tones[if index % 2 == 0 then 3 else 1], rad(6, 0, 0)))
	end
	group(site, CFrame.new(x, y, z), parts, "Jelly", { Seed = seed, Speed = 0.9, Reach = 5 })
end

-- A turtle with rowing flippers, on a wide lap
local function turtle(site: Site, s: number, x: number, y: number, z: number, wide: number, deep: number, seed: number)
	local at = sub(site, x, y, z)
	local lap = { Seed = seed, Wide = wide, Deep = deep, Speed = 0.17 }
	group(site, CFrame.new(x, y, z), {
		block(at, s * 0.9, s * 0.22, s * 1.1, 0, 0, 0, DOME[1]), block(at, s * 0.7, s * 0.18, s * 0.86, 0, s * 0.18, 0, DOME[2]), block(at, s * 0.4, s * 0.12, s * 0.5, 0, s * 0.33, 0, DOME[3]),
		block(at, s * 0.7, s * 0.1, s * 0.9, 0, -s * 0.08, 0, SAND[2]), block(at, s * 0.34, s * 0.28, s * 0.4, 0, s * 0.02, -s * 0.72, KELP[3]),
		block(at, s * 0.38, s * 0.08, s * 0.08, 0, s * 0.16, -s * 0.84, DARK, nil, SMOOTH), block(at, s * 0.16, s * 0.08, s * 0.3, -s * 0.34, 0, s * 0.62, KELP[2], rad(0, -30, 0)),
		block(at, s * 0.16, s * 0.08, s * 0.3, s * 0.34, 0, s * 0.62, KELP[2], rad(0, 30, 0)),
	}, "Swim", lap)
	for _, way in { -1, 1 } do
		local row = table.clone(lap) :: { [string]: any }
		row.Way, row.Offset = way, Vector3.new(way * s * 0.4, s * 0.08, -s * 0.3)
		group(site, CFrame.new(x + way * s * 0.4, y + s * 0.08, z - s * 0.3), {
			block(at, s * 0.7, s * 0.09, s * 0.26, way * s * 0.7, s * 0.04, -s * 0.22, KELP[2], rad(0, way * -24, 0)),
			block(at, s * 0.3, s * 0.07, s * 0.2, way * s * 1.04, s * 0.05, -s * 0.05, KELP[3], rad(0, way * -44, 0)),
		}, "Swim", row)
	end
end

local function buildNear(chunkAt: Chunks, side: number, rng: Random)
	local yaw = CFrame.Angles(0, if side < 0 then math.pi else 0, 0)
	local function siteAt(offset: number, y: number, z: number): Site
		return { Parent = chunkAt(X0 + offset), At = CFrame.new(X0 + offset, y, side * z) * yaw }
	end

	-- Sand drifts against the wall, with a pearl of light now and then
	for offset = 25, LENGTH - 24, 25 do
		local s = siteAt(offset, LANE_Y, WALL_Z)
		block(s, 26, 2.4 + offset % 3, 5, 0, -0.6, -1.6, SAND[offset % 2 + 2], rad(0, rng:NextNumber(-5, 5), 0))
		if offset % 75 == 0 then
			glow(s, 2.6, 2.4, 2.6, 6, 3, -2.6, AQUA, rad(0, 45, 0))
		end
	end
	-- The edge of the wall: sand that spills over, rock and coral under it
	local count = 74
	local wide = LENGTH / count
	for index = 1, count do
		local s = siteAt((index - 0.5) * wide, SHELF_Y, WALL_Z)
		if index % 2 == 0 then
			local h = rng:NextNumber(3.4, 7)
			block(s, wide + 1, h, 4, 0, 0.3 - h, -0.4, SAND[if index % 4 == 0 then 2 else 3])
		else
			local h = rng:NextNumber(5, 9)
			block(s, wide + 0.4, h, 3, 0, 0.15 - h, -0.2, if index % 4 == 1 then SAND[1] else ROCK[3])
		end
	end
	-- Coral all over the wall: shelves, fans pressed flat, clumps on small ledges
	local kind = 1
	for offset = 24, LENGTH - 14, 34 do
		local s = siteAt(offset + rng:NextNumber(-3, 3), LANE_Y + rng:NextNumber(9, 22), WALL_Z)
		local tones = pickTones(rng)
		kind = (kind + rng:NextInteger(1, 4) - 1) % 5 + 1 -- never the same twice in a row
		if kind == 1 then -- shelves
			block(s, 20, 3, 11, 0, 0, -3.8, tones[2], rad(0, 9, 4))
			block(s, 13, 2.6, 8.4, 5, 2.6, -3.2, tones[3], rad(0, 12, 4))
			block(s, 13, 3, 7, 1, -2.7, -2, tones[1], rad(0, 9, 4))
		elseif kind == 2 then
			fanCoral(sub(s, 0, -6, -1.4, rad(-9, 0, 0)), rng:NextNumber(20, 25), tones)
		elseif kind == 3 then
			placeNamed(s.Parent, "LavaCanyonRock", s.At * CFrame.new(0, -7, -1), 2.4, { RockLow = ROCK[1], Rock = ROCK[3] })
			brainCoral(sub(s, 0, 2, -4), 8.6, tones)
		elseif kind == 5 then -- a shelf coral that grows out sideways
			tableCoral(sub(s, 0, -5, 2, rad(-38, 0, 0)), 16, tones)
			block(s, 12, 5, 5, 0, -8, -1.4, ROCK[2], rad(0, 6, 5))
		else
			placeNamed(s.Parent, "LavaCanyonRock", s.At * CFrame.new(0, -8, -1), 2.2, { RockLow = ROCK[1], Rock = ROCK[2] })
			branchCoral(sub(s, 0, 0, -3), 15.9, tones)
		end
	end

	local foot, top = if side < 0 then LEFT_FOOT else RIGHT_FOOT, if side < 0 then LEFT_TOP else RIGHT_TOP
	local function pickOther(last: number, count: number): number -- never the same twice in a row
		return (last + rng:NextInteger(1, count - 1) - 1) % count + 1
	end
	local low, high = 1, 1
	for offset = 58, LENGTH - 16, 61 do
		low, high = pickOther(low, #foot), pickOther(high, #top)
		foot[low](siteAt(offset + rng:NextNumber(-3, 3), LANE_Y, WALL_Z), rng)
		local x = offset + 29
		if not (side < 0 and math.abs(x - 805) < 40) then -- keeps the gate of the palace in view
			top[high](siteAt(x + rng:NextNumber(-3, 3), SHELF_Y, WALL_Z + 9), rng)
		end
	end
	for index = 0, 3 do
		local offset = 170 + index * 330 + side * 60
		crab(siteAt(offset, SHELF_Y, WALL_Z + 8), 0, index * 2.3 + side)
	end
	-- Jellyfish and turtles over the shelves, shoals along them and high over the lane
	for index = 0, 6 do
		local offset = 130 + index * 200 + side * 40
		jelly(siteAt(offset, 0, 0), 13 + index % 3 * 3, 0, 70 + index % 2 * 16, 96 + index % 3 * 8, CORALS[index % #CORALS + 1], index * 1.4 + side)
		if index % 2 == 0 then
			jelly(siteAt(offset + 34, 0, 0), 9, 0, 84 - index % 2 * 14, 108, CORALS[(index + 2) % #CORALS + 1], index * 2.2)
		end
	end
	for index, start in { 135, 240, 480, 730, 890, 1060, 1355 } do -- clear of the arches
		shoal(siteAt(start + side * 14, 0, 0), 7 + index % 2 * 2, 0, 58 + index % 3 * 8, 94, 60, 15, if index % 2 == 0 then 0.3 else -0.26, CORALS[(index * 2 + 3) % #CORALS + 1])
	end
	for index = 0, 1 do
		turtle(siteAt((if side < 0 then 470 else 765) + index * (if side < 0 then 500 else 310), 0, 0), 18, 0, 100, 104, 72, 18, index * 3 + side)
	end
	if side > 0 then
		for index, start in { 235, 480, 860, 1110 } do
			local s: Site = { Parent = chunkAt(X0 + start), At = CFrame.new(X0 + start, 0, 0) }
			shoal(s, 11, 0, 115 + index % 2 * 6, 0, 64, 92, if index % 2 == 0 then 0.24 else -0.22, CORALS[index])
		end
	end
	for index = 0, 8 do
		bubbles(siteAt(74 + index * 158 + side * 24, LANE_Y, WALL_Z), 3.2, 5, 14, 0, 1, -5, 8)
	end

end

-- Big loose things on the hills wherever no landmark stands. Built last: a chunk
-- that is already full of landmark gets no more.
local MOST = 248 -- parts in one chunk
local function buildLoose(chunkAt: Chunks, side: number, rng: Random)
	local yaw = CFrame.Angles(0, if side < 0 then math.pi else 0, 0)
	local function hasRoom(chunk: Instance): boolean
		local count = 0
		for _, item in chunk:GetDescendants() do
			if item:IsA("BasePart") then
				count += 1
			end
		end
		return count < MOST
	end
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
	for _, row in { { 112, 52, 1.1 }, { 152, 62, 1.6 }, { 200, 74, 2.2 }, { 262, 88, 3.1 } } do
		local z, gap, s = row[1], row[2], row[3]
		for offset = 48 + z % 17, LENGTH - 18, gap do
			local x, deep = offset + rng:NextNumber(-6, 6), z + rng:NextNumber(-5, 5)
			local free = hasRoom(chunkAt(X0 + x))
			for _, area in CLEAR[side] do
				if x > area[1] - 6 and x < area[2] + 6 and deep > area[3] - 6 and deep < area[4] + 8 then
					free = false
				end
			end
			if free then
				local site: Site = { Parent = chunkAt(X0 + x), At = CFrame.new(X0 + x, getGround(x, deep) - 0.5, side * deep) * yaw }
				local pick = rng:NextInteger(1, 8)
				if side < 0 and pick <= 2 then
					column(site, 7 * s, 44 * s, if pick == 1 then 1 else 0.55)
				elseif pick == 8 then
					rocks(site, 19 * s, rng:NextNumber(0, 50))
				else
					local kind = (pick - 1) % 6 + 1
					KINDS[kind](sub(site, 0, 0, 0, rad(0, rng:NextNumber(-24, 24), 0)), 25 * s * SHARE[kind] * rng:NextNumber(0.85, 1.15), pickTones(rng))
				end
			end
		end
	end
end

-- BIOME -----------------------------------------------------------------------
function SunkenKingdomBuilder.build(parent: Instance, scenery: Instance): Folder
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
	local function landmark(name: string, offset: number, y: number, z: number): (Site, Site)
		local at = CFrame.new(X0 + offset, y, z) * CFrame.Angles(0, if z < 0 then math.pi else 0, 0)
		return { Parent = persistent(zone, name), At = at }, { Parent = details, At = at }
	end
	local far, near = landmark("Shipwreck", 205, PLATEAU_Y, -144)
	shipwreck(far, near)
	far, near = landmark("LeaningKing", 480, PLATEAU_Y, -140)
	leaningKing(far, near)
	far, near = landmark("Palace", 805, PLATEAU_Y, -140)
	palace(far, near)
	far, near = landmark("Aqueduct", 1100, 54, -158)
	aqueduct(far, near)
	far, near = landmark("RoundTemple", 1337, PLATEAU_Y, -150)
	roundTemple(far, near)

	far, near = landmark("GiantReef", 192, PLATEAU_Y, 140)
	giantReef(far, near)
	far, near = landmark("KelpForest", 480, 41, 118)
	kelpForest(far, near)
	far, near = landmark("ClamGarden", 765, PLATEAU_Y, 140)
	clamGarden(far, near)
	far, near = landmark("Vents", 1045, 52, 142)
	vents(far, near)
	far, near = landmark("Nautilus", 1315, PLATEAU_Y, 146)
	nautilus(far, near)
	spread(details, chunkAt)
	for _, side in { -1, 1 } do
		buildLoose(chunkAt, side, rng)
	end

	buildGateway(zone)
	buildArches(zone)
	buildLight(zone, rng)
	buildWhale(zone, "Whale", 1, 0, Vector3.zero, WHALE, true)
	buildWhale(zone, "WhaleCalf", 0.36, 1.6, Vector3.new(44, -6, 0), { WHALE[2], WHALE[3], rgb(170, 206, 250) }, false)
	zone.Parent = parent
	return zone
end

return SunkenKingdomBuilder
