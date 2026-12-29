--!strict
-- SavannaBuilder: biome 3, x 500 to 1250. Map folder: YeetMap.Biome3_Savanna.
-- See docs/AGENTS.md. Hot air balloons drift along the whole length.
--   left   the wild: baobabs, a watering hole, giant bones, a lion rock, a canyon
--   right  people: a safari camp, a village, the balloon field, an arch, a tree house
-- The land is cut from the same bands of coloured rock everywhere (STRATA).
-- LAND says how high it is; it keeps the standard heights at both ends.
-- Things that move are tagged "SavannaMover"; SavannaLife moves them on each
-- client. A thing made of several parts is welded to one anchored root.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BiomeBuilder = require(script.Parent.BiomeBuilder)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)

local SavannaBuilder = {}

local INDEX = 3
local brick, box, solid, persistent = BiomeBuilder.brick, BiomeBuilder.box, BiomeBuilder.solid, BiomeBuilder.persistent
local zRange, gridCells, placeNamed = BiomeBuilder.zRange, BiomeBuilder.gridCells, BiomeBuilder.placeNamed

local style = Config.getStyle(INDEX)
local rgb = Color3.fromRGB
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon

local GOLD, GOLD_LOW, GOLD_TOP = style.GroundA, style.GroundB, rgb(255, 218, 112)
local ROCK_DEEP, ROCK_LOW, ROCK, ROCK_HOT, ROCK_PALE = rgb(142, 70, 50), style.WallB, style.WallA, rgb(232, 142, 74), rgb(246, 200, 132)
local STONE, STONE_LOW, STONE_TOP = rgb(176, 156, 160), rgb(134, 114, 128), rgb(208, 190, 186)
local BARK, BARK_LOW, BARK_TOP = rgb(178, 122, 92), rgb(136, 88, 72), rgb(206, 152, 114)
local LEAF, LEAF_LOW, LEAF_TOP = rgb(134, 166, 54), rgb(92, 126, 48), rgb(180, 196, 72)
local CACTUS, CACTUS_LOW = rgb(76, 162, 104), rgb(48, 120, 86)
local WOOD, WOOD_LOW, PLANK = rgb(142, 84, 48), rgb(100, 58, 40), rgb(210, 146, 82)
local THATCH, THATCH_LOW, THATCH_TOP = rgb(222, 172, 84), rgb(178, 124, 60), rgb(246, 208, 122)
local CLAY, CLAY_LOW = rgb(232, 158, 104), rgb(190, 108, 74)
local BONE, BONE_LOW = rgb(255, 244, 214), rgb(226, 200, 160)
local WHITE, IRON, DARK = rgb(252, 250, 244), rgb(70, 64, 82), rgb(34, 20, 26)
local WATER, WATER_LOW, WATER_TOP = rgb(70, 190, 224), rgb(40, 146, 206), rgb(164, 232, 246)
local GLOW = rgb(255, 206, 92)
local RED, YELLOW, BLUE, TEAL = rgb(232, 64, 48), rgb(255, 204, 48), rgb(56, 124, 232), rgb(36, 190, 178)
local PINK, PURPLE, ORANGE, GREEN = rgb(255, 116, 166), rgb(142, 88, 226), rgb(255, 136, 40), rgb(88, 196, 84)

-- LAYOUT (studs)
local X0, X1 = GameConfig.Biomes[INDEX].Start / GameConfig.MetersPerStud, GameConfig.Biomes[INDEX].End / GameConfig.MetersPerStud
local LANE_Y = GameConfig.getGroundY(X0)
local WALL_Z = Config.LaneHalfWidth
local OUTER_Z = Config.HillOuterZ
local LEFT, RIGHT = -1, 1

-- The coloured bands in the rock: how high each one ends and how far it sticks out.
local STRATA = {
	{ Top = 3, Color = ROCK_LOW, Out = 2.3 }, { Top = 9, Color = ROCK, Out = 1.3 },
	{ Top = 12.5, Color = ROCK_PALE, Out = 1.8 }, { Top = 21, Color = ROCK_HOT, Out = 0.9 },
	{ Top = 25, Color = ROCK, Out = 1.5 }, { Top = 33, Color = rgb(222, 132, 70), Out = 0.8 },
	{ Top = 36.5, Color = ROCK_PALE, Out = 1.6 }, { Top = 45, Color = ROCK, Out = 0.9 },
	{ Top = 50, Color = ROCK_LOW, Out = 1.5 }, { Top = 59, Color = ROCK_HOT, Out = 0.8 },
	{ Top = 63, Color = ROCK_PALE, Out = 1.6 }, { Top = 73, Color = ROCK, Out = 0.9 },
	{ Top = 78, Color = ROCK_LOW, Out = 1.5 }, { Top = 88, Color = ROCK_HOT, Out = 0.8 },
	{ Top = 92, Color = ROCK_PALE, Out = 1.6 }, { Top = 120, Color = ROCK, Out = 0.9 },
}

-- A stretch of land up to x = To. Step i starts at |z| = Near[i], Top[i] high.
type Stretch = { To: number, Near: { number }, Top: { number } }
local STANDARD_NEAR, STANDARD_TOP = { 75, 89, 103, 117, 131 }, { 29, 39, 49, 59, 69 }
local LAND: { [number]: { Stretch } } = {
	[LEFT] = {
		{ To = 525, Near = STANDARD_NEAR, Top = STANDARD_TOP },
		{ To = 575, Near = { 75, 103, 131, 215 }, Top = { 34, 44, 54, 62 } },
		{ To = 675, Near = { 75, 89, 180 }, Top = { 29, 34, 46 } }, -- baobabs
		{ To = 700, Near = { 75, 100, 180 }, Top = { 24, 39, 46 } },
		{ To = 800, Near = { 75, 100, 160, 215 }, Top = { 13, 24, 34, 46 } }, -- watering hole
		{ To = 925, Near = { 75, 103, 190 }, Top = { 24, 29, 46 } }, -- bones
		{ To = 950, Near = { 75, 89, 145 }, Top = { 34, 49, 59 } },
		{ To = 1050, Near = { 75, 95, 190 }, Top = { 29, 39, 54 } }, -- lion rock
		{ To = 1100, Near = { 75, 89, 117, 145 }, Top = { 49, 69, 84, 99 } }, -- canyon
		{ To = 1125, Near = { 75, 145, 190 }, Top = { 19, 44, 84 } },
		{ To = 1175, Near = { 75, 95, 131 }, Top = { 59, 79, 104 } },
		{ To = 1200, Near = { 75, 103, 145 }, Top = { 29, 54, 84 } },
		{ To = 1225, Near = { 75, 89, 117, 145 }, Top = { 39, 54, 69, 79 } },
		{ To = 1250, Near = STANDARD_NEAR, Top = STANDARD_TOP },
	},
	[RIGHT] = {
		{ To = 525, Near = STANDARD_NEAR, Top = STANDARD_TOP },
		{ To = 575, Near = { 75, 103, 131, 215 }, Top = { 34, 44, 54, 62 } },
		{ To = 675, Near = { 75, 89, 170 }, Top = { 24, 29, 44 } }, -- camp
		{ To = 700, Near = { 75, 89, 131, 160 }, Top = { 39, 59, 74, 84 } },
		{ To = 850, Near = { 75, 89, 160, 215 }, Top = { 29, 34, 44, 54 } }, -- village
		{ To = 875, Near = { 75, 103, 150 }, Top = { 39, 49, 59 } },
		{ To = 1000, Near = { 75, 87, 200 }, Top = { 19, 24, 44 } }, -- balloon field
		{ To = 1100, Near = { 75, 95, 160 }, Top = { 34, 44, 54 } }, -- arch
		{ To = 1175, Near = { 75, 103, 170 }, Top = { 24, 34, 49 } }, -- termites
		{ To = 1225, Near = { 75, 89, 170 }, Top = { 34, 44, 59 } }, -- tree house
		{ To = 1250, Near = STANDARD_NEAR, Top = STANDARD_TOP },
	},
}

-- Places the scattered plants and stones keep free: x from, to, |z| from, to.
type Zone = { number }
local CLEAR: { [number]: { Zone } } = {
	[LEFT] = {
		{ 500, 562, 60, 122 }, { 584, 634, 100, 160 }, { 636, 672, 92, 140 }, { 686, 803, 60, 158 },
		{ 806, 872, 74, 165 }, { 872, 922, 96, 165 }, { 646, 666, 76, 88 }, { 1063, 1073, 76, 88 }, { 952, 1040, 95, 170 }, { 1096, 1128, 60, 200 }, { 1048, 1100, 96, 130 },
	},
	[RIGHT] = {
		{ 679, 689, 76, 88 }, { 817, 827, 76, 88 }, { 1087, 1097, 76, 88 }, { 500, 562, 60, 122 }, { 572, 675, 80, 142 }, { 696, 854, 89, 154 }, { 872, 1003, 78, 172 },
		{ 1000, 1098, 95, 150 }, { 1106, 1172, 78, 160 }, { 1176, 1228, 92, 145 },
	},
}

-- Where something big stands against the wall: x from, to.
local BUSY: { [number]: { Zone } } = {
	[LEFT] = { { 512, 564 }, { 594, 618 }, { 720, 764 }, { 822, 878 }, { 948, 972 }, { 1098, 1126 }, { 1138, 1162 } },
	[RIGHT] = { { 512, 564 }, { 640, 664 }, { 706, 822 }, { 888, 912 }, { 1024, 1080 }, { 1174, 1226 } },
}
local function isWithin(spans: { Zone }, x: number, room: number): boolean
	for _, span in spans do
		if x > span[1] - room and x < span[2] + room then
			return true
		end
	end
	return false
end

-- Hot air balloons. Tall is the envelope; Y is where the basket's floor is.
-- Each one follows an oval, Rx by Rz studs, once every Period seconds. Over the
-- lane the basket hangs above y 95; beside it the envelope stays outside |z| 62.
type Balloon = {
	X: number, Y: number, Z: number, Tall: number, Rx: number, Rz: number, Period: number, Seed: number,
	A: Color3, B: Color3, C: Color3, Pattern: string, Lift: number?,
}
local BALLOONS: { Balloon } = {
	{ X = 608, Y = 66, Z = 102, Tall = 44, Rx = 26, Rz = 8, Period = 60, Seed = 0.1, A = RED, B = WHITE, C = YELLOW, Pattern = "Stripe" },
	{ X = 668, Y = 101, Z = -22, Tall = 50, Rx = 44, Rz = 26, Period = 88, Seed = 0.35, A = YELLOW, B = ORANGE, C = RED, Pattern = "Spiral" },
	{ X = 640, Y = 104, Z = -200, Tall = 32, Rx = 36, Rz = 22, Period = 74, Seed = 0.7, A = TEAL, B = WHITE, C = BLUE, Pattern = "Band" },
	{ X = 752, Y = 69, Z = -104, Tall = 56, Rx = 30, Rz = 8, Period = 72, Seed = 0.55, A = BLUE, B = YELLOW, C = RED, Pattern = "Stripe" },
	{ X = 800, Y = 113, Z = 205, Tall = 38, Rx = 34, Rz = 24, Period = 80, Seed = 0.2, A = PURPLE, B = PINK, C = YELLOW, Pattern = "Check" },
	{ X = 880, Y = 101, Z = 14, Tall = 60, Rx = 46, Rz = 24, Period = 96, Seed = 0.85, A = PINK, B = WHITE, C = PURPLE, Pattern = "Stripe" },
	{ X = 934, Y = 26.6, Z = 128, Tall = 48, Rx = 12, Rz = 12, Period = 64, Seed = 0.12, A = GREEN, B = YELLOW, C = ORANGE, Pattern = "Stripe", Lift = 92 },
	{ X = 978, Y = 118, Z = -205, Tall = 40, Rx = 40, Rz = 24, Period = 84, Seed = 0.4, A = ORANGE, B = WHITE, C = TEAL, Pattern = "Spiral" },
	{ X = 1040, Y = 100, Z = 34, Tall = 42, Rx = 40, Rz = 30, Period = 82, Seed = 0.62, A = TEAL, B = YELLOW, C = PINK, Pattern = "Check" },
	{ X = 1136, Y = 74, Z = 104, Tall = 54, Rx = 20, Rz = 8, Period = 64, Seed = 0.95, A = PURPLE, B = ORANGE, C = WHITE, Pattern = "Stripe" },
	{ X = 1186, Y = 102, Z = -34, Tall = 48, Rx = 30, Rz = 24, Period = 76, Seed = 0.3, A = RED, B = YELLOW, C = BLUE, Pattern = "Band" },
	{ X = 1096, Y = 122, Z = -98, Tall = 38, Rx = 34, Rz = 16, Period = 70, Seed = 0.5, A = WHITE, B = BLUE, C = ORANGE, Pattern = "Stripe" },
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

local function beam(site: Site, from: Vector3, to: Vector3, width: number, color: Color3): Part
	return brick(site.Parent, "Beam", Vector3.new(width, width, (to - from).Magnitude), site.At * CFrame.lookAt((from + to) / 2, to), color)
end

-- Eight-sided drum out of four crossed blocks. Two colours make upright stripes.
-- Every block ends a little earlier than the last, so nothing flickers.
local function drum(site: Site, width: number, h: number, x: number, y: number, z: number, color: Color3, other: Color3?)
	for index = 0, 3 do
		local tone = if other and index % 2 == 1 then other else color
		block(site, width, h - index * 0.24, width * 0.414, x, y + index * 0.12, z, tone, CFrame.Angles(0, index * math.pi / 4, 0)).CastShadow = index == 0
	end
end

-- Two canvas or thatch slabs that meet in a ridge along Z.
local function tentRoof(site: Site, x: number, y: number, z: number, half: number, rise: number, depth: number, thick: number, color: Color3)
	local angle, length = math.atan2(rise, half), math.sqrt(rise * rise + half * half)
	for _, way in { -1, 1 } do
		local at = CFrame.new(x + way * half / 2, y + rise / 2, z) * CFrame.Angles(0, 0, -way * angle)
		-- One slab a touch longer, so they do not share a face at the ridge.
		brick(site.Parent, "Roof", Vector3.new(length + 0.8 + way * 0.2, thick, depth + way * 0.2), site.At * at, color).CastShadow = true
	end
end

-- MOVING THINGS ---------------------------------------------------------------
local function move(p: BasePart, motion: string, attributes: { [string]: any }?)
	p:SetAttribute("Motion", motion)
	for key, value in attributes or {} do
		p:SetAttribute(key, value)
	end
	CollectionService:AddTag(p, "SavannaMover")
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

-- Builds something in its own model and hands back what it made.
local function gather(parent: Instance, at: CFrame, build: (site: Site) -> ()): (Model, { BasePart })
	local model = Instance.new("Model")
	model.Name = "Moving"
	model.Parent = parent
	build({ Parent = model, At = at })
	return model, getParts(model)
end

-- TERRAIN ---------------------------------------------------------------------
local function getStretch(side: number, x: number): Stretch
	local land = LAND[side]
	for _, stretch in land do
		if x < stretch.To then
			return stretch
		end
	end
	return land[#land]
end

-- How high the land is; z counts away from the lane on either side.
local function heightAt(side: number, x: number, z: number): number
	local stretch = getStretch(side, x)
	local top = LANE_Y
	for index, near in stretch.Near do
		if z >= near then
			top = stretch.Top[index]
		end
	end
	return top
end

-- A site on the land. It looks at the lane, turned by `yaw` degrees.
local function land(parent: Instance, side: number, x: number, z: number, yaw: number?): Site
	local at = CFrame.lookAlong(Vector3.new(x, heightAt(side, x, z), side * z), Vector3.new(0, 0, -side))
	return { Parent = parent, At = at * CFrame.Angles(0, math.rad(yaw or 0), 0) }
end

local function buildLand(zone: Instance, side: number)
	local rock, grass = persistent(zone, "Rock"), persistent(zone, "Grass")
	local x0 = X0
	for index, stretch in LAND[side] do
		local x1 = math.min(stretch.To, X1)
		local count = #stretch.Near
		for step = 1, count do
			local near, top = stretch.Near[step], stretch.Top[step]
			local far = if step < count then stretch.Near[step + 1] else OUTER_Z
			-- The rock shows above the lowest land around it; below that one body is enough.
			local shown = if step == 1 then LANE_Y else stretch.Top[step - 1]
			for _, z in { near + 1, (near + far) / 2, far - 1 } do
				if x0 > X0 then
					shown = math.min(shown, heightAt(side, x0 - 1, z))
				end
				if x1 < X1 then
					shown = math.min(shown, heightAt(side, x1 + 1, z))
				end
			end
			local low = LANE_Y - 1
			for _, band in STRATA do
				local last = band.Top > top - 4
				-- The far steps do without the thin stripes
				local plain = near > 110 and band.Out > 1.4
				if band.Top > shown - 1 and not plain or last then
					local high = if last then top - 0.6 else band.Top
					local out = band.Out + index % 2 * 0.15
					local z0, z1 = zRange(side, near - out, far)
					solid(rock, "Hill", Vector3.new(math.max(x0 - out, X0), low, z0), Vector3.new(math.min(x1 + out, X1 - 0.2), high, z1), band.Color).CastShadow = high > shown
					low = high
				end
				if last then
					break
				end
			end
			-- Squares of dry grass on top, bigger where nobody comes close
			local from = near - 2.6
			local wide = near > 80
			while from < far - 0.5 do
				local to = math.min(from + (if wide then 60 else 34), far)
				if far - to < 16 then
					to = far
				end
				local z0, z1 = zRange(side, from, to)
				for _, cell in gridCells(x0, x1, if wide then 50 else 25) do
					local even = (cell.Index + step + math.floor(from / 28)) % 2 == 0
					box(grass, "Grass", Vector3.new(cell.Low, top - 1.7, z0), Vector3.new(cell.High, top, z1), if even then GOLD else GOLD_LOW)
				end
				from = to
			end
		end
		x0 = x1
	end
end

-- Dry grass over the edges, and bricks that stick out of the wall.
local function buildEdges(chunkAt: Chunks, side: number, rng: Random)
	local inward = Vector3.new(0, 0, -side)
	local x0 = X0
	for _, stretch in LAND[side] do
		for step, near in stretch.Near do
			if near < 118 then
				local count = math.floor((stretch.To - x0) / (if step == 1 then 8.3 else 12.5) + 0.5)
				local width = (stretch.To - x0) / count
				for index = 1, count do
					local long = index % 2 == 0
					local h = if long then rng:NextNumber(3.6, 6) else rng:NextNumber(2, 3)
					local at = Vector3.new(x0 + (index - 0.5) * width, stretch.Top[step] - h / 2 + (if long then -0.25 else 0.15), side * (near - (if long then 2.3 else 2.7)))
					brick(chunkAt(at.X), "Lip", Vector3.new(width + (if long then -0.6 else 0.5), h, if long then 1.6 else 2), CFrame.lookAlong(at, inward), if long then GOLD_LOW else GOLD_TOP)
				end
			end
		end
		x0 = stretch.To
	end
	for x = X0 + 14, X1 - 14, 10 do
		if isWithin(BUSY[side], x, 1) then
			continue
		end
		local top = heightAt(side, x, WALL_Z)
		local w, h, y = rng:NextNumber(6, 11), rng:NextNumber(3.4, 5.6), rng:NextNumber(LANE_Y, top - 11)
		local out = rng:NextNumber(2.6, 3.6)
		brick(chunkAt(x), "Stone", Vector3.new(w, h, out + 1), CFrame.new(x, y + h / 2, side * (WALL_Z + 0.5 - out / 2)), if y < 4 then ROCK_LOW elseif rng:NextInteger(1, 2) == 1 then ROCK_HOT else ROCK)
	end
end

-- PLANTS AND STONES -----------------------------------------------------------
-- The flat-topped tree of the plains.
local function acacia(site: Site, s: number, rng: Random)
	local lean = rng:NextNumber(-1, 1)
	local at: Site = { Parent = site.Parent, At = site.At * CFrame.Angles(0, rng:NextNumber(-0.7, 0.7), 0) }
	local fork = Vector3.new(lean * 2.5, 8.5, 0) * s
	beam(at, Vector3.new(0, -1, 0), fork, 2.7 * s, BARK_LOW)
	beam(at, fork - Vector3.new(0, 1, 0) * s, Vector3.new(-6.5, 15, 1) * s, 1.8 * s, BARK)
	beam(at, fork - Vector3.new(0, 1, 0) * s, Vector3.new(6.5, 18, -1) * s, 1.8 * s, BARK)
	big(at, 19 * s, 2.2 * s, 15 * s, -4.5 * s, 14 * s, 0.5 * s, LEAF_LOW)
	block(at, 15.5 * s, 2 * s, 12 * s, -5 * s, 16.1 * s, 0, LEAF)
	big(at, 16 * s, 2.2 * s, 13 * s, 6.5 * s, 17.4 * s, -1 * s, LEAF_LOW)
	block(at, 13 * s, 2.4 * s, 10 * s, 6 * s, 19.5 * s, -0.6 * s, LEAF_TOP)
end

-- Tall grass that waves.
local function tuft(site: Site, s: number, rng: Random)
	local _, parts = gather(site.Parent, site.At, function(inner)
		for index = 0, 3 do
			local lean = index - 1.5
			local h = (8.4 - math.abs(lean) * 2) * s * rng:NextNumber(0.88, 1.12)
			local turn = CFrame.Angles(rng:NextNumber(-0.18, 0.18), lean * 0.5, -lean * 0.24)
			block(inner, 1.8 * s, h, 1 * s, lean * 1.5 * s, -0.5, index % 2 * 0.9 * s, if index % 2 == 0 then GOLD_TOP else THATCH, turn)
		end
	end)
	-- Half of them stand still: enough moves already
	if rng:NextInteger(1, 2) == 1 then
		return
	end
	group(site.Parent, site.At, parts, "Sway", { Seed = rng:NextNumber(0, 6) })
end

-- Thick arms, like a candlestick.
local function cactus(site: Site, s: number, rng: Random)
	local turn = rng:NextNumber(-0.5, 0.5)
	local at: Site = { Parent = site.Parent, At = site.At * CFrame.Angles(0, turn, 0) }
	block(at, 2.6 * s, 11 * s, 2.6 * s, 0, -0.4, 0, CACTUS_LOW)
	for index, arm in { { X = -3.4, Y = 3.4, H = 7 }, { X = 3.4, Y = 5, H = 6.6 } } do
		block(at, 3.4 * s, 1.9 * s, 1.9 * s, arm.X * 0.55 * s, arm.Y * s, 0, CACTUS_LOW)
		block(at, 2 * s, arm.H * s, 2.1 * s, arm.X * s, arm.Y * s, 0.1, CACTUS)
		block(at, 1.4 * s, 1 * s, 1.4 * s, arm.X * s, (arm.Y + arm.H) * s, 0, if index == 1 then PINK else YELLOW)
	end
	block(at, 1.7 * s, 1.1 * s, 1.7 * s, 0, 11 * s - 0.4, 0, PINK)
end

local function rocks(site: Site, s: number, rng: Random)
	local colors = { RockLow = ROCK_LOW, Rock = ROCK_HOT }
	placeNamed(site.Parent, "LavaCanyonRock", site.At * CFrame.Angles(0, rng:NextNumber(-0.6, 0.6), 0), s * 1.25, colors)
	block(site, 2.6 * s, 1.8 * s, 2.4 * s, 4.4 * s, -0.3, -0.4 * s, ROCK, CFrame.Angles(0.2, 0.5, 0))
end

local function bones(site: Site, s: number, rng: Random)
	placeNamed(site.Parent, "LavaCanyonBones", site.At * CFrame.Angles(0, rng:NextNumber(-0.6, 0.6), 0), s * 1.1, { Bone = BONE, BoneLow = BONE_LOW })
end

local function fence(site: Site, s: number, rng: Random)
	for index = -1, 1 do
		block(site, 1.5 * s, (5.6 + index) * s, 1.3 * s, index * 5 * s, -0.4, 0, WOOD, CFrame.Angles(rng:NextNumber(-0.12, 0.12), 0, rng:NextNumber(-0.16, 0.16)))
	end
	block(site, 12 * s, 1.1 * s, 0.7 * s, 0.6 * s, 3.4 * s, -0.8 * s, PLANK, CFrame.Angles(0, 0, 0.06))
	block(site, 7 * s, 1.1 * s, 0.7 * s, -2.6 * s, 1.5 * s, -0.9 * s, PLANK, CFrame.Angles(0, 0, -0.2))
end

local function pots(site: Site, s: number, rng: Random)
	for index, x in { -2.8, 1.6, 4.8 } do
		local k = (if index == 2 then 1.25 else 0.85) * s
		local tone = if index == 2 then CLAY else CLAY_LOW
		block(site, 3 * k, 3 * k, 3 * k, x * s, 0, 0, tone, CFrame.Angles(0, rng:NextNumber(0, 1), 0))
		block(site, 3.4 * k, 0.8 * k, 3.4 * k, x * s, 1.1 * k, 0, if index == 1 then TEAL else WHITE)
		block(site, 2 * k, 1.2 * k, 2 * k, x * s, 3 * k, 0, tone)
	end
end

local function crate(site: Site, size: number, x: number, y: number, z: number, turn: number)
	local yaw = CFrame.Angles(0, turn, 0)
	block(site, size, size, size, x, y, z, PLANK, yaw)
	block(site, size + 0.5, size * 0.22, size + 0.5, x, y + size * 0.1, z, WOOD, yaw)
	block(site, size + 0.5, size * 0.22, size + 0.5, x, y + size * 0.82, z, WOOD, yaw)
end

local function mound(site: Site, s: number, rng: Random)
	local lean = rng:NextNumber(-0.08, 0.08)
	local tilt = CFrame.Angles(lean, rng:NextNumber(-0.3, 0.3), lean)
	big(site, 9 * s, 7 * s, 8 * s, 0, -0.5, 0, CLAY_LOW, tilt)
	big(site, 6.4 * s, 9 * s, 6 * s, 0.6 * s, 5 * s, 0, CLAY, tilt)
	block(site, 4 * s, 8 * s, 4 * s, -0.3 * s, 12 * s, 0.2 * s, ROCK_HOT, tilt)
	block(site, 2.2 * s, 5.4 * s, 2.2 * s, 0.4 * s, 18.4 * s, 0, CLAY, tilt)
	block(site, 3.4 * s, 9 * s, 3.4 * s, -4.4 * s, -0.5, -1.4 * s, CLAY, tilt)
	block(site, 3 * s, 6.4 * s, 3 * s, 4.6 * s, -0.5, -1.8 * s, ROCK_HOT, tilt)
end

-- ANIMALS ---------------------------------------------------------------------
-- They look along -Z.
local HIDE, HIDE_LOW, HIDE_TOP = rgb(150, 144, 172), rgb(118, 112, 146), rgb(178, 172, 196)
local COAT, COAT_LOW, PATCH = rgb(255, 208, 104), rgb(240, 176, 74), rgb(168, 86, 44)

-- Walks an oval of Rx by Rz around the site.
local function elephant(site: Site, s: number, rx: number, rz: number, period: number, seed: number)
	local shared = { Centre = site.At.Position, Rx = rx, Rz = rz, Period = period, Seed = seed, Scale = s, Waddle = if s < 0.9 then 0.09 else 0.02 }
	local function piece(motion: string, offset: Vector3, extra: { [string]: any }, build: (inner: Site) -> ())
		-- Built where it stands, so nothing pops when the client starts.
		local at = site.At.Position + offset * s
		local _, parts = gather(site.Parent, CFrame.new(at), build)
		for key, value in shared do
			extra[key] = value
		end
		extra.Offset = offset * s
		group(site.Parent, CFrame.new(at), parts, motion, extra)
	end
	local calf = s < 0.9 -- too small to see its legs swing: it waddles
	piece("Walk", Vector3.zero, {}, function(inner)
		if calf then
			for index = 0, 3 do
				block(inner, 3.4 * s, 6.2 * s, 3.6 * s, (if index % 2 == 0 then -2.9 else 2.9) * s, 0.1, (if index < 2 then -4.4 else 4.4) * s, HIDE_LOW)
			end
		end
		big(inner, 9.6 * s, 8.6 * s, 13.4 * s, 0, 5.6 * s, 0, HIDE)
		block(inner, 7.6 * s, 1.6 * s, 10.4 * s, 0, 13.8 * s, 0.4 * s, HIDE_TOP)
		big(inner, 7 * s, 7.4 * s, 6 * s, 0, 8.6 * s, -8.6 * s, HIDE)
		block(inner, 5 * s, 1.4 * s, 4.4 * s, 0, 15.8 * s, -8.4 * s, HIDE_TOP)
		block(inner, 1 * s, 6 * s, 1 * s, 0, 5.4 * s, 7.4 * s, HIDE_LOW)
		for _, way in { -1, 1 } do
			block(inner, 6 * s, 7.2 * s, 1.2 * s, way * 5.8 * s, 7.6 * s, -7 * s, HIDE_LOW, CFrame.Angles(0, way * -0.5, way * 0.1))
			block(inner, 0.6 * s, 1.3 * s, 1.2 * s, way * 3.5 * s, 12.4 * s, -10.4 * s, DARK, nil, SMOOTH)
			beam(inner, Vector3.new(way * 2.4, 9, -11) * s, Vector3.new(way * 3, 6.6, -15.4) * s, 1.1 * s, BONE)
		end
	end)
	for index = 0, if calf then -1 else 3 do
		local x, z = if index % 2 == 0 then -2.9 else 2.9, if index < 2 then -4.4 else 4.4
		piece("Leg", Vector3.new(x, 6.4, z), { Beat = if index == 0 or index == 3 then 0 else math.pi }, function(inner)
			block(inner, 3.4 * s, 6.4 * s, 3.6 * s, 0, -6.3 * s, 0, HIDE_LOW)
		end)
	end
	piece("Trunk", Vector3.new(0, 11, -11.4), {}, function(inner)
		block(inner, 3 * s, 4.6 * s, 2.8 * s, 0, -4 * s, -0.8 * s, HIDE)
		block(inner, 2.5 * s, 4 * s, 2.3 * s, 0, -7.4 * s, -1 * s, HIDE_TOP)
		block(inner, 2 * s, 2 * s, 3.6 * s, 0, -8.8 * s, -2 * s, HIDE)
	end)
end

-- Stands still; the long neck bends down and comes up again.
local function giraffe(site: Site, s: number, seed: number)
	for index = 0, 3 do
		local x, z = if index % 2 == 0 then -2.2 else 2.2, if index < 2 then -3.6 else 3.8
		block(site, 1.7 * s, 11 * s, 1.8 * s, x * s, -0.2, z * s, COAT_LOW)
	end
	big(site, 6 * s, 6 * s, 11 * s, 0, 10.4 * s, 0, COAT)
	block(site, 6.4 * s, 3 * s, 3 * s, 0, 12.4 * s, 2.8 * s, PATCH)
	block(site, 6.4 * s, 2.6 * s, 2.6 * s, 0, 11 * s, -1.6 * s, PATCH)
	block(site, 1 * s, 6 * s, 0.9 * s, 0, 9 * s, 5.9 * s, PATCH)
	local at = site.At * CFrame.new(0, 14 * s, -4 * s)
	local _, parts = gather(site.Parent, at, function(inner)
		big(inner, 3.6 * s, 17 * s, 3.6 * s, 0, -1 * s, 0, COAT)
		block(inner, 4 * s, 2.6 * s, 4 * s, 0, 3.4 * s, 0, PATCH)
		block(inner, 4 * s, 2.4 * s, 4 * s, 0, 9 * s, 0, PATCH)
		block(inner, 1 * s, 14 * s, 1.4 * s, 0, 1 * s, 2.2 * s, PATCH)
		block(inner, 4.2 * s, 4 * s, 5 * s, 0, 15.4 * s, -0.8 * s, COAT)
		block(inner, 3.2 * s, 2.6 * s, 3.4 * s, 0, 15.4 * s, -4.6 * s, COAT_LOW)
		block(inner, 7.4 * s, 1.4 * s, 1 * s, 0, 17.6 * s, 0.8 * s, COAT_LOW)
		block(inner, 4.6 * s, 1.1 * s, 1.1 * s, 0, 17 * s, -2 * s, DARK, nil, SMOOTH)
		for _, way in { -1, 1 } do
			block(inner, 0.8 * s, 2.6 * s, 0.8 * s, way * 1.1 * s, 19.2 * s, 0.2 * s, PATCH)
		end
	end)
	group(site.Parent, at, parts, "Nod", { Seed = seed })
end

-- Pops up out of its hole and looks around.
local function meerkat(site: Site, seed: number)
	block(site, 5, 0.9, 5, 0, 0, 0, CLAY_LOW)
	block(site, 3.2, 0.3, 3.2, 0, 0.8, 0, DARK, nil, SMOOTH)
	local _, parts = gather(site.Parent, site.At, function(inner)
		block(inner, 1.9, 4.6, 1.7, 0, 0.4, 0, THATCH)
		block(inner, 1.2, 2.6, 0.4, 0, 1.4, -0.9, BONE)
		block(inner, 2.4, 1.9, 2.2, 0, 4.9, -0.2, THATCH_TOP)
		block(inner, 2.6, 0.7, 0.8, 0, 5.7, -1, DARK, nil, SMOOTH)
	end)
	group(site.Parent, site.At, parts, "Pop", { Seed = seed })
end

local function flag(site: Site, x: number, y: number, z: number, h: number, a: Color3, b: Color3)
	block(site, 1, h, 1, x, y, z, WHITE)
	block(site, 1.8, 1.6, 1.8, x, y + h, z, YELLOW)
	for index = 1, 3 do
		local strip = block(site, 3.6, 6.4 - index * 0.7, 0.6, x + index * 3.4 - 1.2, y + h - 6.8 + index * 0.35, z, if index % 2 == 0 then a else b)
		move(strip, "Wave", { Index = index })
	end
end

local function campfire(site: Site, x: number, z: number)
	for index = 0, 2 do
		block(site, 6, 1.2, 1.3, x, index * 0.3, z, WOOD_LOW, CFrame.Angles(0, index * 1.05, 0))
	end
	move(block(site, 2.6, 3.4, 2.6, x, 1, z, ORANGE, nil, NEON), "Flicker", { Seed = x })
	move(block(site, 1.5, 5, 1.5, x, 1, z, YELLOW, nil, NEON), "Flicker", { Seed = x + 2 })
end

-- BALLOONS --------------------------------------------------------------------
-- Height of each ring as a share of the envelope, and its width.
local RINGS = {
	{ H = 0.1, W = 0.32 }, { H = 0.12, W = 0.58 }, { H = 0.15, W = 0.82 },
	{ H = 0.25, W = 1 }, { H = 0.15, W = 0.9 }, { H = 0.12, W = 0.68 }, { H = 0.07, W = 0.42 },
}
local ROPE_ROOM = 14 -- from the basket's floor to the envelope, for one 40 tall

local function buildBalloons(zone: Instance)
	for number, b in BALLOONS do
		local model = persistent(zone, `Balloon{number}`)
		local s = b.Tall / 40
		local at = CFrame.new(b.X, b.Y, b.Z)
		local site: Site = { Parent = model, At = at }
		-- Basket with a rim, ropes and a burner
		big(site, 8 * s, 5.4 * s, 8 * s, 0, 0, 0, PLANK)
		block(site, 8.5 * s, 1.2 * s, 8.5 * s, 0, 1.6 * s, 0, WOOD)
		block(site, 9 * s, 1.2 * s, 9 * s, 0, 5.2 * s, 0, b.C)
		local far = math.abs(b.Z) > 150 -- too far away to see the small things
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				beam(site, Vector3.new(x * 3.8, 5.4, z * 3.8) * s, Vector3.new(x * 3.2, ROPE_ROOM + 1, z * 3.2) * s, 0.6 * s, BONE)
			end
			if not far then
				block(site, 1.8 * s, 2.6 * s, 2.2 * s, x * 4.9 * s, 2.6 * s, 0, b.A)
			end
		end
		block(site, 3 * s, 2 * s, 3 * s, 0, 9 * s, 0, IRON)
		-- Envelope: crossed blocks in rings, so the colours run up in stripes
		local y = ROPE_ROOM * s
		local wide = b.Tall * 0.84
		for ring, part in RINGS do
			local h, w = part.H * b.Tall, part.W * wide
			-- The narrow ends make do with one cross
			local count = if ring == 1 or ring == #RINGS then 2 else 4
			for index = 0, count - 1 do
				local other = false
				if b.Pattern == "Stripe" then
					other = index % 2 == 1
				elseif b.Pattern == "Check" then
					other = (index + ring) % 2 == 1
				elseif b.Pattern == "Spiral" then
					other = (index + ring) % 4 < 2
				else
					other = ring % 2 == 1
				end
				local color = if ring == 1 then b.C elseif other then b.B else b.A
				local p = block(site, w, h + 0.6 - index * 0.3, if count == 2 then w * 0.8 else w * 0.414, 0, y - 0.3 + index * 0.15, 0, color, CFrame.Angles(0, index * math.pi / 4, 0))
				p.CastShadow = ring == 4 and index % 2 == 0
			end
			y += h
		end
		block(site, wide * 0.2, 0.05 * b.Tall, wide * 0.2, 0, y - 0.1, 0, b.C)

		local data: { [string]: any } = {
			Centre = at.Position, Rx = b.Rx, Rz = b.Rz, Period = b.Period, Seed = b.Seed, Lift = b.Lift or 0, Scale = s, Always = true,
		}
		local flame = block(site, 1.9 * s, 4 * s, 1.9 * s, 0, 9.4 * s, 0, rgb(255, 170, 50), nil, NEON)
		if far then
			group(model, at, getParts(model), "Balloon", data)
		else
			-- The flame leaps by itself, so it stays out of the group
			local parts = getParts(model)
			table.remove(parts, table.find(parts, flame))
			group(model, at, parts, "Balloon", data)
			data.Offset = Vector3.new(0, 11.4 * s, 0)
			move(flame, "Flame", data)
		end
	end
end

-- GATEWAY ---------------------------------------------------------------------
-- An old elephant carved out of the wall on each side; the tusks almost meet
-- high over the lane.
local TUSK = {
	Vector3.new(11, 41, -8), Vector3.new(17, 52, -8), Vector3.new(21, 68, -7), Vector3.new(20, 88, -4.5),
	Vector3.new(15, 105, -9), Vector3.new(9, 115, -23), Vector3.new(4, 121, -38),
}
local function buildGate(zone: Instance, side: number)
	local model = persistent(zone, "Gate")
	local site: Site = { Parent = model, At = CFrame.lookAlong(Vector3.new(538, LANE_Y, side * WALL_Z), Vector3.new(0, 0, -side)) }
	-- Head, brow and crown
	big(site, 32, 34, 30, 0, 32, 8, STONE)
	big(site, 25, 12, 25, 0, 62, 11, STONE_TOP)
	big(site, 17, 7, 17, 0, 73.6, 13, STONE)
	block(site, 27, 5, 4, 0, 57, -8.4, STONE_TOP)
	-- Painted bands of the people who live here
	block(site, 25.6, 2.6, 25.8, 0, 65, 11, TEAL)
	block(site, 25.8, 1.6, 26, 0, 69, 11, YELLOW)
	block(site, 8, 8, 1, 0, 62.5, -2.2, RED, CFrame.Angles(0, 0, math.pi / 4))
	-- The trunk hangs down the wall to the lane
	big(site, 13, 17, 9, 0, 33, -7, STONE)
	big(site, 11.6, 14, 8, 0, 19.4, -5.6, STONE_LOW)
	big(site, 10.4, 12, 7.6, 0, 8, -6, STONE)
	big(site, 9.6, 9, 8.6, 0, -0.6, -7.4, STONE_LOW)
	for _, y in { 14, 25, 39 } do
		block(site, 13.8, 1.6, 9.6, 0, y, -6.4, if y == 25 then YELLOW else TEAL)
	end
	for _, way in { -1, 1 } do
		-- Ears spread along the wall
		big(site, 20, 34, 5, way * 24, 30, 4, STONE_LOW, CFrame.Angles(0, way * 0.3, way * 0.1))
		block(site, 14, 25, 5, way * 23.4, 35, 2.4, STONE_TOP, CFrame.Angles(0, way * 0.3, way * 0.1))
		block(site, 5, 3.4, 1.4, way * 10.6, 53, -7.4, DARK, nil, SMOOTH)
		block(site, 1.8, 1.8, 1, way * 10, 54, -8, GLOW, nil, NEON)
		block(site, 9, 10, 8, way * 11, 34, -7, STONE_LOW)
		for index = 1, #TUSK - 1 do
			local from, to = TUSK[index], TUSK[index + 1]
			local reach = (to - from).Unit * 1.4
			local flip = Vector3.new(way, 1, 1)
			beam(site, (from - reach) * flip, (to + reach) * flip, 7.6 - index * 0.85, if index == 1 or index == 4 then YELLOW elseif index % 2 == 0 then BONE else BONE_LOW).CastShadow = true
		end
	end
end

-- LEFT: THE WILD --------------------------------------------------------------
local function baobab(site: Site, s: number): Site
	drum(site, 22 * s, 9 * s, 0, -0.6, 0, BARK_LOW, BARK)
	drum(site, 18.5 * s, 17 * s, 0, 8 * s, 0, BARK, BARK_TOP)
	big(site, 19 * s, 9 * s, 17 * s, 0, 24.6 * s, 0, BARK_LOW, CFrame.Angles(0, 0.2, 0))
	big(site, 18 * s, 8.6 * s, 18 * s, 0, 24.8 * s, 0, BARK, CFrame.Angles(0, 0.98, 0))
	for index = 0, 5 do
		local angle = index * math.pi / 3 + 0.3
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local h = (44 + index % 2 * 7 + index % 3 * 3) * s
		local tip = out * (17 + index % 3 * 3) * s + Vector3.new(0, h, 0)
		beam(site, out * 5 * s + Vector3.new(0, 30, 0) * s, tip, (4.6 - index % 2 * 0.8) * s, BARK).CastShadow = true
		big(site, (15 + index % 2 * 3) * s, 4 * s, (13 + index % 3 * 2) * s, tip.X, h - 1.5 * s, tip.Z, LEAF_LOW, CFrame.Angles(0, angle, 0))
		block(site, (11 + index % 2 * 3) * s, 3 * s, 10 * s, tip.X, h + 2.4 * s, tip.Z, if index % 2 == 0 then LEAF else LEAF_TOP, CFrame.Angles(0, angle + 0.2, 0))
	end
	beam(site, Vector3.new(0, 30, 0) * s, Vector3.new(1, 54, 0) * s, 5 * s, BARK_LOW)
	big(site, 17 * s, 4 * s, 16 * s, 1 * s, 54 * s, 0, LEAF)
	block(site, 11 * s, 3 * s, 10 * s, 0, 57.8 * s, 0, LEAF_TOP)
	return site
end

local function buildWateringHole(zone: Instance)
	local model = persistent(zone, "WateringHole")
	local site: Site = { Parent = model, At = CFrame.lookAlong(Vector3.new(742, LANE_Y, LEFT * WALL_Z), Vector3.zAxis) }
	-- Pond on the low ground, a small fall behind it and a long one to the lane.
	-- Heights from the lane: low ground 18, the ground behind it 29.
	block(site, 72, 0.6, 19, 0, 17.8, 14, WATER_LOW, nil, SMOOTH)
	block(site, 58, 0.5, 12, 2, 18.2, 14.4, WATER, nil, SMOOTH)
	block(site, 15, 11.4, 1.8, 0, 18, 23.4, WATER, nil, SMOOTH)
	block(site, 3, 11.8, 1.6, -4, 18, 22.8, WATER_TOP, nil, SMOOTH)
	block(site, 15, 0.7, 40, 0, 28.7, 44, WATER, nil, SMOOTH)
	block(site, 15, 0.6, 9, 0, 18.1, 1.4, WATER, nil, SMOOTH)
	block(site, 15, 18.6, 1.8, 0, 0, -3.4, WATER, nil, SMOOTH)
	block(site, 3.4, 19, 1.5, -4.2, 0, -4, WATER_TOP, nil, SMOOTH)
	block(site, 2.6, 19, 1.5, 3.8, 0, -4, WATER_LOW, nil, SMOOTH)
	block(site, 26, 0.7, 8.4, 0, 0, -8, WATER, nil, SMOOTH)
	for _, way in { -1, 1 } do
		big(site, 6, 15, 7, way * 11, 0, -3, STONE_LOW)
		block(site, 5.4, 8, 6, way * 10.6, 14.6, -1.8, STONE, CFrame.Angles(0, way * 0.2, 0))
		block(site, 4.6, 3.4, 8, way * 14.6, 0, -7.4, STONE)
		big(site, 7, 13, 6, way * 11, 18, 24, STONE_LOW)
		block(site, 5, 8, 5, way * 16, 18, 22, STONE, CFrame.Angles(0, way * 0.3, 0))
		block(site, 6, 3, 5, way * 37, 17.6, 9, STONE)
		block(site, 5, 4, 6, way * 38, 17.6, 18, STONE_LOW, CFrame.Angles(0, way * 0.4, 0))
	end
	for index = 0, 4 do
		move(block(site, 3.6, 1.8, 1, (index % 3 - 1) * 4.6, 16.6, -4.6, WHITE, nil, SMOOTH), "Fall", { Seed = index * 0.4 % 1, Drop = 17 })
	end
	block(site, 13, 1.5, 2.6, 0, 0.1, -6, WHITE, nil, SMOOTH)
	-- A hippo dozes in the water
	for _, spot in { { X = -22, Z = 13 }, { X = 24, Z = 16 } } do
		local at = site.At * CFrame.new(spot.X, 18.4, spot.Z) * CFrame.Angles(0, spot.X * 0.02, 0)
		local _, parts = gather(model, at, function(inner)
			block(inner, 8, 3.4, 11, 0, -0.8, 3, HIDE_LOW)
			block(inner, 6.4, 3.6, 7, 0, -0.6, -5.4, HIDE)
			block(inner, 7, 2.2, 3.4, 0, -0.6, -8.6, HIDE_TOP)
			block(inner, 5.6, 1.4, 1.4, 0, 2.7, -3.4, HIDE_LOW)
		end)
		group(model, at, parts, "Bob", { Seed = spot.X })
	end
end

local function buildBones(zone: Instance)
	local model = persistent(zone, "GiantBones")
	-- The spine runs beside the lane; the ribs stand over it like a hall.
	local site = land(model, LEFT, 870, 128)
	for index = 0, 5 do
		local x, size = -38 + index * 14.5, 1 - math.abs(index - 2.2) * 0.1
		block(site, 9, 6.4 * size, 7, x, 45 * size, 5, if index % 2 == 0 then BONE else BONE_LOW)
		block(site, 3.4, 5, 3, x, 45 * size + 6 * size, 5, BONE)
		if index < 5 then
			for _, way in { -1, 1 } do
				local rib = { Vector3.new(x, 47, 5 + way * 2), Vector3.new(x + 1, 42, 5 + way * 15), Vector3.new(x + 1.5, 24, 5 + way * 21), Vector3.new(x + 0.5, -1, 5 + way * 15) }
				for piece = 1, 3 do
					local from, to = rib[piece], rib[piece + 1]
					beam(site, Vector3.new(from.X, from.Y * size, from.Z), Vector3.new(to.X, to.Y * size, to.Z), 5 - piece * 0.6, if piece == 2 then BONE_LOW else BONE).CastShadow = way == -1
				end
			end
		end
	end
	-- The skull rests on its jaw and looks at those who come down the lane.
	local skull: Site = { Parent = model, At = site.At * CFrame.new(49, 0, -5) * CFrame.Angles(0, -0.75, 0) }
	big(skull, 24, 15, 20, 0, 10, 0, BONE)
	big(skull, 16, 11, 14, 0, 6, -14, BONE)
	block(skull, 18, 5, 16, 0, -0.5, -10, BONE_LOW)
	block(skull, 19, 4, 14, 0, 24.6, 1, BONE_LOW)
	block(skull, 6, 4, 1, 0, 12, -21, DARK, nil, SMOOTH)
	for _, way in { -1, 1 } do
		block(skull, 6.4, 6.4, 2, way * 7, 14, -9.6, DARK, nil, SMOOTH)
		block(skull, 9, 2.6, 5, way * 7, 20.6, -9, BONE_LOW, CFrame.Angles(0, 0, way * 0.2))
		beam(skull, Vector3.new(way * 10, 22, 0), Vector3.new(way * 22, 26, -4), 5, BONE_LOW)
		beam(skull, Vector3.new(way * 21, 25, -4), Vector3.new(way * 25, 40, -12), 3.6, BONE)
		for tooth = 0, 2 do
			block(skull, 2.2, 3.4, 2.2, way * 5.6, 3.6, -19.6 + tooth * 5, WHITE)
		end
	end
end

-- A lion as big as a hill, sitting and watching the lane.
local function buildLion(zone: Instance)
	local model = persistent(zone, "LionRock")
	local site = land(model, LEFT, 996, 134, -16)
	-- Ledge it sits on
	big(site, 66, 8, 52, 0, -1, 4, ROCK_LOW)
	block(site, 60, 4, 47, 0, 6.6, 4, ROCK_PALE)
	-- Haunches, body and chest
	big(site, 44, 21, 24, 0, 10.4, 13, ROCK)
	big(site, 31, 31, 24, 0, 10.4, 8, ROCK_HOT)
	big(site, 25, 25, 12, 0, 13, -5, ROCK_PALE)
	for _, way in { -1, 1 } do
		big(site, 10, 27, 12, way * 11, 10.4, -9, ROCK_HOT)
		block(site, 12, 5.4, 9, way * 11, 10.5, -16.6, ROCK_PALE)
		block(site, 13, 6, 19, way * 21, 10.3, -1, ROCK_HOT)
		for toe = -1, 1 do
			block(site, 0.9, 2.6, 0.8, way * 11 + toe * 3, 10.6, -21.3, ROCK_DEEP)
		end
	end
	-- Mane: a ring of dark slabs behind the face, a deeper one behind that
	for index = 0, 7 do
		local angle = index * math.pi / 4
		local turn = CFrame.Angles(0, 0, angle)
		big(site, 17, 14, 13, -math.sin(angle) * 17.5, 48 + math.cos(angle) * 17, 2 + index % 2 * 0.8, if index % 2 == 0 then ROCK_DEEP else ROCK_LOW, turn)
	end
	big(site, 37, 37, 15, 0, 36.5, 7, ROCK_DEEP)
	-- Face
	big(site, 27, 25, 18, 0, 43, -5, ROCK_HOT)
	block(site, 23, 6, 4, 0, 61, -13.4, ROCK_PALE)
	block(site, 17, 11, 8, 0, 42.6, -16.4, ROCK_PALE)
	block(site, 8, 13, 5, 0, 50, -14.6, ROCK)
	block(site, 9.6, 5, 3, 0, 51, -19.8, ROCK_DEEP)
	block(site, 1.6, 5, 0.8, 0, 46, -20.6, ROCK_DEEP)
	block(site, 11, 1.4, 0.8, 0, 45, -20.7, ROCK_DEEP)
	for _, way in { -1, 1 } do
		block(site, 6, 4.6, 1.2, way * 8.4, 55.4, -14.5, DARK, nil, SMOOTH)
		block(site, 2.8, 3.2, 1, way * 7.8, 56, -15.1, GLOW, nil, NEON)
		big(site, 9, 9, 7, way * 13, 66, -3, ROCK_HOT, CFrame.Angles(0, 0, way * -0.3))
		block(site, 5, 5.4, 1, way * 13, 67.4, -6.8, ROCK_DEEP, CFrame.Angles(0, 0, way * -0.3))
	end
	-- Tail curls round to the front
	beam(site, Vector3.new(26, 14, 20), Vector3.new(35, 13.6, 4), 5, ROCK)
	beam(site, Vector3.new(35, 13.4, 5), Vector3.new(30, 13.2, -11), 4.6, ROCK_HOT)
	block(site, 9, 7, 9, 28, 10.4, -15, ROCK_DEEP, CFrame.Angles(0, 0.4, 0))
end

local function hoodoo(site: Site, s: number)
	local y = -0.6
	for index, part in { { W = 11, H = 9, C = ROCK_LOW }, { W = 8.4, H = 10, C = ROCK_PALE }, { W = 9.6, H = 6, C = ROCK_HOT }, { W = 6.6, H = 10, C = ROCK }, { W = 13, H = 5, C = ROCK_DEEP } } do
		big(site, part.W * s, part.H * s, part.W * 0.9 * s, index % 2 * 0.6 * s, y, 0, part.C, CFrame.Angles(0, index * 0.35, 0))
		y += part.H * s - 0.2
	end
	block(site, 10 * s, 1.4, 9 * s, 0.6 * s, y - 0.1, 0, GOLD, CFrame.Angles(0, 1.75, 0))
end

-- A rope bridge over the narrow part of the canyon, hoodoos on both rims.
local function buildCanyon(zone: Instance)
	local model = persistent(zone, "Canyon")
	local z = LEFT * 84
	local site: Site = { Parent = model, At = CFrame.new(1112.5, 0, z) }
	for index = -4, 4 do
		local sag = 49.6 + math.abs(index) ^ 1.6 * 0.42 + (index + 4) * 1.2
		block(site, 2.7, 1.1, 8, index * 3.2, sag, 0, if index % 2 == 0 then PLANK else WOOD, CFrame.Angles(0, 0, index * 0.06 + 0.3))
	end
	for _, side in { -1, 1 } do
		beam(site, Vector3.new(-14, 56, side * 4), Vector3.new(0, 57, side * 4), 0.8, BONE)
		beam(site, Vector3.new(0, 57, side * 4), Vector3.new(14, 67, side * 4), 0.8, BONE)
		block(site, 2, 10, 2, -14.4, 48, side * 4, WOOD_LOW)
		block(site, 2, 10, 2, 14.4, 58, side * 4, WOOD_LOW)
	end
	hoodoo(land(model, LEFT, 1074, 100, 10), 1.05)
	hoodoo(land(model, LEFT, 1187, 88, -20), 1.1)
	hoodoo(land(model, LEFT, 1212, 101, 20), 0.8)
	-- A dry river of pale sand runs out of the canyon
	local floor = land(model, LEFT, 1112.5, 110)
	block(floor, 15, 0.8, 68, 0, -0.5, 0, ROCK_PALE)
	block(floor, 8, 0.6, 66, 1, 0.1, 0, THATCH_TOP)
end

-- RIGHT: PEOPLE ---------------------------------------------------------------
local function tent(site: Site, x: number, z: number, yaw: number, s: number, color: Color3, trim: Color3)
	local at: Site = { Parent = site.Parent, At = site.At * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0) }
	block(at, 24 * s, 1, 27 * s, 0, 0, 0, PLANK)
	tentRoof(at, 0, 1, 0, 12 * s, 17 * s, 25 * s, 1.3, color)
	-- Filled ends, in steps under the slope, with a dark door
	for index = 0, 3 do
		block(at, (20 - index * 5.2) * s, 4 * s, 22 * s, 0, 1 + index * 3.9 * s, 0, trim)
	end
	block(at, 6.4 * s, 9 * s, 0.6, 0, 1, -11.2 * s, DARK, nil, SMOOTH)
	block(at, 2.4 * s, 9.6 * s, 0.8, -3.6 * s, 1, -11.6 * s, color, CFrame.Angles(0, 0, -0.16))
	block(at, 2.4 * s, 9.6 * s, 0.8, 3.6 * s, 1, -11.6 * s, color, CFrame.Angles(0, 0, 0.16))
	block(at, 1.3, 1.3, 30 * s, 0, 17.6 * s, 0, WOOD_LOW)
end

local function jeep(site: Site)
	for _, x in { -1, 1 } do
		for _, z in { -7, 7 } do
			block(site, 2.6, 5.6, 3.6, x * 5.4, 0, z, IRON)
			block(site, 2.5, 3.6, 5.6, x * 5.4, 1, z, IRON)
			block(site, 2.9, 2, 2, x * 5.4, 1.8, z, WHITE)
		end
		block(site, 1, 1.6, 21, x * 5.5, 5.2, 0, ORANGE)
		block(site, 2.2, 2.2, 0.8, x * 3.6, 6, -11.3, GLOW, nil, NEON)
	end
	big(site, 10, 4.6, 21, 0, 2.6, 0, GREEN)
	block(site, 9.4, 2.6, 7.6, 0, 7, -6.6, rgb(64, 160, 72))
	block(site, 11, 1.8, 1.6, 0, 2.8, -11.4, WHITE)
	block(site, 9.6, 4.4, 1, 0, 9, -2.2, WATER_TOP, CFrame.Angles(-0.2, 0, 0))
	block(site, 9.6, 3, 7.6, 0, 7, 6.4, rgb(64, 160, 72))
	block(site, 7.6, 3.4, 2, 0, 7, 1.8, WOOD)
	for _, x in { -1, 1 } do
		block(site, 0.9, 7, 0.9, x * 4.4, 9.4, 9.4, IRON)
		block(site, 0.9, 7.4, 0.9, x * 4.4, 9, -1.2, IRON)
	end
	big(site, 11, 1.2, 13, 0, 16.2, 4, THATCH_TOP)
	block(site, 8, 2.8, 5, 0, 17.3, 5, WOOD, CFrame.Angles(0, 0.1, 0))
end

local function lookout(site: Site)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			beam(site, Vector3.new(x * 8, -1, z * 8), Vector3.new(x * 5.6, 30, z * 5.6), 2, WOOD)
		end
		beam(site, Vector3.new(x * 7.6, 4, -7.8), Vector3.new(x * -6, 24, -6.4), 1.2, WOOD_LOW)
	end
	big(site, 17, 1.6, 17, 0, 28, 0, PLANK)
	block(site, 17.6, 1.2, 17.6, 0, 32.6, 0, WOOD)
	block(site, 13, 8, 13, 0, 29.4, 0, THATCH_LOW)
	big(site, 21, 2.6, 21, 0, 38, 0, THATCH_LOW)
	big(site, 15, 3, 15, 0, 40.4, 0, THATCH)
	block(site, 8, 3.2, 8, 0, 43.2, 0, THATCH_TOP)
	for rung = 0, 6 do
		block(site, 4, 1.1, 0.9, 0, 2 + rung * 3.9, -8.6 + rung * 0.31, PLANK)
	end
end

local function buildCamp(zone: Instance, chunkAt: Chunks)
	local model = persistent(zone, "Camp")
	tent(land(chunkAt(592), RIGHT, 592, 112), 0, 0, 24, 1, rgb(246, 226, 176), rgb(214, 180, 122))
	tent(land(model, RIGHT, 626, 122), 0, 0, 0, 1.15, rgb(120, 178, 92), rgb(84, 136, 72))
	tent(land(model, RIGHT, 660, 112), 0, 0, -22, 0.9, rgb(246, 226, 176), rgb(214, 180, 122))
	jeep(land(model, RIGHT, 643, 90.5, 62))
	local yard = land(chunkAt(608), RIGHT, 608, 93)
	campfire(yard, 0, 0)
	for _, x in { -6, 6 } do
		block(yard, 5, 2, 2.2, x, 0, 1.6, WOOD, CFrame.Angles(0, x * 0.1, 0))
	end
	lookout(land(model, RIGHT, 686, 118, -20))
end

local function hut(site: Site, s: number, band: Color3)
	drum(site, 20 * s, 11 * s, 0, -0.5, 0, CLAY)
	drum(site, 20.6 * s, 2.4 * s, 0, 6.6 * s, 0, band, WHITE)
	block(site, 7 * s, 9 * s, 1.4, 0, -0.2, -10 * s, DARK, nil, SMOOTH)
	block(site, 8.4 * s, 1.4 * s, 2, 0, 8.6 * s, -10.2 * s, WOOD)
	-- Thatch in steps
	drum(site, 27 * s, 3.6 * s, 0, 10 * s, 0, THATCH_LOW, THATCH)
	drum(site, 20.5 * s, 5 * s, 0, 13.2 * s, 0, THATCH, THATCH_TOP)
	block(site, 13.5 * s, 6 * s, 13.5 * s, 0, 17.8 * s, 0, THATCH_LOW, CFrame.Angles(0, 0.4, 0))
	block(site, 7.4 * s, 6 * s, 7.4 * s, 0, 23.4 * s, 0, THATCH_TOP)
	block(site, 2.8 * s, 4.6 * s, 2.8 * s, 0, 29 * s, 0, band)
end

local function buildVillage(zone: Instance, chunkAt: Chunks)
	local model = persistent(zone, "Village")
	for index, spot in { { X = 720, Z = 105, S = 1.1 }, { X = 751, Z = 122, S = 1.3 }, { X = 780, Z = 110, S = 1.4 }, { X = 828, Z = 106, S = 1.2 } } do
		hut(land(model, RIGHT, spot.X, spot.Z, (index - 2.5) * -9), spot.S, ({ TEAL, RED, BLUE, PINK, ORANGE })[index])
	end
	-- A drum, a fire and a grain store on legs between the huts
	local yard = land(model, RIGHT, 744, 97)
	campfire(yard, 2, 0)
	drum(land(model, RIGHT, 757, 95), 7, 7, 0, 0, 0, WOOD, RED)
	block(land(model, RIGHT, 757, 95), 6, 1, 6, 0, 6.9, 0, BONE)
	local store = land(chunkAt(806), RIGHT, 806, 99)
	for _, x in { -1, 1 } do
		block(store, 1.6, 8, 1.6, x * 4, -0.5, -3, WOOD)
		block(store, 1.6, 8, 1.6, x * 4, -0.5, 3, WOOD)
	end
	block(store, 11, 7, 9.4, 0, 7, 0, CLAY_LOW)
	block(store, 14, 2.4, 12.4, 0, 13.6, 0, THATCH_LOW)
	block(store, 9, 3, 8, 0, 15.8, 0, THATCH_TOP)
	flag(land(chunkAt(802), RIGHT, 802, 91), 0, 0, 0, 24, TEAL, YELLOW)
	flag(land(chunkAt(726), RIGHT, 730, 91), 0, 0, 0, 24, RED, YELLOW)
end

-- Where the green balloon comes down
local function buildField(zone: Instance, chunkAt: Chunks)
	local model = persistent(zone, "BalloonField")
	local site = land(model, RIGHT, 934, 128)
	drum(site, 62, 1.1, 0, -0.45, 0, WHITE)
	drum(site, 50, 1.9, 0, -0.45, 0, RED)
	drum(site, 34, 2.7, 0, -0.45, 0, WHITE)
	for index = 0, 5 do
		local angle = index * math.pi / 3 + 0.5
		local x, z = math.cos(angle) * 36, math.sin(angle) * 36
		block(site, 3.4, 6, 3.4, x, -0.5, z, WOOD, CFrame.Angles(0, angle, 0))
		block(site, 4.2, 1.6, 4.2, x, 5.4, z, YELLOW, CFrame.Angles(0, angle, 0))
	end
	-- A second balloon lies on its side, half filled
	local flat = land(model, RIGHT, 893, 116, 30)
	for index = 0, 4 do
		local w = ({ 9, 18, 24, 21, 12 })[index + 1]
		-- Two crossed blocks make a round ring; it sags a little into the ground
		big(flat, 7.4, w * 0.76, w * 0.76, -14 + index * 7, -1, 0, if index % 2 == 0 then BLUE else WHITE)
		block(flat, 7, w * 0.76, w * 0.76, -14 + index * 7, -1, 0, if index % 2 == 0 then BLUE else WHITE, CFrame.Angles(math.pi / 4, 0, 0))
	end
	block(flat, 8, 8, 8, -26, 0, 0, PLANK, CFrame.Angles(0, 0.2, 0))
	block(flat, 1.6, 9, 9, -30, -0.2, 0.6, RED, CFrame.Angles(0, 0.2, 0))
	-- The crew's hut with a striped awning, and a windsock
	local crew = land(model, RIGHT, 981, 112, -18)
	big(crew, 22, 14, 14, 0, -0.5, 3, rgb(248, 232, 196))
	big(crew, 25, 2.4, 17, 0, 13.4, 3, BLUE)
	block(crew, 20, 2, 12, 0, 15.7, 3, WHITE)
	block(crew, 13, 6, 0.8, 0, 5, -4.2, DARK, nil, SMOOTH)
	block(crew, 15, 1.4, 3, 0, 4, -5, WOOD)
	for index = -2, 2 do
		block(crew, 3.6, 1, 7, index * 3.6, 11.4, -6.6, if index % 2 == 0 then RED else WHITE, CFrame.Angles(-0.35, 0, 0))
	end
	flag(land(chunkAt(962), RIGHT, 962, 92), 0, 0, 0, 26, ORANGE, WHITE)
	-- Bunting along the edge of the field
	for x = 884, 992, 27 do
		local post = land(chunkAt(x), RIGHT, x, 79)
		block(post, 1.4, 8, 1.4, 0, -0.4, 0, WHITE)
		if x < 990 then
			block(post, 26, 0.5, 0.5, 13.5, 6.4, 0, BONE)
			for index = 0, 3 do
				block(post, 3.4, 3.4, 0.5, 4.5 + index * 6, 4, 0, ({ RED, YELLOW, TEAL, PINK })[index + 1], CFrame.Angles(0, 0, math.pi / 4))
			end
		end
	end
end

local function buildArch(zone: Instance)
	local model = persistent(zone, "RockArch")
	local site = land(model, RIGHT, 1050, 122, 8)
	-- Two uneven legs in the colours of the land, and steps closing over them
	for index, part in { { W = 30, H = 12, C = ROCK_LOW }, { W = 25, H = 7, C = ROCK_PALE }, { W = 22, H = 15, C = ROCK }, { W = 25, H = 9, C = ROCK_HOT } } do
		local y = ({ -1, 10.8, 17.6, 32.4 })[index]
		big(site, part.W, part.H, 30 - index * 1.6, -32 + index, y, 0, part.C, CFrame.Angles(0, index % 2 * 0.06, 0))
		big(site, part.W * 0.78, part.H, 27 - index * 1.4, 31 - index, y - 0.2, 0, part.C, CFrame.Angles(0, index % 2 * -0.08, 0))
	end
	big(site, 28, 8, 25, -22, 41, 0, ROCK_PALE)
	big(site, 26, 8, 24, 23, 41.2, 0, ROCK_PALE)
	big(site, 82, 9, 26, -1, 48.6, 0, ROCK)
	big(site, 75, 7, 23.4, -2, 57.4, 0, ROCK_LOW)
	big(site, 64, 6, 21, -5, 64.2, 0, ROCK_HOT)
	block(site, 66, 1.8, 23, -5, 69.8, 0, GOLD)
	block(site, 14, 8, 15, 30, 63.6, 1, ROCK_PALE)
	acacia({ Parent = model, At = site.At * CFrame.new(-16, 71, 0) }, 0.95, Random.new(7))
	for _, x in { -38, 24 } do
		big(site, 12, 10, 10, x, -1, -17, ROCK_HOT, CFrame.Angles(0, 0.4, 0.1))
	end
end

local function buildTermites(zone: Instance)
	local model = persistent(zone, "TermiteTowers")
	for index, spot in { { X = 1112, Z = 116, S = 1.3 }, { X = 1130, Z = 128, S = 1.9 }, { X = 1148, Z = 114, S = 1.05 }, { X = 1163, Z = 130, S = 1.6 } } do
		mound(land(model, RIGHT, spot.X, spot.Z), spot.S, Random.new(index))
	end
end

-- A home in an old baobab
local function buildTreeHouse(zone: Instance)
	local model = persistent(zone, "TreeHouse")
	local site = baobab(land(model, RIGHT, 1201, 122), 0.95)
	big(site, 30, 1.8, 15, 0, 25, -14, PLANK)
	block(site, 31, 1.2, 1.2, 0, 29.6, -21, WOOD)
	for _, x in { -14, -5, 5, 14 } do
		block(site, 1.3, 5, 1.3, x, 25.6, -21.1, WOOD)
		beam(site, Vector3.new(x * 0.9, 25, -19), Vector3.new(x * 0.5, 13, -8), 1.6, WOOD_LOW)
	end
	big(site, 15, 11, 10, 2, 26.6, -12, CLAY)
	block(site, 5, 7.6, 0.8, -0.5, 26.7, -17.2, DARK, nil, SMOOTH)
	block(site, 3.4, 3.4, 0.7, 5.8, 30.6, -17.2, GLOW, nil, NEON)
	big(site, 20, 2.6, 15, 2, 37.4, -12.6, THATCH_LOW)
	block(site, 14, 2.8, 11, 2, 39.8, -12.4, THATCH)
	block(site, 7, 2.6, 6, 2, 42.4, -12.4, THATCH_TOP)
	for _, x in { -1, 1 } do
		beam(site, Vector3.new(-10 + x * 2, -1, -26), Vector3.new(-10 + x * 2, 27, -21.6), 1, WOOD_LOW)
	end
	for rung = 0, 5 do
		block(site, 4.4, 1, 0.9, -10, 2 + rung * 4, -25.9 + rung * 0.62, PLANK)
	end
end

-- AGAINST THE WALL ------------------------------------------------------------
-- These sites stand at the foot of the wall and look at the lane. Nothing may
-- come closer to it than z = -12.5; the rock sticks out to z = -2.5.
local function wallSite(parent: Instance, side: number, x: number): Site
	return { Parent = parent, At = CFrame.lookAlong(Vector3.new(x, LANE_Y, side * WALL_Z), Vector3.new(0, 0, -side)) }
end

-- Somebody's den, eyes and all
local function den(site: Site)
	block(site, 15, 12, 0.8, 0, 0, -2.6, DARK, nil, SMOOTH)
	for _, way in { -1, 1 } do
		block(site, 5, 9, 6, way * 8.6, -0.4, -3.4, STONE_LOW, CFrame.Angles(0, way * 0.2, way * 0.08))
		block(site, 5, 6, 5, way * 7.4, 8, -3.2, STONE, CFrame.Angles(0, 0, way * 0.5))
		block(site, 1.5, 1.7, 0.4, way * 1.8, 4.6, -3.3, GLOW, nil, NEON)
	end
	block(site, 16, 4.6, 6.6, 0, 11.6, -3.4, STONE_TOP)
end

-- Old pictures on the rock: four animals out of flat blocks
local function paintings(site: Site, balloons: boolean)
	block(site, 50, 14, 1, 0, 5.4, -2.6, ROCK_PALE)
	block(site, 44, 11, 1, 1, 7, -2.9, THATCH_TOP)
	for index = 0, 3 do
		local x, tone = -16.5 + index * 11, if index % 2 == 0 then ROCK_DEEP else rgb(214, 74, 48)
		local z, tall = -3.6 - index * 0.01, if index == 1 then 5 else 2
		if balloons then
			local size, y = 6.4 - index % 2 * 1.4, 10.4 + index % 2
			block(site, size, size * 0.7, 0.6, x, y, z, tone)
			block(site, size * 0.6, size, 0.6, x, y - size * 0.15, z - 0.14, ({ TEAL, RED, BLUE, ORANGE })[index + 1])
			block(site, 1.8, 1.5, 0.6, x, y - 2.9, z, ROCK_DEEP)
			continue
		end
		block(site, 6, 2.6, 0.6, x, 10.4, z, tone)
		for leg = -1, 1, 2 do
			block(site, 1, 3.4, 0.6, x + leg * 2.2, 7.6, z + 0.12, tone)
		end
		block(site, 1.2, tall, 0.6, x - 2.8, 12.6, z + 0.12, tone, CFrame.Angles(0, 0, 0.2))
		block(site, 2.6, 1.3, 0.6, x - 3.6, 12.2 + tall, z - 0.12, tone)
	end
	block(site, 3, 3, 0.7, 19.5, 13, -3.6, ORANGE, CFrame.Angles(0, 0, math.pi / 4))
end

-- A row of painted shields and spears
local function shields(site: Site)
	for index = -1, 1 do
		local x, a = index * 13, ({ TEAL, RED, BLUE })[index + 2]
		block(site, 7.4, 14, 1, x, 7, -3.9, a)
		block(site, 5, 18, 0.9, x, 5, -3.6, a)
		block(site, 1.8, 18.6, 0.8, x, 4.7, -4.4, WHITE)
		block(site, 7.9, 2, 0.8, x, 13, -4.7, DARK)
	end
end

local function scaffold(site: Site, h: number)
	block(site, 20, 1.5, 8, 0, 13, -5.6, PLANK).CastShadow = true
	for _, x in { -8, 8 } do
		block(site, 1.6, 13.4, 1.6, x, -0.2, -8.4, WOOD)
		beam(site, Vector3.new(x, 5, -2.6), Vector3.new(x, 13, -8.4), 1.2, WOOD_LOW)
		block(site, 1, 4, 1, x, 14.4, -9, WHITE)
	end
	block(site, 17, 1, 0.7, 0, 17.4, -9, WHITE)
	for _, way in { -1, 1 } do
		block(site, 0.9, 14, 0.9, 5 + way * 2, 0, -10.4, WOOD_LOW)
		block(site, 0.9, h - 12, 0.9, -5 + way * 2, 14, -3.4, WOOD_LOW)
	end
	for rung = 0, 4 do
		block(site, 3.6, 0.8, 0.7, 5, 1.6 + rung * 2.7, -10.6, PLANK)
		block(site, 3.6, 0.8, 0.7, -5, 15.6 + rung * 2.4, -3.6, PLANK)
	end
	crate(site, 4, 0.6, 14.4, -5.4, 0.2)
	block(site, 1.8, 2.2, 1.8, 8, 18.4, -9, GLOW, nil, NEON)
end

-- Long woven cloths over the edge of the wall
local function banners(site: Site)
	for index = -2, 2 do
		local x, long = index * 9.4, if index % 2 == 0 then 24 else 18
		local a, b = ({ RED, TEAL, ORANGE, BLUE, PINK })[index + 3], if index % 2 == 0 then YELLOW else WHITE
		block(site, 7, long, 0.8, x, 33.2 - long, -3.8, a)
		block(site, 7.1, 2.6, 0.8, x, 36 - long, -4, b)
		block(site, 4, 4, 0.7, x, 27.4 - long * 0.3, -4, b, CFrame.Angles(0, 0, math.pi / 4))
		block(site, 8.4, 1.4, 1.8, x, 32.6, -3.8, WOOD)
	end
end

-- Broad stone steps up the wall to the village
local function stairs(site: Site, h: number)
	for index = 0, 8 do
		local x, y = -26 + index * 6, (index + 1) * h / 9
		block(site, 6, y - 1.4, 8.4 - index * 0.2, x, 0, -6 + index * 0.1, if index % 2 == 0 then ROCK else ROCK_HOT).CastShadow = true
		block(site, 6.5, 1.5, 9, x, y - 1.5, -6, if index % 2 == 0 then ROCK_PALE else THATCH_TOP)
	end
end

local function tumbleweed(parent: Instance, side: number, x: number, z: number, y: number, radius: number, reach: number, seed: number)
	local at = CFrame.new(x, y + radius, side * z)
	local _, parts = gather(parent, at, function(inner)
		for index = 0, 2 do
			local size = radius * 1.42
			block(inner, size, size, size, 0, -size / 2, 0, if index == 1 then THATCH_LOW else BARK, CFrame.Angles(index * 0.9, index * 0.7, index * 0.8))
		end
	end)
	group(parent, at, parts, "Tumble", { Radius = radius, Reach = reach, Seed = seed })
end

local function buildWalls(chunkAt: Chunks, rng: Random)
	local function at(side: number, x: number): Site
		return wallSite(chunkAt(x), side, x)
	end
	den(at(LEFT, 606))
	den(at(LEFT, 960))
	paintings(at(LEFT, 850), false)
	den(at(LEFT, 1150))
	scaffold(at(RIGHT, 652), 29)
	banners(at(RIGHT, 796))
	stairs(at(RIGHT, 738), 34)
	scaffold(at(RIGHT, 900), 24)
	paintings(at(RIGHT, 1052), true)
	shields(at(RIGHT, 1200))

	-- Free of deep things: the tumbleweeds roll here
	local rolls: { [number]: { { number } } } = {
		[LEFT] = { { 566, 18 }, { 676, 22 }, { 794, 18 }, { 905, 22 }, { 1058, 24 } },
		[RIGHT] = { { 604, 20 }, { 686, 14 }, { 848, 18 }, { 962, 24 }, { 1112, 22 } },
	}
	for _, side in { LEFT, RIGHT } do
		local rolling: { Zone } = {}
		for index, roll in rolls[side] do
			tumbleweed(chunkAt(roll[1]), side, roll[1], 67, LANE_Y, 3.2, roll[2], index * 1.7 + side)
			table.insert(rolling, { roll[1] - roll[2] - 5, roll[1] + roll[2] + 5 })
		end
		local turn = 0
		for x = X0 + 6, X1 - 6, 11.5 do
			if not isWithin(BUSY[side], x, 3) and not isWithin(rolling, x, 3) then
				local site: Site = { Parent = chunkAt(x), At = wallSite(chunkAt(x), side, x).At * CFrame.new(0, 0, -6.4) }
				local kind = turn % 6
				if kind == 0 or kind == 3 then
					tuft(site, rng:NextNumber(1.1, 1.4), rng)
				elseif kind == 1 then
					cactus(site, rng:NextNumber(0.9, 1.25), rng)
				elseif kind == 4 then
					rocks(site, rng:NextNumber(1, 1.3), rng)
				elseif side == LEFT then
					bones(site, rng:NextNumber(0.9, 1.1), rng)
				elseif kind == 2 then
					fence(site, 1, rng)
				else
					pots(site, 1.1, rng)
				end
				turn += 1
			end
		end
	end
end

-- SCATTER ---------------------------------------------------------------------
local function buildScatter(zone: Instance, chunkAt: Chunks, side: number, rng: Random)
	local skyline = persistent(zone, "Trees")
	local function isFree(x: number, z: number, room: number): boolean
		for _, spot in CLEAR[side] do
			if x > spot[1] - room and x < spot[2] + room and z > spot[3] - room and z < spot[4] + room then
				return false
			end
		end
		-- Not across a step
		local y = heightAt(side, x, z)
		return heightAt(side, x - room, z) == y and heightAt(side, x + room, z) == y and heightAt(side, x, z + room * 0.8) == y and heightAt(side, x, z - room * 0.8) == y
	end
	-- The wall's edge: the small things a player sees best
	local turn = 0
	for x = X0 + 7, X1 - 6, 12 do
		local z = 80 + rng:NextNumber(-0.6, 1.4)
		if isFree(x, z, 2) then
			local site = land(chunkAt(x), side, x, z, rng:NextNumber(-20, 20))
			local kind = turn % 5
			if kind == 0 or kind == 2 then
				tuft(site, rng:NextNumber(1, 1.4), rng)
			elseif kind == 1 then
				rocks(site, rng:NextNumber(0.9, 1.3), rng)
			elseif kind == 3 then
				cactus(site, rng:NextNumber(0.9, 1.2), rng)
			elseif side == LEFT then
				bones(site, 1, rng)
			else
				fence(site, 1.1, rng)
			end
			turn += 1
		end
	end
	-- Acacias behind it, then bigger ones for the skyline
	for x = X0 + 14, X1 - 30, 18 do
		local z = 96 + rng:NextNumber(0, 44)
		if isFree(x, z, 5) then
			acacia(land(chunkAt(x), side, x, z), rng:NextNumber(0.9, 1.35), rng)
		end
	end
	for x = X0 + 42, X1 - 36, 78 do
		local at, z = x + rng:NextNumber(-7, 7), rng:NextNumber(168, 235)
		if isFree(at, z, 8) then
			acacia(land(skyline, side, at, z), rng:NextNumber(1.8, 2.4), rng)
		end
	end
	for x = X0 + 38, X1 - 60, 62 do
		local z = rng:NextNumber(150, 200)
		if isFree(x, z, 6) then
			mound(land(chunkAt(x), side, x, z), rng:NextNumber(0.9, 1.5), rng)
		end
	end
end

local function buildAnimals(zone: Instance, chunkAt: Chunks)
	local herd = persistent(zone, "Herd")
	-- Behind the watering hole, on the bone field, and on the termites' ledge
	elephant(land(chunkAt(776), LEFT, 776, 117), 1.25, 22, 9, 40, 0)
	elephant(land(chunkAt(776), LEFT, 776, 117), 0.75, 22, 9, 40, 0.86)
	elephant(land(herd, LEFT, 844, 90), 1.05, 18, 5, 44, 0.3)
	elephant(land(herd, RIGHT, 1138, 90), 1.15, 25, 5, 46, 0.6)
	elephant(land(herd, RIGHT, 1138, 90), 0.7, 25, 5, 46, 0.46)
	for index, spot in {
		{ Side = LEFT, X = 578, Z = 97, Yaw = -50, S = 1.25 }, { Side = LEFT, X = 698, Z = 112, Yaw = -70, S = 1.4 },
		{ Side = LEFT, X = 714, Z = 122, Yaw = 40, S = 1.15 }, { Side = LEFT, X = 906, Z = 87, Yaw = 75, S = 1.1 },
		{ Side = LEFT, X = 1040, Z = 86, Yaw = -85, S = 1.1 }, { Side = RIGHT, X = 862, Z = 112, Yaw = 40, S = 1.4 },
		{ Side = RIGHT, X = 1012, Z = 86, Yaw = -85, S = 1.25 },
	} do
		giraffe(land(chunkAt(spot.X), spot.Side, spot.X, spot.Z, spot.Yaw), spot.S, index * 2.3)
	end
	for index, spot in { { LEFT, 652, 81 }, { LEFT, 660, 84 }, { LEFT, 1068, 81 }, { RIGHT, 684, 81 }, { RIGHT, 822, 81 }, { RIGHT, 1092, 81 } } do
		meerkat(land(chunkAt(spot[2]), spot[1], spot[2], spot[3]), index * 1.9)
	end
	-- Three flocks circle high up
	local sky = persistent(zone, "Birds")
	for flock, spot in { Vector3.new(548, 122, -95), Vector3.new(715, 120, 118), Vector3.new(966, 124, -100) } do
		for index = 0, 2 do
			local at = CFrame.new(spot)
			local site: Site = { Parent = sky, At = at }
			local data: { [string]: any } = { Centre = spot, Index = index, Seed = flock * 2.1 }
			local body: { BasePart } = {
				block(site, 2.2, 2, 6, 0, -1, 0, WHITE), block(site, 1.8, 1.8, 2, 0, -0.2, -3.6, PINK), block(site, 3, 0.7, 2.4, 0, -0.3, 3.8, IRON),
			}
			group(sky, at, body, "Bird", data)
			for _, way in { -1, 1 } do
				data.Side = way
				move(brick(sky, "Wing", Vector3.new(7.4, 0.7, 3.2), at * CFrame.new(way * 4, 0.5, 0), if index % 2 == 0 then WHITE else PINK), "Wing", data)
			end
		end
	end
end

-- FAR AWAY --------------------------------------------------------------------
-- Layered mesas, paler the farther they are, and one great mountain.
local HAZE = rgb(255, 218, 170)
local function mesa(model: Instance, side: number, x: number, z: number, w: number, d: number, top: number, haze: number, rng: Random)
	local foot, size = LANE_Y - 1, 1
	local tones = { ROCK_LOW, ROCK_HOT, ROCK_PALE }
	for step = 1, 3 do
		local high = ({ 0.62, 0.9, 1 })[step] * top
		local half, deep = w * size / 2, d * size / 2
		-- Never past the ends of the biome
		local low, far = math.max(x - half, X0 + 1), math.min(x + half, X1 - 1)
		box(model, "Mesa", Vector3.new(low, foot, side * z - deep), Vector3.new(far, high, side * z + deep), tones[step]:Lerp(HAZE, haze)).CastShadow = false
		foot = high - 0.5
		size -= if step == 1 then 0.2 else -0.05
		x += rng:NextNumber(-2, 2)
	end
end

local function buildSkyline(zone: Instance, side: number, rng: Random)
	local model = persistent(zone, "Skyline")
	-- Closed at the back: nobody sees under the edge of the land.
	local z0, z1 = zRange(side, OUTER_Z - 8, OUTER_Z + 6)
	box(model, "Ridge", Vector3.new(X0 + 0.4, LANE_Y - 1, z0), Vector3.new(X1 - 0.4, 97, z1), ROCK:Lerp(HAZE, 0.62))
	for index = 0, 6 do
		local x = X0 + 56 + index * 106
		mesa(model, side, x + rng:NextNumber(-8, 8), 288 + index % 2 * 26, rng:NextNumber(84, 118), 50, (if index % 2 == 0 then 104 else 138) + rng:NextNumber(-10, 14), 0.3 + index % 2 * 0.14, rng)
	end
	if side == LEFT then
		-- The great flat-topped mountain
		local at: Site = { Parent = model, At = CFrame.new(880, 0, side * 400) }
		for index, part in { { W = 330, H = 100, C = ROCK_LOW }, { W = 262, H = 46, C = ROCK_HOT }, { W = 214, H = 16, C = ROCK_PALE }, { W = 196, H = 52, C = ROCK }, { W = 206, H = 9, C = ROCK_PALE } } do
			local y = ({ -6, 93, 138, 153, 204 })[index]
			block(at, part.W, part.H, part.W * 0.4, index * 3, y, 0, part.C:Lerp(HAZE, 0.5))
		end
		for index = -3, 3 do
			block(at, 16, 40 + index % 2 * 10, 10, index * 28 + 10, 146, 37, ROCK_LOW:Lerp(HAZE, 0.45))
		end
	end
end

-- parent is YeetMap; scenery holds the chunks BiomeView shows near the camera.
-- Returns the folder it built.
function SavannaBuilder.build(parent: Instance, scenery: Instance): Folder
	local rng = Random.new(Config.Seed + INDEX)
	local zone = Instance.new("Folder")
	zone.Name = `Biome{INDEX}_{GameConfig.Biomes[INDEX].Name}`
	local chunkAt: Chunks = BiomeBuilder.chunkMaker(scenery, INDEX, X0, X1)

	-- What you stand on
	local ground = persistent(zone, "Ground")
	BiomeBuilder.checkerboard(ground, X0, X1, WALL_Z, LANE_Y, style, style.Tile)
	solid(ground, "Floor", Vector3.new(X0, LANE_Y - 4, -WALL_Z - 1), Vector3.new(X1, LANE_Y, WALL_Z + 1))
	BiomeBuilder.buildSeam(ground, Config.getStyle(INDEX - 1), style, X0)

	for _, side in { LEFT, RIGHT } do
		buildLand(zone, side)
		buildEdges(chunkAt, side, rng)
		buildGate(zone, side)
		buildScatter(zone, chunkAt, side, rng)
		buildSkyline(zone, side, rng)
	end
	buildWalls(chunkAt, rng)

	local trees = persistent(zone, "Baobabs")
	baobab(land(chunkAt(609), LEFT, 609, 130, 12), 1.05)
	baobab(land(trees, LEFT, 654, 116, -30), 0.72)
	buildWateringHole(zone)
	buildBones(zone)
	buildLion(zone)
	buildCanyon(zone)

	buildCamp(zone, chunkAt)
	buildVillage(zone, chunkAt)
	buildField(zone, chunkAt)
	buildArch(zone)
	buildTermites(zone)
	buildTreeHouse(zone)

	buildAnimals(zone, chunkAt)
	buildBalloons(zone)
	zone.Parent = parent
	return zone
end

return SavannaBuilder
