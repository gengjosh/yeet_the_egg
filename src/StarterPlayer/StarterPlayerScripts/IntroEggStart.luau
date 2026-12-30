--!strict
-- IntroEggStart: the first ten seconds of the intro. The comet and the clouds it breaks through,
-- the slam and its dust, the energy, cracks and stones of the charge, and the launch.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("IntroConfig"))
local Kit = require(script.Parent:WaitForChild("IntroEggKit"))

local IntroEggStart = {}

local rgb, v = Color3.fromRGB, Vector3.new
local WHITE = Color3.new(1, 1, 1)
local NEON = Enum.Material.Neon
local Events = Config.Events

local COMET = {
	Size = 25, Small = 0.24, -- studs; its size as it hits the pad, so it doesn't swallow the camera
	Colors = { rgb(255, 120, 20), rgb(255, 170, 30), rgb(240, 66, 40) }, Core = rgb(255, 200, 60),
	Fins = 6, Turn = 7,
}
-- Its tails: wide and dark outside, thin and light inside, so it shows in front of a bright sky.
local TAILS = {
	{ Width = 24, Long = 135, Color = rgb(196, 30, 150), Clear = 0.35 },
	{ Width = 16, Long = 112, Color = rgb(255, 84, 20), Clear = 0.15 },
	{ Width = 7, Long = 84, Color = rgb(255, 236, 130), Clear = 0 },
}
local CLOUDS = { Count = 11, From = 0.08, To = 0.95, Size = 25, Push = 40, Reach = 260 } -- shares of the comet's first stretch; studs
local DUST = { Count = 36, Size = 2, Speed = 13, Time = 0.8, Colors = { rgb(236, 214, 178), rgb(214, 184, 142), rgb(250, 238, 214) } }
local CRACKS = { Count = 8, Joints = 3, Long = 3.4, Glow = rgb(255, 122, 24), Edge = rgb(70, 40, 44) }
local STONES = { Count = 16, Near = 3.6, Far = 9.5, From = 160, To = 335 } -- degrees: away from the camera's side
local ORBS = { Count = 7, Reach = 7, Rounds = 1.4, Pace = 0.75, Colors = { rgb(255, 214, 60), rgb(90, 230, 255), rgb(255, 120, 40) } }
local LEAVE = 10 -- when the last of it goes

local comet: BasePart? = nil
local cometParts: { any } = {}
local tails: { any } = {}
local sparks: ParticleEmitter? = nil
local clouds: { any } = {}
local dust: { any } = {}
local cracks: { any } = {}
local stones: { any } = {}
local orbs: { any } = {}
local halos: { Kit.Circle } = {}
local pull: ParticleEmitter? = nil
local pullPart: BasePart? = nil
local charging = false
local lastComet: Vector3? = nil
local lastWay = v(-1, 0, 0)

local function buildComet()
	-- A faceted ball: three blocks turned into each other, with fins swept back.
	for index = 1, 3 do
		local size = Vector3.one * COMET.Size * 0.72
		table.insert(cometParts, { Part = Kit.part(size, COMET.Colors[index]), Size = size, At = CFrame.Angles(index * 0.9, index * 0.55, index * 1.3) })
	end
	local core = Vector3.one * COMET.Size * 0.62
	table.insert(cometParts, { Part = Kit.part(core, COMET.Core, NEON), Size = core, At = CFrame.new(-COMET.Size * 0.3, 0, 0) * CFrame.Angles(0.8, 0.6, 0) })
	for index = 1, COMET.Fins do
		for side = 0, 1 do
			local size = v(3, COMET.Size * (if index % 2 == 0 then 1.25 else 0.9), 4)
			table.insert(cometParts, {
				Part = Kit.part(size, if index % 2 == 0 then rgb(255, 190, 40) else rgb(236, 50, 60), nil, "Wedge"), Size = size,
				At = CFrame.Angles(index / COMET.Fins * math.pi * 2, 0, 0) * CFrame.new(COMET.Size * 0.1, COMET.Size * 0.3, 0) * CFrame.Angles(0, 0, math.rad(-62)) * CFrame.Angles(0, side * math.pi, 0) * CFrame.new(0, size.Y / 2, -2),
			})
		end
	end
	for _, tail in TAILS do
		local from, to = Kit.point(), Kit.point()
		table.insert(tails, { Look = tail, From = from, To = to, Beam = Kit.beam(from, to, {
			Segments = 4, Color = ColorSequence.new(tail.Color), Width0 = tail.Width, Width1 = 0,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, tail.Clear), NumberSequenceKeypoint.new(0.45, tail.Clear + 0.25), NumberSequenceKeypoint.new(1, 1) }),
		}) })
	end
	local body = Kit.part(Vector3.one * COMET.Size * 0.8, WHITE)
	body.Transparency = 1
	comet = body
	sparks = Kit.emitter(body, "Spark", {
		LockedToPart = true, EmissionDirection = Enum.NormalId.Right, SpreadAngle = Vector2.new(24, 24), Rate = 70 * Kit.quality, Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(50, 110), Size = Kit.fade(5), Color = ColorSequence.new(rgb(255, 236, 130), rgb(255, 80, 60)), LightEmission = 0.4,
	})
end

local function buildClouds(random: Random)
	local first, second = Config.Comet[1], Config.Comet[2]
	for index = 1, CLOUDS.Count do
		local s = CLOUDS.From + (CLOUDS.To - CLOUDS.From) * index / CLOUDS.Count
		local middle = v(first.X, first.Y, first.Z):Lerp(v(second.X, second.Y, second.Z), s)
		local angle = index * 2.399
		local out = v(0, math.cos(angle), -math.abs(math.sin(angle))) -- away from the camera's side
		-- Every third one is right in its way.
		local place = middle + out * (if index % 3 == 1 then 9 else random:NextNumber(48, 105))
		local cloud = Kit.group()
		for puff = 1, 5 do
			local size = v(random:NextNumber(0.8, 1.3), random:NextNumber(0.5, 0.8), random:NextNumber(0.8, 1.2)) * CLOUDS.Size * (if puff == 1 then 1 else 0.66)
			local at = if puff == 1 then Vector3.zero else v(math.cos(puff * 1.6), random:NextNumber(-0.25, 0.3), math.sin(puff * 1.6)) * CLOUDS.Size * 0.62
			Kit.add(cloud, size, if puff % 2 == 0 then rgb(226, 238, 252) else WHITE, CFrame.new(at) * CFrame.Angles(0, random:NextNumber(0, 1.5), 0))
		end
		table.insert(clouds, { Root = cloud.Root, Place = place, Out = out, Turn = random:NextNumber(-1.5, 1.5) })
	end
end

local function buildPad(random: Random)
	for index = 1, math.max(math.ceil(DUST.Count * Kit.quality), 20) do
		local size = Vector3.one * DUST.Size * random:NextNumber(0.7, 1.15)
		-- The first ones stay in the middle: they hide the player.
		local still = index <= 14
		local angle = index * 2.399
		table.insert(dust, {
			Part = Kit.part(size, DUST.Colors[index % 3 + 1], Enum.Material.SmoothPlastic, "Ball"), Size = size, Life = DUST.Time * random:NextNumber(0.72, 1),
			From = if still then v(math.cos(angle) * 0.9, 0.5 + index * 0.4, math.sin(angle) * 0.9) else v(math.cos(angle), 0.6, math.sin(angle)),
			Way = v(math.cos(angle), if still then 0.3 else 0.22, math.sin(angle)) * DUST.Speed * (if still then 0.35 else random:NextNumber(0.7, 1.2)),
			Turn = random:NextUnitVector(), Spin = random:NextNumber(1, 4),
		})
	end
	for index = 1, CRACKS.Count do
		local angle = (index + random:NextNumber(-0.25, 0.25)) / CRACKS.Count * math.pi * 2
		local at = v(math.cos(angle), 0, math.sin(angle)) * 0.9
		for joint = 1, CRACKS.Joints do
			local bend = angle + (if joint % 2 == 0 then 1 else -1) * random:NextNumber(0.25, 0.6)
			local way = v(math.cos(bend), 0, math.sin(bend))
			local long, wide = CRACKS.Long * random:NextNumber(0.75, 1.15), 0.55 - joint * 0.12
			local start = 4.35 + (joint - 1) * 0.75 + random:NextNumber(0, 0.5)
			for layer = 1, 2 do
				table.insert(cracks, {
					Part = Kit.part(v(0.1, 0.1, 0.1), if layer == 1 then CRACKS.Edge else CRACKS.Glow, if layer == 1 then nil else NEON),
					From = at, Way = way, Long = long, Wide = if layer == 1 then wide + 0.35 else wide, High = if layer == 1 then 0.08 else 0.14, Start = start, Grown = -1,
				})
			end
			at += way * long * 0.96
		end
	end
	for index = 1, math.max(math.ceil(STONES.Count * Kit.quality), 8) do
		local angle = math.rad(random:NextNumber(STONES.From, STONES.To))
		local far = random:NextNumber(STONES.Near, STONES.Far)
		local size = v(random:NextNumber(0.6, 1), random:NextNumber(0.5, 0.9), random:NextNumber(0.6, 1)) * random:NextNumber(0.5, 1.4)
		table.insert(stones, {
			Part = Kit.part(size, if index % 3 == 0 then rgb(150, 156, 176) elseif index % 3 == 1 then rgb(122, 92, 72) else rgb(98, 104, 128)),
			Out = v(math.cos(angle), 0, math.sin(angle)), Far = far, High = random:NextNumber(1.2, 6), Start = random:NextNumber(4.5, 6.2), Seed = index, Turn = random:NextUnitVector(),
		})
	end
end

local function buildCharge()
	for index = 1, ORBS.Count do
		local color = ORBS.Colors[index % #ORBS.Colors + 1]
		local from, to = Kit.point(), Kit.point()
		table.insert(orbs, { Part = Kit.part(Vector3.one * 0.42, color, NEON), From = from, To = to, Beam = Kit.beam(from, to, {
			Segments = 6, Color = ColorSequence.new(color), Width0 = 0.4, Width1 = 0, Transparency = NumberSequence.new(0.1, 1),
		}) })
	end
	for _ = 1, 2 do
		table.insert(halos, Kit.circle())
	end
	local ball = Kit.part(Vector3.one * 9, WHITE)
	ball.Transparency = 1
	pullPart = ball
	pull = Kit.emitter(ball, "Spark", {
		Shape = Enum.ParticleEmitterShape.Sphere, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, LockedToPart = true,
		Rate = 0, Lifetime = NumberRange.new(0.34), Speed = NumberRange.new(12.5), Size = Kit.fade(0.7), Color = ColorSequence.new(rgb(120, 236, 255), rgb(255, 214, 70)), LightEmission = 0.5,
	})
end

function IntroEggStart.build()
	charging, lastComet, lastWay = false, nil, v(-1, 0, 0)
	local random = Random.new(7)
	buildComet()
	buildClouds(random)
	buildPad(random)
	buildCharge()
	local floor = CFrame.new(Config.Pad + v(0, 0.4, 0))
	-- The slam.
	for wave = 1, (if Kit.calm then 1 else 3) do
		Kit.wave({ At = Events.Slam + (wave - 1) * 0.07, Place = floor, Radius = 14 + wave * 12, Time = 0.6, Width = 2.2, Color = if wave == 2 then WHITE else rgb(255, 150, 40) })
	end
	Kit.spray({ At = Events.Slam, From = Config.Pad + v(0, 0.6, 0), Count = 30, Colors = { rgb(122, 92, 72), rgb(150, 156, 176), rgb(255, 130, 30) }, Size = 1.2, Speed = 34, Life = 0.9, Gravity = 80, Spread = v(5, 0, 5), Up = true })
	-- The release: along the ground, and rings that the egg shoots through.
	Kit.wave({ At = Events.Release, Place = floor, Radius = 44, Time = 0.7, Width = 2.8, Color = rgb(255, 214, 80) })
	local along = CFrame.Angles(0, 0, math.pi / 2)
	for wave = 0, (if Kit.calm then 0 else 2) do
		Kit.wave({ At = Events.Release + wave * 0.07, Place = CFrame.new(Config.Pad + v(4 + wave * 4, 4.4 + wave * 0.6, 0)) * along, Radius = 7 + wave * 4, Time = 0.55, Width = 1.3, Color = if wave == 1 then WHITE else rgb(255, 130, 40) })
	end
	Kit.spray({ At = Events.Release, From = Config.Pad + v(2, 1, 0), Count = 24, Colors = { rgb(255, 180, 40), rgb(255, 100, 30), rgb(150, 156, 176) }, Size = 0.9, Speed = 26, Life = 1.1, Gravity = 30, Drift = v(8, 4, 0), Spread = v(4, 1, 6) })
end

local function stepComet(at: Vector3?, clock: number)
	local body, dots = comet, sparks
	if not body or not dots then
		return
	end
	dots.Enabled = at ~= nil
	if not at then
		if lastComet then
			lastComet = nil
			dots:Clear()
			for _, item in cometParts do
				Kit.hide(item.Part)
			end
			for _, tail in tails do
				tail.Beam.Enabled = false
			end
		end
		return
	end
	if lastComet and (at - lastComet).Magnitude > 0.5 then
		lastWay = (at - lastComet).Unit
	end
	lastComet = at
	local scale = 1 - (1 - COMET.Small) * math.clamp((clock - Events.Slam + 0.3) / 0.3, 0, 1)
	-- X points back along its tail.
	local up = lastWay:Cross(Vector3.zAxis).Unit
	local place = CFrame.fromMatrix(at, -lastWay, up)
	local rolled = place * CFrame.Angles(clock * COMET.Turn, 0, 0)
	for _, item in cometParts do
		if scale < 1 then
			item.Part.Size = item.Size * scale
		end
		Kit.move(item.Part, rolled * CFrame.new(item.At.Position * scale) * item.At.Rotation)
	end
	Kit.move(body, place)
	for index, tail in tails do
		local long = tail.Look.Long * scale
		tail.From.CFrame = place * CFrame.new(1 - index, 0, 0)
		tail.To.CFrame = place * CFrame.new(long, math.sin(clock * 9 + index * 2) * 2, 0)
		tail.Beam.CurveSize0, tail.Beam.CurveSize1 = long * 0.33, long * 0.33
		tail.Beam.Width0 = tail.Look.Width * scale
		tail.Beam.Enabled = true
	end
end

local function stepClouds(at: Vector3?)
	for _, cloud in clouds do
		if not at or at.X < Config.Comet[2].X - 900 then
			Kit.hide(cloud.Root)
		else
			-- They are thrown aside as it passes.
			local s = Kit.out((cloud.Place.X - at.X) / CLOUDS.Reach)
			Kit.move(cloud.Root, CFrame.new(cloud.Place + cloud.Out * s * CLOUDS.Push) * CFrame.Angles(cloud.Turn * s, cloud.Turn, 0))
		end
	end
end

local function stepPad(clock: number)
	local age = clock - Events.Slam
	for _, puff in dust do
		local left = 1 - age / puff.Life
		if age < 0 or left <= 0 then
			Kit.hide(puff.Part)
		else
			puff.Part.Size = puff.Size * (if age < 0.08 then 0.7 + age * 4 else math.min(left * 1.7, 1.02))
			local far = (1 - math.exp(-age * 3)) / 3 -- quick at first, then it hangs
			Kit.move(puff.Part, CFrame.new(Config.Pad + puff.From + puff.Way * far * 1.6) * CFrame.fromAxisAngle(puff.Turn, puff.Spin * age))
		end
	end
	for _, crack in cracks do
		local grown = if clock < LEAVE then Kit.out((clock - crack.Start) / 0.5) else 0
		if grown <= 0 then
			Kit.hide(crack.Part)
			crack.Grown = 0
		elseif grown ~= crack.Grown then
			crack.Grown = grown
			local long = crack.Long * grown
			crack.Part.Size = v(crack.Wide, crack.High, long)
			local middle = Config.Pad + crack.From + crack.Way * (long / 2) + v(0, 0.02, 0)
			Kit.move(crack.Part, CFrame.lookAlong(middle, crack.Way))
		end
	end
	-- The stones rise, hang there in the silence and are blown away by the shot.
	local calm = math.min(clock, Events.Silence)
	local blown = math.max(clock - Events.Release, 0)
	for _, stone in stones do
		local s = Kit.smooth((calm - stone.Start) / 1.6)
		if s <= 0 or blown > 1.4 then
			Kit.hide(stone.Part)
		else
			local out = stone.Far + blown * 22
			local high = stone.High * s + math.sin(calm * 2.4 + stone.Seed) * 0.25 * s + blown * 7 - blown * blown * 16
			Kit.move(stone.Part, CFrame.new(Config.Pad + stone.Out * out + v(0, math.max(high, -0.2), 0)) * CFrame.fromAxisAngle(stone.Turn, calm * 0.9 + stone.Seed + blown * 6))
		end
	end
end

-- cup: where the egg sits. Everything spirals into it, faster and faster, and then it stops.
local function stepCharge(clock: number, cup: Vector3?, size: number)
	local on = cup ~= nil and clock >= Events.Charge and clock < Events.Release
	local ball, dots = pullPart, pull
	local now = math.min(clock, Events.Silence)
	local power = math.clamp((now - Events.Charge) / (Events.Silence - Events.Charge), 0, 1)
	if ball and dots then
		dots.Enabled = on
		if on and cup then
			dots.Rate = (18 + power * 110) * Kit.quality
			Kit.move(ball, CFrame.new(cup))
		elseif charging then
			dots:Clear()
		end
	end
	charging = on
	for index, orb in orbs do
		-- One after the other joins in.
		if on and cup and power * #orbs * 1.6 > index - 1 then
			local run = (now - Events.Charge) * ORBS.Pace * (1 + power * 0.8) + index / #orbs
			local function spot(s: number): Vector3
				local angle = s * ORBS.Rounds * math.pi * 2
				local far = ORBS.Reach * (1 - s) ^ 1.3 + 0.2
				return cup + (CFrame.Angles(index * 1.1, index * 2.2, 0) * v(math.cos(angle) * far, (1 - s) * 0.8, math.sin(angle) * far))
			end
			local s = run % 1
			local at, before = spot(s), spot(math.max(s - 0.12, 0))
			Kit.move(orb.Part, CFrame.new(at) * CFrame.Angles(run * 5, run * 7, 0))
			orb.From.Position, orb.To.Position = at, before
			orb.Beam.Enabled = true
		else
			Kit.hide(orb.Part)
			orb.Beam.Enabled = false
		end
	end
	for index, halo in halos do
		if on and cup and power > 0.08 then
			local tilt = CFrame.Angles(index * 1.2 + now * (1.4 + index * 0.5), 0, now * 1.1 + index)
			local radius = size * (0.62 + power * 0.4 + index * 0.1) + math.sin(now * (5 + power * 6) + index) * 0.08
			Kit.setCircle(halo, CFrame.new(cup) * tilt, radius, 0.1 + power * 0.1, ORBS.Colors[index], 0.15)
		else
			Kit.hideCircle(halo)
		end
	end
end

-- egg: where it is now, or nil. cometAt: where the comet is, or nil.
function IntroEggStart.step(clock: number, egg: Vector3?, size: number, cometAt: Vector3?)
	stepComet(cometAt, clock)
	stepClouds(cometAt)
	stepPad(clock)
	stepCharge(clock, egg, size)
end

function IntroEggStart.slam()
	Kit.puff("Smoke", Config.Pad + v(0, 2.4, 0), DUST.Colors[1], 34, 15, 4, 0.75)
	Kit.puff("Spark", Config.Pad + v(0, 2, 0), rgb(255, 160, 40), 50, 46, 1.4, 0.7)
end
function IntroEggStart.release(at: Vector3)
	Kit.puff("Spark", at, rgb(255, 190, 50), 70, 48, 1.3, 0.9)
	Kit.puff("Smoke", Config.Pad + v(-1, 0.6, 0), DUST.Colors[1], 20, 24, 2.6, 0.8)
end

function IntroEggStart.stop()
	comet, sparks, pull, pullPart, lastComet = nil, nil, nil, nil, nil
	for _, list in { cometParts, tails, clouds, dust, cracks, stones, orbs, halos } :: { any } do
		table.clear(list)
	end
end

return IntroEggStart
