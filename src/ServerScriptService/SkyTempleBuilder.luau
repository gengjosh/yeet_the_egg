--!strict
-- SkyTempleBuilder: biome 9, x 8000 to 9750, the last place in the game.
-- Map folder: YeetMap.Biome9_SkyTemple. See docs/AGENTS.md.
--   left   (z < 0) wind garden, cascade isles, the golden sun temple, a teal pagoda,
--          the sun sphere
--   right  (z > 0) waterfall isles, the great bell, the giant blossom tree, the sky
--          harbour, the stairway of sun gates
--   lane   a gateway, a golden bridge between two isles, and above it all a slow
--          procession of golden barges and a dragon kite made of lanterns
--   end    the great sun temple above a sea of clouds, behind the finish
-- X is given from the start of the biome ("offset") unless a comment says so.
-- Moving things are tagged "SkyTempleMover" and moved by SkyTempleLife on each client.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BiomeBuilder = require(script.Parent.BiomeBuilder)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)

local SkyTempleBuilder = {}

local brick, box, solid, persistent = BiomeBuilder.brick, BiomeBuilder.box, BiomeBuilder.solid, BiomeBuilder.persistent
local zRange = BiomeBuilder.zRange

local INDEX = 9
local style = Config.getStyle(INDEX)
local rgb = Color3.fromRGB
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local WHITE = Color3.new(1, 1, 1)

-- Tones run from low (dark) to top (light)
type Tones = { Color3 }
local MARBLE: Tones = { rgb(204, 192, 212), rgb(238, 230, 230), rgb(255, 252, 244) }
local GOLD: Tones = { rgb(206, 122, 22), rgb(255, 184, 40), rgb(255, 224, 112) }
local CLOUD: Tones = { rgb(136, 180, 252), rgb(186, 216, 255), rgb(250, 252, 255) }
local GRASS: Tones = { rgb(34, 138, 92), rgb(70, 194, 92), rgb(150, 232, 100) }
local ROCK: Tones = { rgb(108, 94, 164), rgb(146, 130, 198), rgb(188, 174, 224) }
local BLOSSOM: Tones = { rgb(214, 66, 134), rgb(255, 122, 178), rgb(255, 190, 216) }
local GINKGO: Tones = { rgb(226, 132, 26), rgb(255, 186, 46), rgb(255, 226, 110) }
local CORAL: Tones = { rgb(182, 42, 58), rgb(238, 78, 68), rgb(255, 142, 108) }
local TEAL: Tones = { rgb(14, 108, 142), rgb(26, 168, 188), rgb(118, 226, 222) }
local AZURE: Tones = { rgb(40, 78, 192), rgb(62, 126, 242), rgb(142, 188, 255) }
local WATER: Tones = { rgb(48, 146, 236), rgb(104, 204, 255), rgb(214, 246, 255) }
local WOOD: Tones = { rgb(108, 56, 58), rgb(150, 84, 66) }
local INK = rgb(50, 42, 104) -- openings
local LIT = rgb(255, 222, 116) -- neon

-- The lane and wall in cooler tones than the shared ones: on nearly white marble
-- bright sunlight would swallow the pattern, the eggs and the creatures.
local marble = table.clone(style)
marble.GroundA, marble.GroundB = rgb(238, 226, 214), rgb(206, 194, 212)
marble.WallA, marble.WallB = rgb(244, 228, 224), rgb(216, 200, 220)

-- LAYOUT (studs)
local BIOME = GameConfig.Biomes[INDEX]
local LANE_END = 9750 -- where the map ends; the metres of the last biome go further
local X0, X1 = BIOME.Start / GameConfig.MetersPerStud, LANE_END
local LENGTH = X1 - X0
local LANE_Y = GameConfig.getGroundY(X0)
local WALL_Z = Config.LaneHalfWidth
local SHELF_Y = BiomeBuilder.terraceY(0)
local SLAB = 37.5 -- one marble square of the lane: grander than elsewhere, four across
local OUTER_Z = Config.HillOuterZ
local BANK_Z = 288 -- the cloud banks that close the view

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
		{ To = 350, Steps = { { 75, 29 }, { 93, 39 }, { 212, 56 }, { 252, 76 } } },
		{ To = 640, Steps = { { 75, 29 }, { 90, 36 }, { 224, 54 }, { 258, 78 } } },
		{ To = 1070, Steps = { { 75, 29 }, { 96, 39 }, { 238, 60 }, { 264, 84 } } },
		{ To = 1360, Steps = { { 75, 29 }, { 91, 41 }, { 112, 52 }, { 214, 68 }, { 252, 86 } } },
		{ To = 1705, Steps = { { 75, 29 }, { 95, 39 }, { 214, 58 }, { 256, 78 } } },
		{ To = 1750, Steps = EDGE_STEPS },
	},
	[1] = {
		{ To = 45, Steps = EDGE_STEPS },
		{ To = 335, Steps = { { 75, 29 }, { 92, 38 }, { 222, 56 }, { 256, 78 } } },
		{ To = 600, Steps = { { 75, 29 }, { 91, 41 }, { 114, 50 }, { 210, 66 }, { 248, 84 } } },
		{ To = 865, Steps = { { 75, 29 }, { 97, 39 }, { 218, 58 }, { 254, 80 } } },
		{ To = 1130, Steps = { { 75, 29 }, { 90, 37 }, { 226, 56 }, { 258, 80 } } },
		{ To = 1400, Steps = { { 75, 29 }, { 94, 41 }, { 220, 60 }, { 256, 82 } } },
		{ To = 1705, Steps = { { 75, 29 }, { 92, 39 }, { 120, 50 }, { 150, 61 }, { 182, 72 }, { 216, 84 } } },
		{ To = 1750, Steps = EDGE_STEPS },
	},
}

-- Room the landmarks need: { from, to, |z| from, |z| to }. Loose scenery stays out.
local CLEAR: { [number]: { { number } } } = {
	[-1] = { { 95, 315, 96, 200 }, { 385, 615, 96, 222 }, { 712, 1008, 90, 250 }, { 1110, 1330, 96, 205 }, { 1450, 1625, 96, 205 } },
	[1] = { { 70, 310, 96, 215 }, { 390, 545, 100, 205 }, { 645, 820, 96, 212 }, { 890, 1105, 92, 215 }, { 1185, 1345, 92, 190 }, { 1490, 1605, 78, 250 } },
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

-- MOVING THINGS ---------------------------------------------------------------
local function move(p: BasePart, motion: string, attributes: { [string]: any }?)
	p:SetAttribute("Motion", motion)
	for key, value in attributes or {} do
		p:SetAttribute(key, value)
	end
	CollectionService:AddTag(p, "SkyTempleMover")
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

-- PIECES ----------------------------------------------------------------------
-- What the whole biome is made of. All stand on y with their front to -Z.

-- A chunky layered cloud, about 30 wide and 20 high at s = 1.
local function cloud(site: Site, s: number, x: number, y: number, z: number, turn: number, tones: Tones?)
	local c = sub(site, x, y, z, CFrame.Angles(0, turn, 0))
	local t = tones or CLOUD
	block(c, 31 * s, 7 * s, 17 * s, 0, 0, 0, t[1])
	block(c, 15 * s, 11 * s, 15 * s, -9 * s, 2.6 * s, -1.4 * s, t[2])
	block(c, 13 * s, 8 * s, 14 * s, 10 * s, 3 * s, 1.2 * s, t[2]:Lerp(t[3], 0.5))
	block(c, 17 * s, 12 * s, 12 * s, 0.5 * s, 7 * s, 0.6 * s, t[3])
end

-- A blossom or ginkgo tree, about 30 high at s = 1.
local function tree(site: Site, s: number, x: number, y: number, z: number, tones: Tones, turn: number)
	local t = sub(site, x, y, z, CFrame.Angles(0, turn, 0))
	block(t, 3.6 * s, 15 * s, 3.6 * s, 0.6 * s, -0.8 * s, 0, WOOD[2], rad(0, 0, -9))
	block(t, 2.4 * s, 9 * s, 2.4 * s, 4.6 * s, 9 * s, 0, WOOD[2], rad(0, 0, -38))
	big(t, 17 * s, 6 * s, 15 * s, -1 * s, 13 * s, 0, tones[1], rad(0, 10, 4))
	block(t, 12 * s, 6 * s, 11 * s, 8.5 * s, 14.6 * s, -1 * s, tones[2], rad(0, -18, -6))
	big(t, 15 * s, 6.4 * s, 13 * s, -1.6 * s, 17.6 * s, 0.6 * s, tones[2], rad(0, 24, 3))
	block(t, 9.5 * s, 5.4 * s, 8.6 * s, 0.6 * s, 23 * s, 0, tones[3], rad(0, 42, -4))
end

-- A temple roof: dark eaves, four slopes, corner ridges that curl up. w and d
-- are the eaves; the flat top is a good third of that.
local function roof(site: Site, w: number, d: number, h: number, x: number, y: number, z: number, tones: Tones, ridge: Color3)
	local r = sub(site, x, y, z)
	local iw, id = w * 0.4, d * 0.4
	local sw, sd = (w - iw) / 2, (d - id) / 2
	local e = h * 0.2
	big(r, w * 1.02, e, d * 1.02, 0, 0, 0, tones[1])
	big(r, iw + 0.4, h * 1.02, id + 0.4, 0, e * 0.5, 0, tones[3])
	wedge(r, w * 0.93, h - e, sd, 0, e - 0.1, -(id + sd) / 2, tones[2])
	wedge(r, w * 0.93, h - e, sd, 0, e - 0.1, (id + sd) / 2, tones[2], rad(0, 180, 0))
	wedge(r, id + 0.6, h - e, sw, -(iw + sw) / 2, e, 0, tones[2]:Lerp(tones[3], 0.35), rad(0, 90, 0))
	wedge(r, id + 0.6, h - e, sw, (iw + sw) / 2, e, 0, tones[2]:Lerp(tones[3], 0.35), rad(0, -90, 0))
	local thick = math.clamp(math.min(w, d) * 0.055, 1, 5)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local tip = Vector3.new(sx * w * 0.54, h * 0.36, sz * d * 0.54)
			beam(r, Vector3.new(sx * iw * 0.46, h, sz * id * 0.46), tip, thick, ridge)
			if w > 90 then
				block(r, thick * 1.3, thick * 2.6, thick * 1.3, tip.X, tip.Y - thick * 0.6, tip.Z, ridge, rad(0, 45, 0))
			end
		end
	end
end

-- A simple roof for small and far things: eaves, two slopes and a golden ridge
local function gable(site: Site, w: number, d: number, h: number, x: number, y: number, z: number, tones: Tones)
	local r = sub(site, x, y, z)
	block(r, w * 1.06, h * 0.26, d * 1.1, 0, 0, 0, tones[1])
	wedge(r, w, h * 0.8, d / 2, 0, h * 0.24, -d / 4, tones[2])
	wedge(r, w, h * 0.8, d / 2, 0, h * 0.24, d / 4, tones[3], rad(0, 180, 0))
	block(r, w * 1.14, h * 0.3, d * 0.16, 0, h * 0.94, 0, GOLD[2])
end

-- A pillar with a gold head
local function pillar(site: Site, w: number, h: number, x: number, z: number, color: Color3, y: number?)
	local p = sub(site, x, y or 0, z)
	block(p, w, h, w, 0, 0, 0, color)
	block(p, w * 1.6, h * 0.09, w * 1.6, 0, h * 0.86, 0, GOLD[2])
end

-- A small shrine with a light in it, 24 high at s = 1.
local function shrine(site: Site, s: number, x: number, y: number, z: number, tones: Tones)
	local t = sub(site, x, y, z)
	block(t, 23 * s, 5 * s, 18 * s, 0, -0.6 * s, 0, MARBLE[2])
	for _, sx in { -7, 7 } do
		block(t, 3 * s, 10 * s, 11 * s, sx * s, 4 * s, 0, CORAL[2])
	end
	glow(t, 4.4 * s, 5 * s, 4.4 * s, 0, 5 * s, 0, LIT, rad(0, 45, 0))
	gable(t, 25 * s, 21 * s, 9 * s, 0, 13.4 * s, 0, tones)
end

-- A paper lantern that hangs below y and bobs on its cord
local function lantern(site: Site, s: number, x: number, y: number, z: number, tones: Tones, seed: number)
	local l = sub(site, x, y, z)
	group(site, CFrame.new(x, y, z), {
		block(l, 1.6 * s, 6 * s, 1.6 * s, 0, -5.4 * s, 0, GOLD[1]),
		block(l, 5.4 * s, 5.4 * s, 5.4 * s, 0, -10.2 * s, 0, tones[2]),
		glow(l, 5.8 * s, 1.5 * s, 5.8 * s, 0, -8.2 * s, 0, LIT),
		block(l, 1.4 * s, 4 * s, 1.4 * s, 0, -15 * s, 0, tones[1]),
	}, "Swing", { Seed = seed, Speed = 1.1, Reach = 0.09 })
end

-- A tall banner on a pole; the cloth swings from the crossbar.
local function banner(site: Site, h: number, x: number, y: number, z: number, tones: Tones, seed: number)
	local b = sub(site, x, y, z)
	local w = h * 0.28
	block(b, h * 0.06, h, h * 0.06, 0, 0, 0, GOLD[1])
	block(b, w * 1.3, h * 0.05, h * 0.05, 0, h * 0.9, -h * 0.05, GOLD[2])
	local top = h * 0.9
	group(b, CFrame.new(0, top, -h * 0.06), {
		block(b, w, h * 0.56, h * 0.03, 0, top - h * 0.56, -h * 0.06, tones[2]),
		block(b, w * 0.34, h * 0.13, h * 0.03, -w * 0.33, top - h * 0.68, -h * 0.06, tones[1]),
		block(b, w * 0.34, h * 0.13, h * 0.03, w * 0.33, top - h * 0.68, -h * 0.06, tones[1]),
		block(b, w * 0.5, w * 0.5, h * 0.045, 0, top - h * 0.36, -h * 0.06, GOLD[3], rad(0, 0, 45)),
	}, "Sway", { Seed = seed })
end

-- A wind wheel: eight broad blades round a hub at (x, y, z), facing -Z.
local function windWheel(site: Site, radius: number, x: number, y: number, z: number, a: Tones, b: Tones, speed: number, always: boolean?)
	local at = CFrame.new(x, y, z) * rad(90, 0, 0) -- its own Y is the axle
	local hub = sub(site, x, y, z)
	local parts: { BasePart } = {
		block(hub, radius * 0.34, radius * 0.34, radius * 0.2, 0, -radius * 0.17, 0, GOLD[2]),
	}
	for index = 0, 7 do
		local arm = sub(site, x, y, z, rad(0, 0, index * 45))
		local t = if index % 2 == 0 then a else b
		table.insert(parts, block(arm, radius * 0.3, radius * 0.72, radius * 0.06, radius * 0.07, radius * 0.24, 0, t[2], rad(0, 24, 0)))
		if index % 2 == 0 then
			table.insert(parts, block(arm, radius * 0.2, radius * 0.2, radius * 0.08, radius * 0.1, radius * 0.84, 0, GOLD[3], rad(0, 24, 0)))
		end
	end
	group(site, at, parts, "Turn", { Speed = speed, Seed = x % 6, Always = always })
end

-- Water that pours from y = top down to y = foot. It has a dark back, a pale core and
-- tiles that fall; they start inside the lip and end inside the foam.
local function waterfall(far: Site, near: Site, w: number, x: number, top: number, foot: number, z: number, tiles: number)
	local high = top - foot
	block(far, w, high, 1.6, x, foot, z, WATER[2])
	block(far, w * 0.4, high, 1.6, x - w * 0.12, foot, z - 0.7, WATER[3])
	block(far, w * 0.3, high * 0.8, 1.8, x + w * 0.58, foot + high * 0.2, z + 0.3, WATER[1])
	block(far, w * 1.3, 7, 9, x, top - 5, z + 1.6, WATER[3])
	block(near, w * 1.9, 5, w * 1.1, x, foot - 0.4, z - 1, CLOUD[2], rad(0, 8, 0))
	block(near, w * 1.2, 9, w * 0.8, x + w * 0.2, foot - 0.4, z - 0.6, CLOUD[3], rad(0, -12, 0))
	for index = 0, tiles - 1 do
		local wide = w * (0.24 + index % 3 * 0.1)
		local p = block(near, wide, 5.6, 1.2, x + (index % 3 - 1) * w * 0.29, top - 5, z - 1.7 - index % 2 * 0.3, if index % 2 == 0 then WHITE else WATER[2]:Lerp(WHITE, 0.35))
		move(p, "Fall", { Seed = index / tiles, Speed = 34 / high, Reach = high - 4 })
	end
end

-- A floating island, 60 wide and 48 deep at s = 1. y is its lawn.
local function island(far: Site, s: number, x: number, y: number, z: number, turn: number, pale: number?)
	local i = sub(far, x, y, z, CFrame.Angles(0, turn, 0))
	local function tint(color: Color3): Color3
		return color:Lerp(CLOUD[2], pale or 0)
	end
	big(i, 58 * s, 5 * s, 42 * s, 0, -5 * s, 0, tint(GRASS[2]))
	block(i, 42 * s, 5 * s, 52 * s, 4 * s, -5.5 * s, 0, tint(GRASS[2]:Lerp(GRASS[3], 0.4)))
	block(i, 62 * s, 4 * s, 34 * s, -1 * s, -8.4 * s, 1 * s, tint(GRASS[1]))
	big(i, 50 * s, 11 * s, 40 * s, 1 * s, -16 * s, 0, tint(ROCK[3]))
	block(i, 40 * s, 13 * s, 44 * s, -3 * s, -21 * s, 0, tint(ROCK[2]), rad(0, 8, 0))
	block(i, 28 * s, 22 * s, 24 * s, 2 * s, -39 * s, 0, tint(ROCK[1]), rad(0, -14, 0))
end

-- A golden bridge that arches from one point to the other
local function goldBridge(site: Site, from: Vector3, to: Vector3, wide: number, rise: number, count: number)
	local side = (to - from).Unit:Cross(Vector3.yAxis).Unit
	local function at(t: number): Vector3
		return from:Lerp(to, t) + Vector3.new(0, rise * 4 * t * (1 - t), 0)
	end
	local thick = math.max(wide * 0.1, 1.2)
	for index = 1, count do
		local a, b = at((index - 1) / count), at(index / count)
		local mid, long = (a + b) / 2, (b - a).Magnitude
		local frame = site.At * CFrame.lookAt(mid, b)
		local even = index % 2 == 0
		brick(site.Parent, "Deck", Vector3.new(wide + (if even then 0.6 else 0), thick * 2, long + 0.8), frame * CFrame.new(0, -thick, 0), if even then MARBLE[3] else MARBLE[2]).CastShadow = true
		for _, way in { -1, 1 } do
			local off = side * way * wide * 0.52
			beam(site, a + off + Vector3.new(0, wide * 0.24, 0), b + off + Vector3.new(0, wide * 0.24, 0), thick, GOLD[2])
			if even then
				block(site, thick * 1.8, wide * 0.44, thick * 1.8, a.X + off.X, a.Y - thick * 1.4, a.Z + off.Z, GOLD[3])
			end
		end
	end
end

-- A crane made of paper-like planes: body and two wings that beat by themselves.
local function bird(site: Site, middle: Vector3, across: number, seed: number, speed: number)
	local at = CFrame.new(middle)
	local b = sub(site, middle.X, middle.Y, middle.Z)
	local data = { Seed = seed, Speed = speed, Across = across }
	group(site, at, {
		block(b, 2.4, 2.2, 7, 0, -1.1, 0, WHITE), block(b, 1.2, 1.2, 5, 0, 0, -5, GOLD[2]),
	}, "Bird", data)
	for _, way in { -1, 1 } do
		group(site, at, {
			block(b, 6, 0.7, 4.4, way * 3.6, 0.2, 0, WHITE), block(b, 4, 0.6, 3, way * 8, 0.2, 0.7, AZURE[2]),
		}, "Wing", { Seed = seed, Speed = speed, Across = across, Way = way })
	end
end

-- THE PROCESSION ----------------------------------------------------------------
-- A golden sky barge, 92 long, riding on its own cloud. y = 0 is its deck.
local function barge(s: Site, sail: Tones): { BasePart }
	local parts: { BasePart } = {
		big(s, 17, 7, 56, 0, -13, 2, GOLD[1]),
		big(s, 24, 8, 62, 0, -7.4, 2, GOLD[2]),
		block(s, 26, 2.6, 64, 0, -1.6, 2, MARBLE[3]),
		-- Bow and stern sweep up
		wedge(s, 20, 13, 18, 0, -11, -36, GOLD[2], rad(180, 0, 0)),
		block(s, 7, 24, 8, 0, -5, -41, GOLD[2], rad(24, 0, 0)),
		block(s, 9, 7, 11, 0, 15, -49, GOLD[3], rad(10, 0, 0)),
		glow(s, 5, 5, 5, 0, 8.6, -54, LIT, rad(0, 45, 0)),
		big(s, 21, 13, 15, 0, 0, 27, MARBLE[2]),
		block(s, 8, 27, 7, 0, 2, 38, GOLD[2], rad(-20, 0, 0)),
		-- The cloud it rides on
		block(s, 34, 7, 52, 0, -20, 4, CLOUD[1]),
		block(s, 38, 6, 26, 0, -17.4, 16, CLOUD[2]),
		block(s, 26, 7, 22, 3, -18.4, -18, CLOUD[3]),
		block(s, 24, 6, 26, -3, -19, 40, CLOUD[3]),
		-- Mast with two sails like fans
		block(s, 3, 60, 3, 0, 0, 6, WOOD[2]),
		big(s, 36, 21, 2, 0, 12, 3, sail[2], rad(9, 0, 0)),
		block(s, 30, 6, 2.4, 0, 31, 5.4, sail[3], rad(9, 0, 0)),
		big(s, 23, 14, 2, 0, 39, 4, sail[2], rad(9, 0, 0)),
		block(s, 40, 2.4, 3, 0, 10, 2, GOLD[1]),
		block(s, 10, 10, 2.8, 0, 19, 1.6, GOLD[3], rad(9, 0, 45)),
		glow(s, 12, 4, 0.8, 0, 5, 19.2, LIT),
	}
	for _, way in { -1, 1 } do
		-- Oars that look like wings, and lamps along the rail
		table.insert(parts, block(s, 20, 1.8, 13, way * 20, -5, 8, sail[3], rad(0, way * -14, way * 16)))
		table.insert(parts, block(s, 14, 1.6, 9, way * 32, -1.4, 13, WHITE, rad(0, way * -20, way * 22)))
		table.insert(parts, glow(s, 0.8, 1.6, 44, way * 13.2, -3, 2, LIT))
	end
	return parts
end

-- Everything here is parked along its loop; SkyTempleLife moves it.
local BARGES, DRAGON_PARTS = 4, 14
local function buildProcession(zone: Instance)
	local sky = persistent(zone, "Procession")
	local sails = { CORAL, TEAL, BLOSSOM, AZURE }
	for index = 1, BARGES do
		local s: Site = { Parent = sky, At = CFrame.new(X0 + 200 + index * 220, 172, -58) }
		group(s, CFrame.identity, barge(s, sails[index]), "Barge", { Seed = (index - 1) / BARGES, Always = true })
	end

	-- The dragon kite: a head, lantern segments that get thinner, and a tail
	local GAP = 21
	local function parked(index: number): Site
		return { Parent = sky, At = CFrame.new(X0 + 300, 132, 40 + index * GAP) }
	end
	local h = parked(0)
	local head: { BasePart } = {
		big(h, 19, 13, 20, 0, -6, 0, CORAL[2]), block(h, 15, 8, 17, 0, -4.4, -16, CORAL[2]), block(h, 16, 4, 12, 0, 1.8, -18, GOLD[2]),
		block(h, 13, 4, 18, 0, -9.6, -14, GOLD[1], rad(-10, 0, 0)),
		block(h, 24, 15, 5, 0, -7, 11, GOLD[2], rad(0, 0, 45)), block(h, 30, 20, 4, 0, -10, 14, CORAL[1]), block(h, 20, 20, 5, 0, -10, 13, TEAL[2], rad(0, 0, 45)),
		glow(h, 5, 5, 5, 0, -4, -30, LIT, rad(45, 0, 45)),
	}
	for _, way in { -1, 1 } do
		local more: { BasePart } = {
			glow(h, 2, 4.4, 5, way * 9.4, 0.6, -5, LIT), block(h, 3, 2.6, 9, way * 8.8, 4.8, -5.4, GOLD[3], rad(14, 0, 0)),
			block(h, 3.4, 15, 3.4, way * 7, 8, 5, GOLD[2], rad(34, 0, way * -20)), block(h, 2.8, 9, 2.8, way * 11, 15, 9, GOLD[3], rad(10, 0, way * -52)),
			block(h, 1.6, 1.6, 22, way * 13, -2, -20, GOLD[3], rad(0, way * -28, 0)),
			wedge(h, 3, 9, 10, way * 12, -6, 6, TEAL[3], rad(0, way * -40, way * -60)),
		}
		for _, p in more do
			table.insert(head, p)
		end
	end
	group(h, CFrame.identity, head, "Dragon", { Lag = 0, Always = true })
	for index = 1, DRAGON_PARTS do
		local s = parked(index)
		local w = 17 - 9 * (index / DRAGON_PARTS) ^ 1.4
		local body = if index % 2 == 0 then CORAL else GOLD
		local parts: { BasePart } = {
			big(s, w, w, 17, 0, -w / 2, 0, body[2]),
			block(s, w * 1.16, w * 1.16, 3, 0, -w * 0.58, -7, if index % 2 == 0 then GOLD[2] else CORAL[2]),
			wedge(s, 2.4, w * 0.7, 11, 0, w * 0.5, 1, TEAL[2]),
			glow(s, w * 1.04, 1.6, 9, 0, -w * 0.36, 1.6, LIT),
		}
		if index == 3 or index == 8 then -- kite wings
			for _, way in { -1, 1 } do
				table.insert(parts, block(s, 22, 1.4, 15, way * (w / 2 + 9), -1, 1, TEAL[2], rad(0, way * -16, way * 14)))
				table.insert(parts, block(s, 13, 1.3, 9, way * (w / 2 + 24), 4, 6, TEAL[3], rad(0, way * -26, way * 20)))
			end
		elseif index == DRAGON_PARTS then
			for order = -1, 1 do
				table.insert(parts, block(s, 6, 2, 26, order * 7, -1, 18, if order == 0 then TEAL[2] else TEAL[3], rad(0, order * 24, 0)))
			end
		end
		group(s, CFrame.identity, parts, "Dragon", { Lag = index * GAP, Always = true })
	end
end

-- TERRAIN ---------------------------------------------------------------------
-- Solid hills with broad slabs on top: marble along the lane, clouds above it.
local function buildTerrain(zone: Instance, side: number)
	local walls, terraces = persistent(zone, "Walls"), persistent(zone, "Terraces")
	local wide = table.clone(marble)
	wide.Tile = 125
	BiomeBuilder.buildCliff(walls, wide, Vector3.new((X0 + X1) / 2, LANE_Y, side * WALL_Z), Vector3.new(0, 0, -side), LENGTH)
	local from = 0
	for _, stretch in STRETCHES[side] do
		local below = LANE_Y
		for index, step in stretch.Steps do
			local near, top = step[1], step[2]
			local following = stretch.Steps[index + 1]
			local far = if following then following[1] else BANK_Z + 14
			local z0, z1 = zRange(side, near + 0.5, OUTER_Z)
			solid(terraces, "Hill", Vector3.new(X0 + from + 0.5, LANE_Y - 1, z0), Vector3.new(X0 + stretch.To - 0.2, top - 0.5, z1), style.Hill).CastShadow = true
			local count = math.ceil((stretch.To - from) / (if index == 1 then 60 elseif index == 2 then 105 else 130))
			local long = (stretch.To - from) / count
			for column = 1, count do
				local even = (column + index) % 2 == 0
				local color = if index == 1
					then (if even then marble.GroundA else marble.GroundB)
					elseif index == 2 then (if even then MARBLE[2] else MARBLE[3])
					else (if even then CLOUD[2] else CLOUD[2]:Lerp(CLOUD[3], 0.6))
				z0, z1 = zRange(side, near, far)
				local bottom = if index == 1 then top - 1 else below - 0.5
				local x = X0 + from + (column - 1) * long
				box(terraces, "Terrace", Vector3.new(x, bottom, z0), Vector3.new(x + long, top, z1), color)
			end
			below = top
		end
		from = stretch.To
	end
end

-- Towering clouds along the outer edge. Together they are one closed wall.
local function buildBank(zone: Instance, side: number, rng: Random)
	local bank = persistent(zone, "CloudBank")
	local count = 14
	local wide = LENGTH / count
	for index = 1, count do
		local high = 102 + rng:NextNumber(0, 26) + (if index % 4 == 2 then 36 elseif index % 4 == 0 then 14 else 0)
		local site: Site = { Parent = bank, At = CFrame.new(X0 + (index - 0.5) * wide, LANE_Y, side * (BANK_Z + 27)) * CFrame.Angles(0, if side < 0 then math.pi else 0, 0) }
		-- Every body is wider than its place, at its own depth, so none are level
		block(site, wide + 3, high, 40 + index % 3 * 2.4, 0, 0, 0, CLOUD[1]:Lerp(CLOUD[2], 0.35 + index % 2 * 0.3))
		block(site, wide * 0.9, high * 0.24, 22, rng:NextNumber(-9, 9), high * 0.56, -16 - index % 2 * 3, CLOUD[2])
		block(site, wide * 0.78, high * 0.24, 48, rng:NextNumber(-9, 9), high * 0.84, -3, CLOUD[2]:Lerp(CLOUD[3], 0.55))
		block(site, wide * 0.5, high * 0.17, 36, rng:NextNumber(-13, 13), high * 1.06, -2, CLOUD[3])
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
local function windGarden(far: Site, near: Site)
	for index, item in { { -66, 14, 62, 27 }, { 4, 34, 92, 40 }, { 74, 8, 54, 24 } } do
		local x, z, h, radius = item[1], item[2], item[3], item[4]
		local t = sub(far, x, 0, z)
		local w = radius * 0.6
		big(t, w * 1.9, h * 0.1, w * 1.9, 0, -0.5, 0, MARBLE[1])
		big(t, w * 1.3, h * 0.52, w * 1.3, 0, h * 0.08, 0, MARBLE[3], rad(0, 6, 0))
		big(t, w, h * 0.42, w, 0, h * 0.56, 0, MARBLE[2], rad(0, -5, 0))
		block(t, w * 1.45, h * 0.05, w * 1.45, 0, h * 0.55, 0, GOLD[2])
		roof(t, w * 1.9, w * 1.9, h * 0.22, 0, h * 0.97, 0, if index == 2 then TEAL else CORAL, GOLD[2])
		block(sub(near, x, 0, z), w * 0.5, h * 0.2, 1, 0, h * 0.09, -w * 0.72, INK)
		glow(sub(near, x, 0, z), w * 0.34, h * 0.12, 1, 0, h * 0.66, -w * 0.56, LIT)
		windWheel(if index == 2 then far else near, radius, x, h * 0.82, z - w * 0.98, if index == 2 then CORAL else TEAL, MARBLE, 0.5 + index * 0.12)
	end
	for index, item in { { -100, -4 }, { 36, -14 }, { 102, 0 } } do
		tree(near, 0.85 + index % 3 * 0.18, item[1], 0, item[2], if index % 2 == 0 then GINKGO else BLOSSOM, index * 1.7)
	end
	-- A small stream between marble kerbs
	block(near, 84, 1.4, 9, -10, -0.5, -40, WATER[2])
	block(near, 86, 2.2, 2, -10, -0.5, -34.6, MARBLE[3])
end

local function cascadeIsles(far: Site, near: Site)
	-- Water runs from the highest island to the next, and from there to the clouds
	island(far, 1.15, 6, 122, 52, 0.2)
	island(far, 1.3, 62, 76, 8, -0.3)
	island(far, 1, -66, 58, -4, 0.35)
	waterfall(far, near, 13, 40, 122, 77, 32, 4)
	waterfall(far, near, 16, 62, 76, 0, -30, 6)
	waterfall(far, near, 11, -66, 58, 0, -31, 5)
	goldBridge(near, Vector3.new(-38, 58, 2), Vector3.new(30, 76, 6), 11, 9, 6)
	shrine(near, 1.5, -6, 122, 50, AZURE)
	shrine(near, 1, 78, 76, 12, CORAL)
	tree(near, 1.25, -30, 122, 56, BLOSSOM, 1)
	tree(near, 1.2, 40, 76, 14, GINKGO, 2)
	tree(near, 1.25, -78, 58, 4, BLOSSOM, 0.4)
	for index, item in { { 62, -34 }, { -66, -35 } } do -- pools
		block(near, 44, 1.6, 26, item[1], -0.4, item[2], WATER[2], rad(0, index * 7, 0))
		block(near, 30, 1.8, 32, item[1] + 2, -0.4, item[2], WATER[2], rad(0, index * -9, 0))
	end
	cloud(near, 1.1, 0, 0, -12, 0.4)
	cloud(near, 0.9, -104, 0, -24, 0.3)
	-- Stepping stones that bob on the way up
	for index = 0, 3 do
		local p = big(near, 12 - index % 2 * 2, 5, 11, 20 - index * 7, 82 + index * 11, 14 + index * 7, if index % 2 == 0 then ROCK[3] else GRASS[2], rad(0, index * 25, 0))
		move(p, "Bob", { Seed = index * 1.3, Speed = 0.7, Reach = 2.6 })
	end
end

-- The landmark: the golden sun temple. Three great roofs, a sun ring turning behind it.
local function sunTemple(far: Site, near: Site)
	-- Two terraces and a stairway between golden kerbs
	big(far, 250, 13, 104, 0, -0.6, 10, MARBLE[2])
	block(far, 254, 3, 108, 0, 11, 10, GOLD[2])
	big(far, 196, 13, 84, 0, 12, 12, MARBLE[3])
	block(far, 200, 3, 88, 0, 24, 12, GOLD[2])
	for step = 0, 5 do
		block(far, 52 - step * 1.4, 4.7, 9, 0, step * 4.4 - 0.4, -66 + step * 6.6, if step % 2 == 0 then MARBLE[3] else MARBLE[2])
	end
	for _, way in { -1, 1 } do
		wedge(far, 6, 28, 42, way * 30, -0.4, -51, GOLD[2])
		block(far, 11, 15, 11, way * 32, 0, -72, MARBLE[2])
		orb(far, 9, way * 32, 19, -72, GOLD[3])
	end
	-- Halls, each smaller than the one below
	local halls = { { 146, 35, 60, 27, 184, 98, 26 }, { 98, 27, 44, 82, 136, 78, 24 }, { 60, 23, 30, 128, 92, 56, 26 } }
	for index, hall in halls do
		local w, h, d, y = hall[1], hall[2], hall[3], hall[4]
		big(far, w, h, d, 0, y - 1, 14, MARBLE[3])
		block(far, w + 2, h * 0.14, d + 2, 0, y + h * 0.78, 14, if index == 2 then CORAL[2] else TEAL[2])
		roof(far, hall[5], hall[6], hall[7], 0, y + h - 2, 14, GOLD, GOLD[3])
		-- Pillars along the front, doors and lit windows between them
		local count = 9 - index * 2
		for column = 0, count do
			local x = (column / count - 0.5) * (w - 6)
			pillar(near, 5.6 - index * 0.6, h, x, 14 - d / 2 - 5, CORAL[2], y - 1)
		end
		for column = 1, count do
			local x = ((column - 0.5) / count - 0.5) * (w - 6)
			local middle = column == (count + 1) / 2
			local wide = (w - 6) / count * (if middle then 0.8 else 0.46)
			if middle then
				block(near, wide, h * 0.62, 1, x, y, 14 - d / 2 - 0.4, INK)
			end
			glow(near, wide * 0.72, h * (if middle then 0.46 else 0.4), 1, x, y + h * 0.08, 14 - d / 2 - 0.9, LIT)
		end
	end
	-- Crown
	big(far, 26, 14, 20, 0, 176, 14, MARBLE[3])
	roof(far, 46, 36, 20, 0, 188, 14, GOLD, GOLD[3])
	block(far, 8, 18, 8, 0, 206, 14, GOLD[2], rad(0, 45, 0))
	orb(far, 15, 0, 229, 14, GOLD[3])
	-- Side towers with their own roofs
	for _, way in { -1, 1 } do
		local t = sub(far, way * 104, 12, 6)
		big(t, 32, 44, 32, 0, 0, 0, MARBLE[3])
		block(t, 34.4, 5, 34.4, 0, 34, 0, CORAL[2])
		roof(t, 52, 52, 18, 0, 43, 0, TEAL, GOLD[2])
		big(t, 20, 20, 20, 0, 59, 0, MARBLE[2])
		gable(t, 34, 34, 19, 0, 77, 0, TEAL)
		block(t, 5, 13, 5, 0, 92, 0, GOLD[3], rad(0, 45, 0))
		local d = sub(near, way * 104, 12, 6)
		block(d, 12, 22, 1, 0, 5, -16.6, INK)
		glow(d, 8, 17, 1, 0, 6, -17, LIT)
		banner(near, 46, way * 74, 0, -52, CORAL, way)
		lantern(near, 1.6, way * 62, 60, -42, CORAL, way * 2)
		-- Water from the upper terrace
		waterfall(far, near, 12, way * 84, 27, 0, -46, 3)
		cloud(near, 1, way * 118, 0, -58, way * 0.3)
	end
	-- The sun ring: rays around a golden hoop, and a thin line of light inside it
	local place = CFrame.new(0, 168, 48) * rad(90, 0, 0)
	local parts = ring(far, place, 92, 13, 7, 20, { GOLD[2], GOLD[3] })
	for index = 0, 11 do
		local ray = sub(far, 0, 168, 48, rad(0, 0, index * 30))
		local long = if index % 2 == 0 then 34 else 20
		table.insert(parts, block(ray, if index % 2 == 0 then 13 else 9, long, 5, 0, 97, 0, if index % 2 == 0 then GOLD[3] else CORAL[3]))
		if index % 2 == 0 then
			table.insert(parts, block(ray, 9, 9, 5.6, 0, 97 + long - 4.5, 0, GOLD[2], rad(0, 0, 45)))
		end
	end
	group(far, place, parts, "Turn", { Speed = 0.13, Always = true })
	local light = ring(far, place, 80, 3, 5, 12, { LIT })
	for _, p in light do
		p.Material = NEON
	end
	group(far, place, light, "Turn", { Speed = -0.2, Always = true })
end

local function lanternPagoda(far: Site, near: Site)
	big(far, 78, 9, 74, 0, -0.5, 0, MARBLE[1])
	big(far, 66, 7, 62, 0, 7, 0, MARBLE[3])
	local y = 13
	for floor = 0, 5 do
		local w, h = 40 - floor * 5, 16 - floor
		big(far, w, h, w, 0, y, 0, if floor % 2 == 0 then MARBLE[3] else MARBLE[2])
		local tones = if floor % 2 == 0 then TEAL else AZURE
		if floor < 4 then
			roof(far, w * 1.62, w * 1.62, h * 0.72, 0, y + h - 1, 0, tones, GOLD[2])
		else
			gable(far, w * 1.6, w * 1.6, h * 0.8, 0, y + h - 1, 0, tones)
		end
		if floor < 5 then
			for _, way in { -1, 1 } do
				glow(near, w * 0.2, h * 0.5, 1, way * w * 0.25, y + h * 0.24, -w / 2 - 0.4, LIT)
				if floor % 2 == 0 then
					lantern(near, 1.3 - floor * 0.1, way * w * 0.8, y + h + 1.6, -w * 0.8, CORAL, floor + way)
				end
			end
		end
		y += h * 1.64
	end
	block(far, 4, 24, 4, 0, y - 4, 0, GOLD[2])
	for index = 0, 3 do
		block(far, 11 - index * 2, 2, 11 - index * 2, 0, y + 1 + index * 4.6, 0, GOLD[3], rad(0, index * 20, 0))
	end
	-- Two golden lions guard the way in: chest, head and mane
	for _, way in { -1, 1 } do
		local l = sub(near, way * 25, 0, -46)
		block(l, 15, 6, 20, 0, -0.5, 0, MARBLE[2])
		block(l, 9, 9, 14, 0, 5, 2, GOLD[2])
		block(l, 9.6, 13, 7, 0, 5, -4, GOLD[2], rad(8, 0, 0))
		block(l, 13, 12, 6, 0, 13, -4, GOLD[1], rad(0, 0, 45))
		block(l, 9, 8.6, 9, 0, 15, -7, GOLD[3])
		block(l, 5, 4, 4, 0, 15.6, -12, GOLD[2])
		tree(near, 1.1, way * 58, 0, -18, BLOSSOM, way)
	end
	for step = 0, 2 do
		block(near, 22, 4.8, 7, 0, step * 4.4 - 0.4, -52 + step * 6, if step % 2 == 0 then MARBLE[3] else MARBLE[2])
	end
	cloud(near, 1, -84, 0, -8, 0.4)
	cloud(near, 0.8, 86, 0, 6, -0.4)
end

-- A great model of the sky: three golden rings around a small sun
local function sunSphere(far: Site, near: Site)
	big(far, 104, 8, 84, 0, -0.5, 0, MARBLE[1])
	big(far, 84, 8, 66, 0, 7, 0, MARBLE[3])
	block(far, 88, 3, 70, 0, 13, 0, GOLD[2])
	big(far, 34, 22, 30, 0, 15, 0, MARBLE[2])
	for _, way in { -1, 1 } do
		big(far, 11, 72, 13, way * 46, 14, 0, MARBLE[3], rad(0, 0, way * 9))
		block(far, 15, 7, 17, way * 41, 50, 0, GOLD[2], rad(0, 0, way * 9))
		block(far, 14, 12, 16, way * 34, 84, 0, GOLD[3], rad(0, 0, way * 30))
	end
	local middle = CFrame.new(0, 90, 0)
	orb(far, 32, 0, 90, 0, GOLD[2])
	for _, p in ring(far, middle * rad(20, 0, 12), 19, 3, 3, 9, { LIT }) do
		p.Material = NEON
	end
	for index, item in { { 34, 6, 0.42, TEAL }, { 45, 7, -0.3, CORAL }, { 57, 8, 0.2, GOLD } } do
		local place = middle * rad(64 - index * 22, index * 40, index * 24)
		local tones = item[4]
		local parts = ring(far, place, item[1], item[2], item[2] * 0.8, 15, { tones[2], tones[2], tones[3], tones[2] })
		local ball = far.At * place * CFrame.new(item[1], 0, 0)
		local moon = brick(far.Parent, "Orb", Vector3.one * (item[2] * 1.9), ball, WHITE:Lerp(tones[3], 0.35))
		moon.Shape = Enum.PartType.Ball
		table.insert(parts, moon)
		group(far, place, parts, "Turn", { Speed = item[3], Always = true })
	end
	-- Sundial posts around it, trees and clouds
	for index = 0, 4 do
		local s = sub(near, -44 + index * 22, 0, -50 - (2 - math.abs(index - 2)) * 3)
		block(s, 7, 3, 7, 0, -0.4, 0, MARBLE[1])
		block(s, 4, 12 + index % 2 * 6, 4, 0, 2, 0, MARBLE[3])
		block(s, 6, 6, 6, 0, 13 + index % 2 * 6, 0, if index % 2 == 0 then AZURE[2] else CORAL[2], rad(35, 45, 0))
	end
	for _, way in { -1, 1 } do
		tree(near, 1.15, way * 72, 0, -14, GINKGO, way)
		tree(near, 0.9, way * 66, 0, 22, BLOSSOM, way * 2)
		cloud(near, 1, way * 86, 0, 8, way * 0.4)
		block(near, 20, 12, 1, way * 26, 1, -42.6, INK)
		glow(near, 15, 3, 1, way * 26, 4, -43, LIT)
	end
end

-- LANDMARKS, RIGHT --------------------------------------------------------------
local function fallIsles(far: Site, near: Site)
	island(far, 1.25, -62, 66, 6, -0.2)
	island(far, 1.5, 16, 104, 34, 0.15)
	island(far, 1.05, 84, 60, -4, 0.3)
	waterfall(far, near, 15, -62, 66, 0, -29, 6)
	waterfall(far, near, 18, 14, 104, 0, -9, 7)
	waterfall(far, near, 12, 84, 60, 0, -33, 5)
	goldBridge(near, Vector3.new(-36, 66, 10), Vector3.new(-16, 104, 28), 12, 3, 4)
	goldBridge(near, Vector3.new(50, 104, 24), Vector3.new(76, 60, 4), 12, 5, 4)
	shrine(near, 1.6, 26, 104, 36, CORAL)
	tree(near, 1.4, -14, 104, 40, BLOSSOM, 2)
	tree(near, 1.3, -76, 66, 8, BLOSSOM, 0.6)
	tree(near, 1.3, 84, 60, 2, BLOSSOM, 3)
	for index, item in { { -62, -34, 1 }, { 14, -14, 1.25 }, { 84, -36, 0.9 } } do
		local s = item[3]
		block(near, 46 * s, 1.6, 26 * s, item[1], -0.4, item[2], WATER[2], rad(0, index * 7, 0))
	end
	cloud(near, 1.2, -24, 0, 6, 0.4)
	cloud(near, 1, -104, 0, -12, 0.2)
	for index = 0, 1 do
		bird(near, Vector3.new(14, 84 + index % 2 * 6, -34), 44, index * 0.5, 0.42)
	end
end

local function greatBell(far: Site, near: Site)
	big(far, 112, 9, 82, 0, -0.5, 0, MARBLE[1])
	big(far, 96, 7, 68, 0, 7, 0, MARBLE[3])
	block(far, 99, 2.6, 71, 0, 12, 0, GOLD[2])
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = sx * 34, sz * 23
			big(far, 12, 68, 12, x, 13, z, CORAL[2])
			block(far, 17, 7, 17, x, 13, z, GOLD[1])
			block(far, 15, 5, 15, x, 60, z, GOLD[2])
		end
	end
	big(far, 90, 9, 62, 0, 78, 0, TEAL[1])
	block(far, 94, 4, 66, 0, 85, 0, GOLD[2])
	roof(far, 124, 90, 30, 0, 88, 0, TEAL, GOLD[2])
	big(far, 34, 13, 26, 0, 116, 0, CORAL[2])
	roof(far, 62, 48, 20, 0, 128, 0, TEAL, GOLD[2])
	block(far, 7, 16, 7, 0, 146, 0, GOLD[3], rad(0, 45, 0))
	-- The bell: stepped rings, wider toward the mouth, on a yoke
	local top = 78
	local parts: { BasePart } = { block(far, 7, 12, 7, 0, top - 11, 0, GOLD[1]) }
	for index, item in { { 14, 6 }, { 21, 8 }, { 25, 14 }, { 28, 7 }, { 33, 5 } } do
		top -= item[2]
		local y = top - 9
		table.insert(parts, big(far, item[1], item[2] + 0.4, item[1], 0, y, 0, GOLD[if index % 2 == 0 then 2 else 3]))
		table.insert(parts, block(far, item[1] * 0.98, item[2] + 0.2, item[1] * 0.98, 0, y + 0.1, 0, GOLD[2], rad(0, 45, 0)))
	end
	table.insert(parts, block(far, 9, 9, 1.4, 0, top + 12, -14.6, CORAL[2], rad(0, 0, 45)))
	table.insert(parts, block(far, 7, 9, 7, 0, top - 15, 0, GOLD[1], rad(0, 45, 0)))
	group(far, CFrame.new(0, 79, 0), parts, "Swing", { Seed = 0, Speed = 0.9, Reach = 0.13, Always = true })
	-- The beam that strikes it, hanging on two cords
	group(near, CFrame.new(-34, 70, -10), {
		block(near, 34, 6, 6, -38, 32, -10, WOOD[2]), block(near, 5, 7, 7, -22, 31.4, -10, GOLD[2]), block(near, 5, 7, 7, -53, 31.4, -10, GOLD[2]),
		block(near, 1.4, 34, 1.4, -48, 37, -10, WOOD[1]), block(near, 1.4, 34, 1.4, -28, 37, -10, WOOD[1]),
	}, "Swing", { Seed = 1.7, Speed = 0.9, Reach = 0.07 })
	for step = 0, 2 do
		block(near, 34, 4.8, 7, 0, step * 4.4 - 0.4, -55 + step * 6, if step % 2 == 0 then MARBLE[3] else MARBLE[2])
	end
	for _, way in { -1, 1 } do
		banner(near, 44, way * 68, 0, -40, CORAL, way)
		lantern(near, 1.5, way * 57, 91, -40, CORAL, way)
		tree(near, 1.15, way * 74, 0, -14, GINKGO, way)
	end
end

local function blossomTree(far: Site, near: Site)
	-- Roots grip a mound of cloud and grass
	big(far, 96, 7, 76, 0, -0.5, 0, GRASS[2])
	block(far, 76, 7, 88, 4, -0.8, 0, GRASS[1])
	block(far, 58, 6, 50, -4, 5, 2, GRASS[3])
	for index = 0, 6 do
		local root = sub(far, 0, 4, 0, rad(0, index * 51 + 12, 0))
		big(root, 9, 26, 11, 0, 0, -15, WOOD[index % 2 + 1], rad(-34, 0, 0))
	end
	big(far, 23, 46, 21, 0, 4, 0, WOOD[2], rad(0, 12, 4))
	big(far, 19, 36, 18, -4, 44, 1, WOOD[1], rad(0, -14, 10))
	beam(far, Vector3.new(-4, 60, 0), Vector3.new(44, 92, -6), 11, WOOD[2])
	beam(far, Vector3.new(-4, 64, 0), Vector3.new(-46, 88, -8), 11, WOOD[2])
	beam(far, Vector3.new(-6, 72, 0), Vector3.new(-2, 104, 24), 10, WOOD[1])
	-- { x, y, z, width, height, depth, tone }
	for index, puff in {
		{ 0, 84, 6, 92, 20, 70, 1 }, { 50, 82, -6, 50, 18, 46, 1 }, { -52, 78, -6, 52, 18, 48, 1 },
		{ -30, 94, -14, 50, 22, 42, 2 }, { 24, 98, -12, 58, 22, 46, 2 }, { 56, 96, 4, 34, 18, 36, 3 }, { -60, 92, 2, 34, 17, 34, 3 },
		{ 0, 112, 10, 72, 20, 54, 2 }, { -22, 126, 4, 42, 17, 38, 3 }, { 22, 124, -2, 40, 18, 36, 3 }, { 2, 138, 8, 34, 15, 30, 3 },
	} do
		big(far, puff[4], puff[5], puff[6], puff[1], puff[2], puff[3], BLOSSOM[puff[7]], rad(index % 3 * 2 - 2, index * 23 % 40 - 20, index % 2 * 4 - 2))
	end
	-- Wishes: lanterns on every branch
	for index, item in { { -66, 80, -20 }, { -46, 78, -32 }, { -20, 84, -32 }, { 8, 84, -34 }, { 34, 84, -30 }, { 60, 82, -22 } } do
		lantern(near, 1.3 + index % 2 * 0.4, item[1], item[2], item[3], if index % 2 == 0 then CORAL else GINKGO, index * 1.4)
	end
	shrine(near, 1.2, -52, 0, -38, TEAL)
	shrine(near, 1, 50, 0, -40, AZURE)
	for index = 0, 5 do -- petals drift down
		local p = block(near, 3, 0.8, 3, -55 + index * 22, 72, -26 - index % 2 * 9, BLOSSOM[index % 2 + 2])
		move(p, "Petal", { Seed = index / 6, Speed = 0.1, Reach = 70 })
	end
	cloud(near, 1.1, -78, 0, -6, 0.3)
	cloud(near, 1, 76, 0, -4, -0.3)
end

local function skyHarbour(far: Site, near: Site)
	-- Piers of marble reach over a lake of cloud; a barge lies between them
	for _, x in { -96, -16 } do
		big(far, 22, 30, 74, x, -0.5, 8, MARBLE[2])
		block(far, 26, 4, 78, x, 28, 8, GOLD[2])
		for index = 0, 2 do
			local z = -26 + index * 26
			block(near, 5, 9, 5, x - 9, 32, z, CORAL[2])
			glow(near, 4, 4, 4, x - 9, 41, z, LIT)
		end
		block(near, 14, 19, 1, x, 1, -29.4, INK)
	end
	local dock = sub(far, -56, 34, 2)
	group(far, CFrame.new(-56, 34, 2), barge(dock, AZURE), "Bob", { Seed = 2, Speed = 0.6, Reach = 1.6, Always = true })
	cloud(near, 1.3, -56, 0, -8, 0.1)
	cloud(near, 1.1, -54, 0, -36, 0.5)
	-- The lighthouse with a turning light
	local t = sub(far, 66, 0, 12)
	big(t, 58, 10, 56, 0, -0.5, 0, MARBLE[1])
	big(t, 36, 40, 36, 0, 9, 0, MARBLE[3])
	block(t, 39, 5, 39, 0, 46, 0, GOLD[2])
	big(t, 28, 36, 28, 0, 50, 0, CORAL[2])
	block(t, 31, 5, 31, 0, 82, 0, GOLD[2])
	big(t, 22, 32, 22, 0, 86, 0, MARBLE[3])
	block(t, 32, 4, 32, 0, 116, 0, GOLD[2])
	for _, sx in { -10, 10 } do
		block(t, 3, 18, 22, sx, 119, 0, GOLD[1])
	end
	roof(t, 42, 42, 18, 0, 136, 0, TEAL, GOLD[2])
	block(t, 5, 14, 5, 0, 153, 0, GOLD[3], rad(0, 45, 0))
	group(t, CFrame.new(0, 127, 0), {
		glow(t, 12, 12, 12, 0, 121, 0, LIT), block(t, 40, 9, 5, 0, 122.6, 0, GOLD[3]), block(t, 24, 12, 7, 0, 121, 0, GOLD[2]),
	}, "Turn", { Speed = 0.8, Always = true })
	local d = sub(near, 66, 0, 12)
	block(d, 13, 21, 1, 0, 9, -18.4, INK)
	for index = 0, 2 do
		glow(d, 5, 9, 1, 0, 34 + index * 24, (if index == 0 then -18.4 elseif index == 1 then -14.4 else -11.4), LIT)
	end
	-- Cargo, a stair and trees
	for index, item in { { 20, -30, CORAL }, { 31, -34, TEAL }, { 25, -24, GOLD } } do
		block(near, 10, 9, 9, item[1], -0.4, item[2], item[3][2], rad(0, index * 13, 0))
		block(near, 10.8, 2, 9.8, item[1], 7.2, item[2], item[3][3], rad(0, index * 13, 0))
	end
	banner(near, 44, 28, 0, -8, AZURE, 1)
	banner(near, 40, 104, 0, -20, CORAL, 2)
	tree(near, 1.2, 100, 0, 8, BLOSSOM, 1)
	cloud(near, 1, 66, 0, -36, -0.2)
end

-- Half of the golden bridge over the lane, with the isle it rests on. Its lowest
-- point stays above y 96, over the flying eggs.
local function crossing(far: Site, near: Site, side: number)
	local s = if side < 0 then BLOSSOM else GINKGO
	island(far, 1.35, 0, 54, 12, side * 0.12)
	waterfall(far, near, 15, side * 26, 54, 0, -22, 5)
	waterfall(far, near, 9, side * -28, 54, 0, -21, 4)
	tree(near, 1.3, 27, 54, 24, s, 1)
	tree(near, 1.15, -28, 54, 20, s, 2)
	block(near, 64, 1.6, 30, 0, -0.4, -30, WATER[2], rad(0, 5, 0))
	cloud(near, 1, 56, 0, -8, -0.4)
end

local function sunStair(far: Site, near: Site)
	-- The stair follows the terraces up the hill, through three gates to a shrine
	local steps = { { 79, 29, 13 }, { 92, 39, 28 }, { 120, 50, 30 }, { 150, 61, 32 }, { 182, 72, 34 } }
	for index, step in steps do
		local z, y, deep = step[1] :: number, step[2] :: number, step[3] :: number
		if index > 1 then -- the flight from the level below
			local rise = y - (steps[index - 1][2] :: number)
			for part = 0, 2 do
				block(far, 44 - part, rise * (part + 1) / 3.6, 4.4, 0, y - rise - 0.3, z - 12.4 + part * 4, if part % 2 == 0 then MARBLE[3] else MARBLE[2])
			end
			for _, way in { -1, 1 } do
				wedge(near, 5, rise + 2, 13, way * 25, y - rise - 0.4, z - 6.4, GOLD[2])
			end
		end
		block(far, 40, 1, deep - 2, 0, y - 0.4, z + deep / 2 - 0.6, if index % 2 == 0 then style.GroundB else MARBLE[3])
	end
	for index, item in { { 106, 39, 1 }, { 136, 50, 1.12 }, { 168, 61, 1.24 } } do
		local z, y, s = item[1], item[2], item[3]
		local g = sub(far, 0, y, z)
		for _, way in { -1, 1 } do
			big(g, 9 * s, 46 * s, 10 * s, way * 27 * s, -0.4, 0, if index == 2 then TEAL[2] else CORAL[2])
			block(g, 12 * s, 4 * s, 13 * s, way * 27 * s, 34 * s, 0, GOLD[2])
			block(g, 24 * s, 7 * s, 13 * s, way * 32 * s, 47 * s, 0, GOLD[2], rad(0, 0, way * 13))
		end
		big(g, 60 * s, 7 * s, 11 * s, 0, 44.6 * s, 0, GOLD[2])
		block(g, 48 * s, 5 * s, 8 * s, 0, 34 * s, 0, GOLD[1])
		block(g, 15 * s, 15 * s, 5 * s, 0, 41 * s, -5 * s, GOLD[3], rad(0, 0, 45))
		glow(g, 7 * s, 7 * s, 1.4 * s, 0, 45 * s, -8 * s, LIT, rad(0, 0, 45))
		for _, way in { -1, 1 } do
			lantern(near, 1.2 * s, way * 15 * s, y + 34 * s, z, if index == 2 then CORAL else AZURE, index * 1.7 + way)
		end
	end
	-- The shrine at the top
	local top = sub(far, 0, 72, 200)
	for _, way in { -1, 1 } do
		big(top, 13, 34, 13, way * 27, 0, 4, CORAL[2])
	end
	big(top, 72, 40, 34, 0, 0, 18, MARBLE[3])
	roof(top, 98, 66, 26, 0, 34, 12, AZURE, GOLD[2])
	big(top, 34, 16, 24, 0, 58, 12, MARBLE[2])
	roof(top, 58, 46, 22, 0, 72, 12, AZURE, GOLD[2])
	block(top, 7, 17, 7, 0, 92, 12, GOLD[3], rad(0, 45, 0))
	block(top, 26, 27, 1, 0, 0, 0.6, INK)
	glow(top, 20, 22, 1, 0, 0, 0, LIT)
	for _, way in { -1, 1 } do
		for index = 0, 2 do
			tree(near, 1 + index * 0.16, way * (44 + index % 2 * 8), ({ 39, 50, 61 })[index + 1], ({ 105, 134, 165 })[index + 1], if index == 1 then GINKGO else BLOSSOM, index + way)
		end
	end
end

-- GATEWAY -----------------------------------------------------------------------
-- Two winged pillars, and a bow of cloud with a sun in the middle.
local function buildGateway(zone: Instance)
	local gate = persistent(zone, "Gateway")
	for _, side in { -1, 1 } do
		-- Its front looks back toward the start, so x runs across the lane
		local s: Site = { Parent = gate, At = CFrame.new(X0 + 26, LANE_Y, side * 80) * CFrame.Angles(0, math.pi / 2, 0) }
		local out = -side -- away from the lane
		big(s, 30, 13, 30, 0, -0.5, 0, MARBLE[1])
		big(s, 23, 34, 23, 0, 12, 0, MARBLE[3])
		big(s, 19, 42, 19, 0, 46, 0, MARBLE[2])
		block(s, 24, 6, 24, 0, 84, 0, GOLD[2])
		block(s, 9, 22, 1.4, 0, 16, -12, INK)
		glow(s, 5, 17, 1, 0, 18, -12.6, LIT)
		roof(s, 27, 34, 17, 0, 89, 0, TEAL, GOLD[2])
		block(s, 6, 15, 6, 0, 104, 0, GOLD[3], rad(0, 45, 0))
		-- Wings of long golden feathers that open away from the lane
		for index = 0, 4 do
			local feather = sub(s, out * 9, 52 + index * 7, 1 + index * 0.9, rad(0, 0, -out * (74 - index * 15)))
			local long = 40 + index * 9
			big(feather, 11 - index * 0.6, long, 4, 0, 0, 0, if index % 2 == 0 then GOLD[2] else GOLD[3])
		end
		-- Half of the bow of cloud
		for index, item in { { 60, 98, 24, 11 }, { 45, 103, 24, 12 }, { 29, 107, 24, 12 }, { 11, 109.5, 24, 12 } } do
			local z = side * item[1]
			local b: Site = { Parent = gate, At = CFrame.new(X0 + 26, item[2], z) }
			big(b, 19 - index, item[4], item[3], 0, 0, 0, if index % 2 == 0 then CLOUD[2] else CLOUD[3])
			block(b, 13, 7, item[3] * 0.56, 0, item[4] - 2, side * -2, CLOUD[3])
		end
	end
	local at = CFrame.new(X0 + 26, 149, 0) * rad(0, 0, 90)
	local s: Site = { Parent = gate, At = CFrame.new(X0 + 26, 149, 0) }
	local hoop: Site = { Parent = gate, At = CFrame.identity }
	local parts = ring(hoop, at, 25, 6, 5, 12, { GOLD[2], GOLD[3] })
	for index = 0, 7 do
		local ray = sub(s, 0, 0, 0, rad(index * 45, 0, 0))
		table.insert(parts, block(ray, 3.4, if index % 2 == 0 then 13 else 8, 7, 0, 27, 0, if index % 2 == 0 then GOLD[3] else CORAL[2]))
	end
	group(hoop, at, parts, "Turn", { Speed = 0.35, Always = true })
	orb(s, 25, 0, 0, 0, GOLD[2])
	for _, turn in { 0, 45 } do
		block(s, 6, 19, 19, 0, -9.5, 0, GOLD[3], rad(turn, 0, 0))
	end
end

-- SKY -------------------------------------------------------------------------
-- Pale isles and clouds far behind the cloud banks
local function buildFar(zone: Instance)
	local far = persistent(zone, "FarIsles")
	for index, item in {
		{ 170, 205, -390, 1.7 }, { 400, 250, 430, 2.1 }, { 660, 225, -430, 1.8 }, { 1080, 245, 420, 2.2 },
		
	} do
		local s: Site = { Parent = far, At = CFrame.new(X0 + item[1], item[2], item[3]) * CFrame.Angles(0, if item[3] < 0 then math.pi else 0, 0) }
		local k = item[4]
		island(s, k, 0, 0, 0, index * 0.3 % 0.6 - 0.3, 0.42)
		block(s, 10 * k, 60 * k, 2, 14 * k, -61 * k, -27 * k, WATER[3])
		big(s, 17 * k, 17 * k, 14 * k, -8 * k, -0.5, 2, MARBLE[3])
		gable(s, 27 * k, 23 * k, 11 * k, -8 * k, 16 * k, 2, if index % 2 == 0 then GOLD else TEAL)
	end
	-- Loose clouds that drift a little
	for index, item in { { 90, 236, 170, 2 }, { 480, 262, -200, 2.4 }, { 950, 280, 160, 2.4 }, { 1430, 262, -190, 2.4 } } do
		local s: Site = { Parent = far, At = CFrame.new(X0 + item[1], item[2], item[3]) }
		local k = item[4]
		group(s, CFrame.identity, {
			block(s, 44 * k, 7 * k, 20 * k, 0, 0, 0, CLOUD[1]), block(s, 24 * k, 11 * k, 18 * k, -8 * k, 3 * k, -1, CLOUD[2]), block(s, 19 * k, 9 * k, 15 * k, 11 * k, 4 * k, 2, CLOUD[3]), block(s, 13 * k, 8 * k, 12 * k, -3 * k, 12 * k, 0, CLOUD[3]),
		}, "Drift", { Seed = index * 1.7, Speed = 0.09, Reach = 34, Always = true })
	end
end

-- NEAR SCENERY ----------------------------------------------------------------
-- Small things at the foot of the wall. z = 0 is the wall, -12 the closest to
-- the lane they may come.
type Small = (site: Site, rng: Random) -> ()

local function niche(s: Site, _rng: Random) -- an arch with a golden crane in it
	block(s, 20, 3, 7, 0, -0.4, -3, MARBLE[1])
	block(s, 13, 21, 1, 0, 1, -0.4, INK)
	block(s, 4, 22, 5, -8, 1, -1.4, MARBLE[3])
	block(s, 4, 22, 5, 8, 1, -1.4, MARBLE[3])
	block(s, 24, 5, 6.6, 0, 21, -1.6, GOLD[2])
	block(s, 14, 4, 5.6, 0, 25.4, -1.4, GOLD[3])
	block(s, 6, 8, 4.4, 0, 5, -2.8, GOLD[2], rad(12, 0, 0))
	block(s, 2.4, 9, 2.4, 0, 11, -3.8, GOLD[2], rad(-10, 0, 0))
	wedge(s, 2.6, 2.6, 5, 0, 18, -5.4, GOLD[3])
	block(s, 3, 6, 3, 0, 1.6, -2.8, MARBLE[2])
end

local function fountain(s: Site, _rng: Random) -- water out of the wall into a basin
	block(s, 9, 9, 4, 0, 17, -1.4, GOLD[2], rad(0, 0, 45))
	block(s, 5, 5, 4, 0, 18.4, -3.4, GOLD[1])
	block(s, 4.6, 17, 1.4, 0, 2, -4.6, WATER[2])
	block(s, 2, 17, 1.4, -0.7, 2, -5, WATER[3])
	block(s, 20, 5, 10, 0, -0.4, -5.6, MARBLE[2])
	block(s, 17, 1, 7.4, 0, 4.2, -5.6, WATER[2])
	block(s, 7, 2, 4.4, 0, 4.4, -5.6, WATER[3], rad(0, 14, 0))
	for index = 0, 1 do
		move(block(s, 2, 3.4, 0.8, index * 1.8 - 0.4, 16, -5.6, WHITE), "Fall", { Seed = index / 2, Speed = 1.6, Reach = 12 })
	end
end

local function planter(s: Site, rng: Random) -- a trimmed blossom bush in a gold pot
	local tones = if rng:NextInteger(1, 2) == 1 then BLOSSOM else GRASS
	block(s, 11, 5, 8, 0, -0.4, -4.6, GOLD[2])
	block(s, 12.4, 2, 9.4, 0, 4, -4.6, GOLD[3])
	block(s, 12, 7, 8.6, 0, 5.4, -4.6, tones[1], rad(0, 10, 0))
	block(s, 9.6, 6, 7.4, 0.6, 10.6, -4.4, tones[2], rad(0, -12, 0))
	block(s, 6, 4.4, 5, -0.6, 15.6, -4.4, tones[3], rad(0, 24, 0))
end

local function cloudHeap(s: Site, rng: Random)
	cloud(s, rng:NextNumber(0.52, 0.66), 0, -0.4, -5, 0)
end

local function wallBanners(s: Site, rng: Random) -- three cloths under a golden bar
	local tones = ({ CORAL, AZURE, TEAL })[rng:NextInteger(1, 3)]
	block(s, 25, 2, 2.4, 0, 25, -1.6, GOLD[2])
	block(s, 9, 20, 0.8, 0, 5.6, -1.6, tones[2])
	block(s, 6, 6, 1, 0, 14, -1.8, GOLD[3], rad(0, 0, 45))
	for _, way in { -1, 1 } do
		block(s, 6, 14, 0.8, way * 8.4, 11.6, -1.5, tones[3])
		block(s, 2.6, 4, 0.8, way * 3, 2, -1.6, tones[1])
	end
end

local function brokenPillar(s: Site, _rng: Random) -- an old column with a flame on it
	block(s, 10, 3, 9, 0, -0.4, -5, MARBLE[1])
	block(s, 6.6, 12, 6.6, 0, 2, -5, MARBLE[3], rad(0, 12, 0))
	block(s, 8, 2, 8, 0, 12.6, -5, GOLD[2], rad(0, 12, 0))
	block(s, 13, 5.4, 5.4, 11, -0.4, -6, MARBLE[2], rad(0, 18, 0))
	glow(s, 3.6, 4, 3.6, 0, 14.4, -5, LIT, rad(0, 45, 0))
end

local function bellRack(s: Site, rng: Random)
	block(s, 14, 2, 6, 0, -0.4, -5, MARBLE[1])
	block(s, 2.4, 17, 2.4, -5.6, 1, -5, CORAL[2])
	block(s, 2.4, 17, 2.4, 5.6, 1, -5, CORAL[2])
	block(s, 18, 2.6, 3.6, 0, 17, -5, TEAL[2])
	group(s, CFrame.new(0, 17, -5), {
		block(s, 4.6, 5, 4.6, 0, 9.6, -5, GOLD[3]), block(s, 6.4, 2.4, 6.4, 0, 7.6, -5, GOLD[2]), block(s, 1.4, 4, 1.4, 0, 13.6, -5, GOLD[1]),
	}, "Swing", { Seed = rng:NextNumber(0, 6), Speed = 1.7, Reach = 0.2 })
end

local FOOT: { [number]: { Small } } = {
	[-1] = { niche, planter, wallBanners, fountain, cloudHeap, bellRack },
	[1] = { fountain, wallBanners, brokenPillar, niche, cloudHeap, planter },
}

-- Things on top of the wall, in the first 14 studs behind the edge
local function smallTree(s: Site, rng: Random)
	tree(s, rng:NextNumber(0.72, 0.95), 0, 0, 2, if rng:NextInteger(1, 3) == 1 then GINKGO else BLOSSOM, rng:NextNumber(0, 6))
end
local function smallWheel(s: Site, rng: Random)
	block(s, 6, 3, 6, 0, -0.5, 1, MARBLE[1])
	block(s, 2.6, 17, 2.6, 0, 1, 1, MARBLE[3])
	windWheel(s, 9, 0, 19, -1.4, if rng:NextInteger(1, 2) == 1 then CORAL else AZURE, MARBLE, rng:NextNumber(0.8, 1.5))
end
local function stoneLamp(s: Site, _rng: Random)
	block(s, 9, 3, 9, 0, -0.5, 0, MARBLE[1])
	block(s, 4.6, 8, 4.6, 0, 2, 0, MARBLE[2])
	glow(s, 5.4, 5, 5.4, 0, 10, 0, LIT)
	block(s, 9.6, 2.4, 9.6, 0, 15, 0, TEAL[2])
	block(s, 5.4, 3, 5.4, 0, 17, 0, TEAL[3], rad(0, 45, 0))
end
local function topBanner(s: Site, rng: Random)
	banner(s, rng:NextNumber(24, 30), 0, 0, 0, ({ CORAL, AZURE, TEAL })[rng:NextInteger(1, 3)], rng:NextNumber(0, 6))
end
local function topCloud(s: Site, rng: Random)
	cloud(s, rng:NextNumber(0.6, 0.8), 0, -0.6, 2, rng:NextNumber(-0.3, 0.3))
end

local TOP: { [number]: { Small } } = {
	[-1] = { smallTree, smallWheel, topCloud, stoneLamp, topBanner },
	[1] = { smallTree, stoneLamp, topBanner, topCloud, smallTree },
}

local function buildNear(chunkAt: Chunks, side: number, rng: Random)
	local yaw = CFrame.Angles(0, if side < 0 then math.pi else 0, 0)
	local function siteAt(offset: number, y: number, z: number): Site
		return { Parent = chunkAt(X0 + offset), At = CFrame.new(X0 + offset, y, side * z) * yaw }
	end

	-- A golden kerb shows where the lane ends
	for offset = 25, LENGTH - 24, 50 do
		block(siteAt(offset, LANE_Y, WALL_Z), 49, 2, 2.6, 0, -0.2, -1.3, GOLD[2])
	end
	-- Pillars in the wall
	for offset = 47, LENGTH - 20, 42 do
		local s = siteAt(offset, LANE_Y, WALL_Z)
		block(s, 6, 30, 3, 0, 0, -0.9, MARBLE[3])
		block(s, 9, 3.4, 4.4, 0, 27.4, -1.4, GOLD[2])
	end
	-- The edge of the wall: a marble cornice, with cloud that spills over it
	local count = 60
	local wide = LENGTH / count
	for index = 1, count do
		local s = siteAt((index - 0.5) * wide, SHELF_Y, WALL_Z)
		block(s, wide + 0.4, 3, 4, 0, -2.6, -0.6, if index % 2 == 0 then MARBLE[3] else MARBLE[2])
		if index % 3 ~= 0 then
			local h = rng:NextNumber(8, 13)
			local x = rng:NextNumber(-3, 3)
			block(s, wide * rng:NextNumber(0.75, 0.95), h, 9, x, 4.4 - h, 1, if index % 3 == 1 then CLOUD[2] else CLOUD[2]:Lerp(CLOUD[3], 0.5))
			block(s, wide * 0.5, h * 0.6, 8, x + (if index % 2 == 0 then 5 else -5), 7.6 - h * 0.6, 0.4, CLOUD[3])
		end
	end

	local foot, top = FOOT[side], TOP[side]
	local function pickOther(last: number, amount: number): number -- never the same twice in a row
		return (last + rng:NextInteger(1, amount - 1) - 1) % amount + 1
	end
	local low, high = 1, 1
	for offset = 68, LENGTH - 16, 42 do
		low, high = pickOther(low, #foot), pickOther(high, #top)
		foot[low](siteAt(offset, LANE_Y, WALL_Z), rng)
		-- Nothing in front of the sun stair, the bell and the temple's steps
		local x = offset + 20
		if not (side > 0 and (math.abs(x - 1548) < 36 or math.abs(x - 467) < 30) or side < 0 and math.abs(x - 860) < 30) then
			top[high](siteAt(offset + 20 + rng:NextNumber(-3, 3), SHELF_Y, WALL_Z + 8), rng)
		end
	end

	-- Islets high above the hills; the lowest hang over the second row of trees
	for index, item in {
		{ 340, 172, -205, 0.95 }, { 690, 150, -180, 0.8 }, { 1050, 178, -200, 1 }, { 1400, 160, -190, 0.9 },
		{ 330, 178, 210, 0.95 }, { 610, 152, 185, 0.85 }, { 875, 172, 200, 1 }, { 1180, 168, 205, 0.9 }, { 1445, 176, 200, 1 },
	} do
		if (item[3] < 0) == (side < 0) then
			local s, k = siteAt(item[1], item[2], math.abs(item[3])), item[4] :: number
			island(s, k, 0, 0, 0, index % 3 * 0.3 - 0.3)
			tree(s, 1.3 * k, -13 * k, -0.6, 2, if index % 2 == 0 then GINKGO else BLOSSOM, index)
			block(s, 7 * k, 44 * k, 1.8, 12 * k, -45 * k, -27.4 * k, WATER[3])
			block(s, 3 * k, 30 * k, 1.8, 17 * k, -31 * k, -27 * k, WATER[2])
		end
	end

	-- Clouds well up along the second step
	for offset = 58, LENGTH - 50, 36 do
		local step: Step? = nil
		for _, stretch in STRETCHES[side] do
			step = step or (if offset < stretch.To then stretch.Steps[2] else nil)
		end
		if step and not (side > 0 and math.abs(offset - 1548) < 40) then
			local s = siteAt(offset + rng:NextNumber(-4, 4), step[2], step[1])
			block(s, rng:NextNumber(19, 27), 13, 8, 0, -10.4, 0.4, CLOUD[2])
			block(s, rng:NextNumber(11, 16), 9, 9, rng:NextNumber(-6, 6), -5.4, 0.8, CLOUD[3])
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
	local kind = 0
	for _, row in { { 112, 56, 1.05 }, { 152, 64, 1.4 }, { 196, 72, 1.8 }, { 238, 76, 2.3 }, { 272, 86, 2.8 } } do
		local z, gap, s = row[1], row[2], row[3]
		for offset = 44 + z % 17 + s * 9, LENGTH - 14, gap do
			local x, deep = offset + rng:NextNumber(-6, 6), z + rng:NextNumber(-5, 5)
			local free = true
			for _, area in CLEAR[side] do
				if x > area[1] - 6 and x < area[2] + 6 and deep > area[3] - 6 and deep < area[4] + 8 then
					free = false
				end
			end
			if free then
				kind += rng:NextInteger(1, 2)
				local site = siteAt(x, getGround(x, deep), deep)
				local pick = kind % 6
				if pick == 1 then
					tree(site, 1.15 * s, 0, 0, 0, BLOSSOM, rng:NextNumber(0, 6))
				elseif pick == 3 then
					tree(site, 1.05 * s, 0, 0, 0, GINKGO, rng:NextNumber(0, 6))
				elseif pick == 4 and s < 2 then
					shrine(site, s, 0, 0, 0, if kind % 4 < 2 then TEAL else CORAL)
				elseif pick == 5 then -- a tall lantern tower
					big(site, 8 * s, 32 * s, 8 * s, 0, -1, 0, MARBLE[3])
					glow(site, 6.4 * s, 6 * s, 6.4 * s, 0, 31 * s, 0, LIT)
					block(site, 14 * s, 3 * s, 14 * s, 0, 36 * s, 0, TEAL[1])
					block(site, 10 * s, 4 * s, 10 * s, 0, 38 * s, 0, TEAL[2], rad(0, 45, 0))
				else
					cloud(site, 1.15 * s, 0, -0.8, 0, rng:NextNumber(-0.4, 0.4))
				end
			end
		end
	end
end

-- BEHIND THE FINISH -------------------------------------------------------------
-- A sea of clouds, and the great sun temple rising out of it. The whole lane
-- points at it. Here x counts from the finish.
local function buildBackdrop(zone: Instance, rng: Random)
	local far = persistent(zone, "Backdrop")
	-- The clouds rise in steps, so there is no hole behind the wall
	local steps = { { 34, 250, 27 }, { 150, 400, 36 }, { 320, 895, 47 } }
	for index, step in steps do
		box(far, "Ground", Vector3.new(X1 + step[1], LANE_Y - 1, -640), Vector3.new(X1 + step[2], step[3], 640), CLOUD[2]:Lerp(CLOUD[if index == 2 then 3 else 1], 0.4))
	end
	-- Cloud towers form a funnel toward the temple; the last row closes the horizon
	for _, side in { -1, 1 } do
		for index = 0, 7 do
			local x, z = 52 + index * 92, 122 + (7 - index) * 15 + rng:NextNumber(-10, 10)
			local wide, high = rng:NextNumber(100, 128), rng:NextNumber(62, 96) + index * 5
			local s: Site = { Parent = far, At = CFrame.new(X1 + x, 20, side * (z + wide / 2)) * CFrame.Angles(0, if side < 0 then math.pi else 0, 0) }
			block(s, 95, high, wide, 0, 0, 0, CLOUD[1]:Lerp(CLOUD[2], 0.3 + index % 2 * 0.3))
			block(s, 76, high * 0.36, wide * 0.8, rng:NextNumber(-8, 8), high * 0.82, -4, CLOUD[2]:Lerp(CLOUD[3], 0.5))
			block(s, 48, high * 0.3, wide * 0.54, rng:NextNumber(-10, 10), high * 1.1, -8, CLOUD[3])
			if index < 4 then
				block(s, 58, high * 0.4, 26, rng:NextNumber(-14, 14), -1, -wide / 2 - 9, CLOUD[3])
			end
		end
		for index = 0, 4 do
			local high = 84 + index * 18 + rng:NextNumber(0, 22)
			block({ Parent = far, At = CFrame.new(X1 + 850 - index % 2 * 9, 40, side * (60 + index * 120)) }, 60, high, 126, 0, 0, 0, CLOUD[index % 2 + 1]:Lerp(CLOUD[2], 0.4))
		end
	end

	-- Puffs on the two towers beside the finish, which you see from close by
	for _, side in { -1, 1 } do
		for index, item in { { 21, 212, 46, 44, 30 }, { 58, 262, 60, 36, 22 }, { 88, 206, 54, 28, 26 }, { 30, 306, 66, 58, 24 } } do
			local at = CFrame.new(X1 + 8 - index * 1.5, item[1] :: number, side * (item[2] :: number))
			block({ Parent = far, At = at }, item[5] :: number, item[4] :: number, item[3] :: number, 0, 0, 0, if index % 2 == 0 then CLOUD[2] else CLOUD[3])
		end
	end

	local s: Site = { Parent = far, At = CFrame.new(X1 + 560, 40, 0) * CFrame.Angles(0, math.pi / 2, 0) }
	-- The mountain of cloud and marble it stands on
	big(s, 440, 42, 230, 0, -4, 10, CLOUD[2])
	big(s, 350, 40, 190, 0, 34, 16, CLOUD[3])
	big(s, 290, 26, 150, 0, 70, 20, MARBLE[2])
	block(s, 298, 6, 158, 0, 94, 20, GOLD[2])
	big(s, 226, 20, 122, 0, 98, 22, MARBLE[3])
	block(s, 232, 5, 128, 0, 116, 22, GOLD[2])
	for _, item in { { -176, 4, -116, 1 }, { 172, 6, -112, 1.1 }, { -120, 30, -98, 0.8 }, { 126, 32, -96, 0.8 } } do
		cloud(s, 3.4 * item[4], item[1], item[2], item[3], 0.1)
	end
	-- The way up: from behind the finish over the sea of clouds to the first hall
	for step = 0, 9 do
		local z, y = -466 + step * 43, -8 + step * 12.6
		big(s, 74 - step * 2, 16, 44, 0, y - 7, z, if step % 2 == 0 then MARBLE[3] else MARBLE[2])
		for _, way in { -1, 1 } do
			block(s, 7, 19, 44.4, way * (40 - step), y - 7, z, GOLD[step % 2 + 1])
		end
	end
	for index = 0, 3 do -- pillars of light along it
		for _, way in { -1, 1 } do
			local p = sub(s, way * (98 - index * 8), index * 22 - 14, -430 + index * 80)
			big(p, 17, 72, 17, 0, 0, 0, MARBLE[3])
			glow(p, 13, 13, 13, 0, 72, 0, LIT, rad(0, 45, 0))
			block(p, 27, 7, 27, 0, 85, 0, GOLD[2])
		end
	end
	-- Four halls with golden roofs
	for index, hall in { { 176, 46, 78, 121, 232, 128, 34 }, { 126, 38, 60, 197, 178, 104, 32 }, { 82, 32, 44, 263, 126, 80, 32 }, { 46, 26, 30, 324, 80, 60, 30 } } do
		local w, h, d, y = hall[1], hall[2], hall[3], hall[4]
		big(s, w, h, d, 0, y - 1, 24, MARBLE[3])
		block(s, w + 3, h * 0.16, d + 3, 0, y + h * 0.76, 24, if index % 2 == 1 then CORAL[2] else TEAL[2])
		roof(s, hall[5], hall[6], hall[7], 0, y + h - 2, 24, GOLD, GOLD[3])
		local count = 6 - index
		for column = 0, count do
			block(s, 9 - index, h, 9 - index, (column / count - 0.5) * (w - 8), y - 1, 24 - d / 2 - 7, CORAL[2])
		end
		glow(s, w * 0.8, h * 0.44, 1, 0, y + h * 0.1, 24 - d / 2 - 0.6, LIT)
	end
	block(s, 14, 40, 14, 0, 380, 24, GOLD[3], rad(0, 45, 0))
	-- Two teal towers and two falling rivers
	for _, way in { -1, 1 } do
		local t = sub(s, way * 158, 56, 10)
		for floor = 0, 2 do
			local w = 62 - floor * 13
			big(t, w, 64, w, 0, floor * 70, 0, if floor % 2 == 0 then MARBLE[3] else MARBLE[2])
			gable(t, w * 1.5, w * 1.5, 34, 0, floor * 70 + 60, 0, if floor % 2 == 0 then TEAL else AZURE)
			glow(t, w * 0.4, 18, 1, 0, floor * 70 + 24, -w / 2 - 0.6, LIT)
		end
		block(t, 9, 30, 9, 0, 228, 0, GOLD[3], rad(0, 45, 0))
		waterfall(s, s, 26, way * 122, 96, 8, -66, 4)
	end
	-- The sun behind it: a pale disc, a hoop, and two wheels of rays
	local sun = CFrame.new(0, 300, 120) * rad(90, 0, 0)
	drum(s, 270, 8, 0, 296, 126, rgb(255, 214, 96), rad(90, 0, 0))
	drum(s, 226, 8, 0, 296, 121, rgb(255, 238, 168), rad(90, 0, 0))
	local hoop = ring(s, sun, 146, 20, 14, 16, { GOLD[2], GOLD[3] })
	group(s, sun, hoop, "Turn", { Speed = 0.05, Always = true })
	for order, item in { { 14, 164, 84, 24, 0.05 }, { 10, 176, 48, 40, -0.035 } } do
		local rays: { BasePart } = {}
		for index = 1, item[1] do
			local ray = sub(s, 0, 300, 124 + order * 9, rad(0, 0, index * 360 / item[1]))
			table.insert(rays, block(ray, item[4], item[3], 7, 0, item[2], 0, if order == 1 then GOLD[3] else CORAL[3]))
			if order == 1 and index % 2 == 0 then
				table.insert(rays, block(ray, 17, 17, 7.6, 0, item[2] + item[3] - 8, 0, GOLD[2], rad(0, 0, 45)))
			end
		end
		group(s, sun, rays, "Turn", { Speed = item[5], Always = true })
	end
	-- Isles on both sides, with water that falls into the clouds
	for _, item in { { -250, 150, -230, 2.2 }, { 262, 176, -200, 2.4 }, { -330, 250, 10, 2.2 }, { 340, 270, 30, 2 } } do
		local i = sub(s, item[1], item[2], item[3])
		local k = item[4]
		island(i, k, 0, 0, 0, 0.2, 0.16)
		block(i, 11 * k, 70 * k, 2.4, 6 * k, -70.5 * k, -27 * k, WATER[3])
		tree(i, 1.6 * k, -14 * k, 0, 0, if item[1] < 0 then BLOSSOM else GINKGO, 1)
	end
end

-- BIOME -----------------------------------------------------------------------
function SkyTempleBuilder.build(parent: Instance, scenery: Instance): Folder
	local zone = Instance.new("Folder")
	zone.Name = `Biome{INDEX}_{BIOME.Key}`
	local rng = Random.new(Config.Seed + INDEX)
	local chunkAt = BiomeBuilder.chunkMaker(scenery, INDEX, X0, X1)

	local ground = persistent(zone, "Ground")
	BiomeBuilder.checkerboard(ground, X0, X1, WALL_Z, LANE_Y, marble, SLAB)
	solid(ground, "Floor", Vector3.new(X0, LANE_Y - 4, -WALL_Z - 1), Vector3.new(X1, LANE_Y, WALL_Z + 1))
	BiomeBuilder.buildSeam(ground, Config.getStyle(INDEX - 1), marble, X0)
	for _, side in { -1, 1 } do
		buildTerrain(zone, side)
		buildBank(zone, side, rng)
		buildNear(chunkAt, side, rng)
	end

	-- A landmark's skyline is always there; its details come with the chunks.
	local details = Instance.new("Folder")
	local function landmark(name: string, offset: number, y: number, z: number): (Site, Site)
		local at = CFrame.new(X0 + offset, y, z) * CFrame.Angles(0, if z < 0 then math.pi else 0, 0)
		return { Parent = persistent(zone, name), At = at }, { Parent = details, At = at }
	end
	local far, near = landmark("WindGarden", 205, 39, -152)
	windGarden(far, near)
	far, near = landmark("CascadeIsles", 500, 36, -146)
	cascadeIsles(far, near)
	far, near = landmark("SunTemple", 860, 39, -172)
	sunTemple(far, near)
	far, near = landmark("LanternPagoda", 1165, 52, -166)
	lanternPagoda(far, near)
	far, near = landmark("SunSphere", 1538, 39, -152)
	sunSphere(far, near)

	far, near = landmark("FallIsles", 190, 38, 150)
	fallIsles(far, near)
	far, near = landmark("GreatBell", 467, 50, 168)
	greatBell(far, near)
	far, near = landmark("BlossomTree", 732, 39, 152)
	blossomTree(far, near)
	far, near = landmark("SkyHarbour", 1000, 37, 146)
	skyHarbour(far, near)
	-- The stair is measured from the middle of the lane
	far, near = landmark("SunStair", 1548, 0, 0)
	sunStair(far, near)

	far, near = landmark("CrossingLeft", 1290, 41, -128)
	crossing(far, near, -1)
	far, near = landmark("CrossingRight", 1265, 41, 128)
	crossing(far, near, 1)
	local over: Site = { Parent = persistent(zone, "GoldenBridge"), At = CFrame.new(X0, 0, 0) }
	goldBridge(over, Vector3.new(1290, 95, -112), Vector3.new(1265, 95, 112), 17, 9, 9)
	spread(details, chunkAt)

	buildGateway(zone)
	buildFar(zone)
	buildProcession(zone)
	buildBackdrop(zone, rng)
	zone.Parent = parent
	return zone
end

return SkyTempleBuilder
