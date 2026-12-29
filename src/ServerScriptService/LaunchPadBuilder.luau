--!strict
-- LaunchPadBuilder: the launch pad's look: planks and studded dirt with grass
-- hanging over the edge, built from the same blocks as the Meadow around it.
-- StationBuilder calls it. PadFX finds the chevrons and the edge by name.
-- TrainingPadBuilder borrows the palette and the small helpers.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)
local BiomeBuilder = require(script.Parent.BiomeBuilder)
local Kit = require(script.Parent.MapKit)

local rgb = Color3.fromRGB
local v3 = Vector3.new
local NEON = Enum.Material.Neon
local style = Config.getStyle(1)

-- The Meadow's own colours: ground from its style, stone from MeadowBuilder,
-- wood from the pens, lamps from the shop.
local Look = {
	Grass = style.GroundA, GrassLow = style.GroundB, GrassTop = rgb(110, 218, 48),
	Dirt = style.WallA, DirtLow = style.WallB,
	Stone = rgb(150, 190, 216), StoneLow = rgb(104, 144, 182), StoneTop = rgb(198, 224, 240),
	Wood = { rgb(204, 136, 72), rgb(184, 116, 58), rgb(166, 100, 50) },
	Plank = {} :: { Color3 }, -- the same wood, walked on for years
	WoodDark = rgb(122, 72, 42), WoodDeep = rgb(96, 54, 34),
	Rope = rgb(240, 214, 150), RopeLow = rgb(204, 166, 104),
	Lamp = rgb(255, 220, 120),
}
for index, wood in Look.Wood do
	Look.Plank[index] = wood:Lerp(rgb(122, 108, 96), 0.35)
end
local PETALS = { rgb(250, 250, 250), rgb(255, 206, 40), rgb(120, 170, 255) }
local ORANGE, CREAM = rgb(255, 108, 10), rgb(255, 246, 226)

-- LAYOUT (studs). Players walk on y 1.5: the top of the invisible floor.
local FLOOR_Y = 1.5
local BACK_X, BEAM_X = -20, 4.1 -- the beam takes over from here to the launch line
local HALF_Z = 70
local DECK_HALF, TRACK_HALF = 8, 4 -- planks around each slingshot, and the sunk ones under it
local TRACK_X = -11
local TRACK_Y = 1.2 -- low, so the slingshots' feet (y 1) aren't buried
local STAND_X = -13.6

local LaunchPadBuilder = {}
LaunchPadBuilder.Look = Look

-- HELPERS ----------------------------------------------------------------------
-- A studded block given by its lowest and highest corners.
local function box(parent: Instance, name: string, low: Vector3, high: Vector3, color: Color3, shadow: boolean?): Part
	return Kit.deco(parent, name, high - low, CFrame.new((low + high) / 2), color, nil, nil, shadow)
end

-- Blocky grass over an edge, like the canyon walls: short bright pieces in
-- front of long dark ones. `drop` is how far the longest hangs down.
local function grassEdge(parent: Instance, from: Vector3, to: Vector3, out: Vector3, drop: number, piece: number, rng: Random)
	local length = (to - from).Magnitude
	local count = math.max(math.floor(length / piece + 0.5), 1)
	local at0 = 0 -- 0 to 1 along the edge
	for index = 1, count do
		local long = index % 2 == 0
		local at1 = if index == count then 1 else (index + rng:NextNumber(-0.28, 0.28)) / count
		local width, middle = (at1 - at0) * length, (at0 + at1) / 2
		at0 = at1
		local h = drop * (if long then rng:NextNumber(0.65, 1) else rng:NextNumber(0.35, 0.6))
		local thick = if long then rng:NextNumber(0.9, 1.2) else rng:NextNumber(1.3, 1.8)
		local top = if long then 0.04 else 0.12
		local at = from:Lerp(to, middle) + out * (thick / 2 - 0.5) + v3(0, top - h / 2, 0)
		Kit.deco(parent, "Grass", v3(width + (if long then 0 else 0.5), h, thick), CFrame.lookAlong(at, out), if long then Look.GrassLow else Look.GrassTop)
	end
end

-- One of the Meadow's sculpted props, without its shadow.
local function prop(parent: Instance, name: string, at: Vector3, yaw: number, scale: number, colors: { [string]: Color3 }?)
	for _, p in BiomeBuilder.placeNamed(parent, "Meadow" .. name, CFrame.new(at) * CFrame.Angles(0, math.rad(yaw), 0), scale, colors) do
		p.CastShadow = false
	end
end

local function rock(parent: Instance, at: Vector3, yaw: number, scale: number)
	prop(parent, "Rock", at, yaw, scale, { RockLow = Look.StoneLow, Rock = Look.Stone })
end

-- The same flowers as on the hills around the hub.
local function flowers(parent: Instance, at: Vector3, yaw: number, scale: number, petals: Color3)
	local frame = CFrame.new(at) * CFrame.Angles(0, math.rad(yaw), 0)
	Kit.deco(parent, "Leaves", v3(3.6, 1.2, 2.4) * scale, frame * CFrame.new(0, 0.5 * scale, 0), Look.GrassLow)
	Kit.deco(parent, "Leaves", v3(2.2, 1.6, 2.8) * scale, frame * CFrame.new(0.5 * scale, 0.7 * scale, 0.35 * scale), Look.Grass)
	for _, spot in { v3(-1.1, 1.5, 0.4), v3(0.2, 2, -0.7), v3(1.2, 1.9, 0.8) } do
		Kit.deco(parent, "Petals", v3(1.1, 0.8, 1.1) * scale, frame * CFrame.new(spot * scale) * CFrame.Angles(0, spot.X, spot.Z * 0.2), petals)
	end
end

local function bush(parent: Instance, at: Vector3, yaw: number, scale: number)
	local frame = CFrame.new(at) * CFrame.Angles(0, math.rad(yaw), 0)
	Kit.deco(parent, "Leaves", v3(3, 1.5, 2.6) * scale, frame * CFrame.new(0, 0.6 * scale, 0), Look.GrassLow)
	Kit.deco(parent, "Leaves", v3(2, 1.8, 2.1) * scale, frame * CFrame.new(-0.3 * scale, 1.4 * scale, 0.1 * scale) * CFrame.Angles(0, 0.5, 0.08), Look.Grass)
	Kit.deco(parent, "Leaves", v3(1.3, 1, 1.3) * scale, frame * CFrame.new(-0.2 * scale, 2.4 * scale, 0.1 * scale) * CFrame.Angles(0, 0.2, 0.1), Look.GrassTop)
end

-- A blocky stone for where a sculpted rock would be too much.
local function pebble(parent: Instance, at: Vector3, yaw: number, scale: number)
	local frame = CFrame.new(at) * CFrame.Angles(0, math.rad(yaw), 0)
	Kit.deco(parent, "Pebble", v3(1.6, 1, 1.3) * scale, frame * CFrame.new(0, 0.3 * scale, 0), Look.StoneLow)
	Kit.deco(parent, "Pebble", v3(1.1, 0.8, 1) * scale, frame * CFrame.new(-0.2 * scale, 0.75 * scale, 0) * CFrame.Angles(0, 0.4, 0.1), Look.Stone)
end

-- A sagging rope between two posts.
local function rope(parent: Instance, from: Vector3, to: Vector3, sag: number)
	local low = from:Lerp(to, 0.5) - v3(0, sag, 0)
	Kit.bar(parent, "Rope", from, low, 0.42, Look.Rope)
	Kit.bar(parent, "Rope", low, to, 0.42, Look.RopeLow)
end

-- What players feel; everything you see is only decoration.
local function collider(parent: Instance, at: Vector3, size: Vector3)
	Kit.part(parent, "Collider", size, at, Kit.WHITE, nil, { Transparency = 1, CastShadow = false, CanTouch = false })
end

LaunchPadBuilder.box, LaunchPadBuilder.grassEdge, LaunchPadBuilder.prop = box, grassEdge, prop
LaunchPadBuilder.rock, LaunchPadBuilder.flowers, LaunchPadBuilder.collider = rock, flowers, collider
LaunchPadBuilder.bush, LaunchPadBuilder.pebble = bush, pebble

-- FLOOR --------------------------------------------------------------------------
-- Weathered planks across each lane, and sunk ones along it for the slingshot.
local function buildDeck(pad: Instance, z: number, rng: Random)
	box(pad, "DeckLow", v3(-18.6, 1, z - DECK_HALF + 0.3), v3(BEAM_X, 1.16, z + DECK_HALF - 0.3), Look.WoodDeep)
	local count = 9
	local pitch = (BEAM_X + 18.8) / count
	for index = 1, count do
		local x0 = -18.8 + (index - 1) * pitch
		local top = FLOOR_Y + rng:NextNumber(-0.05, 0.03)
		local color = Look.Plank[rng:NextInteger(1, #Look.Plank)]
		local left, right = z - DECK_HALF - rng:NextNumber(-0.3, 0.6), z + DECK_HALF + rng:NextNumber(-0.3, 0.6)
		if x0 + pitch / 2 < TRACK_X then
			box(pad, "Plank", v3(x0, 1.05, left), v3(x0 + pitch - 0.14, top, right), color)
		else
			box(pad, "Plank", v3(x0, 1.05, left), v3(x0 + pitch - 0.14, top, z - TRACK_HALF), color)
			box(pad, "Plank", v3(x0, 1.05, z + TRACK_HALF), v3(x0 + pitch - 0.14, top, right), Look.Plank[rng:NextInteger(1, #Look.Plank)])
		end
	end
	for index = 0, 3 do
		local side = z - TRACK_HALF + index * 2
		box(pad, "TrackPlank", v3(TRACK_X, 1.02, side + 0.06), v3(BEAM_X, TRACK_Y - index % 2 * 0.03, side + 1.94), if index % 2 == 0 then Look.WoodDeep else Look.WoodDeep:Lerp(Look.WoodDark, 0.4))
	end
	for _, side in { -1, 1 } do
		box(pad, "TrackKerb", v3(TRACK_X, 1.02, z + side * (TRACK_HALF + 0.2) - 0.3), v3(BEAM_X, FLOOR_Y + 0.16, z + side * (TRACK_HALF + 0.2) + 0.3), Look.WoodDark)
	end
end

-- Studded dirt between the decks.
local function buildDirt(pad: Instance, z0: number, z1: number)
	local columns, rows = 3, math.floor((z1 - z0) / 6 + 0.5)
	local length, width = (BEAM_X - BACK_X) / columns, (z1 - z0) / rows
	for column = 1, columns do
		for row = 1, rows do
			local x, z = BACK_X + (column - 1) * length, z0 + (row - 1) * width
			box(pad, "Dirt", v3(x, 0.9, z), v3(x + length, FLOOR_Y - 0.12, z + width), if (column + row) % 2 == 0 then Look.Dirt else Look.Dirt:Lerp(Look.DirtLow, 0.6))
		end
	end
end

-- LANE DIVIDERS --------------------------------------------------------------------
-- A low green mound with a roped fence that opens toward the launch line, kept
-- under y 5 so you can see down the lane. `flip` swaps its two sides.
local function buildDivider(pad: Instance, z: number, flip: number, petals: Color3, rng: Random)
	local top = 2.5
	local function at(x: number, y: number, side: number): Vector3
		return v3(x, y, z + side * flip)
	end
	box(pad, "MoundLow", v3(-5, 1.3, z - 4.4), v3(BEAM_X + 0.15, top - 0.4, z + 4.4), Look.DirtLow)
	box(pad, "Mound", v3(-4.8, top - 0.5, z - 4.2), v3(BEAM_X + 0.1, top, z + 4.2), Look.Grass, true)
	grassEdge(pad, v3(-4.8, top, z - 4.2), v3(-4.8, top, z + 4.2), -Vector3.xAxis, 0.95, 2.1, rng)
	for _, side in { -1, 1 } do
		grassEdge(pad, v3(-4.8, top, z + side * 4.2), v3(BEAM_X, top, z + side * 4.2), v3(0, 0, side), 0.95, 2.2, rng)
	end

	local tie = top + 1.75
	local first = at(-4, tie, 0)
	Kit.deco(pad, "Post", v3(1.1, 2.4, 1.1), CFrame.new(at(-4, top + 1, 0)) * CFrame.Angles(0, 0.2, 0.04), Look.Wood[2], nil, nil, true)
	Kit.deco(pad, "PostCap", v3(1.5, 0.45, 1.5), CFrame.new(at(-4, top + 2.35, 0)) * CFrame.Angles(0, 0.2, 0.04), Look.WoodDark)
	for _, side in { -1, 1 } do
		local last = first
		for index, x in { -0.4, 3.2 } do
			local spot = at(x, 0, side * (if index == 1 then 2.2 else 3.7))
			local turn = CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.06, 0.06))
			Kit.deco(pad, "Post", v3(1, 2.4, 1), CFrame.new(spot + v3(0, top + 1, 0)) * turn, Look.Wood[index * 2 - 1])
			Kit.deco(pad, "PostCap", v3(1.4, 0.45, 1.4), CFrame.new(spot + v3(0, top + 2.35, 0)) * turn, Look.WoodDark)
			local tied = spot + v3(0, tie, 0)
			rope(pad, last, tied, 0.5)
			last = tied
		end
	end

	bush(pad, at(1.4, top, 0.7), 30 * flip, 0.85)
	rock(pad, at(-5.6, FLOOR_Y - 0.15, 2.8), 200 * flip, 0.45)
	flowers(pad, at(-3.2, top, -2.9), 20 * flip, 0.62, petals)
	-- The lawn creeping in from behind
	box(pad, "Mat", v3(BACK_X - 0.1, 1.2, z - 4.4 + flip), v3(-15.8, FLOOR_Y + 0.08, z + 3 + flip), Look.Grass)
	box(pad, "Mat", v3(-17, 1.2, z - 1.6 - flip), v3(-13.4, FLOOR_Y + 0.15, z + 1.8 - flip), Look.GrassLow)
	bush(pad, at(-17.6, FLOOR_Y, 2.4), 80, 0.6)
	pebble(pad, at(-14.6, FLOOR_Y, -2.6), 20 * flip, 0.75)
end

-- ENDS ---------------------------------------------------------------------------
-- A grassy bank with a lantern post, like the frames around the hub's gates.
local function buildEnd(pad: Instance, side: number, rng: Random)
	local out = v3(0, 0, side)
	local function bank(x0: number, x1: number, near: number, top: number, color: Color3)
		local z0, z1 = BiomeBuilder.zRange(side, near, HALF_Z - 0.1)
		box(pad, "Bank", v3(x0, 1, z0), v3(x1, top - 0.4, z1), color, true)
		box(pad, "BankTop", v3(x0 - 0.1, top - 0.5, z0 - 0.1), v3(x1 + 0.1, top, z1 + 0.1), Look.Grass)
		grassEdge(pad, v3(x0, top, side * near), v3(x1, top, side * near), -out, (top - 1) * 0.6, 2.1, rng)
		grassEdge(pad, v3(x0, top, side * HALF_Z), v3(x1, top, side * HALF_Z), out, (top - 1) * 0.6, 4, rng)
		grassEdge(pad, v3(x0, top, side * near), v3(x0, top, side * HALF_Z), -Vector3.xAxis, (top - 1) * 0.6, 2, rng)
	end
	bank(-6.4, BEAM_X, 64.4, 4.2, Look.Dirt)
	bank(-18.6, -6.4, 68, 2.6, Look.DirtLow)

	-- The post, and a lantern hanging over the pad
	local x, z = -1.5, side * 67
	box(pad, "LampFoot", v3(x - 1.5, 3.8, z - 1.5), v3(x + 1.5, 5.4, z + 1.5), Look.StoneLow)
	box(pad, "LampFoot", v3(x - 1.2, 5.4, z - 1.2), v3(x + 1.2, 6.1, z + 1.2), Look.Stone)
	box(pad, "LampPost", v3(x - 0.8, 5.8, z - 0.8), v3(x + 0.8, 13.4, z + 0.8), Look.Wood[2], true)
	box(pad, "LampBand", v3(x - 1, 9, z - 1), v3(x + 1, 9.6, z + 1), Look.WoodDark)
	box(pad, "LampCap", v3(x - 1.2, 13.2, z - 1.2), v3(x + 1.2, 13.9, z + 1.2), Look.WoodDark)
	local tip = z - side * 4
	Kit.bar(pad, "LampArm", v3(x, 12.2, z + side * 1.4), v3(x, 12.2, tip - side * 0.8), 0.9, Look.Wood[1])
	Kit.bar(pad, "LampBrace", v3(x, 9.6, z - side * 0.4), v3(x, 12, z - side * 2.7), 0.7, Look.WoodDark)
	box(pad, "LanternHook", v3(x - 0.2, 11, tip - 0.2), v3(x + 0.2, 11.9, tip + 0.2), Look.WoodDeep)
	box(pad, "LanternCap", v3(x - 1.05, 10.5, tip - 1.05), v3(x + 1.05, 11.1, tip + 1.05), Look.Wood[3])
	Kit.deco(pad, "Lantern", v3(1.2, 1.7, 1.2), CFrame.new(x, 9.7, tip), Look.Lamp, NEON)
	box(pad, "LanternFoot", v3(x - 0.9, 8.4, tip - 0.9), v3(x + 0.9, 8.9, tip + 0.9), Look.Wood[3])

	bush(pad, v3(-4.8, 4.1, side * 67.2), 40, 1.1)
	pebble(pad, v3(2.2, 4.1, side * 66.6), 120, 1.4)
	pebble(pad, v3(-8, FLOOR_Y, side * 66.6), 30, 1.1)
	flowers(pad, v3(-15.5, 2.5, side * 69), 10, 0.7, PETALS[2])
end

-- LAUNCH EDGE ----------------------------------------------------------------------
-- A squared log with the glowing line let into it. It hides the plain line of
-- the ground below, so it goes on to the walls on both sides.
local function buildEdge(pad: Instance, rng: Random)
	local wall = Config.LaneHalfWidth
	local spacing = GameConfig.Hub.PenSpacing
	local far = GameConfig.PlatformEdge + 0.5
	for index = -2, 2 do
		local z = index * spacing
		box(pad, "Beam", v3(BEAM_X, 0.2, z - spacing / 2), v3(far, 1.72, z + spacing / 2), Look.Wood[if index % 2 == 0 then 2 else 3], true)
	end
	for _, side in { -1, 1 } do
		local z0, z1 = BiomeBuilder.zRange(side, HALF_Z, wall)
		box(pad, "Beam", v3(BEAM_X, 0.2, z0), v3(far, 1.72, z1), Look.WoodDark)
		for _, z in { spacing / 2, spacing * 1.5, HALF_Z } do
			box(pad, "BeamBand", v3(BEAM_X - 0.15, 0.1, side * z - 0.8), v3(far + 0.15, 1.8, side * z + 0.8), Look.WoodDark)
		end
	end
	-- PadFX lights these up at a launch
	local x = GameConfig.PlatformEdge - 1
	Kit.deco(pad, "EdgeOrange", v3(0.5, 0.6, HALF_Z * 2), CFrame.new(x, 1.6, 0), ORANGE, NEON)
	Kit.deco(pad, "EdgeWhite", v3(0.28, 0.6, HALF_Z * 2), CFrame.new(x + 0.39, 1.66, 0), CREAM, NEON)
	-- Over the edge, down the dirt wall toward the lane
	grassEdge(pad, v3(far, 0.75, -wall), v3(far, 0.75, wall), Vector3.xAxis, 4.4, 4.4, rng)
end

-- One sculpted part holds the same chevron of every lane, so the light runs
-- through all lanes at once.
local function buildChevrons(pad: Instance)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local pads = assets and assets:FindFirstChild("Pads")
	local template = pads and pads:FindFirstChild("LaunchPad")
	for index = 1, 4 do
		local item = template and template:FindFirstChild("Chevron" .. index)
		if item and item:IsA("BasePart") then
			local copy = item:Clone()
			copy.Anchored = true
			copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.CastShadow = false, false, false, false
			-- Stored around the origin with its top at 0.58; paint is thin
			copy.CFrame += v3(0, TRACK_Y + 0.06 - 0.58, 0)
			copy:SetAttribute("Pivot", nil)
			copy.Parent = pad
		else
			-- Still paint. PadFX counts parts, so separate ones can't join the wave.
			for lane = 1, GameConfig.MaxPlayers do
				for _, side in { -1, 1 } do
					Kit.deco(pad, "Paint", v3(1, 0.1, 4.2), CFrame.new(-10 + index * 2.35, TRACK_Y + 0.02, GameConfig.getLaneZ(lane) + side * 1.8) * CFrame.Angles(0, side * math.rad(-28), 0), ORANGE)
				end
			end
		end
	end
end

-- STANDING SPOT ---------------------------------------------------------------------
-- The lane's own colour, softened, inside a rim of uneven stones.
function LaunchPadBuilder.buildStand(parent: Instance, z: number, color: Color3)
	local soft = color:Lerp(Look.Stone, 0.16)
	box(parent, "Stand", v3(STAND_X - 2.1, 1.1, z - 2.1), v3(STAND_X + 2.1, FLOOR_Y + 0.06, z + 2.1), soft)
	box(parent, "StandTop", v3(STAND_X - 1.3, 1.1, z - 1.3), v3(STAND_X + 1.3, FLOOR_Y + 0.12, z + 1.3), soft:Lerp(Kit.WHITE, 0.14))
	local tones = { Look.Stone, Look.StoneLow, Look.Stone:Lerp(Look.StoneLow, 0.5) }
	for turn = 0, 3 do
		local frame = CFrame.new(STAND_X, 0, z) * CFrame.Angles(0, turn * math.pi / 2, 0)
		for index, item in { { -1.3, 3 }, { 1.4, 2.2 } } do
			local top = FLOOR_Y + (if index == 1 then 0.24 else 0.17)
			Kit.deco(parent, "StandRim", v3(item[2], top - 1.1, 0.9), frame * CFrame.new(item[1], (top + 1.1) / 2, 2.45), tones[(turn + index * 2) % #tones + 1])
		end
	end
end

-- BUILD ------------------------------------------------------------------------------
-- The boxes players have always walked on and bumped into here.
local function buildColliders(pad: Instance)
	local spacing = GameConfig.Hub.PenSpacing
	collider(pad, v3(-7, 1.25, 0), v3(26, 0.5, 140))
	for index = -2, 1 do
		local z = (index + 0.5) * spacing
		collider(pad, v3(-3.5, 1.9, z), v3(3, 1.8, 5))
		collider(pad, v3(1.5, 2.5, z), v3(7, 3, 9))
		collider(pad, v3(0.8, 4.6, z), v3(5, 1.2, 4)) -- the fence
	end
	for _, side in { -1, 1 } do
		collider(pad, v3(-13, 2, side * 69.1), v3(12, 2, 1.8))
		collider(pad, v3(-0.5, 3, side * 67), v3(12, 4, 6))
		collider(pad, v3(-1.5, 9, side * 66.9), v3(7, 10, 4))
		for index = -2, 2 do -- the slingshots' forks
			collider(pad, v3(0.4, 5.4, index * spacing + side * 5.2), v3(4.6, 8.8, 3))
		end
	end
end

function LaunchPadBuilder.build(parent: Instance): Model
	local pad = Kit.persistentModel("LaunchPad")
	local rng = Random.new(31)
	buildColliders(pad)

	local spacing = GameConfig.Hub.PenSpacing
	local edge = -HALF_Z
	for lane = -2, 2 do
		local z = lane * spacing
		buildDirt(pad, edge, z - DECK_HALF)
		buildDeck(pad, z, rng)
		edge = z + DECK_HALF
	end
	buildDirt(pad, edge, HALF_Z)
	-- Grass creeps over the back edge, but leaves the way onto each deck open.
	edge = -HALF_Z
	for lane = -2, 3 do
		local to = if lane == 3 then HALF_Z else lane * spacing - DECK_HALF + 1
		grassEdge(pad, v3(BACK_X, FLOOR_Y, edge), v3(BACK_X, FLOOR_Y, to), -Vector3.xAxis, 0.5, 3.4, rng)
		if lane < 3 then
			local z = lane * spacing
			box(pad, "Step", v3(BACK_X - 0.7, 0.9, z - DECK_HALF + 1), v3(-18.7, FLOOR_Y - 0.12, z + DECK_HALF - 1), Look.WoodDark)
			edge = z + DECK_HALF - 1
		end
	end
	for index = -2, 1 do
		buildDivider(pad, (index + 0.5) * spacing, if index % 2 == 0 then 1 else -1, PETALS[index % #PETALS + 1], rng)
	end
	for _, side in { -1, 1 } do
		buildEnd(pad, side, rng)
	end
	buildEdge(pad, rng)
	buildChevrons(pad)

	CollectionService:AddTag(pad, "LaunchPad")
	pad.Parent = parent
	return pad
end

return LaunchPadBuilder
