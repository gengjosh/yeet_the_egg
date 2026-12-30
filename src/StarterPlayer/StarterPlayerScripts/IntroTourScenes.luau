--!strict
-- IntroTourScenes: what the egg does to each biome on its way: flowers and grass, leaves and river
-- water, golden dust, the snowbank, floating stones, lava, the sea of the Sunken Kingdom, clouds
-- and sunbeams. Built once while loading. Things that stand somewhere follow from the clock;
-- what the egg stirs up starts where the egg is at that moment.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("IntroConfig"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Kit = require(script.Parent:WaitForChild("IntroEggKit"))
local getPath = require(script.Parent:WaitForChild("IntroTourPath"))

local IntroTourScenes = {}

local rgb, v = Color3.fromRGB, Vector3.new
local WHITE = Color3.new(1, 1, 1)
local NEON = Enum.Material.Neon
local Events, Tour = Config.Events, Config.Tour

local GRASS = { rgb(74, 200, 60), rgb(130, 232, 70), rgb(44, 160, 62) }
local PETALS = { rgb(255, 96, 150), rgb(255, 214, 50), rgb(255, 255, 255), rgb(190, 110, 255), rgb(255, 130, 60) }
local LEAVES = { rgb(70, 190, 70), rgb(150, 220, 60), rgb(255, 170, 50), rgb(226, 90, 50) }
local GOLD = { rgb(255, 206, 90), rgb(244, 178, 70), rgb(255, 226, 140) }
local SNOW = { rgb(240, 248, 255), rgb(206, 230, 252), rgb(168, 208, 246) }
local WATER = { rgb(70, 190, 240), rgb(130, 224, 250), rgb(210, 246, 255) }
local LAVA = { rgb(255, 84, 16), rgb(255, 150, 30), rgb(226, 40, 16) }
local STONE = { rgb(96, 70, 170), rgb(130, 96, 214), rgb(64, 52, 130) }
local CANDY = { rgb(255, 90, 140), rgb(255, 210, 70), rgb(90, 226, 150), rgb(90, 180, 255), rgb(200, 120, 255) }

local BANK = { Lumps = 30, Wide = 40, High = 20, Deep = 20, From = 12.6, Gone = 1.1 } -- the snowbank; Gone: seconds after the burst
local SEA = { From = 6500, To = 8000, Wide = 640, Color = rgb(56, 178, 230), Clear = 0.42, Rise = 18.35, Gone = 20.55 }
local CROWN = { Count = 16, Time = 0.75 } -- the ring of water that stands up around a splash
local ROCKS = { Count = 18, From = 16.35, Till = 17.65, Speed = 9 }
local CLOUDS = { Count = 7, From = 20.62, To = 20.86, Size = 18, Show = 20.12, Push = 38 }
local BEAMS = { Count = 8, From = 20.72, Till = 21.24, Long = 330, Color = rgb(255, 226, 120), Clear = 0.6 }

-- What the egg stirs up while it flies: every so often a few new pieces.
type Stream = { From: number, Till: number, Every: number, Make: (at: Vector3, way: Vector3, time: number) -> () }
local streams: { Stream } = {}
local bank: { any } = {}
local crown: { BasePart } = {}
local splash: { At: number, Place: Vector3, Size: number }? = nil
local rocks: { any } = {}
local clouds: { any } = {}
local beams: { any } = {}
local sea: BasePart? = nil
local mist: ParticleEmitter? = nil
local mistPart: BasePart? = nil
local waiting: { string } = {} -- events that need to know where the egg is
local beat: { number } = {}

local function floorAt(at: Vector3): number
	return GameConfig.getGroundY(at.X)
end

local function buildPools()
	-- A flower: a stem, two crossed petals and a heart.
	Kit.pool("Flower", 28, true, function(index)
		local flower, color = Kit.group(), PETALS[index % #PETALS + 1]
		Kit.add(flower, v(0.3, 2.2, 0.3), GRASS[3], CFrame.new(0, -1.1, 0))
		for side = 0, 1 do
			Kit.add(flower, v(2.1, 0.4, 0.8), color, CFrame.new(0, side * 0.02, 0) * CFrame.Angles(0, side * math.pi / 2, 0))
		end
		Kit.add(flower, v(0.8, 0.6, 0.8), if color == PETALS[2] then rgb(230, 120, 40) else PETALS[2], CFrame.new(0, 0.14, 0))
		return flower.Root
	end)
	Kit.pool("Blade", 40, false, function()
		return Kit.part(Vector3.one, GRASS[1], nil, "Wedge")
	end)
	Kit.pool("Puff", 34, false, function()
		return Kit.part(Vector3.one, GOLD[1], nil, "Ball")
	end)
end

local function buildStreams()
	-- MEADOW: a wake of grass and flowers on both sides of it.
	table.insert(streams, { From = 9.62, Till = 10.45, Every = 0.05, Make = function(at, way, time)
		local foot = v(at.X + 3, floorAt(at) + 0.5, at.Z)
		if at.Y - foot.Y < 12 then
			Kit.spray({ At = time, From = foot, Count = 2, Colors = PETALS, Pool = "Flower", Size = 1, Speed = 24, Life = 0.9, Gravity = 42, Drift = v(way.X * 34, 13, 0), Spread = v(6, 0.4, 14), Hole = 3.4 }, true)
			Kit.spray({ At = time, From = foot, Count = 4, Colors = GRASS, Pool = "Blade", Size = 1.5, Speed = 26, Life = 0.7, Gravity = 60, Drift = v(way.X * 40, 12, 0), Spread = v(6, 0.4, 10), Hole = 3 }, true)
		end
	end })
	-- FOREST: leaves torn along behind it.
	table.insert(streams, { From = 10.95, Till = 12.25, Every = 0.06, Make = function(at, way, time)
		Kit.spray({ At = time, From = at + way * 5, Count = 3, Colors = LEAVES, Pool = "Blade", Size = 1.8, Speed = 16, Life = 0.8, Gravity = 10, Drift = way * 70, Spread = v(5, 13, 13), Hole = 5 }, true)
	end })
	-- SAVANNA: golden dust, behind the egg and along the herd.
	table.insert(streams, { From = 12.4, Till = 13.75, Every = 0.07, Make = function(at, way, time)
		Kit.spray({ At = time, From = at - way * 6, Count = 1, Colors = GOLD, Pool = "Puff", Size = 3, Speed = 8, Life = 0.7, Gravity = -8, Drift = way * 30, Spread = v(4, 8, 8), Hole = 4.5 }, true)
	end })
	-- SNOW: powder off the snowbank.
	table.insert(streams, { From = Events.Burst, Till = 15.05, Every = 0.07, Make = function(at, way, time)
		Kit.spray({ At = time, From = at - way * 3, Count = 2, Colors = SNOW, Size = 1.1, Speed = 14, Life = 0.6, Gravity = 24, Drift = way * 60, Spread = v(4, 9, 9), Hole = 5 }, true)
	end })
	-- RAINBOW: confetti.
	table.insert(streams, { From = 15.3, Till = 16.2, Every = 0.07, Make = function(at, way, time)
		Kit.spray({ At = time, From = at, Count = 2, Colors = CANDY, Size = 1.4, Speed = 18, Life = 0.7, Gravity = 26, Drift = way * 40, Spread = v(4, 10, 10), Hole = 6, Flat = true }, true)
	end })
	-- SUNKEN KINGDOM: bubbles.
	table.insert(streams, { From = Events.Plunge + 0.04, Till = Events.Surface, Every = 0.05, Make = function(at, way, time)
		Kit.spray({ At = time, From = at + way * 4, Count = 2, Colors = WATER, Pool = "Puff", Size = 1.7, Speed = 12, Life = 0.8, Gravity = -40, Drift = way * 60, Spread = v(6, 14, 14), Hole = 6 }, true)
	end })
end

local function buildBank(random: Random)
	local foot = Config.Snowbank
	for index = 1, BANK.Lumps do
		-- Rows from the bottom up, each narrower: big slabs below, small caps on top.
		local s = (index - 0.5) / BANK.Lumps
		local row = math.floor(s * 4)
		local high = row / 4
		local across = random:NextNumber(-0.5, 0.5) * BANK.Wide * (1 - high * 0.72)
		local size = v(random:NextNumber(0.8, 1.1) * BANK.Deep * (0.75 - high * 0.35), BANK.High * random:NextNumber(0.34, 0.46), random:NextNumber(11, 16) * (1 - high * 0.35))
		local at = v(random:NextNumber(-0.3, 0.3) * BANK.Deep * (1 - high), high * BANK.High * 0.8 + size.Y * 0.32, across)
		local tone = SNOW[math.clamp(3 - row, 1, 3)]
		local aside = v(0, at.Y - 9, at.Z)
		local out = if aside.Magnitude > 0.5 then aside.Unit else Vector3.yAxis
		table.insert(bank, {
			Part = Kit.part(size, tone), Size = size,
			Place = CFrame.new(foot + at) * CFrame.Angles(random:NextNumber(-0.22, 0.22), random:NextNumber(-0.5, 0.5), random:NextNumber(-0.2, 0.2)),
			Speed = out * random:NextNumber(26, 60) + v(random:NextNumber(-10, 40), random:NextNumber(4, 24), 0), Open = out * random:NextNumber(12, 18), Turn = random:NextUnitVector(), Spin = random:NextNumber(2, 7),
		})
	end
	Kit.spray({ At = Events.Burst, From = foot + v(6, 9, 0), Count = 46, Colors = SNOW, Size = 3.4, Speed = 60, Life = 1, Gravity = 55, Drift = v(50, 14, 0), Spread = v(6, 16, 26), Hole = 11 })
	for wave = 1, (if Kit.calm then 1 else 2) do
		Kit.wave({ At = Events.Burst + wave * 0.05, Place = CFrame.new(foot + v(4, 11, 0)) * CFrame.Angles(0, 0, math.pi / 2), Radius = 20 + wave * 12, Time = 0.5, Width = 1.6, Color = rgb(150, 214, 255) })
	end
end

local function buildSky(random: Random)
	-- COSMIC: stones that drift up as gravity lets go, behind the egg as the camera sees it.
	local slow = getPath(Tour[6].Best)
	for index = 1, math.max(math.ceil(ROCKS.Count * Kit.quality), 8) do
		local rock = Kit.group()
		local size = random:NextNumber(2.2, 6.5)
		Kit.add(rock, v(size * 1.2, size * 0.8, size), STONE[index % 3 + 1], CFrame.identity)
		Kit.add(rock, v(size * 0.7, size * 0.8, size * 0.8), STONE[(index + 1) % 3 + 1], CFrame.new(size * 0.4, -size * 0.35, 0) * CFrame.Angles(0.5, 0.4, 0.6))
		if index % 3 == 0 then
			Kit.add(rock, Vector3.one * size * 0.4, rgb(120, 236, 255), CFrame.new(-size * 0.2, size * 0.5, 0) * CFrame.Angles(0.8, 0, 0.6), NEON)
		end
		table.insert(rocks, { Root = rock.Root, Place = slow + v(random:NextNumber(-70, 110), random:NextNumber(-40, 26), -random:NextNumber(18, 80)), Speed = ROCKS.Speed * random:NextNumber(0.5, 1.6), Turn = random:NextUnitVector(), Spin = random:NextNumber(0.3, 1.2) })
	end
	-- VOLCANO: lava thrown up around it.
	local fire = Tour[7].Best
	local over = getPath(fire)
	for wave = 0, 1 do
		Kit.spray({ At = fire - 0.3 + wave * 0.22, From = over + v(16 + wave * 22, -26, 0), Count = 22, Colors = LAVA, Size = 2.8, Speed = 40, Life = 1, Gravity = 62, Drift = v(46, 44, 0), Spread = v(40, 6, 56), Hole = 9, Up = true, Neon = true })
	end
	-- SKY TEMPLE: the clouds it breaks through.
	for index = 1, CLOUDS.Count do
		local time = CLOUDS.From + (CLOUDS.To - CLOUDS.From) * (index - 0.5) / CLOUDS.Count
		local cloud = Kit.group()
		for puff = 1, 5 do
			local size = v(random:NextNumber(0.9, 1.3), random:NextNumber(0.5, 0.75), random:NextNumber(0.9, 1.3)) * CLOUDS.Size * (if puff == 1 then 1 else 0.62)
			local at = if puff == 1 then Vector3.zero else v(math.cos(puff * 1.57) * 0.62, random:NextNumber(-0.2, 0.25), math.sin(puff * 1.57) * 0.62) * CLOUDS.Size
			Kit.add(cloud, size, if puff % 2 == 0 then rgb(255, 240, 214) else rgb(255, 252, 244), CFrame.new(at) * CFrame.Angles(0, random:NextNumber(0, 1.5), 0))
		end
		local angle = index * 2.399
		local out = v(math.cos(angle) * 0.6, 0, math.sin(angle)).Unit
		table.insert(clouds, { Root = cloud.Root, At = time, Place = getPath(time) + out * (if index % 2 == 0 then 16 else random:NextNumber(34, 52)), Out = out, Turn = random:NextNumber(-1, 1) })
	end
	-- And the sunbeams at the top, all from one point high ahead.
	local top = getPath(Tour[9].Best)
	local sun = Kit.point()
	sun.Position = top + v(150, 190, 0)
	for index = 1, BEAMS.Count do
		local tip = Kit.point()
		local angle = (index - 0.5) / BEAMS.Count * math.pi * 2
		-- A cone around the egg: none of them runs over it.
		tip.Position = top + v(-90, -110, 0) + v(math.cos(angle) * 0.6, -math.cos(angle) * 0.6, math.sin(angle)) * 95
		table.insert(beams, { Turn = index, Beam = Kit.beam(sun, tip, { Segments = 1, Color = ColorSequence.new(BEAMS.Color), Width0 = 5, Width1 = 26 }) })
	end
end

function IntroTourScenes.build()
	IntroTourScenes.stop()
	local random = Random.new(23)
	buildPools()
	buildStreams()
	buildBank(random)
	buildSky(random)
	-- THE SEA: one sheet over the whole Sunken Kingdom, and the ring of water for every splash.
	local sheet = Kit.part(v(SEA.To - SEA.From, 0.6, SEA.Wide), SEA.Color)
	sheet.MaterialVariant = ""
	sheet.Transparency = 1
	sea = sheet
	for index = 1, CROWN.Count do
		crown[index] = Kit.part(Vector3.one, WATER[index % 3 + 1], nil, "Wedge")
	end
	-- Dust at the feet of the herd.
	local ground = Kit.part(v(110, 2, 22), WHITE)
	ground.Transparency = 1
	mistPart = ground
	mist = Kit.emitter(ground, "Smoke", {
		Rate = 60 * Kit.quality, Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(4, 12), SpreadAngle = Vector2.new(40, 40), Size = NumberSequence.new(5, 12),
		Color = ColorSequence.new(GOLD[3], GOLD[2]), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.55), NumberSequenceKeypoint.new(1, 1) }), LightEmission = 0.15,
	})
end

-- For events that lie at the egg: they are played in the next step, which knows its place.
function IntroTourScenes.event(name: string, index: number)
	table.insert(waiting, if name == "Best" then name .. index else name)
end

-- Rings on the water, a crown of it, and drops.
local function makeSplash(time: number, place: Vector3, size: number, drift: Vector3)
	splash = { At = time, Place = place, Size = size }
	for wave = 1, (if Kit.calm then 1 else 3) do
		Kit.wave({ At = time + (wave - 1) * 0.1, Place = CFrame.new(place + v(0, 0.6, 0)), Radius = size * (0.8 + wave * 0.7), Time = 0.8, Width = size * 0.07, Color = if wave == 2 then WATER[2] else WATER[3] }, true)
	end
	Kit.spray({ At = time, From = place, Count = 30, Colors = WATER, Size = size * 0.1, Speed = size * 1.9, Life = 1, Gravity = size * 2.6, Drift = drift, Spread = v(size * 0.7, 1, size * 0.7), Hole = size * 0.25, Up = true }, true)
	Kit.puff("Spark", place, WATER[2], 40, size * 2, size * 0.09, 0.7)
end

local function play(name: string, time: number, at: Vector3, way: Vector3, size: number)
	if name == "Skip" then
		makeSplash(time, at - v(0, size * 0.45, 0), 20, v(way.X, 0, 0) * 24)
	elseif name == "Plunge" or name == "Surface" then
		makeSplash(time, v(at.X, Config.Surface, at.Z), 44, v(way.X, 0, 0) * (if name == "Plunge" then 40 else 90))
	elseif name == "Burst" then
		Kit.puff("Smoke", Config.Snowbank + v(8, 9, 0), SNOW[1], 26, 44, 7, 0.8)
	elseif name == "Best1" then
		Kit.puff("Spark", at, PETALS[1], 24, 40, 1.6, 0.6)
	elseif name == "Best7" then
		Kit.puff("Spark", at + way * 14, LAVA[2], 90, 80, 2.6, 1)
		Kit.puff("Fire", at + v(20, -26, 0), LAVA[1], 24, 40, 9, 0.8)
	elseif name == "Best9" then
		Kit.puff("Spark", at, BEAMS.Color, 60, 70, 3, 0.8)
	end
end

local function stepBank(clock: number)
	local age = clock - Events.Burst
	for _, lump in bank do
		if clock < BANK.From or age > BANK.Gone then
			Kit.hide(lump.Part)
		elseif age <= 0 then
			Kit.move(lump.Part, lump.Place)
		else
			local left = 1 - age / BANK.Gone
			lump.Part.Size = lump.Size * math.clamp(left * 1.6, 0.05, 1)
			Kit.move(lump.Part, (lump.Place + lump.Open * Kit.out(age / 0.1) + lump.Speed * age - v(0, 38 * age * age, 0)) * CFrame.fromAxisAngle(lump.Turn, lump.Spin * age))
		end
	end
end

local function stepCrown(clock: number)
	local now = splash
	local s = if now then (clock - now.At) / CROWN.Time else 1
	for index, part in crown do
		if not now or s <= 0 or s >= 1 then
			Kit.hide(part)
		else
			local angle = index / #crown * math.pi * 2
			local high = now.Size * (if index % 2 == 0 then 0.9 else 0.6) * math.sin(math.pi * s ^ 0.7)
			part.Size = v(now.Size * 0.13, math.max(high, 0.1), now.Size * 0.12)
			-- The slope of the wedge faces outward and it leans that way.
			Kit.move(part, CFrame.new(now.Place) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -now.Size * (0.3 + 0.35 * Kit.out(s))) * CFrame.Angles(-0.35 - s * 0.4, 0, 0) * CFrame.new(0, high / 2, 0))
		end
	end
	if now and s >= 1 then
		splash = nil
	end
end

local function stepSea(clock: number)
	local sheet = sea
	if not sheet then
		return
	end
	if clock < SEA.Rise or clock > SEA.Gone then
		Kit.hide(sheet)
	else
		sheet.Transparency = 1 - (1 - SEA.Clear) * Kit.smooth((clock - SEA.Rise) / 0.3) * Kit.smooth((SEA.Gone - clock) / 0.25)
		Kit.move(sheet, CFrame.new((SEA.From + SEA.To) / 2, Config.Surface, 0))
	end
end

local function stepSky(clock: number)
	for _, rock in rocks do
		if clock < ROCKS.From or clock > ROCKS.Till then
			Kit.hide(rock.Root)
		else
			local age = clock - ROCKS.From
			Kit.move(rock.Root, CFrame.new(rock.Place + v(0, rock.Speed * age * 1.6, 0)) * CFrame.fromAxisAngle(rock.Turn, rock.Spin * age + rock.Speed))
		end
	end
	for _, cloud in clouds do
		if clock < CLOUDS.Show or clock >= Events.Impact then
			Kit.hide(cloud.Root)
		else
			local s = Kit.out((clock - cloud.At) / 0.22)
			Kit.move(cloud.Root, CFrame.new(cloud.Place + cloud.Out * s * CLOUDS.Push) * CFrame.Angles(0, cloud.Turn * (1 + s), 0))
		end
	end
	local light = Kit.smooth((clock - BEAMS.From) / 0.2) * Kit.smooth((BEAMS.Till - clock) / 0.15)
	for _, item in beams do
		item.Beam.Enabled = light > 0
		if light > 0 then
			local clear = 1 - (1 - BEAMS.Clear) * light * (0.75 + 0.25 * math.sin(clock * 3 + item.Turn * 2))
			item.Beam.Transparency = NumberSequence.new(clear, 1)
		end
	end
end

-- at: where the egg is, or nil. moving: false while the clock stands still.
function IntroTourScenes.step(clock: number, at: Vector3?, way: Vector3, size: number, moving: boolean)
	if at then
		for _, name in waiting do
			play(name, clock, at, way, size)
		end
		if moving then
			for index, stream in streams do
				local now = math.floor(clock / stream.Every)
				if now ~= beat[index] then
					beat[index] = now
					if clock >= stream.From and clock < stream.Till then
						stream.Make(at, way, clock)
					end
				end
			end
		end
	end
	table.clear(waiting)
	stepBank(clock)
	stepCrown(clock)
	stepSea(clock)
	stepSky(clock)
	local herd, dust = mistPart, mist
	if herd and dust then
		local on = at ~= nil and clock > 12.9 and clock < 13.7
		dust.Enabled = on
		if on and at then
			Kit.move(herd, CFrame.new(at.X, floorAt(at) + 36, at.Z + 34))
		end
	end
end

function IntroTourScenes.stop()
	sea, mist, mistPart, splash = nil, nil, nil, nil
	for _, list in { streams, bank, crown, rocks, clouds, beams, waiting, beat } :: { any } do
		table.clear(list)
	end
end

return IntroTourScenes
