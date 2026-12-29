--!strict
-- SnowBuilder: biome 4, x 1250 to 2250. Map folder: YeetMap.Biome4_Snow.
-- See docs/AGENTS.md. The left side is a ski resort: village, piste, snowman,
-- ski jump, grand hotel. The right side is the wild ice: igloos, glacier, the
-- great summit, an ice palace, a ship frozen in, an observatory.
-- Cable cars tie them together: one line along the left terrace, two high over
-- the lane. Things that move are tagged "SnowMover"; SnowLife moves them.
-- `u` is always studs from the start of the biome, `side` -1 is the left.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BiomeBuilder = require(script.Parent.BiomeBuilder)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)

local SnowBuilder = {}

local brick, box, solid, persistent = BiomeBuilder.brick, BiomeBuilder.box, BiomeBuilder.solid, BiomeBuilder.persistent
local zRange, gridCells, placeNamed = BiomeBuilder.zRange, BiomeBuilder.gridCells, BiomeBuilder.placeNamed

local INDEX = 4
local style = Config.getStyle(INDEX)
local rgb = Color3.fromRGB
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon

local SNOW, SNOW_MID, SNOW_LOW = rgb(240, 248, 255), rgb(200, 224, 250), rgb(150, 190, 238)
local ICE, ICE_LOW, ICE_TOP = rgb(78, 164, 255), rgb(40, 102, 224), rgb(150, 216, 255)
local ROCK, ROCK_LOW, ROCK_TOP = rgb(84, 112, 178), rgb(54, 76, 142), rgb(120, 152, 210)
local WOOD, WOOD_LOW, PLANK = rgb(150, 84, 44), rgb(98, 54, 38), rgb(206, 138, 74)
local RED, RED_LOW = rgb(230, 56, 52), rgb(164, 34, 48)
local YELLOW, YELLOW_LOW = rgb(255, 200, 40), rgb(236, 142, 30)
local CREAM, NAVY, STEEL = rgb(255, 236, 204), rgb(36, 46, 96), rgb(72, 96, 160)
local GLOW, DARK, WHITE = rgb(255, 206, 92), rgb(16, 20, 48), rgb(252, 252, 255)
local HAZE = rgb(188, 218, 250)

-- LAYOUT (studs)
local X0 = GameConfig.Biomes[INDEX].Start / GameConfig.MetersPerStud
local X1 = GameConfig.Biomes[INDEX].End / GameConfig.MetersPerStud
local LENGTH = X1 - X0
local LANE_Y = GameConfig.getGroundY(X0)
local WALL_Z, OUTER_Z = Config.LaneHalfWidth, Config.HillOuterZ
local SHELF_Y = BiomeBuilder.terraceY(0) -- top of the wall
local LEFT, RIGHT = -1, 1
local JOIN = 25 -- standard terraces at both ends

-- Between the joins: from u, to u, then { distance from the lane, height } of
-- each step. The first is always the shelf the sleds run on.
type Section = { From: number, To: number, Steps: { { number } } }
local SECTIONS: { [number]: { Section } } = {
	[LEFT] = {
		{ From = JOIN, To = 85, Steps = { { 75, 29 }, { 89, 39 }, { 124, 52 }, { 150, 69 } } },
		{ From = 85, To = 360, Steps = { { 75, 29 }, { 89, 39 }, { 142, 54 }, { 178, 72 } } },
		{ From = 360, To = 540, Steps = { { 75, 29 }, { 89, 39 }, { 202, 72 } } },
		{ From = 540, To = 680, Steps = { { 75, 29 }, { 89, 39 }, { 168, 58 }, { 198, 72 } } },
		{ From = 680, To = 880, Steps = { { 75, 29 }, { 89, 39 }, { 126, 50 }, { 182, 72 } } },
		{ From = 880, To = LENGTH - JOIN, Steps = { { 75, 29 }, { 89, 39 }, { 160, 56 }, { 180, 70 } } },
	},
	[RIGHT] = {
		{ From = JOIN, To = 170, Steps = { { 75, 29 }, { 91, 37 }, { 152, 54 }, { 184, 72 } } },
		{ From = 170, To = 320, Steps = { { 75, 29 }, { 90, 34 }, { 190, 72 } } },
		{ From = 320, To = 480, Steps = { { 75, 29 }, { 90, 44 }, { 108, 58 }, { 128, 72 } } },
		{ From = 480, To = 660, Steps = { { 75, 29 }, { 90, 38 }, { 174, 56 }, { 196, 72 } } },
		{ From = 660, To = 790, Steps = { { 75, 29 }, { 90, 35 }, { 156, 54 }, { 184, 72 } } },
		{ From = 790, To = 950, Steps = { { 75, 29 }, { 90, 43 }, { 110, 57 }, { 128, 72 } } },
		{ From = 950, To = LENGTH - JOIN, Steps = { { 75, 29 }, { 89, 39 }, { 120, 54 }, { 150, 70 } } },
	},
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

-- An upright round slab.
local function disc(site: Site, width: number, h: number, x: number, y: number, z: number, color: Color3): Part
	local p = big(site, h, width, width, x, y, z, color)
	p.Shape = Enum.PartType.Cylinder
	p.CFrame = site.At * CFrame.new(x, y + h / 2, z) * CFrame.Angles(0, 0, math.pi / 2)
	return p
end

-- Falls away toward its front, which `yaw` (degrees) turns.
local function wedge(site: Site, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, yaw: number): BasePart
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
	return p
end

local function beam(site: Site, from: Vector3, to: Vector3, width: number, color: Color3): Part
	return brick(site.Parent, "Beam", Vector3.new(width, width, (to - from).Magnitude), site.At * CFrame.lookAt((from + to) / 2, to), color)
end

-- Two mirrored roof slabs, from (inner, top) down to (outer, bottom). Ridge along Z.
local function slabs(site: Site, z: number, depth: number, top: number, outer: number, bottom: number, thick: number, color: Color3)
	local angle = math.atan2(top - bottom, outer)
	local length = math.sqrt((top - bottom) ^ 2 + outer ^ 2)
	for _, way in { -1, 1 } do
		local at = CFrame.new(way * outer / 2, (top + bottom) / 2, z) * CFrame.Angles(0, 0, -way * angle)
		brick(site.Parent, "Roof", Vector3.new(length, thick, depth), site.At * at * CFrame.new(0, thick / 2, 0), color).CastShadow = true
	end
end

-- Fills the triangle under a roof.
local function gable(site: Site, width: number, rise: number, depth: number, y: number, z: number, color: Color3)
	wedge(site, depth, rise, width / 2, width / 4, y, z, color, -90)
	wedge(site, depth, rise, width / 2, -width / 4, y, z, color, 90)
end

-- A lit window on a front wall at z.
local function window(site: Site, w: number, h: number, x: number, y: number, z: number, frame: Color3)
	block(site, w + 1.6, h + 1.6, 0.8, x, y - 0.8, z - 0.2, frame)
	block(site, w, h, 0.5, x, y, z - 0.6, GLOW, nil, NEON)
end

-- Points a ridge at whoever comes down the lane, so both sides fall away.
local function towardLaunch(side: number): number
	return if side > 0 then math.pi / 4 else math.pi * 0.75
end

-- A box standing on its corner is a mountain: three flat faces and a sharp top.
-- Smaller ones with the same turn, a little higher, make the snowcap.
local CORNER_UP = CFrame.Angles(-math.atan2(1, math.sqrt(2)), 0, 0) * CFrame.Angles(0, 0, math.pi / 4)
local function peak(parent: Instance, tip: Vector3, size: number, yaw: number, rock: Color3, shade: Color3, snow: Color3, share: number, plain: boolean?)
	local turn = CFrame.Angles(0, yaw, 0) * CORNER_UP
	for index, layer in { { 1, 0, rock }, { share + 0.09, 1.2, shade }, { share, 2.8, snow } } :: { { any } } do
		if plain and index == 2 then
			continue
		end
		local width: number = size * layer[1]
		local at = tip + Vector3.new(0, layer[2] - width * math.sqrt(3) / 2, 0)
		brick(parent, "Peak", Vector3.one * width, CFrame.new(at) * turn, layer[3]).CastShadow = index == 1
	end
end

-- PLACES ----------------------------------------------------------------------
local function groundAt(side: number, u: number, z: number): number
	for _, section in SECTIONS[side] do
		if u >= section.From and u < section.To then
			local y = LANE_Y
			for _, step in section.Steps do
				if z >= step[1] then
					y = step[2]
				end
			end
			return y
		end
	end
	return BiomeBuilder.terraceY(math.clamp(math.floor((z - WALL_Z) / Config.TerraceDepth), 0, Config.TerraceSteps))
end

-- A site that looks at the lane, and `lean` radians back toward the launch pad.
local function facing(parent: Instance, side: number, u: number, y: number, z: number, lean: number?): Site
	local yaw = (if side > 0 then 0 else math.pi) + (lean or 0) * side
	return { Parent = parent, At = CFrame.new(X0 + u, y, side * z) * CFrame.Angles(0, yaw, 0) }
end

-- MOVING THINGS ---------------------------------------------------------------
local function move(p: BasePart, motion: string, attributes: { [string]: any }?)
	p:SetAttribute("Motion", motion)
	for key, value in attributes or {} do
		p:SetAttribute(key, value)
	end
	CollectionService:AddTag(p, "SnowMover")
end

-- Builds a model around `at` and welds it to one anchored root that moves.
local function moving(parent: Instance, name: string, at: CFrame, motion: string, attributes: { [string]: any }, build: (site: Site) -> ())
	local model = persistent(parent, name)
	build({ Parent = model, At = at })
	local parts = model:GetChildren()
	local root = brick(model, "Root", Vector3.one, at, WHITE, SMOOTH)
	root.Transparency = 1
	for _, item in parts do
		local p = item :: BasePart
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = root, p
		weld.C0 = at:ToObjectSpace(p.CFrame)
		weld.Parent = p
		p.Massless = true
		p.Anchored = false
	end
	move(root, motion, attributes)
end

local function flag(site: Site, x: number, y: number, z: number, h: number, colorA: Color3, colorB: Color3, seed: number)
	block(site, 1.1, h, 1.1, x, y, z, WHITE)
	block(site, 1.9, 1.9, 1.9, x, y + h, z, YELLOW)
	moving(site.Parent, "Flag", site.At * CFrame.new(x, y + h - 4, z), "Wave", { Seed = seed }, function(cloth)
		for index = 1, 3 do
			block(cloth, 3.6, 6.6 - index * 0.8, 0.7, index * 3.4 - 1.2, -3 + index * 0.4, (index % 2) * 0.4, if index % 2 == 0 then colorB else colorA)
		end
	end)
end

local function smoke(site: Site, x: number, y: number, z: number, seed: number)
	for index = 0, 1 do
		local puff = block(site, 2, 2, 2, x, y - 1, z, if index == 1 then SNOW_MID else WHITE)
		move(puff, "Puff", { Seed = (seed + index / 2) % 1 })
		CollectionService:AddTag(puff, "SnowPuff")
	end
end

-- TERRAIN ---------------------------------------------------------------------
local function buildTerrain(zone: Instance, side: number)
	local walls, terraces = persistent(zone, "Walls"), persistent(zone, "Terraces")
	-- The plain wall: always there. Chunks add the rough bricks in front.
	for index = 0, LENGTH / 50 - 1 do
		local z0, z1 = zRange(side, WALL_Z, WALL_Z + 2)
		box(walls, "Wall", Vector3.new(X0 + index * 50, LANE_Y - 1, z0), Vector3.new(X0 + (index + 1) * 50, SHELF_Y - 0.6, z1), if index % 2 == 0 then style.WallA else style.WallB)
	end
	-- The same steps as the neighbours at both ends
	BiomeBuilder.buildTerraces(terraces, style, side, X0, X0 + JOIN, false)
	BiomeBuilder.buildTerraces(terraces, style, side, X1 - JOIN, X1, false)

	for _, section in SECTIONS[side] do
		local x0, x1 = X0 + section.From, X0 + section.To
		for index, step in section.Steps do
			local near, top = step[1], step[2]
			local below = if index == 1 then LANE_Y else section.Steps[index - 1][2]
			local after = section.Steps[index + 1]
			local far = if after then after[1] + 0.4 else OUTER_Z
			local z0, z1 = zRange(side, near + 0.5, OUTER_Z)
			solid(terraces, "Hill", Vector3.new(x0, below - 1, z0), Vector3.new(x1, top - 1.4, z1), if index % 2 == 0 then ROCK else ROCK_LOW).CastShadow = true
			-- Snow on top, a little over the edge
			z0, z1 = zRange(side, near - 0.9, far)
			for _, cell in gridCells(x0, x1, if index == 1 then 25 elseif after then 50 else 100) do
				local color = if (cell.Index + index) % 2 == 0 then style.GroundA else style.GroundB
				box(terraces, "Snow", Vector3.new(cell.Low, top - 2.6 - index * 0.2, z0), Vector3.new(cell.High, top, z1), color)
			end
		end
	end
end

-- Rough bricks, a thick lip of snow and icicles, on the wall and the next step.
local function buildFaces(chunkAt: Chunks, side: number, rng: Random)
	local inward = Vector3.new(0, 0, -side)
	local columns = LENGTH / 12.5
	local tall = 0 -- the upper bricks are two columns wide
	for column = 0, columns - 1 do
		local x = X0 + (column + 0.5) * 12.5
		local chunk = chunkAt(x)
		local wall = CFrame.lookAlong(Vector3.new(x, LANE_Y, side * WALL_Z), inward)
		local y = 0
		for row = 1, 2 do
			local h = if row == 2 then 32 - y else rng:NextNumber(11, 19)
			local out = rng:NextNumber(0.2, 0.9) + (2 - row) * 0.8
			local wide = if row == 1 then 12.5 else 25
			if row == 1 then
				if column % 2 == 0 then
					tall = h
				end
				h = tall + (column % 2) * 1.5
			elseif column % 2 == 1 then
				continue
			end
			local tone = rng:NextInteger(1, 4) + row
			local color = if tone <= 3 then ROCK elseif tone <= 5 then style.WallB else style.WallA
			brick(chunk, "Brick", Vector3.new(wide, h, out + 1), wall * CFrame.new(side * (wide - 12.5) / 2, y + h / 2, (1 - out) / 2), color)
			y += h
		end
		-- The lip: three lumps for two columns, icicles below some
		for lump = column % 2, 1 do
			local middle = side * (if column % 2 == 1 then 2.1 elseif lump == 0 then -2.1 else 6.25)
			local h, thick = rng:NextNumber(3, 6.5), if lump == 0 then 3.4 elseif column % 2 == 0 then 2.7 else 3
			local at = wall * CFrame.new(middle, SHELF_Y - LANE_Y + 0.25 - lump * 0.12 - h / 2, 0.6 - thick / 2)
			brick(chunk, "Lip", Vector3.new(8.9, h, thick), at, if lump == 0 then SNOW else SNOW_MID)
			if (column + lump) % 3 == 0 then
				local long = rng:NextNumber(4, 8)
				local site: Site = { Parent = chunk, At = at * CFrame.new(0, -h / 2, 0) }
				block(site, 2, long, 1.7, -1.4, 0.4 - long, 0, ICE_TOP)
			end
		end
		local u = x - X0
		if column % 2 == 0 and u > JOIN and u < LENGTH - JOIN then
			-- The step behind the shelf
			for _, section in SECTIONS[side] do
				if u >= section.From and u < section.To then
					local step = section.Steps[2]
					local h = rng:NextNumber(2.5, 5)
					brick(chunk, "Lip", Vector3.new(rng:NextNumber(12, 18), h, 2.4), CFrame.new(x, step[2] + 0.2 - h / 2, side * (step[1] - 1.4)), if column % 4 == 0 then SNOW else SNOW_MID)
				end
			end
		end
	end
end

-- PLANTS ----------------------------------------------------------------------
local function pine(parent: Instance, foot: Vector3, scale: number, rng: Random)
	placeNamed(parent, "CyberTundraPine", CFrame.new(foot) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), scale)
end

local function buildPlants(chunkAt: Chunks, side: number, clear: { { number } }, rng: Random)
	local function isFree(u: number, z: number, room: number): boolean
		for _, spot in clear do -- u, z, half length, half depth
			if math.abs(u - spot[1]) < spot[3] + room and math.abs(z - spot[2]) < spot[4] + room then
				return false
			end
		end
		return true
	end
	local face = if side > 0 then 0 else math.pi
	-- Rows of pines, bigger the farther back
	for _, row in { { 94, 42, 0.8 }, { 118, 37, 1.1 }, { 146, 42, 1.45 }, { 174, 46, 1.8 }, { 208, 56, 2.2 } } do
		for u = 14 + rng:NextNumber(0, 12), LENGTH - 12, row[2] do
			local at, z = u + rng:NextNumber(-6, 6), row[1] + rng:NextNumber(-3, 5)
			if isFree(at, z, 5 * row[3]) then
				local foot = Vector3.new(X0 + at, groundAt(side, at, z), side * z)
				pine(chunkAt(foot.X), foot, row[3] * rng:NextNumber(0.9, 1.2), rng)
			end
		end
	end
	-- Low things on the edge of the shelf, clear of the sleds
	for index = 0, 27 do
		local u = 20 + index * 35.5 + rng:NextNumber(-5, 5)
		if isFree(u, 77.4, 3) and u < LENGTH - 6 then
			local kind = if side == LEFT then index % 3 else (index + 1) % 3
			local at = CFrame.new(X0 + u, SHELF_Y, side * 77.6) * CFrame.Angles(0, face, 0)
			if kind == 0 then
				placeNamed(chunkAt(at.X), "CyberTundraDrift", at, rng:NextNumber(0.9, 1.1))
			elseif side == RIGHT then
				placeNamed(chunkAt(at.X), if kind == 1 then "CyberTundraCrystal" else "CyberTundraSnowRock", at, rng:NextNumber(0.9, 1.1))
			else
				-- A stretch of snowy fence
				local site: Site = { Parent = chunkAt(at.X), At = at }
				for _, x in { -5.4, 0, 5.4 } do
					block(site, 1.6, 5.4, 1.6, x, 0, 0, WOOD)
				end
				block(site, 14, 1.4, 1, 0, 2.6, -0.4, PLANK)
				block(site, 14.6, 1.1, 1.9, 0, 5.2, 0, SNOW)
			end
		end
	end
end

-- AGAINST THE WALL ------------------------------------------------------------
-- These stand at the foot of the wall and look at the lane. Nothing may come
-- closer to it than z = -12.5.
local function wallSite(chunkAt: Chunks, side: number, u: number): Site
	return { Parent = chunkAt(X0 + u), At = CFrame.lookAlong(Vector3.new(X0 + u, LANE_Y, side * WALL_Z), Vector3.new(0, 0, -side)) }
end

local function drift(site: Site, x: number, w: number, h: number)
	big(site, w, h * 0.55, 9, x, -0.3, -4.2, SNOW_MID, CFrame.Angles(0, 0.06, 0))
	block(site, w * 0.7, h * 0.5, 6.4, x + w * 0.06, h * 0.5, -3.6, SNOW, CFrame.Angles(0, -0.08, 0))
	block(site, w * 0.36, h * 0.35, 4.4, x - w * 0.05, h * 0.94, -3, SNOW, CFrame.Angles(0, 0.1, 0))
end

local function iceCave(site: Site)
	block(site, 12, 14, 0.4, 0, 0, -2.6, DARK, nil, SMOOTH)
	placeNamed(site.Parent, "CyberTundraCaveArch", site.At * CFrame.new(0, 0, -2.2), 1.25)
end

local function crystals(site: Site)
	for _, c in { { 0, 4.6, 17, 0.12, ICE }, { -5, 3.8, 11, 0.35, ICE_LOW }, { 5.4, 3.6, 12.5, -0.3, ICE_TOP }, { 1.6, 2.8, 8, -0.1, ICE_TOP }, { -9, 2.6, 6, 0.5, ICE } } :: { { any } } do
		local w: number, h: number = c[2], c[3]
		local turn = CFrame.Angles(0, 0, c[4]) * CFrame.Angles(0, 0.7, 0)
		local at = site.At * CFrame.new(c[1], -0.6, if w == 2.8 then -8 else -5) * turn
		brick(site.Parent, "Crystal", Vector3.new(w, h, w), at * CFrame.new(0, h / 2, 0), c[5]).CastShadow = true
		brick(site.Parent, "Crystal", Vector3.one * w * 0.72, at * CFrame.new(0, h, 0) * CORNER_UP, c[5])
	end
	block(site, 20, 1.6, 8, -1, -0.2, -5, SNOW)
end

local function frozenColumn(site: Site)
	-- An icefall as thick as a tower
	for _, c in { { -5, 5, 31, 5, ICE }, { 0.4, 6.4, 31.6, 6.4, ICE_TOP }, { 5.6, 4.6, 30, 5, ICE_LOW }, { -2.4, 3, 20, 7.6, ICE_TOP }, { 3.4, 3, 14, 7.8, ICE } } :: { { any } } do
		block(site, c[2], c[3], c[4], c[1], 0, -c[4] / 2 - 0.4, c[5])
	end
	block(site, 19, 2.4, 10, 0, -0.2, -5.6, SNOW)
	block(site, 13, 1.6, 7, 1, 2, -5.4, SNOW_MID)
end

local function skiRack(site: Site)
	for _, way in { -1, 1 } do
		block(site, 1.8, 9, 1.8, way * 8, 0, -5, WOOD)
	end
	block(site, 19, 1.8, 2, 0, 6, -5, PLANK)
	block(site, 20, 1.2, 2.8, 0, 9, -5, SNOW)
	for index, color in { RED, YELLOW, rgb(74, 200, 110) } do
		local x = -7.6 + index * 3.8
		block(site, 2, 13, 0.7, x, 0.6, -6.6, color, CFrame.Angles(-0.14, 0, 0.03))
		block(site, 2.1, 1.8, 1.4, x, 6, -6.8, NAVY, CFrame.Angles(-0.14, 0, 0.03))
	end
end

-- A log cabin half sunk in the wall, with a lit window and a lamp.
local function hut(site: Site, color: Color3)
	big(site, 17, 2, 9, 0, 0, -4.6, ROCK_LOW)
	big(site, 15, 9, 7.4, 0, 2, -4, WOOD)
	for index = 0, 2 do
		block(site, 16, 1.1, 7.8, 0, 3 + index * 3, -4.2, WOOD_LOW)
	end
	gable(site, 15, 5, 7, 11, -3.8, PLANK)
	slabs(site, -4.6, 10, 17.2, 10.4, 10.6, 1.4, color)
	slabs(site, -4.4, 9.4, 18.8, 9.6, 12.4, 1.6, SNOW)
	block(site, 4.6, 7.4, 0.8, -3.6, 2, -8.1, color)
	window(site, 4, 3.6, 3.4, 5, -7.9, WHITE)
	block(site, 1.6, 2, 1.6, 0, 11.4, -8.6, GLOW, nil, NEON)
end

local function lampPost(site: Site)
	block(site, 4, 2.4, 4, 0, 0, -6, ROCK_LOW)
	block(site, 1.8, 13, 1.8, 0, 2, -6, NAVY)
	block(site, 3, 3.4, 3, 0, 15, -6, GLOW, nil, NEON)
	block(site, 4.4, 1.4, 4.4, 0, 18.3, -6, NAVY)
	block(site, 3.6, 1.2, 3.6, 0, 19.6, -6, SNOW)
	-- A sled leans on it
	block(site, 4, 9, 0.9, 3.8, 0.4, -7, RED, CFrame.Angles(-0.12, 0, 0.3))
	block(site, 1, 10, 1.2, 2.4, 0.2, -7.8, PLANK, CFrame.Angles(-0.12, 0, 0.3))
	block(site, 1, 10, 1.2, 5.2, 0.2, -7.6, PLANK, CFrame.Angles(-0.12, 0, 0.3))
end

-- Belly, back, head, beak, and feet: about 6 high.
local function penguin(site: Site)
	big(site, 4, 5, 3.4, 0, 0.6, 0, NAVY)
	block(site, 3, 3.8, 0.8, 0, 0.9, -1.6, WHITE)
	block(site, 3.2, 2.6, 3, 0, 5.4, -0.1, NAVY)
	block(site, 1.4, 0.9, 1.8, 0, 5.9, -2, YELLOW_LOW)
	block(site, 3.4, 0.8, 2.6, 0, 0, -0.7, YELLOW_LOW)
end

local function penguins(site: Site, y: number, z: number, count: number, range: number, seed: number)
	for index = 1, count do
		-- In step, or they would walk through each other
		moving(site.Parent, "Penguin", site.At * CFrame.new((index - (count + 1) / 2) * 7, y, z), "Waddle", { Seed = seed * 1.9, Range = range }, penguin)
	end
end

local function buildWalls(chunkAt: Chunks, rng: Random)
	-- Kept away from the giant pylons at 390 and 830 and the icefall at 245
	for index, u in { 38, 72, 106, 140, 174, 208, 242, 276, 310, 344, 432, 468, 504, 540, 576, 612, 648, 684, 720, 756, 790, 872, 906, 940, 972 } do
		local site = wallSite(chunkAt, LEFT, u)
		local kind = index % 5
		if kind == 1 then
			skiRack(site)
		elseif kind == 2 then
			hut(site, if index % 2 == 0 then RED else ICE_LOW)
		elseif kind == 3 then
			drift(site, 0, 22, 9)
			placeNamed(site.Parent, "CyberTundraSnowRock", site.At * CFrame.new(14, 0, -7), 1.4)
		elseif kind == 4 then
			lampPost(site)
		else
			iceCave(site)
		end
	end
	for index, u in { 38, 72, 108, 144, 180, 210, 284, 318, 344, 428, 464, 500, 536, 572, 608, 644, 680, 716, 752, 786, 872, 906, 940, 972 } do
		local site = wallSite(chunkAt, RIGHT, u)
		local kind = index % 4
		if kind == 1 then
			crystals(site)
		elseif kind == 2 then
			iceCave(site)
			if index % 8 == 2 and index > 2 then
				penguins(site, 0, -9.4, 2, 9, index)
			end
		elseif kind == 3 then
			frozenColumn(site)
		else
			drift(site, 0, 24, 10)
			placeNamed(site.Parent, "CyberTundraIceSpire", site.At * CFrame.new(-10, 0, -5.2) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), 0.62)
		end
	end
end

-- GATEWAY ---------------------------------------------------------------------
-- A pair of giant crossed skis on each side, and tusks of ice below them.
local function buildGateway(zone: Instance, side: number)
	local model = persistent(zone, "Gateway")
	local site = facing(model, side, 13, SHELF_Y, 82, 0.5)
	local main, trim = if side == LEFT then RED else ICE_LOW, if side == LEFT then YELLOW else WHITE
	for index, way in { -1, 1 } do
		local at = CFrame.new(way * 11, 0, index * 2.4 - 3) * CFrame.Angles(0, 0, way * 0.3)
		local ski: Site = { Parent = model, At = site.At * at }
		big(ski, 7.4, 54, 1.8, 0, -4, 0, main)
		block(ski, 2, 50, 2.3, 0, -3, 0, trim)
		block(ski, 7.4, 7, 1.8, 0, 49.2, -1.4, main, CFrame.Angles(0.45, 0, 0))
		block(ski, 4.6, 5, 1.8, 0, 54.4, -4.4, trim, CFrame.Angles(0.8, 0, 0))
		block(ski, 9, 8, 3.4, 0, 19, -0.8, NAVY)
	end
	big(site, 12, 8, 7, 0, 35.5, -0.6, YELLOW)
	big(site, 30, 5, 13, 0, -0.4, 0, SNOW_MID)
	block(site, 20, 4, 10, 0, 4.4, 0, SNOW)
	-- Tusks rise from the lane's edge and bend over it, outside the flight box
	local foot = wallSite(function()
		return model
	end, side, 24)
	for index, part in { { 8, 13, -5.6, 0.0, ICE_LOW }, { 7, 13, -6, 0.05, ICE }, { 5.8, 12, -7, 0.1, ICE }, { 4.4, 11, -8.2, 0.14, ICE_TOP }, { 2.8, 9, -9.6, 0.18, ICE_TOP } } :: { { any } } do
		big(foot, part[1], part[2], part[1], 0, (index - 1) * 11 - 0.5, part[3], part[5], CFrame.Angles(-part[4], 0.4, 0))
	end
	block(foot, 20, 3, 9.6, 0, -0.3, -6.4, SNOW)
end

-- A mound of snow at each end of the shelf: the sleds come out of one and
-- vanish into the other.
local function buildTunnels(zone: Instance, chunkAt: Chunks, side: number)
	local model = persistent(zone, "Tunnels")
	for _, way in { -1, 1 } do
		-- Front toward the middle of the biome
		local u = if way < 0 then 52 else LENGTH - 52
		local parent: Instance = if way < 0 then model else chunkAt(X0 + u)
		local site: Site = { Parent = parent, At = CFrame.lookAlong(Vector3.new(X0 + u, SHELF_Y, side * 82.4), Vector3.new(-way, 0, 0)) }
		big(site, 12.4, 12, 26, 0, -0.3, 13, SNOW_MID)
		big(site, 9, 3.4, 22, 0, 11.6, 14, SNOW)
		block(site, 9, 9.4, 0.6, 0, 0, -0.1, DARK, nil, SMOOTH)
		for _, x in { -1, 1 } do
			block(site, 2.6, 10, 3, x * 5.2, 0, -0.4, if side == LEFT then WOOD else ICE)
		end
		block(site, 13.6, 3, 3.6, 0, 9.4, -0.4, if side == LEFT then PLANK else ICE_TOP)
		block(site, 11, 1.8, 4.4, 0, 12.2, -0.2, SNOW)
	end
end

-- CABLE CARS ------------------------------------------------------------------
local GAP = 8.5 -- from the middle of a line to each cable
local BENDS = 4 -- straight pieces of cable between two pylons
local CABIN_COLORS = { { RED, RED_LOW }, { YELLOW, YELLOW_LOW }, { rgb(40, 150, 240), rgb(24, 96, 196) }, { rgb(255, 124, 44), rgb(206, 78, 30) }, { rgb(66, 200, 104), rgb(32, 142, 82) }, { rgb(160, 92, 236), rgb(108, 56, 186) } }

-- The root is where the cabin holds the cable; the floor hangs 14 below it.
local function cabin(site: Site, tone: { Color3 })
	block(site, 1.6, 1.8, 6, 0, -1.2, 0, NAVY) -- grip
	block(site, 1.8, 4, 1.8, 0, -4.2, 0, NAVY)
	big(site, 8.8, 1.4, 14, 0, -5.4, 0, SNOW)
	block(site, 8.2, 1, 13.2, 0, -6.2, 0, tone[2])
	block(site, 7, 3.8, 12, 0, -9.8, 0, rgb(120, 206, 255), nil, SMOOTH) -- glass
	for _, z in { -5.7, 0, 5.7 } do
		block(site, 7.6, 3.6, 1.5, 0, -9.7, z, tone[1])
	end
	big(site, 8, 3.4, 13, 0, -13, 0, tone[1])
	block(site, 8.4, 0.9, 13.4, 0, -11.6, 0, WHITE)
end

-- `at` is where the wheel turns, at the height of the cable. The front, -Z,
-- opens toward the line. The hall is 36 wide and reaches from z -12 to 19.
local function buildHall(model: Model, at: CFrame, ground: number, name: { Color3 }, speed: number)
	local floor = -19.5
	local site: Site = { Parent = model, At = at }
	local foot = ground - at.Y
	big(site, 40, floor - 1.5 - foot, 34, 0, foot, 4, ROCK_LOW)
	block(site, 43, 2.4, 37.5, 0, floor - 2.4, 3.6, SNOW)
	for _, way in { -1, 1 } do
		big(site, 2.4, 24, 31, way * 17, floor, 3.6, CREAM)
		block(site, 3, 7, 32, way * 17, floor, 3.6, name[1])
		block(site, 0.6, 6, 20, way * 18.4, floor + 10, 4, GLOW, nil, NEON)
		block(site, 1.4, 7.4, 3, way * 18.5, floor + 9.3, 4, name[2])
		block(site, 3.2, 24, 3, way * 16, floor, -12, name[1])
	end
	big(site, 32, 24, 2, 0, floor, 18.4, CREAM)
	block(site, 31, 20, 0.6, 0, floor + 1, 17.2, YELLOW_LOW) -- warm inside
	block(site, 6, 24, 2.4, 0, floor, -12, name[2])
	block(site, 35, 3.4, 3, 0, 2, -12.2, name[1])
	gable(site, 34, 9, 30, 4.6, 3.6, CREAM)
	slabs(site, 3, 38, 15.6, 22, 3.4, 2, name[2])
	slabs(site, 3.6, 36, 18, 20.6, 6.6, 2.4, SNOW)
	-- A clock-like round window over the doors
	block(site, 7, 7, 1, 0, 5.6, -12, WHITE, CFrame.Angles(0, 0, math.pi / 4))
	block(site, 4.8, 4.8, 1, 0, 6.7, -12.5, GLOW, CFrame.Angles(0, 0, math.pi / 4), NEON)
	-- The wheel the cable runs round
	moving(model, "Wheel", at, "Turn", { Speed = -speed / GAP }, function(wheel)
		disc(wheel, GAP * 2 - 1, 1.2, 0, -0.6, 0, NAVY)
		block(wheel, GAP * 2 - 3, 1, 2.6, 0, 0.8, 0, YELLOW)
		block(wheel, 2.6, 1.2, GAP * 2 - 3, 0, 0.8, 0, YELLOW)
	end)
end

-- `at` is the top of the pylon between the cables, looking along the line.
local function buildPylonTop(site: Site, braced: boolean)
	block(site, GAP * 2 + 9, 2.8, 4, 0, 2.6, 0, RED)
	block(site, GAP * 2 + 10, 1.2, 5, 0, 5.3, 0, SNOW)
	for _, way in { -1, 1 } do
		block(site, 1.5, 2.6, 10, way * GAP, 0.6, 0, NAVY) -- wheels that carry the cable
		if braced then
			beam(site, Vector3.new(way * 1.4, -4.4, 0), Vector3.new(way * (GAP - 1), 3, 0), 1.6, RED)
		end
	end
end

local function buildSmallPylon(model: Model, at: CFrame, ground: number)
	local site: Site = { Parent = model, At = at }
	local foot = ground - at.Y
	big(site, 11, 5, 11, 0, foot - 0.5, 0, ROCK_LOW)
	big(site, 6.6, 12, 6.6, 0, foot + 5, 0, STEEL)
	big(site, 4.6, -foot - 14, 4.8, 0, foot + 17, 0, WHITE)
	block(site, 5.2, 4, 5.4, 0, foot + 24, 0, RED)
	buildPylonTop(site, false)
end

-- Straddles from the lane's edge to above the flight box.
local function buildGiantPylon(model: Model, at: CFrame)
	local site: Site = { Parent = model, At = at }
	local foot = LANE_Y - at.Y
	for _, way in { -1, 1 } do
		big(site, 11, 8, 9.6, way * 15, foot - 0.5, 0, ROCK_LOW)
		block(site, 12, 1.6, 10.4, way * 15, foot + 7.2, 0, SNOW)
		-- Three lengths, thinner and lighter toward the top
		for index, part in { { 0, 0.4, 6.4, STEEL }, { 0.36, 0.72, 5.2, WHITE }, { 0.68, 1, 4, RED } } :: { { any } } do
			local low, high = Vector3.new(way * 15, foot + 4, 0), Vector3.new(way * 1.6, 2, 0)
			beam(site, low:Lerp(high, part[1]), low:Lerp(high, part[2]), part[3], part[4]).CastShadow = true
			if way > 0 then
				local t = part[2] - 0.05 * index
				local middle = low:Lerp(high, t)
				block(site, middle.X * 2, 3.2, 3.4, 0, middle.Y, 0, if index == 2 then RED else STEEL)
			end
		end
	end
	buildPylonTop(site, true)
	block(site, 3, 5, 3, 0, 6, 0, GLOW, nil, NEON)
	block(site, 4.4, 1.4, 4.4, 0, 11, 0, RED)
end

-- The first and last points are the middles of the station wheels, the others
-- the tops of the pylons, all at the height of the cable and in one straight
-- line seen from above. SnowLife bends its path in the same way.
local function buildLine(zone: Instance, name: string, points: { Vector3 }, sag: number, speed: number, count: number, tones: { { Color3 } }, grounds: { number })
	local model = persistent(zone, name)
	local first, last = points[1], points[#points]
	local dir = (Vector3.new(last.X, 0, last.Z) - Vector3.new(first.X, 0, first.Z)).Unit
	local side = Vector3.new(-dir.Z, 0, dir.X)
	for span = 1, #points - 1 do
		local from, to = points[span], points[span + 1]
		local before = from
		for step = 1, BENDS do
			local t = step / BENDS
			local corner = from:Lerp(to, t) - Vector3.new(0, 4 * sag * t * (1 - t), 0)
			for _, way in { -1, 1 } do
				local shift = side * (way * GAP)
				brick(model, "Cable", Vector3.new(0.9, 0.9, (corner - before).Magnitude + 0.3), CFrame.lookAt((before + corner) / 2 + shift, corner + shift), NAVY)
			end
			before = corner
		end
	end
	buildHall(model, CFrame.lookAlong(first, dir), grounds[1], tones[1], speed)
	buildHall(model, CFrame.lookAlong(last, -dir), grounds[2], tones[1], speed)
	for index = 2, #points - 1 do
		local at = CFrame.lookAlong(points[index], dir)
		if math.abs(points[index].Z) < WALL_Z then
			buildGiantPylon(model, at)
		else
			buildSmallPylon(model, at, groundAt(if points[index].Z < 0 then LEFT else RIGHT, points[index].X - X0, math.abs(points[index].Z)))
		end
	end
	local attributes: { [string]: any } = { Always = true, Line = name, Points = #points, Sag = sag, Bends = BENDS, Gap = GAP, Speed = speed }
	for index, point in points do
		attributes[`P{index}`] = point
	end
	for index = 1, count do
		attributes.Seed = (index - 1) / count
		-- Built in the first station, so none hangs in the air before SnowLife runs
		moving(zone, "Cabin", CFrame.lookAlong(first, dir), "Cabin", attributes, function(site)
			cabin(site, tones[(index - 1) % #tones + 1])
		end)
	end
end

local function buildLines(zone: Instance)
	local function point(u: number, y: number, z: number): Vector3
		return Vector3.new(X0 + u, y, z)
	end
	local C = CABIN_COLORS
	-- Along the left terrace, from the village to the grand hotel
	local terrace: { Vector3 } = {}
	for index = 0, 8 do
		table.insert(terrace, point(62 + index * 109.5, 80, -100.5))
	end
	buildLine(zone, "TerraceLine", terrace, 5, 18, 14, { C[1], C[2], C[3], C[4], C[5], C[6], C[2] }, { 38, 38 })
	-- Over the lane: from the piste to the great summit, and from the ski jump to
	-- the observatory. Every point lies on the straight line between the stations.
	local function across(name: string, u0: number, y0: number, z0: number, u1: number, y1: number, z1: number, tones: { { Color3 } }, grounds: { number })
		local function at(z: number): number
			return u0 + (u1 - u0) * (z + z0) / (z1 + z0)
		end
		buildLine(zone, name, { point(u0, y0, -z0), point(at(-69.4), 119, -69.4), point(at(69.4), 119, 69.4), point(u1, y1, z1) }, 5, 16, 6, tones, grounds)
	end
	across("SummitLine", 398, 124, 180, 384, 132, 188, { C[4], C[3], C[2] }, { 38, 71 })
	across("StarLine", 822, 126, 186, 838, 130, 184, { C[5], C[1], C[6] }, { 49, 71 })
end

-- THE RESORT, LEFT ------------------------------------------------------------
local function chalet(site: Site, w: number, d: number, tall: number, wall: Color3, roof: Color3, seed: number, hidden: boolean)
	local f = -d / 2
	big(site, w, tall * 0.45 + 3, d, 0, -0.5, 0, CREAM)
	big(site, w + 1.4, tall * 0.55, d + 1.4, 0, 2.5 + tall * 0.45, 0, wall)
	local top = 2.5 + tall
	local rise = w * 0.38
	gable(site, w + 1.4, rise, d + 1, top, 0, wall)
	slabs(site, -1, d + 7, top + rise + 0.4, w * 0.72, top - w * 0.17, 1.8, roof)
	slabs(site, -0.6, d + 5.8, top + rise + 2.8, w * 0.67, top - w * 0.1, 2.4, SNOW)
	-- Balcony, door and windows
	if not hidden then
		block(site, w + 1, 1.2, 4, 0, 2.2 + tall * 0.45, f - 2.4, PLANK)
		block(site, w + 1, 1.2, 0.9, 0, 5.4 + tall * 0.45, f - 4, WHITE)
		block(site, 4, tall * 0.4, 0.9, -w * 0.28, 2.5, f - 0.3, roof)
		window(site, w * 0.24, tall * 0.22, w * 0.2, 4.4, f, wall)
	end
	block(site, w * 0.76, tall * 0.24 + 1.6, 0.8, 0, 3.6 + tall * 0.5, f - 1, WHITE)
	for _, way in { -1, 1 } do
		block(site, w * 0.24, tall * 0.24, 0.5, way * w * 0.21, 4.4 + tall * 0.5, f - 1.4, GLOW, nil, NEON)
	end
	window(site, w * 0.17, rise * 0.4, 0, top + rise * 0.12, f - 0.5, WHITE)
	-- The chimney, with a cap of snow round the smoke
	big(site, 4, rise + 7, 4, w * 0.27, top, d * 0.2, ROCK)
	block(site, 5, 1.4, 5, w * 0.27, top + rise + 7, d * 0.2, SNOW)
	smoke(site, w * 0.27, top + rise + 7, d * 0.2, seed)
end

local function buildVillage(zone: Instance, chunkAt: Chunks, rng: Random)
	local walls, roofs = { WOOD, rgb(186, 96, 50), WOOD_LOW, rgb(176, 70, 48) }, { RED, WOOD_LOW, ICE_LOW, RED_LOW }
	-- u, distance, width, depth, height, turn
	for index, h in { { 104, 128, 24, 20, 17, 0.35 }, { 142, 132, 28, 20, 19, 0.15 }, { 180, 134, 23, 19, 21, 0.4 }, { 262, 129, 26, 20, 18, 0.2 }, { 300, 132, 29, 20, 21, 0.4 }, { 338, 127, 22, 18, 17, 0.1 }, { 124, 162, 27, 20, 20, 0.2 }, { 168, 162, 24, 19, 22, 0.35 }, { 626, 130, 26, 20, 19, 0.35 }, { 662, 128, 24, 19, 22, 0.15 } } do
		chalet(facing(chunkAt(X0 + h[1]), LEFT, h[1], groundAt(LEFT, h[1], h[2]), h[2], h[6]), h[3], h[4], h[5], walls[index % 4 + 1], roofs[(index * 3) % 4 + 1], rng:NextNumber(), h[2] > 150 or h[1] == 662)
	end

	-- The clock tower
	local site = facing(persistent(zone, "ClockTower"), LEFT, 222, 39, 134, 0.35)
	big(site, 21, 8, 21, 0, -0.5, 0, ROCK_LOW)
	big(site, 16, 44, 16, 0, 7, 0, CREAM)
	block(site, 17.6, 2.4, 17.6, 0, 22, 0, WOOD)
	big(site, 19, 17, 19, 0, 49, 0, WOOD)
	for _, turn in { 0, -math.pi / 2 } do
		local face: Site = { Parent = site.Parent, At = site.At * CFrame.Angles(0, turn, 0) }
		block(face, 13, 13, 1, 0, 51, -9.6, WHITE)
		block(face, 10.6, 10.6, 1, 0, 52.2, -10, GLOW, nil, NEON)
		block(face, 1.3, 5, 0.8, 0, 57.2, -10.6, NAVY)
		block(face, 4, 1.3, 0.8, 1.4, 56.8, -10.7, NAVY)
		window(face, 3.4, 7, 0, 30, -8, WOOD)
	end
	for index, tier in { { 24, 5, RED_LOW }, { 19, 6, RED }, { 13, 7, RED }, { 7, 8, RED } } :: { { any } } do
		big(site, tier[1], tier[2], tier[1], 0, 65.6 + ({ 0, 5, 11, 18 })[index], 0, tier[3])
	end
	block(site, 20, 1.6, 20, 0, 70.2, 0, SNOW)
	block(site, 14, 1.4, 14, 0, 76.2, 0, SNOW)
	flag(site, 0, 91, 0, 12, YELLOW, RED, 0)
end

local function skier(site: Site, coat: Color3)
	for _, x in { -1.1, 1.1 } do
		block(site, 1.1, 0.6, 9, x, 0, -0.6, YELLOW)
		block(site, 1.5, 2.6, 1.8, x, 0.6, 0.3, NAVY)
	end
	block(site, 4, 3.8, 3, 0, 3, 0, coat, CFrame.Angles(-0.35, 0, 0))
	block(site, 2.6, 2.6, 2.6, 0, 6.4, -1.1, CREAM)
	block(site, 3, 1.5, 3, 0, 8.2, -1.1, coat)
end

local COATS = { RED, rgb(255, 130, 40), rgb(150, 70, 230), rgb(30, 160, 90), rgb(240, 60, 150), NAVY }
local function buildPiste(zone: Instance, chunkAt: Chunks, rng: Random)
	local model = persistent(zone, "Piste")
	-- Behind it, the resort's own mountain
	peak(model, Vector3.new(X0 + 474, 208, -276), 172, towardLaunch(LEFT), ROCK, SNOW_LOW, SNOW, 0.54)
	peak(model, Vector3.new(X0 + 544, 158, -262), 104, towardLaunch(LEFT) + 0.3, ROCK_LOW, SNOW_LOW, SNOW, 0.45)
	-- The slope runs from distance 126, y 39.5 up to distance 200, y 110
	local u, w = 478, 92
	local low, high = Vector3.new(0, 39.5, -126), Vector3.new(0, 110, -200)
	local site = facing(model, LEFT, u, 0, 0)
	big(site, w, 71, 40, 0, 38, 220, ROCK_LOW)
	wedge(site, w, high.Y - low.Y, 74, 0, low.Y - 0.6, 163, ROCK, 0).CastShadow = true
	local slope = site.At * CFrame.lookAt(Vector3.new(0, high.Y, 200):Lerp(Vector3.new(0, low.Y, 126), 0.5), Vector3.new(0, low.Y, 126))
	local long = (high - low).Magnitude
	brick(model, "Slope", Vector3.new(w + 4, 3, long + 2), slope * CFrame.new(0, -1.4, 0), SNOW).CastShadow = true
	block(site, w + 6, 3, 36, 0, 107.4, 218, SNOW)
	-- Gates in pairs of red and blue
	for index = 1, 4 do
		local gate = slope * CFrame.new((index % 2 * 2 - 1) * 22 + rng:NextNumber(-3, 3), 0, long * (index / 5 - 0.5)) * CFrame.Angles(math.rad(-43.6), 0, 0)
		local color = if index % 2 == 0 then RED else ICE_LOW
		for _, x in { -5, 5 } do
			brick(model, "Gate", Vector3.new(1.1, 9, 1.1), gate * CFrame.new(x, 4, 0), color)
		end
		brick(model, "Gate", Vector3.new(10, 4, 0.8), gate * CFrame.new(0, 6.4, 0), color)
	end
	-- Banks of rock and pines on both edges
	for index = 0, 9 do
		local way, t = index % 2 * 2 - 1, (math.floor(index / 2) + 0.5) / 5
		local foot = site.At * Vector3.new(way * (w / 2 - 2), low.Y + (high.Y - low.Y) * t - 1, 126 + 74 * t)
		pine(chunkAt(foot.X), foot, 1, rng)
	end
	-- The hut they start from and the one they end in
	for index, spot in { { 110.6, 211 }, { 39.6, 119.4 } } do
		local lodge = facing(model, LEFT, u, spot[1], spot[2])
		local way = if index == 1 then -1 else 1
		big(lodge, 20, 9, 9, 0, -0.4, 0, WOOD)
		block(lodge, 14, 7.6, 0.6, 0, -0.2, way * 4.7, DARK, nil, SMOOTH)
		block(lodge, 23, 2, 12, 0, 8.6, 0, RED)
		block(lodge, 21, 2, 10, 0, 10.5, 0, SNOW)
		for _, x in { -6, 6 } do
			window(lodge, 4, 3.6, x, 3, -4.6, WHITE)
		end
	end
	for index = 1, 6 do
		local at = CFrame.new(X0 + u, 112, -211)
		moving(zone, "Skier", at, "Skier", {
			Seed = index / 6, Time = 9, Reach = long + 24, Flat = 10, Width = 26,
			Top = Vector3.new(X0 + u, high.Y + 0.6, -200), Bottom = Vector3.new(X0 + u, low.Y + 0.6, -126),
		}, function(body)
			skier(body, COATS[index])
		end)
	end
end

local function buildSnowman(zone: Instance)
	local model = persistent(zone, "Snowman")
	local site = facing(model, LEFT, 556, 38.6, 140, 0.45)
	for _, layer in { { 32, 6, 0, SNOW_MID }, { 42, 13, 6, SNOW }, { 34, 7, 19, SNOW }, { 26, 4, 26, SNOW_MID }, { 31, 10, 30, SNOW }, { 24, 5, 40, SNOW }, { 18, 3, 47.4, SNOW_MID }, { 23, 9, 50, SNOW }, { 17, 4.6, 59, SNOW } } :: { { any } } do
		disc(site, layer[1], layer[2], 0, layer[3], 0, layer[4])
	end
	-- Hat
	disc(site, 28, 2.6, 0, 62.6, 0, NAVY)
	disc(site, 18, 5, 0, 65.2, 0, RED)
	disc(site, 17, 12, 0, 70, 0, NAVY)
	-- Scarf
	disc(site, 27, 4.4, 0, 44.6, 0, RED)
	block(site, 6, 17, 2.4, 7, 30, -15.4, RED, CFrame.Angles(0.06, -0.2, 0.08))
	block(site, 6.6, 3, 2.8, 7.6, 32.4, -15.5, YELLOW, CFrame.Angles(0.06, -0.2, 0.08))
	-- Face and buttons
	for _, way in { -1, 1 } do
		block(site, 3.4, 4, 2, way * 4.6, 55, -11, DARK)
		block(site, 2, 1.8, 2, way * 5, 50.6, -11, DARK)
		block(site, 2, 1.8, 2, way * 2.4, 49.4, -11.6, DARK)
	end
	big(site, 3.8, 3.8, 6, 0, 51.6, -13.5, YELLOW_LOW)
	block(site, 2.4, 2.4, 6, 0, 52, -18, rgb(255, 122, 30))
	for index = 0, 2 do
		block(site, 3.6, 3.6, 2, 0, 12 + index * 11.5, if index == 2 then -15.6 elseif index == 1 then -17.5 else -21, NAVY, CFrame.Angles(0, 0, math.pi / 4))
	end
	-- One arm holds a broom, the other waves
	beam(site, Vector3.new(14, 37, 0), Vector3.new(27, 27, -4), 3, WOOD)
	beam(site, Vector3.new(27, 1, -5), Vector3.new(27, 44, -5), 2.2, PLANK)
	block(site, 9, 12, 6, 27, 43, -5, YELLOW)
	block(site, 6, 6, 6, 27, 24, -4.6, RED)
	moving(model, "Arm", site.At * CFrame.new(-14, 38, 0), "Arm", {}, function(arm)
		beam(arm, Vector3.zero, Vector3.new(-16, 13, -2), 3, WOOD)
		block(arm, 7, 8, 5, -18, 12.6, -2.2, RED, CFrame.Angles(0, 0, 0.6))
		block(arm, 3, 5, 4.4, -13, 15, -2.2, RED, CFrame.Angles(0, 0, -0.5))
	end)
end

local function buildSkiJump(zone: Instance)
	local model = persistent(zone, "SkiJump")
	local site: Site = { Parent = model, At = CFrame.new(X0, 0, -146) }
	local ramp = { Vector3.new(708, 131, 0), Vector3.new(728, 106, 0), Vector3.new(748, 91, 0), Vector3.new(768, 84, 0) }
	local land, run, out = Vector3.new(804, 74, 0), Vector3.new(846, 51.6, 0), Vector3.new(866, 51.6, 0)
	-- The run: thick, white, with red kerbs, on trestles
	for index = 1, 3 do
		local from, to = ramp[index], ramp[index + 1]
		local at = site.At * CFrame.lookAt((from + to) / 2, to)
		local long = (to - from).Magnitude + 1.6
		brick(model, "Ramp", Vector3.new(16, 3, long), at * CFrame.new(0, -1.7 - index * 0.04, 0), SNOW).CastShadow = true
		brick(model, "Ramp", Vector3.new(13, 3, long - 0.5), at * CFrame.new(0, -4.4, 0), ICE_LOW)
		for _, x in { -8.4, 8.4 } do
			brick(model, "Kerb", Vector3.new(1.8, 4.6, long), at * CFrame.new(x, -0.4, 0), RED)
		end
		local top = to.Y - 5
		for _, z in { -5.6, 5.6 } do
			big(site, 4, top - 49, 4, to.X - 3, 49, z, if index % 2 == 0 then WHITE else STEEL)
		end
		block(site, 3.2, 3, 15, to.X - 3, 49 + (top - 49) * 0.5, 0, RED)
	end
	-- The tower with the judges' lit room
	big(site, 26, 8, 26, 698, 49, 0, ROCK_LOW)
	big(site, 14, 74, 14, 697, 56, 0, WHITE)
	for index = 0, 2 do
		block(site, 15.6, 5, 15.6, 697, 66 + index * 20, 0, RED)
	end
	big(site, 25, 4, 24, 697, 125, 0, NAVY)
	block(site, 20, 8, 20, 694, 129, 0, GLOW, nil, NEON)
	for _, x in { -1, 0, 1 } do
		block(site, 2, 8.4, 21, 694 + x * 9.4, 129, 0, RED)
	end
	big(site, 26, 3, 25, 695, 137, 0, RED)
	block(site, 22, 2.6, 21, 695, 139.8, 0, SNOW)
	flag(site, 694, 142, 0, 14, RED, YELLOW, 2)
	-- The landing hill falls away along the lane, down to a snow tunnel
	big(site, 14, 34, 30, 783, 49, 0, ROCK)
	block(site, 15, 2.6, 32, 783, 82, 0, SNOW)
	local hill: Site = { Parent = model, At = site.At }
	wedge(hill, 30, 34.4, 60, 820, 49, 0, ROCK, -90).CastShadow = true
	local from, to = Vector3.new(790, 83.4, 0), Vector3.new(850, 49.6, 0)
	local face = site.At * CFrame.lookAt((from + to) / 2, to)
	brick(model, "Landing", Vector3.new(32, 2.4, (to - from).Magnitude), face, SNOW).CastShadow = true
	for index = 0, 3 do
		brick(model, "Mark", Vector3.new(28, 0.8, 1.8), face * CFrame.new(0, 1.1, 14 - index * 11), if index % 2 == 0 then RED else ICE_LOW)
	end
	local tunnel: Site = { Parent = model, At = CFrame.lookAlong(Vector3.new(X0 + 857, 49.4, -146), -Vector3.xAxis) }
	big(tunnel, 24, 13, 16, 0, 0, 8, SNOW_MID)
	big(tunnel, 17, 4, 13, 0, 12.8, 8, SNOW)
	block(tunnel, 13, 10, 0.6, 0, 1, -0.2, DARK, nil, SMOOTH)
	block(tunnel, 17, 2.6, 2.6, 0, 11, -0.4, RED)
	for index = 1, 3 do
		moving(zone, "Jumper", CFrame.new(X0 + 697, 132, -146), "Jumper", {
			Seed = index / 3, Time = 10,
			R1 = site.At * (ramp[1] + Vector3.new(-6, 0, 0)), R2 = site.At * ramp[2], R3 = site.At * ramp[3], R4 = site.At * ramp[4],
			Land = site.At * (land + Vector3.new(0, 3, 0)), Run = site.At * run, Out = site.At * out,
		}, function(body)
			skier(body, COATS[index + 2])
		end)
	end
end

local function buildHotel(zone: Instance)
	local model = persistent(zone, "GrandHotel")
	local site = facing(model, LEFT, 906, 38.6, 138, 0.12)
	big(site, 66, 6, 32, 0, 0, 0, ROCK_LOW)
	big(site, 58, 30, 26, 0, 6, 0, CREAM)
	block(site, 60, 2.2, 28, 0, 20, 0, WOOD)
	block(site, 60, 2.2, 28, 0, 34.6, 0, WOOD)
	-- Rows of lit windows in one strip each, cut up by posts
	for _, y in { 10.5, 25 } do
		block(site, 50, 6.4, 0.6, 0, y, -13.4, GLOW, nil, NEON)
	end
	for index = 0, 4 do
		block(site, 3.4, 24, 1.4, -26 + index * 13, 8, -13.6, if index % 4 == 0 then WOOD else CREAM)
	end
	local along: Site = { Parent = model, At = site.At * CFrame.Angles(0, math.pi / 2, 0) }
	gable(along, 28, 15, 58, 36.4, 0, WOOD)
	slabs(along, 0, 66, 52, 18, 33, 2.4, RED)
	slabs(along, 0, 62, 55, 16.4, 37.6, 2.8, SNOW)
	-- A gabled middle and two towers
	local front: Site = { Parent = model, At = site.At * CFrame.new(0, 0, -11) }
	big(front, 20, 40, 12, 0, 4, 0, WOOD)
	gable(front, 20, 10, 14, 44, 0, WOOD)
	slabs(front, -0.6, 17, 55, 14, 41.6, 2, RED)
	slabs(front, -0.4, 16, 57.4, 13, 45, 2.2, SNOW)
	window(front, 8, 7, 0, 36, -6, WHITE)
	window(front, 11, 8, 0, 22, -6, WHITE)
	block(front, 9, 10, 1, 0, 4, -6.2, RED_LOW)
	for index, x in { -31, 31 } do
		big(site, 15, 46, 15, x, 2, -7, ROCK)
		block(site, 16.6, 2.6, 16.6, x, 38, -7, WOOD)
		window(site, 5, 7, x, 28, -14.4, WHITE)
		window(site, 5, 7, x, 12, -14.4, WHITE)
		for step = 0, 2 do
			big(site, 18 - step * 5.6, 6, 18 - step * 5.6, x, 48 + step * 5.8, -7, if step == 0 then RED_LOW else RED)
			block(site, 15 - step * 5.4, 1.4, 15 - step * 5.4, x, 53.4 + step * 5.8, -7, SNOW)
		end
		flag(site, x, 65, -7, 9, if index == 1 then RED else YELLOW, WHITE, index)
	end
end

-- THE WILD ICE, RIGHT ---------------------------------------------------------
local function igloo(site: Site, s: number)
	for _, ring in { { 25, 6, 0, SNOW }, { 23, 5, 6, SNOW_MID }, { 18, 3.6, 11, SNOW }, { 11, 2.6, 14.6, SNOW_MID } } :: { { any } } do
		disc(site, ring[1] * s, ring[2] * s, 0, ring[3] * s, 0, ring[4])
	end
	block(site, 11 * s, 8 * s, 9 * s, 0, 0, -13 * s, SNOW_MID)
	block(site, 8 * s, 2 * s, 8.4 * s, 0, 7.9 * s, -13 * s, SNOW)
	block(site, 6 * s, 6 * s, 0.6, 0, 0, -17.6 * s, GLOW, nil, NEON)
	for _, way in { -1, 1 } do
		block(site, 1.6 * s, 6.6 * s, 1.4 * s, way * 3.8 * s, 0, -17.8 * s, ICE)
	end
end

local function buildIglooCamp(zone: Instance, chunkAt: Chunks)
	local model = persistent(zone, "IglooCamp")
	for _, spot in { { 64, 118, 1.2, 0.5 }, { 108, 124, 1.7, 0.3 }, { 150, 114, 1, -0.2 } } do
		igloo(facing(model, RIGHT, spot[1], groundAt(RIGHT, spot[1], spot[2]) - 0.3, spot[2], spot[4]), spot[3])
	end
	-- A totem of ice animals between them: bear, seal and owl, stacked
	local site = facing(model, RIGHT, 82, 36.6, 106, 0.4)
	big(site, 15, 4, 13, 0, 0, 0, ROCK_LOW)
	big(site, 12, 13, 10, 0, 4, 0, WHITE)
	block(site, 6, 5, 4, 0, 6, -6, SNOW_MID)
	block(site, 3, 2, 1, 0, 9, -8.2, DARK)
	big(site, 11, 11, 9, 0, 17, 0, ICE_LOW)
	block(site, 7, 5, 3, 0, 18, -5.4, ICE_TOP)
	big(site, 10, 11, 8, 0, 28, 0, YELLOW_LOW)
	block(site, 3, 4, 3, 0, 31, -5, YELLOW)
	big(site, 27, 5, 4, 0, 29, 1, RED)
	for level, y in { 13, 24, 34 } do
		for _, way in { -1, 1 } do
			block(site, 2.2, 2.4, 1, way * 3.4, y, if level == 1 then -5.2 elseif level == 2 then -4.8 else -4.4, if level == 1 then DARK else WHITE)
		end
	end
	block(site, 8, 3, 7, 0, 39, 0, SNOW)
	penguins(facing(chunkAt(X0 + 66), RIGHT, 66, 37, 97), 0, 0, 2, 10, 1)
	penguins(facing(chunkAt(X0 + 150), RIGHT, 150, 37, 97), 0, 0, 2, 9, 4)
end

-- Rows of broken ice step down from the hills to the wall, deep blue between.
local function buildGlacier(zone: Instance, rng: Random)
	local model = persistent(zone, "Glacier")
	local u = 245
	-- distance, height, width
	local rows = { { 96, 38, 66 }, { 111, 46, 70 }, { 126, 53, 76 }, { 142, 63, 80 }, { 158, 74, 84 }, { 176, 86, 88 }, { 198, 98, 92 } }
	for index, row in rows do
		local z, top, width = row[1], row[2], row[3]
		local deep = if index >= 6 then 19 else 13.4
		local bend = math.sin(index * 0.8) * 5
		local site = facing(model, RIGHT, u + bend, 0, z)
		block(site, width - 4, top - 34, deep + 5, 0, 30, 0, ICE_LOW)
		local x = -width / 2
		local count = 3
		for piece = 1, count do
			local w = width / count - 3
			local h = top - 30 + rng:NextNumber(-2, 5)
			local turn = CFrame.Angles(rng:NextNumber(-0.05, 0.05), rng:NextNumber(-0.06, 0.06), rng:NextNumber(-0.05, 0.05))
			big(site, w, h, deep - 1, x + w / 2 + 1.5, 30, 0, if (piece + index) % 2 == 0 then ICE else ICE_TOP, turn)
			block(site, w - 1, 3, deep - 2, x + w / 2 + 1.5, 29 + h, 0, if (piece + index) % 3 == 0 then SNOW_MID else SNOW, turn)
			x += width / count
		end
	end
	-- Rocks along both banks
	for index = 0, 7 do
		local way, t = index % 2 * 2 - 1, math.floor(index / 2)
		local z = 120 + t * 20
		local size = 13 + t * 3
		peak(model, Vector3.new(X0 + u + way * (43 + t * 3), 52 + t * 14 + rng:NextNumber(0, 8), z), size + 16, towardLaunch(RIGHT) + rng:NextNumber(-0.5, 0.5), if way > 0 then ROCK else ROCK_LOW, SNOW_LOW, SNOW, 0.42, true)
	end
	peak(model, Vector3.new(X0 + 226, 176, 290), 128, towardLaunch(RIGHT), ROCK_LOW, SNOW_LOW, SNOW, 0.55)
	peak(model, Vector3.new(X0 + 286, 146, 262), 92, towardLaunch(RIGHT) + 0.3, ROCK, SNOW_LOW, SNOW, 0.5)

	-- The frozen waterfall: over the shelf and down the wall
	local fall: Site = { Parent = model, At = CFrame.lookAlong(Vector3.new(X0 + u, LANE_Y, WALL_Z), Vector3.new(0, 0, -1)) }
	local high = SHELF_Y - LANE_Y
	block(fall, 46, 0.7, 15, 0, high - 0.15, 7.6, ICE_TOP)
	for index, c in { { -19, 9, 33, 4, ICE_LOW }, { -11, 9, 35.4, 6, ICE }, { -2.6, 9, 36, 7.4, ICE_TOP }, { 6, 9, 35.6, 6.4, ICE }, { 14, 8, 34.6, 5, ICE_TOP }, { 20.6, 6.4, 32, 3.6, ICE_LOW }, { -7, 4, 24, 9.4, ICE_TOP }, { 2, 3.6, 17, 10, ICE }, { 10, 4, 22, 8.6, ICE_LOW }, { -15, 3.6, 18, 7.4, ICE_TOP } } :: { { any } } do
		big(fall, c[2], c[3], c[4], c[1], -0.2, -c[4] / 2 - 0.5 - index * 0.06, c[5])
	end
	block(fall, 50, 2.2, 9.6, 0, -0.3, -6.6, SNOW_MID)
	block(fall, 32, 2, 7.6, -2, 1.6, -7, SNOW)
	block(fall, 40, 2.4, 6, 0, high - 0.6, -2.6, SNOW)
end

local function buildSummit(zone: Instance, chunkAt: Chunks, rng: Random)
	local model = persistent(zone, "Summit")
	-- The highest mountain of the whole biome: steps that turn as they climb,
	-- too steep for a single box, with shoulders on both sides
	local y = 60
	for index, tier in { { 156, 62 }, { 124, 44 }, { 92, 38 }, { 62, 32 }, { 38, 22 } } do
		local w, h = tier[1], tier[2]
		local at = CFrame.new(X0 + 392, y, 292 - index * 3) * CFrame.Angles(0, 0.35 + index * 0.42, 0) * CFrame.Angles(0.07, 0, (index % 2 - 0.5) * 0.16)
		local step: Site = { Parent = model, At = at }
		big(step, w, h, w * 0.94, 0, 0, 0, if index % 2 == 0 then ROCK else ROCK_LOW)
		big(step, w + 3, 5, w * 0.94 + 3, 0, h - 2, 0, SNOW)
		y += h
	end
	peak(model, Vector3.new(X0 + 392, y + 24, 276), 40, towardLaunch(RIGHT), ROCK, SNOW_LOW, SNOW, 0.7, true)
	peak(model, Vector3.new(X0 + 364, 226, 262), 84, towardLaunch(RIGHT), ROCK, SNOW_LOW, SNOW, 0.5, true)
	peak(model, Vector3.new(X0 + 424, 206, 254), 78, towardLaunch(RIGHT) - 0.5, ROCK_LOW, SNOW_LOW, SNOW, 0.5, true)
	peak(model, Vector3.new(X0 + 452, 176, 226), 118, towardLaunch(RIGHT) - 0.3, ROCK_LOW, SNOW_LOW, SNOW, 0.5)
	peak(model, Vector3.new(X0 + 334, 160, 218), 104, towardLaunch(RIGHT) + 0.3, ROCK_LOW, SNOW_LOW, SNOW, 0.48)
	peak(model, Vector3.new(X0 + 424, 112, 166), 56, towardLaunch(RIGHT), ROCK, SNOW_LOW, SNOW, 0.45)
	-- Crags that hold up the station
	local site = facing(model, RIGHT, 384, 70, 184)
	for _, c in { { -23, 20, 32, 26, -4, ROCK }, { 23, 18, 25, 24, -7, ROCK }, { 6, 24, 17, 14, -18, ROCK_TOP }, { -11, 17, 26, 12, -17, ROCK } } :: { { any } } do
		big(site, c[2], c[3], c[4], c[1], 0, c[5], c[6], CFrame.Angles(0, c[1] * 0.012, 0))
		block(site, c[2] + 1.4, 2.4, c[4] + 1.4, c[1], c[3] - 0.6, c[5], SNOW, CFrame.Angles(0, c[1] * 0.012, 0))
	end
	-- A flag on the very top
	flag({ Parent = model, At = CFrame.new(X0 + 392, 281, 276) * CFrame.Angles(0, 0.6, 0) }, 0, 0, 0, 26, RED, YELLOW, 3)
	for index = 0, 3 do
		local u = 338 + index * 40
		pine(chunkAt(X0 + u), Vector3.new(X0 + u, 58, 118), rng:NextNumber(0.9, 1.2), rng)
	end
end

-- An eight-sided tower with a stepped, pointed roof.
local function iceTower(site: Site, x: number, z: number, w: number, h: number, low: Color3, high: Color3, roof: Color3)
	disc(site, w + 3, h * 0.18, x, 0, z, ICE_LOW)
	disc(site, w, h * 0.55, x, 0, z, low)
	disc(site, w - 1.6, h * 0.46, x, h * 0.54, z, high)
	disc(site, w + 3, 3, x, h - 1.4, z, SNOW)
	local y = h + 1.5
	for index = 1, 4 do
		local size, tall = w * (1.02 - index * 0.21), w * (0.25 + index * 0.1)
		disc(site, size, tall, x, y, z, if index % 2 == 0 then roof else roof:Lerp(WHITE, 0.3))
		y += tall - 0.1
	end
	block(site, 2, w * 0.5, 2, x, y, z, YELLOW, CFrame.Angles(0, 0.7, 0))
	block(site, 3.2, h * 0.16, 1, x, h * 0.66, z - w / 2 + 0.3, GLOW, nil, NEON)
end

local PINK, PINK_LOW = rgb(255, 110, 190), rgb(200, 66, 160)
local function buildPalace(zone: Instance)
	local model = persistent(zone, "IcePalace")
	local site = facing(model, RIGHT, 572, 37.6, 134, 0.22)
	big(site, 92, 5, 50, 0, 0, 0, ICE_LOW)
	block(site, 88, 1.6, 47, 0, 4.8, 0, SNOW)
	big(site, 62, 26, 26, 0, 5, 4, ICE)
	block(site, 64, 3, 28, 0, 18, 4, ICE_TOP)
	for index = 0, 4 do
		block(site, 7, 4.6, 4, -26 + index * 13, 31, -7.6, SNOW)
	end
	iceTower(site, 0, 8, 25, 72, ICE, ICE_TOP, PINK)
	for _, way in { -1, 1 } do
		iceTower(site, way * 19, 4, 14, 52, ICE_LOW, ICE, PINK)
		iceTower(site, way * 37, -5, 17, 36, ICE, ICE_TOP, PINK_LOW)
		window(site, 4, 9, way * 11.5, 9, -9.2, WHITE)
	end
	-- The gate and its stairs
	big(site, 18, 21, 5, 0, 5, -10.4, SNOW)
	block(site, 11, 15, 0.8, 0, 5.2, -13, GLOW, nil, NEON)
	block(site, 7.4, 12, 0.8, 0, 5.2, -13.4, PINK_LOW)
	block(site, 12, 12, 4.6, 0, 20, -10.4, PINK, CFrame.Angles(0, 0, math.pi / 4))
	for index = 0, 2 do
		block(site, 20 + index * 4, 5 - index * 1.6, 4, 0, 0, -26.4 - index * 3.6, if index % 2 == 0 then ICE_TOP else SNOW)
	end
	-- Crystals that float round the great tower
	for index = 0, 3 do
		local angle = index * math.pi / 2 + 0.5
		local gem = brick(model, "Gem", Vector3.new(5, 5, 5), site.At * CFrame.new(math.cos(angle) * 23, 72 + index * 4, 8 + math.sin(angle) * 23) * CORNER_UP, if index % 2 == 0 then ICE_TOP else PINK, NEON)
		move(gem, "Float", { Seed = index * 1.7 })
	end
end

-- An old ship, lifted and tilted by the ice that caught it.
local function buildShip(zone: Instance)
	local model = persistent(zone, "FrozenShip")
	-- Local -Z is the bow, which points down the lane toward the launch pad
	local at = CFrame.lookAlong(Vector3.new(X0 + 725, 42, 129), Vector3.new(-1, 0, -0.28))
	local site: Site = { Parent = model, At = at * CFrame.Angles(0.1, 0, 0.12) }
	for index, level in { { 13, 5, 50, RED_LOW }, { 18, 6, 60, WOOD_LOW }, { 22, 6, 66, WOOD } } :: { { any } } do
		big(site, level[1], level[2] + 0.4, level[3], 0, ({ -6, -1, 5 })[index], 0, level[4])
	end
	for index, level in { { 9, 8, 9, -34, -1 }, { 14, 7, 9, -37, 5 }, { 7, 6, 8, -43, 9 } } do
		big(site, level[1], level[2], level[3], 0, level[5], level[4], if index == 2 then WOOD else WOOD_LOW)
	end
	block(site, 23.4, 1.6, 67, 0, 9.4, 0, YELLOW)
	block(site, 20, 0.6, 64, 0, 11, 0, SNOW)
	for _, way in { -1, 1 } do
		block(site, 1.6, 3.4, 66, way * 11, 11, 0, PLANK)
	end
	-- Stern castle with lit windows, and a cabin
	big(site, 23, 12, 17, 0, 11, 25, WOOD)
	block(site, 25, 1.6, 19, 0, 22.6, 25, YELLOW)
	block(site, 23, 1.8, 17, 0, 24, 25, SNOW)
	for _, way in { -1, 1 } do
		block(site, 0.8, 4.6, 12, way * 11.7, 15, 25, GLOW, nil, NEON)
		for _, z in { 21, 25, 29 } do
			block(site, 1, 5, 1, way * 11.9, 14.8, z, WOOD_LOW)
		end
	end
	-- Bowsprit, masts, yards, sails with a stripe
	beam(site, Vector3.new(0, 13, -40), Vector3.new(0, 25, -62), 2.4, PLANK)
	for index, z in { -20, 6 } do
		local tall = if index == 1 then 58 else 70
		block(site, 3.4, tall, 3.4, 0, 10, z, WOOD_LOW)
		big(site, 36 - index * 2, 19, 2, 0, 24, z - 3, CREAM)
		block(site, 36.6 - index * 2, 6, 2.4, 0, 30, z - 3.1, RED)
		big(site, 26, 15, 2, 0, 46, z - 3, CREAM)
		block(site, 40, 2.4, 2.8, 0, 43, z - 2.4, WOOD)
		block(site, 30, 2.4, 2.8, 0, 61, z - 2.4, WOOD)
		block(site, 8, 5, 8, 0, tall - 3, z, PLANK)
		flag(site, 0, tall + 8, z, 7, RED, YELLOW, index)
	end
	block(site, 2.6, 34, 2.6, 0, 22, 27, WOOD_LOW)
	big(site, 2, 18, 18, 0, 30, 32, CREAM)
	-- The ice that holds it
	local ground: Site = { Parent = model, At = at }
	for index, c in { { -17, -22, 17, 0.5 }, { -20, 4, 20, 0.2 }, { -16, 27, 16, 0.9 }, { 17, -24, 18, 0.3 }, { 20, 8, 21, 1 }, { 15, 34, 16, 0.4 }, { 0, -44, 17, 0.7 } } do
		brick(model, "Floe", Vector3.one * c[3], ground.At * CFrame.new(c[1], -6, c[2]) * CFrame.Angles(0.5, c[4], 0.45), if index % 3 == 0 then ICE_LOW elseif index % 3 == 1 then ICE else ICE_TOP).CastShadow = true
	end
end

local function buildObservatory(zone: Instance, chunkAt: Chunks)
	local model = persistent(zone, "Observatory")
	peak(model, Vector3.new(X0 + 838, 200, 284), 160, towardLaunch(RIGHT), ROCK_LOW, SNOW_LOW, SNOW, 0.52)
	local site = facing(model, RIGHT, 902, 70, 152, 0.4)
	big(site, 52, 9, 44, 0, 0, 0, ROCK_LOW)
	block(site, 54, 2, 46, 0, 8.6, 0, SNOW)
	disc(site, 38, 17, 0, 10, 0, CREAM)
	disc(site, 39.4, 3, 0, 12, 0, ICE_LOW)
	disc(site, 41, 3, 0, 26, 0, YELLOW)
	for _, turn in { -0.9, 0, 0.9 } do
		window({ Parent = model, At = site.At * CFrame.Angles(0, turn, 0) }, 5, 7, 0, 16, -18.6, WHITE)
	end
	-- The dome turns slowly, with the telescope in its slit
	moving(model, "Dome", site.At * CFrame.new(0, 29, 0), "Turn", { Speed = 0.12, Always = true }, function(dome)
		for index, ring in { { 38, 7 }, { 34, 6 }, { 27, 5 }, { 18, 3.4 } } do
			disc(dome, ring[1], ring[2], 0, ({ 0, 6.9, 12.8, 17.7 })[index], 0, if index % 2 == 0 then rgb(56, 132, 226) else rgb(72, 156, 250))
		end
		block(dome, 10, 18, 16, 0, 1.6, -12.4, DARK, nil, SMOOTH)
		for _, way in { -1, 1 } do
			block(dome, 2.4, 20.6, 17, way * 5.6, 1, -12.2, WHITE)
		end
		local barrel = CFrame.new(0, 8, -8) * CFrame.Angles(0.6, 0, 0)
		big(dome, 6, 6, 26, 0, 9, -16, YELLOW, CFrame.Angles(0.6, 0, 0))
		brick(dome.Parent, "Lens", Vector3.new(8, 8, 5), dome.At * barrel * CFrame.new(0, 4, -22), RED)
		brick(dome.Parent, "Lens", Vector3.new(6, 6, 5.4), dome.At * barrel * CFrame.new(0, 4, -22.2), ICE_TOP, NEON)
	end)
	-- A dish and a small house beside it
	local house = facing(chunkAt(X0 + 868), RIGHT, 868, 71.6, 140, 0.3)
	big(house, 15, 11, 13, 0, 0, 0, CREAM)
	block(house, 17, 2, 15, 0, 11, 0, RED)
	block(house, 15.6, 2, 13.6, 0, 12.8, 0, SNOW)
	window(house, 7, 4.6, 0, 3.6, -6.6, WHITE)
end

-- The last landmark before the next biome: a ring of ice on two pillars.
local function buildIceRing(chunkAt: Chunks)
	local model = chunkAt(X0 + 948)
	local site = facing(model, RIGHT, 948, 38.6, 106, 0.6)
	big(site, 34, 4, 15, 0, 0, 0, ROCK_LOW)
	block(site, 31, 2, 13, 0, 3.6, 0, SNOW)
	for index = 0, 11 do
		local angle = index * math.pi / 6
		local at = site.At * CFrame.new(0, 28, 0) * CFrame.Angles(0, 0, angle) * CFrame.new(0, 21, 0)
		brick(model, "Ring", Vector3.new(13, 7 + index % 3, 8 + index % 2 * 1.4), at, if index % 3 == 0 then ICE_LOW elseif index % 3 == 1 then ICE else ICE_TOP).CastShadow = true
	end
	block(site, 15, 3, 9, 0, 53, 0, SNOW)
	move(brick(model, "Gem", Vector3.one * 9, site.At * CFrame.new(0, 27, 0) * CORNER_UP, ICE_TOP, NEON), "Float", { Seed = 2 })
end

-- ON THE SHELF ----------------------------------------------------------------
local function buildRides(zone: Instance)
	local far, near = LENGTH - 40, 37 -- inside the tunnels, nose and tail
	-- Left: snowploughs and a snowmobile, back toward the launch pad
	for index = 1, 3 do
		local at = CFrame.lookAlong(Vector3.new(X0 + far, SHELF_Y + 0.3, LEFT * 82.4), -Vector3.xAxis)
		moving(zone, "Plough", at, "Ride", { Always = true, Seed = index / 3, Speed = 15, Length = far - near, Hop = 0.15 }, function(site)
			local body, low = if index == 2 then YELLOW_LOW else RED, if index == 2 then rgb(196, 96, 24) else RED_LOW
			for _, way in { -1, 1 } do
				block(site, 2.2, 3, 12, way * 3, 0, 1, NAVY)
			end
			big(site, 6.8, 3, 12, 0, 1.8, 1, low)
			big(site, 6.4, 3.4, 5.4, 0, 4.6, 4, body)
			block(site, 5.6, 3, 4.4, 0, 7.8, 3.6, GLOW, nil, NEON)
			block(site, 6.8, 1.2, 6, 0, 10.6, 3.6, body)
			block(site, 1.4, 1.2, 1.4, 0, 11.7, 3.6, ICE_TOP, nil, NEON)
			big(site, 9.6, 4.6, 1.6, 0, 0.2, -7.6, YELLOW, CFrame.Angles(0.2, 0.25, 0))
			block(site, 2, 1.6, 4, 0, 1.6, -5.4, NAVY)
			block(site, 7, 2.6, 2.4, 0.6, 0.2, -9.2, SNOW, CFrame.Angles(0.3, 0.3, 0.1))
		end)
	end
	-- Right: dog sleds, away down the lane
	for index = 1, 3 do
		local at = CFrame.lookAlong(Vector3.new(X0 + near, SHELF_Y + 0.6, RIGHT * 82.4), Vector3.xAxis)
		moving(zone, "Sled", at, "Ride", { Always = true, Seed = index / 3 + 0.1, Speed = 21, Length = far - near, Hop = 0.7 }, function(site)
			for _, way in { -1, 1 } do
				block(site, 1, 0.9, 12, way * 2.4, 0, 5, WOOD_LOW)
			end
			big(site, 5.6, 2.4, 9, 0, 1.2, 5, COATS[index])
			block(site, 4, 2.6, 4, 0, 3.4, 3, YELLOW)
			block(site, 3.6, 4.4, 2.8, 0, 3.4, 8, COATS[index + 3])
			block(site, 2.6, 2.6, 2.6, 0, 7.6, 7.8, CREAM)
			block(site, 3.2, 1.4, 3.2, 0, 9.6, 7.8, RED)
			for dog = 0, 2 do
				local x, z = (dog % 2 * 2 - 1) * 1.7, -3.4 - dog * 3.2
				block(site, 2, 2, 4.4, x, 1.4, z, if dog == 1 then WHITE else STEEL)
				block(site, 1.8, 2, 2, x, 2.8, z - 2.4, if dog == 1 then STEEL else WHITE)
			end
		end)
	end
end

-- FAR AWAY --------------------------------------------------------------------
-- Paler and bluer the farther they are.
local function buildRanges(zone: Instance, side: number, rng: Random)
	local model = persistent(zone, "Ranges")
	local function range(z: number, gap: number, low: number, high: number, haze: number, shift: number)
		for u = 90 + shift, LENGTH - 90, gap do
			local tip = rng:NextNumber(low, high)
			local size = math.min((tip - 30) * 0.95, 112)
			peak(model, Vector3.new(X0 + u + rng:NextNumber(-8, 8), tip, side * (z + rng:NextNumber(-10, 10))), size, towardLaunch(side) + rng:NextNumber(-0.4, 0.4), ROCK:Lerp(HAZE, haze), SNOW_LOW:Lerp(HAZE, haze * 0.6), SNOW, 0.5, true)
		end
	end
	range(300, 104, 118, 150, 0.35, 0)
	range(360, 106, 168, 208, 0.62, 40)
end

local function buildSky(zone: Instance)
	local model = persistent(zone, "Sky")
	for flock, u in { 230, 640 } do
		local center = Vector3.new(X0 + u, 158, 0)
		for index = 0, 2 do
			local data = { Index = index + flock * 5, Center = center }
			moving(model, "Bird", CFrame.new(center), "Bird", data, function(site)
				block(site, 2.2, 1.9, 5.4, 0, -0.9, 0, NAVY)
				block(site, 1.7, 1.7, 1.9, 0, -0.2, -3.2, WHITE)
			end)
			for _, way in { -1, 1 } do
				move(brick(model, "Wing", Vector3.new(6.4, 0.7, 3), CFrame.new(center + Vector3.new(way * 3.6, 0.4, 0)), if index % 2 == 0 then NAVY else STEEL), "Wing", { Index = index + flock * 5, Side = way, Center = center })
			end
		end
	end
end

-- parent is YeetMap; scenery holds the chunks BiomeView shows near the camera.
-- Returns the folder it built.
function SnowBuilder.build(parent: Instance, scenery: Instance): Folder
	local rng = Random.new(Config.Seed + INDEX)
	local zone = Instance.new("Folder")
	zone.Name = `Biome{INDEX}_{GameConfig.Biomes[INDEX].Name}`
	local chunkAt: Chunks = BiomeBuilder.chunkMaker(scenery, INDEX, X0, X1)

	local ground = persistent(zone, "Ground")
	BiomeBuilder.checkerboard(ground, X0, X1, WALL_Z, LANE_Y, style, style.Tile)
	solid(ground, "Floor", Vector3.new(X0, LANE_Y - 4, -WALL_Z - 1), Vector3.new(X1, LANE_Y, WALL_Z + 1))
	BiomeBuilder.buildSeam(ground, Config.getStyle(INDEX - 1), style, X0)

	-- Where no pine may stand: u, distance, half length, half depth
	local clear: { [number]: { { number } } } = {
		[LEFT] = {
			{ 13, 82, 18, 8 }, { 62, 100, 24, 21 }, { 500, 100, 420, 13 }, { 938, 100, 24, 21 }, { 222, 134, 110, 12 }, { 146, 163, 38, 12 },
			{ 398, 184, 26, 26 }, { 478, 164, 54, 80 }, { 556, 138, 30, 26 }, { 643, 130, 36, 12 }, { 770, 146, 100, 20 }, { 822, 190, 26, 26 }, { 906, 138, 44, 24 }, { 40, 82, 14, 8 }, { 960, 82, 14, 8 },
		},
		[RIGHT] = {
			{ 13, 82, 18, 8 }, { 106, 116, 66, 26 }, { 245, 150, 62, 80 }, { 392, 190, 90, 62 }, { 572, 130, 54, 38 }, { 725, 129, 54, 30 },
			{ 838, 188, 24, 32 }, { 896, 150, 44, 28 }, { 948, 106, 20, 12 }, { 40, 82, 14, 8 }, { 960, 82, 14, 8 }, { 838, 220, 70, 30 },
		},
	}
	for _, side in { LEFT, RIGHT } do
		buildTerrain(zone, side)
		buildFaces(chunkAt, side, rng)
		buildPlants(chunkAt, side, clear[side], rng)
		buildGateway(zone, side)
		buildTunnels(zone, chunkAt, side)
		buildRanges(zone, side, rng)
	end
	buildWalls(chunkAt, rng)
	buildLines(zone)

	buildVillage(zone, chunkAt, rng)
	buildPiste(zone, chunkAt, rng)
	buildSnowman(zone)
	buildSkiJump(zone)
	buildHotel(zone)

	buildIglooCamp(zone, chunkAt)
	buildGlacier(zone, rng)
	buildSummit(zone, chunkAt, rng)
	buildPalace(zone)
	buildShip(zone)
	buildObservatory(zone, chunkAt)
	buildIceRing(chunkAt)

	buildRides(zone)
	buildSky(zone)
	zone.Parent = parent
	return zone
end

return SnowBuilder
