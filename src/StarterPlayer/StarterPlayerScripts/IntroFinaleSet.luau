--!strict
-- IntroFinaleSet: what is around the four creatures of the intro's finale: the explosion, the
-- marble islands on their clouds, what comes up with each creature, and the light behind it.
-- All of it is built once and placed by the time alone. Sizes are shares of a creature's height.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("IntroConfig"))
local prop = require(script.Parent:WaitForChild("HatchProp"))

local IntroFinaleSet = {}

local rgb, v = Color3.fromRGB, Vector3.new
local WHITE = Color3.new(1, 1, 1)
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local TAU = math.pi * 2
local AWAY = CFrame.new(9880, -450, 0) -- where parts wait
local CIRCLE = 4 / 3 * math.tan(math.pi / 8) -- makes four beams a circle, in radii
local TEXTURES = {
	Spark = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
}
local MARBLE, MARBLE_LOW = rgb(255, 252, 244), rgb(204, 192, 212)
local GOLD = rgb(255, 184, 40)
local CLOUD = { rgb(186, 216, 255), rgb(250, 252, 255), rgb(222, 236, 255) }

local ISLAND = 0.53 -- radius of the marble
local ISLANDS = { From = 0.12, Each = 0.09, Seconds = 0.55, Deep = 150 } -- seconds after the explosion, studs
local BEHIND = 0.85 -- how far behind the creature its light is
local BLAST = { Seconds = 1.05, Radius = 62, Reach = 300, Shards = 22 }
local GRAVITY = 3.4 -- heights a second, twice

-- WHAT COMES UP WITH EACH CREATURE ----------------------------------------------------------
-- Glow: the light behind it. Pool: what it comes out of. Crown: things around the back of its
-- island that shoot up and stay, lower. Chunks: thrown up and out, never to the front.
type Item = { Shape: string?, Size: Vector3, Colors: { Color3 }, Neon: boolean?, Turn: Vector3?, High: number? }
type Theme = {
	Glow: Color3, Pool: Color3, Ring: Color3,
	Crown: { Item }, Lean: number, Chunks: { Item }, Floats: boolean?,
	Motes: { Texture: string, Colors: { Color3 }, Size: number, Up: number, Fall: number },
}
local THEMES: { [string]: Theme } = {
	["Cinderplate Scorpion"] = { -- an eruption
		Glow = rgb(255, 176, 70), Pool = rgb(255, 112, 24), Ring = rgb(255, 150, 40), Lean = 16,
		Crown = {
			{ Shape = "Wedge", Size = v(0.12, 0.34, 0.13), Colors = { rgb(70, 46, 52), rgb(92, 52, 54) } },
			{ Size = v(0.075, 0.26, 0.075), Colors = { rgb(255, 140, 28), rgb(255, 96, 20) }, Neon = true, Turn = v(0, 45, 0) },
		},
		Chunks = {
			{ Size = v(0.075, 0.065, 0.07), Colors = { rgb(70, 46, 52), rgb(48, 36, 46) } },
			{ Size = v(0.045, 0.06, 0.045), Colors = { rgb(255, 150, 30), rgb(255, 200, 70) }, Neon = true },
		},
		Motes = { Texture = "Fire", Colors = { rgb(255, 210, 90), rgb(255, 90, 20) }, Size = 0.07, Up = 0.85, Fall = -0.1 },
	},
	["Starveil Jellyfish"] = { -- a constellation
		Glow = rgb(255, 176, 244), Pool = rgb(112, 84, 224), Ring = rgb(255, 226, 120), Lean = 0,
		Crown = {
			{ Size = v(0.085, 0.085, 0.04), Colors = { rgb(255, 226, 110), rgb(255, 178, 40) }, Neon = true, Turn = v(0, 0, 45), High = 0.24 },
			{ Size = v(0.13, 0.13, 0.05), Colors = { rgb(120, 96, 236), rgb(200, 170, 255) }, Turn = v(0, 0, 45), High = 0.1 },
		},
		Chunks = {
			{ Size = v(0.05, 0.05, 0.03), Colors = { rgb(255, 236, 150), rgb(160, 236, 255) }, Neon = true, Turn = v(0, 0, 45) },
			{ Size = v(0.07, 0.07, 0.035), Colors = { rgb(255, 178, 40), rgb(210, 180, 255) }, Turn = v(0, 0, 45) },
		}, Floats = true,
		Motes = { Texture = "Spark", Colors = { WHITE, rgb(255, 222, 110) }, Size = 0.06, Up = 0.6, Fall = 0.05 },
	},
	["Reefmane Sea Dragon"] = { -- a wave that breaks outward
		Glow = rgb(255, 232, 160), Pool = rgb(60, 196, 236), Ring = rgb(190, 250, 255), Lean = 30,
		Crown = {
			{ Shape = "Wedge", Size = v(0.27, 0.3, 0.13), Colors = { rgb(48, 146, 236), rgb(64, 170, 240) } },
			{ Shape = "Wedge", Size = v(0.22, 0.2, 0.11), Colors = { rgb(214, 246, 255), rgb(150, 226, 255) } },
		},
		Chunks = {
			{ Size = v(0.05, 0.075, 0.05), Colors = { rgb(104, 204, 255), rgb(60, 160, 240) } },
			{ Size = v(0.035, 0.05, 0.035), Colors = { rgb(230, 250, 255), rgb(170, 236, 255) } },
		},
		Motes = { Texture = "Spark", Colors = { WHITE, rgb(120, 226, 255) }, Size = 0.06, Up = 1.15, Fall = 1.7 },
	},
	["Tempest Serpent"] = { -- a thunderhead
		Glow = rgb(206, 130, 255), Pool = rgb(96, 104, 170), Ring = rgb(255, 220, 90), Lean = 0,
		Crown = {
			{ Size = v(0.27, 0.17, 0.2), Colors = { rgb(96, 104, 156), rgb(70, 76, 128) } },
			{ Size = v(0.21, 0.13, 0.17), Colors = { rgb(176, 186, 226), rgb(130, 140, 196) }, High = 0.07 },
		},
		Chunks = {
			{ Size = v(0.09, 0.07, 0.08), Colors = { rgb(120, 130, 186), rgb(80, 86, 140) } },
			{ Size = v(0.055, 0.055, 0.025), Colors = { rgb(255, 214, 60), rgb(214, 130, 255) }, Neon = true, Turn = v(0, 0, 45) },
		},
		Motes = { Texture = "Spark", Colors = { rgb(255, 240, 170), rgb(196, 84, 255) }, Size = 0.055, Up = 0.95, Fall = 0.5 },
	},
}

-- SMALL HELPERS ----------------------------------------------------------------------------
type Move = (part: BasePart, place: CFrame) -> ()

local function make(parent: Instance, item: Item, index: number, scale: number): BasePart
	local part = prop(item.Size * scale, item.Colors[(index - 1) % #item.Colors + 1], if item.Neon then NEON else PLASTIC, item.Shape == "Wedge")
	part.MaterialVariant = if item.Neon then "" else "Stud8"
	part.CFrame = AWAY
	part.Parent = parent
	return part
end
local function drum(parent: Instance, radius: number, thick: number, color: Color3, neon: boolean?): BasePart
	local part = prop(v(thick, radius * 2, radius * 2), color, if neon then NEON else PLASTIC) :: Part
	part.Shape = Enum.PartType.Cylinder
	part.MaterialVariant = if neon then "" else "Stud16"
	part.CFrame = AWAY
	part.Parent = parent
	return part
end
local function hook(parent: Instance, name: string): BasePart
	local part = prop(Vector3.one, WHITE, PLASTIC)
	part.Name, part.Transparency, part.CFrame = name, 1, AWAY
	part.Parent = parent
	return part
end
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- lays a cylinder flat

local function backOut(s: number): number
	s = math.clamp(s, 0, 1) - 1
	return 1 + 2.4 * s ^ 3 + 1.4 * s ^ 2
end

-- Beams that are seen or not. Sequences are only made when it changes enough to notice.
type Light = { Beam: Beam, Clear: number, Drawn: number, Fades: boolean }
local function beamOf(parent: BasePart, a: Attachment, b: Attachment, color: Color3, clear: number, fades: boolean): Light
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Color = ColorSequence.new(color)
	beam.LightInfluence, beam.LightEmission = 0, 0.3
	beam.FaceCamera, beam.Segments, beam.Enabled = true, 1, false
	beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Enum.TextureMode.Stretch, 1, 0
	beam.Parent = parent
	return { Beam = beam, Clear = clear, Drawn = 0, Fades = fades }
end
local function shine(light: Light, amount: number)
	amount = math.clamp(amount, 0, 1)
	if math.abs(amount - light.Drawn) < 0.04 and (amount > 0 or light.Drawn == 0) and (amount < 1 or light.Drawn == 1) then
		return
	end
	light.Drawn = amount
	light.Beam.Enabled = amount > 0
	local clear = 1 - (1 - light.Clear) * amount
	light.Beam.Transparency = if light.Fades then NumberSequence.new(clear, 1) else NumberSequence.new(clear)
end
local function point(parent: BasePart, at: Vector3): Attachment
	local spot = Instance.new("Attachment")
	spot.Position = at
	spot.Parent = parent
	return spot
end

-- A circle of light that lies flat and grows.
type Ring = { Points: { Attachment }, Lights: { Light } }
local function newRing(parent: BasePart, color: Color3): Ring
	local points, lights = {}, {}
	for index = 1, 4 do
		points[index] = point(parent, Vector3.zero)
	end
	for index = 1, 4 do
		local light = beamOf(parent, points[index], points[index % 4 + 1], color, 0.1, false)
		light.Beam.Segments = 12
		lights[index] = light
	end
	return { Points = points, Lights = lights }
end
local function drawRing(ring: Ring, radius: number, wide: number, amount: number)
	if amount > 0 then
		for index, spot in ring.Points do
			local angle = (index - 1) * math.pi / 2
			spot.CFrame = CFrame.fromMatrix(v(math.cos(angle), 0, math.sin(angle)) * radius, v(-math.sin(angle), 0, math.cos(angle)), Vector3.yAxis)
		end
		for _, light in ring.Lights do
			light.Beam.CurveSize0, light.Beam.CurveSize1 = radius * CIRCLE, radius * CIRCLE
			light.Beam.Width0, light.Beam.Width1 = wide, wide
		end
	end
	for _, light in ring.Lights do
		shine(light, amount)
	end
end

-- A fan of light rays around a hook, and a soft cloud of light in the middle.
type Fan = { Hook: BasePart, Rays: { Light }, Cloud: Light, Drawn: number }
local function newFan(parent: Instance, color: Color3, count: number, from: number, reach: number, wide: number, size: number, clear: number): Fan
	local hub = hook(parent, "Light")
	local rays = {}
	for index = 1, count do
		local angle = index / count * TAU
		local way = v(math.sin(angle), math.cos(angle), 0)
		local long = if index % 2 == 0 then 1 else 0.72
		local ray = beamOf(hub, point(hub, way * from), point(hub, way * reach * long), color:Lerp(WHITE, if index % 2 == 0 then 0.55 else 0.2), clear, true)
		ray.Beam.Width0, ray.Beam.Width1 = wide * 0.25, wide
		rays[index] = ray
	end
	local cloud = beamOf(hub, point(hub, v(0, -size / 2, 0)), point(hub, v(0, size / 2, 0)), color, 0.25, false)
	cloud.Beam.Texture = TEXTURES.Smoke
	cloud.Beam.Width0, cloud.Beam.Width1 = size, size
	return { Hook = hub, Rays = rays, Cloud = cloud, Drawn = 0 }
end

-- THE EXPLOSION -------------------------------------------------------------------------------
type Shard = { Part: BasePart, Way: Vector3, Spin: Vector3 }
export type Blast = { At: Vector3, Balls: { BasePart }, Fan: Fan, Hook: BasePart, Ring: Ring, Shards: { Shard }, Sparks: ParticleEmitter, Gone: boolean, Detail: number }

local RAINBOW = { rgb(255, 80, 100), rgb(255, 160, 50), rgb(255, 226, 70), rgb(90, 230, 120), rgb(70, 190, 255), rgb(170, 110, 255), rgb(255, 250, 240) }

function IntroFinaleSet.newBlast(parent: Instance, detail: number): Blast
	local last = { X = Config.Crater.At.X, Y = 20, Z = 0 }
	local at = v(last.X, last.Y, last.Z)
	local rng = Random.new(7)
	local balls = {}
	for index, color in { rgb(255, 214, 90), WHITE } do
		local ball = prop(Vector3.one, color, NEON) :: Part
		ball.Shape, ball.CFrame, ball.Transparency = Enum.PartType.Ball, AWAY, 1
		ball.Parent = parent
		balls[index] = ball
	end
	local shards: { Shard } = {}
	for index = 1, if detail < 0.7 then BLAST.Shards // 2 else BLAST.Shards do
		local size = rng:NextNumber(4, 9)
		local part = prop(v(size, size * rng:NextNumber(0.6, 1.2), size * 0.3), RAINBOW[index % #RAINBOW + 1], PLASTIC, index % 2 == 0)
		part.MaterialVariant, part.CFrame = "Stud4", AWAY
		part.Parent = parent
		table.insert(shards, { Part = part, Way = rng:NextUnitVector() * rng:NextNumber(90, 210) + v(0, 50, 0), Spin = rng:NextUnitVector() * rng:NextNumber(5, 12) })
	end
	local ringHook = hook(parent, "Blast")
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture, sparks.LightEmission, sparks.LightInfluence = TEXTURES.Spark, 0.7, 0
	sparks.Color = ColorSequence.new(WHITE, rgb(255, 210, 90))
	sparks.Size = NumberSequence.new(8, 0)
	sparks.Lifetime, sparks.Speed = NumberRange.new(0.5, 1), NumberRange.new(80, 260)
	sparks.SpreadAngle, sparks.Drag, sparks.Rate, sparks.Enabled = Vector2.new(180, 180), 2, 0, false
	sparks.Parent = ringHook
	return {
		At = at, Balls = balls, Fan = newFan(parent, rgb(255, 224, 120), if detail < 0.7 then 8 else 12, 6, BLAST.Reach, 46, 150, 0.25),
		Hook = ringHook, Ring = newRing(ringHook, rgb(255, 240, 180)), Shards = shards, Sparks = sparks, Gone = true, Detail = detail,
	}
end

function IntroFinaleSet.burstBlast(blast: Blast)
	blast.Hook.CFrame = CFrame.new(blast.At)
	blast.Sparks:Emit(math.floor(60 * blast.Detail))
end

function IntroFinaleSet.stepBlast(blast: Blast, age: number, calm: boolean, move: Move)
	local on = age >= 0 and age < BLAST.Seconds
	if not on then
		if not blast.Gone then
			blast.Gone = true
			for _, ball in blast.Balls do
				ball.Transparency = 1
				move(ball, AWAY)
			end
			for _, shard in blast.Shards do
				move(shard.Part, AWAY)
			end
			drawRing(blast.Ring, 1, 1, 0)
			IntroFinaleSet.fan(blast.Fan, nil, 0, 0, move)
		end
		return
	end
	blast.Gone = false
	local s = age / BLAST.Seconds
	local grown = 1 - (1 - math.min(age / 0.55, 1)) ^ 3
	for index, ball in blast.Balls do
		local size = 2 * BLAST.Radius * grown * (if index == 1 then 1 else 0.7) + 4
		ball.Size = Vector3.one * size
		-- Calm: a soft bubble instead of a white one.
		ball.Transparency = math.clamp((if calm then 0.6 else 0.05) + age / 0.5, 0, 1)
		move(ball, CFrame.new(blast.At))
	end
	for _, shard in blast.Shards do
		local flown = (1 - math.exp(-2.2 * age)) / 2.2
		move(shard.Part, CFrame.new(blast.At + shard.Way * flown * 1.7 - v(0, 70 * age * age, 0)) * CFrame.Angles(shard.Spin.X * age, shard.Spin.Y * age, shard.Spin.Z * age))
	end
	move(blast.Hook, CFrame.new(blast.At))
	drawRing(blast.Ring, 20 + 250 * (1 - (1 - s) ^ 3), 22 * (1 - s) + 1, (1 - s) * (if calm then 0.5 else 1))
	-- The fan faces back along the lane, where the camera is.
	IntroFinaleSet.fan(blast.Fan, CFrame.new(blast.At) * CFrame.Angles(0, -math.pi / 2, 0), age * 0.5, math.min(age * 8, 1) * (1 - s) * (if calm then 0.5 else 1), move)
end

-- Shows a fan at `place` (its Z axis is the way it is seen), turned by `turn`; nil hides it.
function IntroFinaleSet.fan(fan: Fan, place: CFrame?, turn: number, amount: number, move: Move)
	if not place or amount <= 0 then
		if fan.Drawn > 0 then
			fan.Drawn = 0
			for _, ray in fan.Rays do
				shine(ray, 0)
			end
			shine(fan.Cloud, 0)
			move(fan.Hook, AWAY)
		end
		return
	end
	fan.Drawn = amount
	move(fan.Hook, place * CFrame.Angles(0, 0, turn))
	for _, ray in fan.Rays do
		shine(ray, amount)
	end
	shine(fan.Cloud, amount)
end

-- ONE CREATURE'S PLACE ------------------------------------------------------------------------
type Fixed = { Part: BasePart, At: CFrame }
type Crown = { Part: BasePart, At: CFrame, Tall: number, Delay: number }
type Chunk = { Part: BasePart, Angle: number, Out: number, Up: number, Spin: number, Delay: number, Turn: CFrame }
export type Place = {
	Base: CFrame, Height: number, Theme: Theme, Order: number,
	Island: { Fixed }, IslandAt: number, Pool: BasePart, PoolSize: number,
	Crown: { Crown }, CrownUp: boolean, CrownDone: boolean, Chunks: { Chunk }, ChunksDone: boolean,
	Fan: Fan, Hook: BasePart, Ring: Ring, Motes: ParticleEmitter, Detail: number,
	Bolts: { { BasePart } },
}

-- 0 is in front of the creature, half a turn is behind it.
local function around(angle: number, reach: number, high: number): Vector3
	return v(math.sin(angle) * reach, high, -math.cos(angle) * reach)
end

-- base: its feet, looking the way it looks. order: 1 to 4.
function IntroFinaleSet.newPlace(parent: Instance, name: string, base: CFrame, height: number, order: number, detail: number): Place
	local theme = THEMES[name] or THEMES["Starveil Jellyfish"]
	local few = detail < 0.7
	local rng = Random.new(order * 31)
	local h = height

	-- THE ISLAND: marble with a golden rim on a bank of cloud
	local island: { Fixed } = {}
	local function disc(radius: number, thick: number, top: number, color: Color3)
		table.insert(island, { Part = drum(parent, radius * h, thick * h, color), At = CFrame.new(0, (top - thick / 2) * h, 0) * UPRIGHT })
	end
	disc(ISLAND, 0.05, 0, MARBLE)
	disc(ISLAND + 0.025, 0.035, -0.018, GOLD)
	disc(ISLAND * 0.86, 0.12, -0.05, MARBLE_LOW)
	disc(ISLAND * 0.55, 0.12, -0.15, MARBLE_LOW:Lerp(CLOUD[1], 0.4))
	for index = 1, 10 do
		local angle = (index + rng:NextNumber(-0.2, 0.2)) / 10 * TAU
		local wide = rng:NextNumber(0.3, 0.44)
		local part = prop(v(wide, rng:NextNumber(0.13, 0.2), wide * 0.75) * h, CLOUD[index % 3 + 1], PLASTIC)
		part.MaterialVariant, part.CFrame = "Stud16", AWAY
		part.Parent = parent
		-- Its top stays under the marble, so it never covers any feet.
		local top = rng:NextNumber(-0.07, -0.035) - index % 2 * 0.05
		table.insert(island, { Part = part, At = CFrame.new(around(angle, rng:NextNumber(0.55, 0.64), top) * h - v(0, part.Size.Y / 2, 0)) * CFrame.Angles(0, -angle + rng:NextNumber(-0.3, 0.3), 0) })
	end
	local pool = drum(parent, 0.44 * h, 0.2, theme.Pool, true)
	pool.Transparency = 1

	-- WHAT COMES UP WITH IT
	local crown: { Crown } = {}
	local many = if few then 7 else 11
	for index = 1, many do
		local item = theme.Crown[index % #theme.Crown + 1]
		local angle = math.rad(62 + 236 * (index - 1) / (many - 1))
		local part = make(parent, item, index, h * rng:NextNumber(0.85, 1.15))
		local turn = item.Turn or Vector3.zero
		local lean = CFrame.Angles(0, -angle, 0) * CFrame.Angles(math.rad(-theme.Lean), 0, 0)
		table.insert(crown, {
			Part = part, Tall = part.Size.Y / h + (item.High or 0), Delay = 0.02 * math.abs(index - (many + 1) / 2),
			At = CFrame.new(around(angle, ISLAND + 0.07, 0) * h) * lean * CFrame.new(0, -part.Size.Y / 2, 0) * CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z)),
		})
	end
	local chunks: { Chunk } = {}
	for index = 1, if few then 6 else 12 do
		local item = theme.Chunks[index % #theme.Chunks + 1]
		local turn = item.Turn or Vector3.zero
		table.insert(chunks, {
			Part = make(parent, item, index, h * rng:NextNumber(0.8, 1.25)), Angle = math.rad(rng:NextNumber(72, 288)),
			Out = rng:NextNumber(0.35, 0.95), Up = rng:NextNumber(1.35, 2.3), Spin = rng:NextNumber(-9, 9), Delay = index % 4 * 0.05,
			Turn = CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z)),
		})
	end

	-- LIGHT
	local place = hook(parent, "Place")
	local motes = Instance.new("ParticleEmitter")
	local size = theme.Motes.Size * h
	motes.Texture, motes.LightInfluence = TEXTURES[theme.Motes.Texture], 0
	motes.LightEmission = 0.5
	motes.Color = ColorSequence.new(theme.Motes.Colors[1], theme.Motes.Colors[2])
	motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, 0) })
	motes.Lifetime = NumberRange.new(0.9, 1.5)
	motes.Speed = NumberRange.new(theme.Motes.Up * h * 0.5, theme.Motes.Up * h)
	motes.Acceleration = v(0, -theme.Motes.Fall * h, 0)
	motes.Rotation, motes.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-120, 120)
	motes.SpreadAngle, motes.EmissionDirection = Vector2.new(20, 20), Enum.NormalId.Top
	motes.Rate, motes.Enabled = 9 * detail, false
	-- Behind the creature, so that none is ever between the camera and its face.
	local back = hook(parent, "Motes")
	back.Size = v(1.1, 0.02, 0.12) * h
	motes.Parent = back
	table.insert(island, { Part = back, At = CFrame.new(0, 0.01 * h, 0.5 * h) })

	local bolts: { { BasePart } } = {}
	if name == "Tempest Serpent" then
		for bolt = 1, 2 do
			local pieces: { BasePart } = {}
			for _ = 1, 6 do
				local piece = prop(Vector3.one, rgb(255, 244, 200), NEON)
				piece.CFrame, piece.Transparency = AWAY, 1
				piece.Parent = parent
				table.insert(pieces, piece)
			end
			bolts[bolt] = pieces
		end
	end
	return {
		Base = base, Height = h, Theme = theme, Order = order,
		Island = island, IslandAt = -1, Pool = pool, PoolSize = 0,
		Crown = crown, CrownUp = false, CrownDone = false, Chunks = chunks, ChunksDone = true,
		Fan = newFan(parent, theme.Glow, if few then 7 else 10, 0.3 * h, 1.25 * h, 0.34 * h, 1.75 * h, 0.5),
		Hook = place, Ring = newRing(place, theme.Ring), Motes = motes, Detail = detail,
		Bolts = bolts,
	}
end

-- Throws its sparkles up. share: 1 as it rises, less later.
function IntroFinaleSet.burst(place: Place, share: number)
	place.Motes:Emit(math.floor(26 * place.Detail * share))
end

-- Lightning beside the creature, never in front of it. It fades and does not flicker.
local BOLTS = { { At = 0.14, Angle = 118 }, { At = 0.52, Angle = -122 } } -- seconds after it rises, degrees
local BOLT_TIME = 0.34
local function drawBolts(place: Place, age: number, calm: boolean, move: Move)
	for index, pieces in place.Bolts do
		local given = BOLTS[index]
		local s = (age - given.At) / BOLT_TIME
		local on = s >= 0 and s < 1 and not calm
		for step, piece in pieces do
			if on then
				local rng = Random.new(index * 100 + step)
				local before = Random.new(index * 100 + step - 1)
				local function corner(random: Random, at: number): Vector3
					local loose = if at == 0 or at == #pieces then 0 else 0.13
					return around(math.rad(given.Angle), 0.78, 1.75 * (1 - at / #pieces)) + v(random:NextNumber(-loose, loose), 0, random:NextNumber(-loose, loose))
				end
				local from, to = place.Base * (corner(before, step - 1) * place.Height), place.Base * (corner(rng, step) * place.Height)
				local thick = place.Height * 0.03 * (1 - s * 0.7)
				piece.Size = v(thick, thick, (to - from).Magnitude + thick)
				piece.Transparency = s * s
				move(piece, CFrame.lookAt((from + to) / 2, to))
			elseif piece.Transparency < 1 then
				piece.Transparency = 1
				move(piece, AWAY)
			end
		end
	end
end

-- since: seconds since the explosion. age: since this creature rose. shown: it can be seen now.
-- roar: seconds since its last roar began. time: of the intro.
function IntroFinaleSet.stepPlace(place: Place, since: number, age: number, shown: boolean, roar: number, time: number, calm: boolean, move: Move)
	local base, h = place.Base, place.Height

	-- The islands come up out of the light, one after the other.
	local up = if since < ISLANDS.From then 0 else math.clamp((since - ISLANDS.From - ISLANDS.Each * (place.Order - 1)) / ISLANDS.Seconds, 0, 1)
	if up ~= place.IslandAt then
		place.IslandAt = up
		local drop = v(0, ISLANDS.Deep * (1 - (if calm then up else backOut(up))), 0)
		for _, item in place.Island do
			move(item.Part, if up > 0 then (base - drop) * item.At else AWAY)
		end
	end

	-- The pool it comes out of opens just before, and stays as a thin ring of colour.
	local wide = if age < -0.12 then 0 elseif age < 0.9 then math.clamp((age + 0.12) / 0.16, 0, 1) else math.max(1 - (age - 0.9) * 4, 0.55)
	if wide ~= place.PoolSize then
		place.PoolSize = wide
		place.Pool.Size = v(0.3, 0.88 * h * wide, 0.88 * h * wide)
		place.Pool.Transparency = if wide > 0 then 0.15 else 1
		move(place.Pool, if wide > 0 then base * CFrame.new(0, 0.05, 0) * UPRIGHT else AWAY)
	end

	-- The crown shoots up and settles lower.
	local still = age > 1.4
	if not shown then
		-- In another creature's shot it could stand right in front of the camera.
		if place.CrownUp then
			place.CrownUp, place.CrownDone = false, false
			for _, item in place.Crown do
				move(item.Part, AWAY)
			end
		end
	elseif not (still and place.CrownDone) then
		place.CrownUp, place.CrownDone = true, still
		for _, item in place.Crown do
			local a = age - item.Delay
			local high = backOut(a / 0.26) * (1 - 0.38 * math.clamp((a - 0.4) / 0.6, 0, 1))
			move(item.Part, base * CFrame.new(0, (item.Tall * math.max(high, 0) - 0.06) * h, 0) * item.At)
		end
	end

	-- Things that fly out of it. They are gone before the next creature rises.
	if age >= 0 and age < 1.15 and shown then
		place.ChunksDone = false
		for _, chunk in place.Chunks do
			local a = age - chunk.Delay
			if a <= 0 then
				move(chunk.Part, AWAY)
			else
				local at: Vector3
				if place.Theme.Floats then
					-- Stars wind outward and upward, slower and slower.
					local far = 1 - math.exp(-3 * a)
					at = around(chunk.Angle + far * 0.5, 0.35 + chunk.Out * 0.75 * far, chunk.Up * 0.62 * far)
				else
					at = around(chunk.Angle, 0.4 + chunk.Out * a, chunk.Up * a - GRAVITY / 2 * a * a)
				end
				local fade = math.clamp((a - 0.75) / 0.3, 0, 1)
				if math.abs(chunk.Part.Transparency - fade) > 0.05 then
					chunk.Part.Transparency = fade
				end
				local turn = if calm then 0 else chunk.Spin * a
				move(chunk.Part, base * CFrame.new(at * h) * (if place.Theme.Floats then CFrame.identity else CFrame.Angles(turn, turn * 0.7, 0)) * chunk.Turn)
			end
		end
	elseif not place.ChunksDone then
		place.ChunksDone = true
		for _, chunk in place.Chunks do
			chunk.Part.Transparency = 0
			move(chunk.Part, AWAY)
		end
	end
	drawBolts(place, if shown then age else -1, calm, move)

	-- Light behind it, a ring over the ground with every roar.
	local lit = if shown then math.clamp((age - 0.05) / 0.4, 0, 1) else 0
	IntroFinaleSet.fan(place.Fan, if shown then base * CFrame.new(0, 0.55 * h, BEHIND * h) else nil, time * (if calm then 0.05 else 0.16) * (if place.Order % 2 == 0 then -1 else 1), lit, move)
	local s = roar / 0.75
	local ringed = shown and s >= 0 and s < 1
	if ringed then
		move(place.Hook, base * CFrame.new(0, 0.015 * h, 0))
	end
	drawRing(place.Ring, (0.35 + 0.7 * (1 - (1 - math.clamp(s, 0, 1)) ^ 3)) * h, 0.07 * h * (1 - math.clamp(s, 0, 1)) + 0.2, if ringed then 1 - s else 0)
	if place.Motes.Enabled ~= shown then
		place.Motes.Enabled = shown
		if not shown then
			place.Motes:Clear()
		end
	end
end

return IntroFinaleSet
