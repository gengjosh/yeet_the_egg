--!strict
-- Surroundings: the hub's ground, the launch edge, the lawn behind the pens and
-- everything around them. Map folder: YeetMap.Surroundings. See docs/AGENTS.md.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)
local Bricks = require(script.Parent.BiomeBuilder)

local brick, box, solid, persistent, zRange = Bricks.brick, Bricks.box, Bricks.solid, Bricks.persistent, Bricks.zRange
local gridCells, checkerboard, placeModel, breathe = Bricks.gridCells, Bricks.checkerboard, Bricks.placeModel, Bricks.breathe
local WHITE, NEON = Color3.new(1, 1, 1), Enum.Material.Neon
local EDGE = GameConfig.PlatformEdge
local PLATFORM_Y, LANE_Y = GameConfig.getGroundY(EDGE), GameConfig.getGroundY(EDGE + 1)
local WALL_Z = Config.LaneHalfWidth

-- TERRACES -------------------------------------------------------------------
-- Offset: studs from the edge of the hub or lawn to this step's wall.
-- Length: about how long one straight piece is. Teeth: size of the grass drips.
-- Step 2 ends level with the first canyon terrace (y 29) and starts where that
-- one's end wall stops (|z| 145), so the two hills run into each other.
local TIERS = {
	{ Offset = 0, Top = 13, Length = 52, Teeth = 1 },
	{ Offset = 25, Top = 29.1, Length = 62, Teeth = 1.15 },
	{ Offset = 47, Top = 42, Length = 74, Teeth = 1.35 },
	{ Offset = 70, Top = 58, Length = 90, Teeth = 1.6 },
	{ Offset = 96, Top = 72, Length = 105, Teeth = 1.85 },
}
local MAX_JOG = 5 -- how far a piece may stand in front of or behind its neighbour
local LIP = 3 -- thickness of the grass
local BACK_OUTER = 640 -- the hills behind the lawn end at x = -640
local JOIN_X = Config.Platform.HillStartX + 0.8 -- just inside the canyon's end wall
local LAWN_END = GameConfig.Hub.GiantLawnEndX
local BARRIER_HEIGHT = 50

-- Which way a wall runs: -1 and 1 are the sides (along X), 0 is behind the lawn (along Z).
type Run = number
type Piece = { From: number, To: number, Front: number, Top: number }

-- Corners of a box given along a wall and outward from the hub.
local function corners(run: Run, from: number, to: number, near: number, far: number, bottom: number, top: number): (Vector3, Vector3)
	if run == 0 then
		return Vector3.new(-far, bottom, from), Vector3.new(-near, top, to)
	end
	local z0, z1 = zRange(run, near, far)
	return Vector3.new(from, bottom, z0), Vector3.new(to, top, z1)
end

-- One step of the hills along one wall, in long uneven pieces.
local function buildTier(parent: Instance, style: Config.Style, rng: Random, index: number, run: Run): { Piece }
	local tier, above, below = TIERS[index], TIERS[index + 1], TIERS[index - 1]
	local edge = if run == 0 then -LAWN_END else Config.Platform.HalfWidth
	local outer = if run == 0 then BACK_OUTER else Config.HillOuterZ
	-- Reaches under the next step however far back that one stands
	local far = if above then edge + above.Offset + MAX_JOG + 1 else outer
	local floorY = if below then below.Top else PLATFORM_Y
	local bottom = if below then below.Top - LIP - 1 else LANE_Y
	-- The side walls fill the back corners; the back wall fits between them.
	local cornerX = LAWN_END - tier.Offset
	local first, last = -Config.Platform.HalfWidth - tier.Offset, Config.Platform.HalfWidth + tier.Offset
	if run ~= 0 then
		first, last = if above then LAWN_END - above.Offset - MAX_JOG - 1 else -BACK_OUTER, JOIN_X
	end

	local dirtTones = { style.WallA, style.WallA:Lerp(style.WallB, 0.4) }
	local grassTones = { style.GroundA, style.Hill }
	local pieces: { Piece } = {}
	local from = first
	while from < last do
		local length = tier.Length * rng:NextNumber(0.7, 1.3)
		local to = if run ~= 0 and from == first then cornerX + length / 2 else from + length
		if last - to < tier.Length / 2 then
			to = last
		end
		-- Straight and level at the corners and against the canyon, so they close
		local plain = from == first or to == last
		local jog = if plain then 0 else rng:NextInteger(0, 2) * MAX_JOG / 2
		if index == 1 then
			-- The hub's ground stops at the edge, so the lowest wall only steps inward.
			jog = if run == 0 then 0 else -jog
		end
		local dip = if plain or index < 3 then 0 else rng:NextInteger(0, 1) * 2.5
		-- A hair lower at the back, so overlapping corners don't flicker
		local top = tier.Top - dip - (if run == 0 then 0.1 else 0)
		local front = edge + tier.Offset + jog
		local tone = #pieces % 2 + 1

		local low, high = corners(run, from, to, front, far, bottom, top - LIP)
		solid(parent, "Dirt", low, high, dirtTones[tone]).CastShadow = true
		low, high = corners(run, from, to, front - 1, far, top - LIP, top)
		solid(parent, "Grass", low, high, grassTones[tone]).CastShadow = true

		-- What sticks out of the wall. Nothing on the buried part of a corner.
		local start = if run == 0 then from else math.max(from, cornerX)
		local rise = top - floorY
		local width = (to - start) * rng:NextNumber(0.55, 0.9)
		local at = start + (to - start - width) * rng:NextNumber()
		low, high = corners(run, at, at + width, front - 0.9, front + 0.2, bottom, floorY + rise * rng:NextNumber(0.2, 0.36))
		box(parent, "DirtLow", low, high, style.WallB)

		at = start + rng:NextNumber(0, 6) * tier.Teeth
		while true do
			width = rng:NextNumber(5, 11) * tier.Teeth
			if at + width > to then
				break
			end
			-- Short bright ones in front of the lip, long dark ones behind it
			local bright = rng:NextInteger(1, 3) == 1
			local hang = (rise - LIP) * (if bright then rng:NextNumber(0.12, 0.3) else rng:NextNumber(0.25, 0.62))
			low, high = corners(run, at, at + width, front - (if bright then 1.7 else 0.6), front + 0.2, top - LIP - hang, top - (if bright then 0.5 else 1.5))
			box(parent, "Drip", low, high, if bright then style.GroundA else style.GroundB)
			at += width + rng:NextNumber(4, 14) * tier.Teeth
		end

		table.insert(pieces, { From = from, To = to, Front = front, Top = top })
		from = to
	end
	return pieces
end

-- PROPS ----------------------------------------------------------------------
local PINE_LOW, PINE, PINE_TOP = Color3.fromRGB(24, 122, 48), Color3.fromRGB(46, 164, 50), Color3.fromRGB(112, 210, 62)
local BARK = Color3.fromRGB(116, 66, 38)

local function wedge(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3)
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.MaterialVariant = Config.StudVariant
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Parent = parent
	breathe()
end

local function turned(x: number, y: number, z: number, yaw: number, lean: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), math.rad(lean or 0))
end

-- Both templates stand on y = 0 at the origin and are cloned from there. The
-- pivot is set last: a model without one moves it to the middle of its parts.
-- 22 studs tall and about half as wide: a bare trunk, four twisted blocks that
-- shrink toward the top, and a point of two mirrored wedges. The point's ridge
-- is short, so it looks sharp from the side too.
local function makePine(): Model
	local pine = Instance.new("Model")
	pine.Name = "Pine"
	brick(pine, "Trunk", Vector3.new(2.8, 6, 2.8), turned(0, 2.6, 0, 20), BARK)
	brick(pine, "LeavesLow", Vector3.new(10, 4.2, 9.6), turned(0, 6.7, 0, 6, -2), PINE_LOW).CastShadow = true
	brick(pine, "Leaves", Vector3.new(7.9, 4.2, 7.5), turned(0, 10.6, 0, -9, 2), PINE).CastShadow = true
	brick(pine, "Leaves", Vector3.new(5.8, 3.8, 5.5), turned(0, 14.3, 0, 10, -2), PINE)
	brick(pine, "LeavesTop", Vector3.new(3.9, 3.2, 3.7), turned(0, 17.5, 0, -6), PINE_TOP)
	for _, yaw in { 0, 180 } do
		wedge(pine, "LeavesTop", Vector3.new(1.4, 3.6, 1.4), turned(0, 20.8, 0, yaw - 6) * CFrame.new(0, 0, -0.7), PINE_TOP)
	end
	pine.WorldPivot = CFrame.identity
	return pine
end

local function makeFlowers(style: Config.Style): Model
	local patch = Instance.new("Model")
	patch.Name = "Flowers"
	brick(patch, "Leaves", Vector3.new(5.4, 1.4, 3.6), turned(0, 0.5, 0, 12), style.GroundB)
	brick(patch, "Leaves", Vector3.new(3.4, 2, 4.4), turned(1.2, 0.7, 0.4, -24), PINE)
	for _, spot in { Vector3.new(-1.7, 1.7, 0.5), Vector3.new(0.3, 2.2, -1), Vector3.new(1.9, 2.3, 1.2) } do
		brick(patch, "Petals", Vector3.new(1.6, 1.1, 1.6), turned(spot.X, spot.Y, spot.Z, spot.X * 25, spot.Z * 10), Color3.new(1, 1, 1))
	end
	patch.WorldPivot = CFrame.identity
	return patch
end

type Item = { Kind: string, Along: number, In: number, Scale: number }
-- Small groups. Along runs along the wall, In is studs back from its edge.
local GROUPS: { [string]: { Item } } = {
	Grove = {
		{ Kind = "Pine", Along = -11, In = 11, Scale = 1.15 },
		{ Kind = "Pine", Along = 4, In = 12, Scale = 1.55 },
		{ Kind = "Pine", Along = 16, In = 8, Scale = 0.8 },
		{ Kind = "Rock", Along = -20, In = 6, Scale = 1.2 },
	},
	Pair = {
		{ Kind = "Pine", Along = 0, In = 11, Scale = 1.4 },
		{ Kind = "Pine", Along = 12, In = 8, Scale = 0.9 },
	},
	Solo = {
		{ Kind = "Pine", Along = 0, In = 11, Scale = 1.3 },
		{ Kind = "Flowers", Along = 10, In = 6, Scale = 1.2 },
	},
	Stones = {
		{ Kind = "Rock", Along = 0, In = 9, Scale = 2 },
		{ Kind = "Rock", Along = 8, In = 6, Scale = 1.1 },
		{ Kind = "Flowers", Along = -9, In = 6, Scale = 1.2 },
	},
	Blooms = {
		{ Kind = "Flowers", Along = 0, In = 5, Scale = 1.4 },
		{ Kind = "Flowers", Along = 8, In = 9, Scale = 1.1 },
	},
}
-- Which group stands where: step, wall, X (Z behind the lawn). The gaps are on purpose.
local PLACES: { { Tier: number, Run: Run, At: number, Group: string } } = {
	{ Tier = 1, Run = -1, At = -52, Group = "Stones" },
	{ Tier = 1, Run = -1, At = -118, Group = "Pair" },
	{ Tier = 1, Run = -1, At = -250, Group = "Grove" },
	{ Tier = 1, Run = -1, At = -395, Group = "Solo" },
	{ Tier = 2, Run = -1, At = -78, Group = "Grove" },
	{ Tier = 2, Run = -1, At = -320, Group = "Pair" },
	{ Tier = 3, Run = -1, At = -165, Group = "Pair" },
	{ Tier = 4, Run = -1, At = -110, Group = "Grove" },
	{ Tier = 4, Run = -1, At = -360, Group = "Grove" },
	{ Tier = 5, Run = -1, At = -55, Group = "Grove" },
	{ Tier = 5, Run = -1, At = -215, Group = "Pair" },

	{ Tier = 1, Run = 1, At = -92, Group = "Pair" },
	{ Tier = 1, Run = 1, At = -135, Group = "Blooms" },
	{ Tier = 1, Run = 1, At = -205, Group = "Grove" },
	{ Tier = 1, Run = 1, At = -330, Group = "Stones" },
	{ Tier = 1, Run = 1, At = -440, Group = "Solo" },
	{ Tier = 2, Run = 1, At = -58, Group = "Grove" },
	{ Tier = 2, Run = 1, At = -270, Group = "Pair" },
	{ Tier = 3, Run = 1, At = -140, Group = "Grove" },
	{ Tier = 4, Run = 1, At = -75, Group = "Pair" },
	{ Tier = 4, Run = 1, At = -290, Group = "Grove" },
	{ Tier = 5, Run = 1, At = -180, Group = "Grove" },

	{ Tier = 1, Run = 0, At = 78, Group = "Grove" },
	{ Tier = 1, Run = 0, At = -30, Group = "Stones" },
	{ Tier = 2, Run = 0, At = -85, Group = "Pair" },
	{ Tier = 3, Run = 0, At = 35, Group = "Grove" },
	{ Tier = 4, Run = 0, At = 120, Group = "Pair" },
	{ Tier = 5, Run = 0, At = -60, Group = "Grove" },
}
-- On the hub's own ground: the quiet corner across from the shop, and stones at
-- the foot of the walls, outside the giants' lawn. X, Z, scale.
local CORNER = {
	{ Kind = "Pine", X = -65, Z = -101, Scale = 1.1 },
	{ Kind = "Pine", X = -54, Z = -104, Scale = 0.8 },
	{ Kind = "Pine", X = -41, Z = -102, Scale = 0.95 },
	{ Kind = "Rock", X = -48, Z = -101, Scale = 1.3 },
	{ Kind = "Flowers", X = -58, Z = -97, Scale = 1 },
}
local FOOT = {
	{ Kind = "Rock", X = -172, Z = 109, Scale = 1.2 },
	{ Kind = "Rock", X = -285, Z = -109, Scale = 1.3 },
	{ Kind = "Rock", X = -402, Z = 109, Scale = 1.1 },
}

local function buildProps(root: Instance, style: Config.Style, rng: Random, walls: { [Run]: { { Piece } } })
	local folder = Instance.new("Folder")
	folder.Name = "Props"
	folder.Parent = root
	local templates: { [string]: Model } = { Pine = makePine(), Flowers = makeFlowers(style) }
	local petals = if style.Tint then style.Tint.Colors else { Color3.new(1, 1, 1) }

	local function put(parent: Instance, kind: string, position: Vector3, scale: number)
		-- Sunk a little, so tilted undersides never show
		local at = CFrame.new(position - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
		local template = templates[kind]
		if not template then
			for _, p in placeModel(parent, style, kind, at, scale) do
				p.CastShadow = false
			end
			return
		end
		local copy = template:Clone()
		copy:ScaleTo(scale)
		copy:PivotTo(at)
		local color = petals[rng:NextInteger(1, #petals)]
		for _, item in copy:GetChildren() do
			if item:IsA("BasePart") and item.Name == "Petals" then
				item.Color = color
			end
			breathe()
		end
		copy.Parent = parent
	end
	local function newGroup(name: string): Model
		local group = Instance.new("Model")
		group.Name = name
		group.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		return group
	end

	for _, place in PLACES do
		local group = newGroup(place.Group)
		for _, item in GROUPS[place.Group] do
			local along = place.At + item.Along
			for _, piece in walls[place.Run][place.Tier] do
				if along >= piece.From and along < piece.To then
					local out = piece.Front + item.In
					local position = if place.Run == 0 then Vector3.new(-out, piece.Top, along) else Vector3.new(along, piece.Top, place.Run * out)
					put(group, item.Kind, position, item.Scale * rng:NextNumber(0.92, 1.08))
					break
				end
			end
		end
		group.Parent = folder
	end
	for name, spots in { Corner = CORNER, Foot = FOOT } do
		for _, spot in spots do
			local group = newGroup(name)
			put(group, spot.Kind, Vector3.new(spot.X, PLATFORM_Y, spot.Z), spot.Scale)
			group.Parent = folder
		end
	end
	for _, template in templates do
		template:Destroy()
	end
end

-- HUB ------------------------------------------------------------------------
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

	-- The hills: a rng of their own, so moving a tree never changes the walls
	local rng = Random.new(Config.Seed)
	local walls: { [Run]: { { Piece } } } = { [-1] = {}, [0] = {}, [1] = {} }
	for index in TIERS do
		local model = persistent(root, `Terrace{index}`)
		for _, run in { -1, 1, 0 } do
			walls[run][index] = buildTier(model, style, rng, index, run)
		end
	end

	-- The lowest wall is too high to jump. These stop jumps from a roof.
	local barrierLow, barrierHigh = TIERS[1].Top, TIERS[1].Top + BARRIER_HEIGHT
	local near = P.HalfWidth - MAX_JOG
	for _, run in { -1, 1 } do
		local low, high = corners(run, lawnEnd, P.HillStartX, near, near + 2, barrierLow, barrierHigh)
		solid(ground, "Barrier", low, high).CanQuery = false
	end
	local low, high = corners(0, -P.HalfWidth, P.HalfWidth, -lawnEnd, -lawnEnd + 2, barrierLow, barrierHigh)
	solid(ground, "Barrier", low, high).CanQuery = false

	buildProps(root, style, Random.new(Config.Seed + 1), walls)
end

return Surroundings
