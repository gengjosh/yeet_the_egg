--!strict
-- MythicEntrance: the fire, ice, storm or stars that a Mythical (or rarer) arrives with.
-- What each creature gets is a table in HatchConfig.Mythic.Entrances; here are the few
-- effects they are made of. It all moves on the show's own clock, and nothing in here
-- makes a sound, flashes or stands between the creature and the camera.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Mythic = require(Modules:WaitForChild("HatchConfig")).Mythic
local prop = require(script.Parent:WaitForChild("HatchProp"))

local MythicEntrance = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local GOLDEN = 0.618 -- spreads any number of things evenly
-- Columns stand to its left and right, this far around from right behind it. Never
-- further: the camera swings to the side, and nothing may come near it.
local NEAREST, FURTHEST = math.rad(32), math.rad(78)
local OPEN = math.rad(100) -- falling pieces stay this far around
local LANE = 63 -- nothing stands further to the side: there the canyon begins
local TEXTURES = {
	Spark = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
}

-- The entrance of this creature: its own, or the default in its rarity's colour.
function MythicEntrance.themeOf(name: string, tier: string): any
	local own = Mythic.Entrances[name]
	if own then
		return own
	end
	local color = (GameConfig.Tiers[tier] or GameConfig.Tiers.Mythic).Color
	local theme = table.clone(Mythic.Default) :: any
	theme.Glow, theme.Colors = color, { color, color:Lerp(WHITE, 0.45), color:Lerp(BLACK, 0.35) }
	return theme
end

-- show: the hatch (see prepare in Hatch). toCamera: flat, from the creature to the
-- camera. amount (0 to 1) thins everything out. Everything waits under the ground.
--   set.land()         the creature lands: a ring, the first pieces
--   set.rise()         the camera's circle begins: all of it
--   set.step(dt, turn) every frame; turn: how far the creature is turned, in radians
function MythicEntrance.new(show: any, theme: any, folder: Instance, toCamera: Vector3, amount: number): any
	local home: Vector3, tall: number = show.Home, show.Height
	local floor = GameConfig.getGroundY(home.X)
	local colors: { Color3 } = theme.Colors
	local reach = math.max(show.Front, show.Depth - show.Front, show.Width / 2) * 1.05 + tall * 0.05
	local away = math.atan2(-toCamera.Z, -toCamera.X) -- the direction right behind it
	local pieces: { any } = {}
	local chains: { any } = {} -- the columns: segments on top of each other, that bend and sway
	local parts: { BasePart }, places: { CFrame } = {}, {}
	local age, shown, up, goal, ringAge = 0, 0, 0, 0, math.huge
	local started = false
	local hidden = CFrame.new(home.X, floor - tall * 1.5 - 20, home.Z)

	local function some(count: number): number
		return math.max(math.floor(count * amount + 0.5), 3)
	end
	local function sideOf(z: number): number
		return math.clamp(z, -LANE, LANE)
	end
	local function add(part: BasePart, item: any)
		item.Clear, item.Drawn = part.Transparency, part.Transparency
		part.CFrame = hidden
		part.Parent = folder
		table.insert(pieces, item)
		table.insert(parts, part)
		table.insert(places, hidden)
	end
	local function make(shape: string, size: number, color: Color3, neon: boolean): BasePart
		if shape == "Flat" then
			return prop(Vector3.new(size, size * 0.2, size * 1.7), color, PLASTIC)
		elseif shape == "Shard" then
			return prop(Vector3.new(size * 0.6, size * 2.2, size * 0.8), color, PLASTIC, true)
		end
		local part = prop(Vector3.one * size, color, if neon then NEON else PLASTIC) :: Part
		if shape == "Ball" then
			part.Shape = Enum.PartType.Ball
		end
		return part
	end

	-- COLUMNS: flames, crystals, rocks, water, light. Each is a chain of segments on a
	-- foot, whose X points to the camera and whose Z points outwards, so a positive bend
	-- leans away from the creature.
	local Columns = theme.Columns
	local function column(foot: CFrame, high: number, wide: number, color: Color3, second: Color3, phase: number)
		local bright, dark = color:Lerp(WHITE, 0.45), color:Lerp(BLACK, 0.28)
		local core: Color3 = Columns.Core or bright
		local lean: number = Columns.Lean or 0
		local segments: { any } = {}
		local function put(part: BasePart, offset: CFrame, clear: number?)
			part.Transparency = clear or 0
			if part.Material == PLASTIC then
				part.MaterialVariant = "Stud8" -- the usual studs would be tiny on something this big
			end
			add(part, { Held = true, Offset = offset })
			segments[#segments].Last = #parts
		end
		-- Loose: how much of the sway it takes part in.
		local function segment(long: number, bend: number, loose: number?)
			table.insert(segments, { Long = long * high, Bend = bend, Loose = loose or 1, First = #parts + 1, Last = #parts })
		end
		-- All sizes in shares of the column: deep (to the camera), tall, across.
		local function size(deep: number, tallness: number, across: number): Vector3
			return Vector3.new(deep * wide, tallness * high, across * wide)
		end
		local function block(given: Vector3, tone: Color3, material: Enum.Material, offset: CFrame, clear: number?)
			put(prop(given, tone, material), offset * CFrame.new(0, given.Y / 2, 0), clear)
		end
		-- Its upright side is at +Z, its slope at -Z.
		local function wedge(given: Vector3, tone: Color3, material: Enum.Material, offset: CFrame)
			put(prop(given, tone, material, true), offset * CFrame.new(0, given.Y / 2, 0))
		end
		local function round(across: number, tallness: number, tone: Color3, material: Enum.Material, clear: number?)
			local part = prop(Vector3.new(tallness * high, across * wide, across * wide), tone, material) :: Part
			part.Shape = Enum.PartType.Cylinder
			put(part, CFrame.new(0, tallness * high / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), clear)
		end
		local BACK = CFrame.Angles(0, math.pi, 0)

		local shape: string = Columns.Shape
		if shape == "Flame" then
			-- An outer flame that bends twice, a brighter one inside, and a low lick on both
			-- sides. The inner one is a little deeper, so it shows from the front.
			segment(0.32, lean * 0.4, 0.3)
			block(size(0.5, 0.36, 0.8), color, NEON, CFrame.identity)
			block(size(0.62, 0.3, 0.42), core, NEON, CFrame.identity)
			wedge(size(0.44, 0.3, 0.42), second, NEON, CFrame.new(0, 0, wide * 0.6) * BACK)
			wedge(size(0.44, 0.44, 0.38), second, NEON, CFrame.new(0, 0, -wide * 0.58))
			segment(0.28, lean * 0.6 + 0.16)
			block(size(0.42, 0.33, 0.58), color, NEON, CFrame.identity)
			wedge(size(0.54, 0.34, 0.34), core, NEON, CFrame.new(0, -high * 0.03, 0))
			segment(0.4, lean * 0.6 + 0.24)
			wedge(size(0.34, 0.42, 0.46), color, NEON, CFrame.identity)
		elseif shape == "Crystal" then
			-- One large shard with a cut tip, and two small ones that lean away from it.
			local edge = CFrame.Angles(0, math.pi / 4 + phase % 0.5, 0)
			segment(0.62, lean, 0)
			block(size(0.62, 0.62, 0.62), color, PLASTIC, edge)
			for side = -1, 1, 2 do
				local tallness = if side > 0 then 0.6 else 0.42
				local base = CFrame.new(0, -high * 0.03, side * wide * 0.4) * CFrame.Angles(side * 0.42, phase % 1, 0)
				wedge(size(0.42, tallness, 0.22), second, PLASTIC, base * CFrame.new(0, 0, -wide * 0.11))
				wedge(size(0.42, tallness, 0.22), second:Lerp(BLACK, 0.25), PLASTIC, base * BACK * CFrame.new(0, 0, -wide * 0.11))
			end
			segment(0.38, 0, 0)
			wedge(size(0.62, 0.38, 0.31), core, if Columns.Core then NEON else PLASTIC, edge * CFrame.new(0, 0, -wide * 0.155))
			wedge(size(0.62, 0.38, 0.31), dark, PLASTIC, edge * BACK * CFrame.new(0, 0, -wide * 0.155))
		elseif shape == "Lava" then
			-- Broken rock with lava between the pieces, and a flame out of the top.
			segment(0.4, lean * 0.6, 0)
			block(size(0.95, 0.36, 1), color, PLASTIC, CFrame.Angles(0, 0.3, 0))
			block(size(0.8, 0.14, 0.84), core, NEON, CFrame.new(0, high * 0.31, 0) * CFrame.Angles(0, 0.3, 0))
			segment(0.34, lean * 0.6, 0)
			block(size(0.72, 0.32, 0.76), second, PLASTIC, CFrame.Angles(0, -0.35, 0))
			block(size(0.5, 0.14, 0.54), core, NEON, CFrame.new(0, high * 0.24, 0) * CFrame.Angles(0, -0.35, 0))
			segment(0.3, 0.1)
			wedge(size(0.34, 0.32, 0.44), core:Lerp(WHITE, 0.3), NEON, CFrame.identity)
		elseif shape == "Water" then
			-- A spout: narrow in the middle, light inside, foam below, and it splashes at the top.
			segment(0.42, lean * 0.5, 0.4)
			round(1, 0.44, color, PLASTIC, 0.3)
			round(1.5, 0.05, bright, PLASTIC, 0.25)
			round(0.5, 0.44, bright, NEON, 0.35)
			segment(0.4, lean * 0.5 + 0.06)
			round(0.68, 0.46, second, PLASTIC, 0.3)
			round(0.36, 0.46, bright, NEON, 0.35)
			segment(0.18, 0.08)
			round(1.25, 0.07, bright, PLASTIC, 0.25)
			local crown = prop(Vector3.one * wide * 0.8, bright, PLASTIC) :: Part
			crown.Shape = Enum.PartType.Ball
			put(crown, CFrame.new(0, wide * 0.15, 0), 0.2)
		elseif shape == "Light" then
			-- Light has a bright middle and soft edges, and fades out at the top.
			segment(0.6, lean, 0.4)
			round(0.24, 0.6, core, NEON, 0.1)
			round(0.56, 0.6, color, NEON, 0.6)
			round(1, 0.5, color, NEON, 0.82)
			round(1.5, 0.012, color, NEON, 0.35)
			segment(0.4, 0, 0.4)
			round(0.16, 0.4, core, NEON, 0.45)
			round(0.4, 0.28, color, NEON, 0.8)
		elseif shape == "Twister" then
			-- Rings of wind, wider and wider, that wander around each other.
			for ring = 1, 5 do
				segment(0.2, lean * 0.3)
				round(0.15 + ring * 0.26, 0.13, if ring % 2 == 0 then second else color, if ring == 3 then NEON else PLASTIC, 0.2 + ring * 0.07)
			end
		elseif shape == "Curtain" then
			-- One panel of an aurora: bright below, fading above.
			segment(0.5, lean)
			block(size(0.06, 0.5, 1.04), color, NEON, CFrame.identity, 0.35)
			segment(0.5, 0.05)
			block(size(0.06, 0.5, 1.04), second, NEON, CFrame.identity, 0.72)
		else
			-- "Cubes": a stack that can't hold together.
			for cube = 1, 4 do
				local across = 1.05 - cube * 0.14
				segment(0.25, lean)
				block(size(across, 0.21, across), if cube % 2 == 0 then second else color, if cube % 2 == 0 then NEON else PLASTIC, CFrame.Angles(0, cube * 0.25, 0))
			end
		end
		table.insert(chains, {
			Foot = foot, Segments = segments, High = high * 1.15 + wide, Wide = wide, Phase = phase, Late = (phase * GOLDEN % 1) * 0.35,
			Sway = Columns.Sway or 0, Rate = Columns.Rate or 2, Wave = (Columns.Wave or 0) * high, Float = (Columns.Float or 0) * tall,
			Orbit = if shape == "Twister" then wide * 0.16 else 0, Jump = Columns.Jump,
		})
	end
	if Columns then
		local count = some(Columns.Count)
		local across = toCamera:Cross(Vector3.yAxis)
		for index = 1, count do
			-- Left and right in turn. No two are alike, and they stand in no line.
			local side = if index % 2 == 0 then -1 else 1
			local onSide = if side > 0 then (count + 1) // 2 else count // 2
			local spread, other = index * GOLDEN % 1, index * 0.382 % 1
			local angle = away + side * (NEAREST + (FURTHEST - NEAREST) * ((index + 1) // 2 - 0.5) / onSide)
			local far = reach * (1.08 + 0.26 * spread)
			-- Where the lane is too narrow it stands further back instead of inside the creature.
			local z = sideOf(home.Z + math.sin(angle) * far)
			local back = math.sqrt(math.max(far * far - (z - home.Z) ^ 2, 0))
			local x = math.clamp(home.X + (if math.cos(away) < 0 then -back else back), GameConfig.PlatformEdge + 4, show.WallX + 6)
			local at = Vector3.new(x, floor, z)
			local out = (at - home) * Vector3.new(1, 0, 1)
			if out.Magnitude < reach * 0.8 then
				continue
			end
			local foot = CFrame.fromMatrix(at, toCamera, Vector3.yAxis) * CFrame.Angles(0, if out:Dot(across) < 0 then math.pi else 0, 0) * CFrame.Angles(0, (other - 0.5) * 0.7, 0)
			local high = tall * Columns.Tall * (0.68 + 0.5 * spread)
			local wide = tall * Columns.Wide * (0.8 + 0.4 * other)
			local color, second = colors[(index - 1) % #colors + 1], colors[index % #colors + 1]
			if Columns.Shape == "Flame" then
				color, second = colors[1], colors[3] -- the same fire everywhere, only its core is brighter
			elseif Columns.Shape == "Lava" then
				color, second = colors[1], colors[2] -- rock; the third colour is the lava
			end
			if Columns.Shape == "Curtain" then
				for panel = -1, 1 do -- hung in folds
					column(foot * CFrame.new(0, 0, panel * wide * 0.96) * CFrame.Angles(0, if panel == 0 then -0.35 else 0.35, 0), high * (1 - 0.14 * math.abs(panel + 0.4)), wide, color, second, index * 1.3 + panel * 0.7)
				end
			else
				column(foot, high, wide, color, second, index * 1.3)
			end
		end
	end

	-- FALLING OR RISING pieces, over and over from top to ground.
	local Fall = theme.Fall
	if Fall then
		local count = some(Fall.Count)
		for index = 1, count do
			local angle = away + (2 * (index - 0.5) / count - 1) * OPEN
			local far = reach * (0.6 + 0.6 * (index * GOLDEN % 1))
			local size = tall * Fall.Size * (0.7 + 0.6 * (index * 0.382 % 1))
			local part = make(Fall.Shape, size, colors[index % #colors + 1], index % 2 == 0)
			part.Transparency = Fall.Clear or 0
			add(part, {
				Fall = true, X = home.X + math.cos(angle) * far, Z = sideOf(home.Z + math.sin(angle) * far),
				From = index * GOLDEN % 1, Speed = Fall.Speed * (0.8 + 0.4 * (index % 3) / 2) / (tall * 1.25), Phase = index * 2.1,
			})
		end
	end

	-- PIECES THAT CIRCLE IT, each at its own height.
	local Swirl = theme.Swirl
	if Swirl then
		local count = some(Swirl.Count)
		for index = 1, count do
			local size = tall * Swirl.Size * (0.7 + 0.6 * (index * 0.382 % 1))
			local part = make(Swirl.Shape, size, colors[(index - 1) % #colors + 1], index % 2 == 0)
			add(part, {
				Swirl = true, Angle = index / count * math.pi * 2, Far = reach * (0.85 + 0.35 * (index * GOLDEN % 1)),
				Y = tall * (0.1 + 0.85 * (index * 0.382 % 1)), Speed = Swirl.Speed * (0.8 + 0.4 * (index % 3) / 2), Phase = index * 1.7,
			})
		end
	end

	-- A RING of bricks that heave out of the ground and sink back, further and further out.
	local bricks = some(Mythic.RingBricks)
	for index = 1, bricks do
		local size = tall * 0.045 * (0.75 + 0.5 * (index * GOLDEN % 1))
		local part = make("Block", size, colors[index % #colors + 1], index % 3 == 0)
		add(part, { Ring = true, Angle = index / bricks * math.pi * 2, Size = size })
	end

	-- PARTICLES out of the ground behind and beside it.
	local Motes = theme.Motes
	local emitter: ParticleEmitter? = nil
	if Motes then
		local bed = prop(Vector3.new(reach * 1.5, 1, math.min(reach * 2, LANE * 2)), WHITE, PLASTIC)
		bed.Transparency = 1
		bed.CFrame = CFrame.new(home.X - toCamera.X * reach * 0.6, floor + (if Motes.Up < 0 then tall else 1), home.Z * 0.5)
		local made = Instance.new("ParticleEmitter")
		local smoke = Motes.Texture == "Smoke"
		made.Texture = TEXTURES[Motes.Texture]
		made.Color = ColorSequence.new(colors[2], colors[1])
		made.LightEmission = if smoke then 0.15 else 0.8
		made.Size = if smoke then NumberSequence.new(Motes.Size, Motes.Size * 2)
			else NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, Motes.Size), NumberSequenceKeypoint.new(1, 0) })
		made.Transparency = if smoke then NumberSequence.new(0.6, 1) else NumberSequence.new(0, 0.3)
		made.Lifetime = NumberRange.new(1.2, 2.2)
		made.Speed = NumberRange.new(math.abs(Motes.Up) * 0.6, math.abs(Motes.Up))
		made.EmissionDirection = if Motes.Up < 0 then Enum.NormalId.Bottom else Enum.NormalId.Top
		made.SpreadAngle = Vector2.new(14, 14)
		made.Acceleration = Vector3.new(0, 0, Motes.Side or 0)
		made.RotSpeed = NumberRange.new(-90, 90)
		made.Rate = Motes.Rate * amount
		made.Enabled = false
		made.Parent = bed
		bed.Parent = folder
		emitter = made
	end

	local set: any = { Quake = theme.Quake or 0, Bolts = theme.Bolts or 0 }
	function set.land()
		started, goal, ringAge = true, Mythic.Columns, 0
		if emitter then
			emitter.Enabled = true
		end
	end
	function set.rise()
		if not started then
			set.land()
		end
		goal, ringAge = 1, 0
	end
	function set.step(dt: number, turn: number)
		if not started then
			return
		end
		age += dt
		ringAge += dt
		shown = math.min(shown + dt / 0.5, 1)
		up += (goal - up) * (1 - math.exp(-dt * 3.5))
		local ring = math.min(ringAge / Mythic.RingTime, 1)
		local ringAt = reach * (0.3 + 0.9 * (1 - (1 - ring) ^ 2))
		for _, item in chains do
			-- Each comes a little later than the last.
			local wait = item.Late * (1 - up)
			local s = math.clamp((up - wait) / (1 - wait), 0, 1)
			local at = item.Foot * CFrame.new(0, item.High * (s - 1) * 1.1 - 0.5 + (item.Float + math.sin(age * 1.6 + item.Phase) * item.Wave) * s, 0)
			for step, segment in item.Segments do
				-- Two waves of different speed, stronger further up: it never looks like a pendulum.
				local time = age * item.Rate + item.Phase - step * 0.9
				local sway = (math.sin(time) + 0.45 * math.sin(time * 2.7)) * item.Sway * segment.Loose
				at *= CFrame.Angles(segment.Bend + sway, 0, 0)
				local shift = at
				if item.Orbit > 0 then
					shift = at * CFrame.new(math.cos(time) * item.Orbit, 0, math.sin(time) * item.Orbit)
				elseif item.Jump then
					shift = at * CFrame.new(0, 0, math.noise(math.floor(age / item.Jump + item.Phase) * 7.3, step * 3.1) * item.Wide * 1.6)
				end
				for index = segment.First, segment.Last do
					places[index] = shift * pieces[index].Offset
				end
				at *= CFrame.new(0, segment.Long * (1 + sway * 0.7), 0)
			end
		end
		for index, item in pieces do
			if item.Held then
				continue -- part of a column
			end
			local clear = 1 - (1 - item.Clear) * shown
			if item.Fall then
				local s = (item.From + age * item.Speed) % 1 -- 0 at the top; it runs backwards for what rises
				local sway = math.sin(age * 1.3 + item.Phase) * tall * 0.02
				places[index] = CFrame.new(item.X + sway, floor + tall * 1.25 * (1 - s), item.Z) * CFrame.Angles(age * 1.4 + item.Phase, item.Phase, age * 0.9)
				-- Soft at both ends, so nothing pops in or out.
				clear = 1 - (1 - clear) * math.clamp(math.min(s, 1 - s) * 12, 0, 1)
			elseif item.Swirl then
				local time = if Swirl.Jump then math.floor(age / Swirl.Jump + item.Phase) * Swirl.Jump * 3 else age
				local angle = item.Angle + time * item.Speed - turn
				local y = item.Y + math.sin(time * 1.1 + item.Phase) * tall * 0.05
				local spin = if Swirl.Jump then 0 else age * 1.2 + item.Phase
				places[index] = CFrame.new(home.X + math.cos(angle) * item.Far, floor + y, sideOf(home.Z + math.sin(angle) * item.Far)) * CFrame.Angles(spin, -angle, spin * 0.6)
			else
				local z = home.Z + math.sin(item.Angle) * ringAt
				if ring < 1 and math.abs(z) < LANE then
					local y = floor + item.Size * (1.1 * math.sin(math.pi * ring) - 0.6)
					places[index] = CFrame.new(home.X + math.cos(item.Angle) * ringAt, y, z) * CFrame.Angles(0.5, -item.Angle, 0.4)
				else
					places[index] = hidden
				end
				clear = item.Clear
			end
			if clear ~= item.Drawn and (math.abs(clear - item.Drawn) > 0.04 or clear == item.Clear or clear >= 1) then
				item.Drawn = clear
				parts[index].Transparency = clear
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	return set
end

return MythicEntrance
