--!strict
-- MeteorShower: what the server's meteor shower looks like on this client: the
-- countdown, the dusk, the falling rocks and their craters. See docs/AGENTS.md.
-- Every meteor follows from MeteorStart, its stretch of the lane and its number,
-- so all players see the same ones without a word from the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local BiomeConfig = require(Modules:WaitForChild("BiomeConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local BiomeView = require(script.Parent:WaitForChild("BiomeView"))
local Flight = require(script.Parent:WaitForChild("Flight"))
local Audio: any = require(script.Parent:WaitForChild("Audio"))

local MeteorShower = {}

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local ROCK, ROCK_LOW, ROCK_TOP = rgb(122, 78, 74), rgb(78, 48, 58), rgb(164, 108, 88)
local BURNT, BURNT_TOP = rgb(66, 42, 48), rgb(104, 66, 60)
local HOT, FIRE, EMBER = rgb(255, 232, 130), rgb(255, 122, 28), rgb(110, 26, 20)

-- WHERE THEY FALL (studs)
local CELL = 240 -- the lane is cut into stretches; each has meteors of its own
local PERIOD = 1.5 -- seconds between two of one stretch; three stretches are live
local MIN_X, MAX_X = GameConfig.Hub.GiantLawnEndX + 10, GameConfig.MaxDistance / GameConfig.MetersPerStud - 15
local HILL_X = BiomeConfig.Platform.HillStartX -- hub on one side, lane on the other
-- Near, Middle, Far: |z| of the closest hits, the end of the near ones and of the
-- far ones. Inside |z| Clear a meteor is still above ClearY: over the lane fly
-- eggs and cameras, over the hub stand giants up to 120 tall.
local LANE = { Near = 80, Middle = 150, Far = 310, Clear = 64, ClearY = 98 }
local HUB = { Near = 124, Middle = 216, Far = 310, Clear = 104, ClearY = 135 }
local LOWEST = 5 -- anything lower is the ground of the lane or the hub

local METEORS, CRATERS, PUFFS = 9, 12, 5
local TAIL_OUT, REST = 0.3, 0.9 -- seconds after the hit: flame gone, sparks gone
local CRATER_LIFE, CRATER_FADE = 12, 2.5
local PUFF_LIFE, CHUNK_LIFE, FLASH = 2.4, 1.2, 0.7
local FLASH_GAP = 0.36 -- under three flashes a second
local HEARD = 380

local folder = Instance.new("Folder")
folder.Name = "MeteorShower"

local calm = false
local detail = 1 -- share of the particles
local lastFlash, lastSound = -1, -1

-- PARTS ------------------------------------------------------------------------
local function piece(name: string, color: Color3, material: Enum.Material?, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Color = color
	p.Material = material or SMOOTH
	if not material then
		p.MaterialVariant = BiomeConfig.StudVariant
	end
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function emitter(texture: string, parent: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/" .. texture
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-120, 120)
	e.Rate = 0
	e.Parent = parent
	return e
end

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- METEORS ----------------------------------------------------------------------
-- A rock of radius 1 that flies toward -Z: three crossed blocks, a lump and a
-- glowing nose.
type Row = { Size: Vector3, At: CFrame, Color: Color3, Glow: boolean? }
local ROCK_ROWS: { Row } = {
	{ Size = Vector3.new(1.7, 1.5, 1.8), At = turn(20, 15, 10), Color = ROCK },
	{ Size = Vector3.new(1.4, 1.8, 1.5), At = turn(-25, 40, 35), Color = ROCK_LOW },
	{ Size = Vector3.new(1.9, 1.1, 1.2), At = CFrame.new(0.1, -0.1, 0.2) * turn(10, -35, -30), Color = ROCK_TOP },
	{ Size = Vector3.new(0.85, 0.7, 0.8), At = CFrame.new(-0.75, 0.5, 0.35) * turn(30, 20, 45), Color = ROCK_LOW },
	{ Size = Vector3.new(1.3, 1.2, 0.5), At = CFrame.new(0.05, 0, -0.92) * turn(0, 0, 25), Color = FIRE, Glow = true },
	{ Size = Vector3.new(0.75, 0.7, 0.4), At = CFrame.new(0, 0.05, -1.12) * turn(0, 0, -15), Color = HOT, Glow = true },
}

type Meteor = {
	Busy: boolean, Hit: boolean, Model: Model, Root: Part, Rocks: { Part }, Welds: { Weld },
	Nose: Attachment, Tails: { Attachment }, Flames: { Beam }, Sparks: ParticleEmitter,
	From: Vector3, To: Vector3, Way: CFrame, T0: number, Time: number, Radius: number, Crater: number, Near: boolean, Spin: number,
}
local meteors: { Meteor } = {}

local TAIL_LENGTH = { 26, 13 } -- in radii: the red flame and the pale one inside it

local function newMeteor(): Meteor
	local model = Instance.new("Model")
	model.Name = "Meteor"
	local root = piece("Root", WHITE, nil, model)
	root.Size, root.Transparency = Vector3.one, 1
	model.PrimaryPart = root
	local rocks: { Part }, welds: { Weld } = {}, {}
	for index, row in ROCK_ROWS do
		local p = piece("Rock", row.Color, if row.Glow then NEON else nil, model)
		p.Anchored = false -- the weld to the anchored root carries it
		p.Massless = true
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = root, p
		weld.Parent = p
		rocks[index], welds[index] = p, weld
	end
	-- Beams, not trails: a reused trail would streak across the sky.
	local nose = Instance.new("Attachment")
	nose.Parent = root
	local tails: { Attachment }, flames: { Beam } = {}, {}
	for index = 1, 2 do
		local tail = Instance.new("Attachment")
		tail.Parent = root
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = nose, tail
		beam.FaceCamera = true
		beam.Segments = 8
		beam.LightInfluence = 0
		beam.LightEmission = 0.7
		beam.Brightness = if index == 1 then 1.6 else 2.2
		beam.ZOffset = index - 3 -- behind the rock
		beam.Color = if index == 1 then ColorSequence.new({
			ColorSequenceKeypoint.new(0, FIRE), ColorSequenceKeypoint.new(0.4, rgb(255, 84, 30)), ColorSequenceKeypoint.new(1, rgb(190, 30, 60)),
		}) else ColorSequence.new(HOT, FIRE)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1),
		})
		beam.Parent = root
		tails[index], flames[index] = tail, beam
	end
	local sparks = emitter("fire_main.dds", root)
	sparks.Color = ColorSequence.new(HOT, rgb(255, 70, 30))
	sparks.LightEmission = 0.8
	sparks.Transparency = NumberSequence.new(0.2, 1)
	sparks.Lifetime = NumberRange.new(0.4, 0.75)
	sparks.Speed = NumberRange.new(2, 10)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Enabled = false
	return {
		Busy = false, Hit = false, Model = model, Root = root, Rocks = rocks, Welds = welds,
		Nose = nose, Tails = tails, Flames = flames, Sparks = sparks,
		From = Vector3.zero, To = Vector3.zero, Way = CFrame.identity, T0 = 0, Time = 1, Radius = 1, Crater = 1, Near = false, Spin = 0,
	}
end

local function setTail(m: Meteor, share: number)
	for index, tail in m.Tails do
		tail.Position = Vector3.new(0, 0, m.Radius * TAIL_LENGTH[index] * share)
	end
end

local groundRays = RaycastParams.new()
groundRays.FilterType = Enum.RaycastFilterType.Include

local function heightAt(x: number, z: number): number?
	local hit = workspace:Raycast(Vector3.new(x, 330, z), Vector3.new(0, -360, 0), groundRays)
	return if hit and hit.Normal.Y > 0.9 then hit.Position.Y else nil
end

-- Is there level ground all round, so no crater hangs over a step?
local function isLevel(x: number, y: number, z: number, reach: number): boolean
	for side = -1, 1, 2 do
		local a, b = heightAt(x + side * reach, z), heightAt(x, z + side * reach)
		if not a or not b or math.abs(a - y) > 0.8 or math.abs(b - y) > 0.8 then
			return false
		end
	end
	return true
end

-- Aims meteor `index` of a stretch. It stays away when there is no good hill.
local function launch(from: number, cell: number, index: number, t0: number, now: number)
	local meteor: Meteor? = nil
	for _, item in meteors do
		if not item.Busy then
			meteor = item
			break
		end
	end
	local map = workspace:FindFirstChild("YeetMap")
	if not meteor or not map then
		return
	end
	groundRays.FilterDescendantsInstances = { map }

	local rng = Random.new((math.floor(from) * 131 + (cell + 100) * 7919 + index * 104729) % 2147483647)
	local near = rng:NextNumber() < 0.55
	local radius = if not near then rng:NextNumber(4.5, 7) elseif rng:NextNumber() < 0.4 then rng:NextNumber(6, 8) else rng:NextNumber(3.6, 5)
	local drop, speed = rng:NextNumber(260, 340), rng:NextNumber(150, 190)
	local along, across = rng:NextNumber(110, 230), rng:NextNumber(140, 260)
	local spin = rng:NextNumber(-3, 3)
	local target: Vector3? = nil
	local crater, zone = 0, LANE
	for try = 0, 5 do
		local x = (cell + rng:NextNumber()) * CELL
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local out = rng:NextNumber()
		zone = if x < HILL_X then HUB else LANE
		crater = radius * 1.15 * (1 - 0.09 * try) -- a smaller one fits on a narrow terrace
		local first = zone.Near + crater * 1.15
		local z = side * (if near then first + (zone.Middle - first) * out else zone.Middle + (zone.Far - zone.Middle) * out)
		if x > MIN_X and x < MAX_X then
			local y = heightAt(x, z)
			if y and y > LOWEST and isLevel(x, y, z, crater * 1.1) then
				target = Vector3.new(x, y, z)
				break
			end
		end
	end
	if not target then
		return
	end

	-- It comes from down the lane, over it, and out to the hills. Just steep
	-- enough to clear everything inside zone.Clear.
	local side, away = math.sign(target.Z), math.abs(target.Z)
	local steepest = math.max(zone.ClearY + radius * 1.4 - target.Y, 1) / (away - zone.Clear)
	across = math.min(across, drop / steepest)
	local start = target + Vector3.new(along, drop, -side * across)
	local way = target - start
	local blocked = workspace:Raycast(start, way * 0.96, groundRays)
	local time = math.clamp(way.Magnitude / speed, 1.8, 2.5)
	if blocked or now - t0 > time * 0.5 then
		return -- behind a higher hill, or too late to join its fall
	end

	local m = meteor :: Meteor
	m.Busy, m.Hit, m.Near = true, false, near
	m.From, m.To, m.Way = start, target, CFrame.lookAt(Vector3.zero, way)
	m.T0, m.Time, m.Radius, m.Crater, m.Spin = t0, time, radius, crater, spin
	m.Root.CFrame = m.Way + start
	for row, spec in ROCK_ROWS do
		local p, at = m.Rocks[row], spec.At.Rotation + spec.At.Position * radius
		p.Size, p.Transparency = spec.Size * radius, 0
		m.Welds[row].C0 = at
		p.CFrame = m.Root.CFrame * at
	end
	setTail(m, 0.02)
	m.Flames[1].Width0, m.Flames[1].Width1 = radius * 2.7, 0
	m.Flames[2].Width0, m.Flames[2].Width1 = radius * 1.6, 0
	m.Sparks.Size = NumberSequence.new(radius * 0.9, 0)
	m.Sparks.Rate = 14 * detail
	m.Model.Parent = folder
	m.Sparks.Enabled = true
end

-- CRATERS ----------------------------------------------------------------------
-- The solid hill lies up to 1.4 under the bricks you see, so a crater is a low
-- mound: everything starts below the hill and the bowl's floor lies at 1.6.
local RIM = 8
local SINK, FLOOR = 2, 1.6
type Crater = { Busy: boolean, Model: Model, Bowl: { Part }, Lava: { Part }, Rim: { Part }, All: { Part }, Spot: Vector3, Radius: number, Born: number }
local craters: { Crater } = {}

local function newCrater(): Crater
	local model = Instance.new("Model")
	model.Name = "Crater"
	local bowl: { Part }, lava: { Part }, rim: { Part } = {}, {}, {}
	for index = 1, 2 do
		bowl[index] = piece("Bowl", BURNT, nil, model)
	end
	for index = 1, 3 do
		lava[index] = piece("Lava", FIRE, NEON, model)
	end
	for index = 1, RIM do
		rim[index] = piece("Rim", if index % 2 == 0 then BURNT else BURNT_TOP, nil, model)
	end
	return { Busy = false, Model = model, Bowl = bowl, Lava = lava, Rim = rim, All = model:GetChildren() :: any, Spot = Vector3.zero, Radius = 1, Born = 0 }
end

-- A block standing on the crater's own ground, from below the hill up to `top`.
local function stand(p: Part, at: CFrame, width: number, top: number, depth: number)
	p.Size = Vector3.new(width, top + SINK, depth)
	p.CFrame = at * CFrame.new(0, (top - SINK) / 2, 0)
end

local function coolCrater(crater: Crater, age: number)
	local cold = math.clamp(age / (CRATER_LIFE - 1), 0, 1)
	for index, p in crater.Lava do
		-- The middle stays hot longest.
		local s = math.clamp(cold * (1.5 - index * 0.17), 0, 1)
		p.Color = if s < 0.35 then HOT:Lerp(FIRE, s / 0.35) else FIRE:Lerp(EMBER, (s - 0.35) / 0.65)
	end
	local fade = math.clamp((age - CRATER_LIFE + CRATER_FADE) / CRATER_FADE, 0, 1)
	if age == 0 or fade > 0 then
		for _, p in crater.All do
			p.Transparency = fade
		end
	end
end

local function addCrater(spot: Vector3, radius: number, near: boolean, now: number)
	local free: Crater?, oldest: Crater? = nil, nil
	for _, item in craters do
		if item.Busy then
			if (item.Spot - spot).Magnitude < (item.Radius + radius) * 1.1 then
				free = item -- a fresh hit replaces the one it lands on
				break
			elseif not oldest or item.Born < oldest.Born then
				oldest = item
			end
		else
			free = free or item
		end
	end
	local crater = free or (if near then oldest else nil)
	if not crater then
		return -- far away and all in use: the dust is enough
	end
	crater.Busy, crater.Spot, crater.Radius, crater.Born = true, spot, radius, now
	local at = CFrame.new(spot) * CFrame.Angles(0, spot.X, 0)
	-- Crossed squares make eight corners; each top a hair higher, so none flicker.
	for index, p in crater.Bowl do
		stand(p, at * turn(0, index * 45, 0), radius * 1.4, FLOOR + index * 0.05, radius * 1.4)
	end
	for index, p in crater.Lava do
		local width = radius * (if index == 3 then 0.55 else 0.92)
		stand(p, at * turn(0, index * 45 + 20, 0), width, FLOOR + 0.12 + index * 0.08, width)
	end
	for index, p in crater.Rim do
		local tall = FLOOR + radius * (if index % 2 == 0 then 0.24 else 0.36)
		stand(p, at * turn(0, index * 360 / RIM, 0) * CFrame.new(0, 0, -radius * 0.9) * turn(-14, 0, 0), radius * 0.84, tall, radius * 0.38)
	end
	coolCrater(crater, 0)
	crater.Model.Parent = folder
end

-- IMPACTS ----------------------------------------------------------------------
-- Dust, sparks, a soft light and a few flying chunks.
local CHUNK_WAYS = {
	Vector3.new(0.9, 1.5, 0.2), Vector3.new(-0.7, 1.8, 0.6), Vector3.new(0.1, 2.1, -0.8), Vector3.new(-0.5, 1.4, -0.9), Vector3.new(0.5, 1.7, 1),
}
type Puff = {
	Busy: boolean, Lit: boolean, Base: Part, Dust: ParticleEmitter, Sparks: ParticleEmitter, Glow: ParticleEmitter, Light: PointLight,
	Stones: Model, Chunks: { Part }, Spot: Vector3, Radius: number, Born: number,
}
local puffs: { Puff } = {}
local nextPuff = 1

local function newPuff(): Puff
	local base = piece("Impact", WHITE, nil, folder)
	base.Size, base.Transparency = Vector3.one, 1
	local dust = emitter("smoke_main.dds", base)
	dust.Color = ColorSequence.new(rgb(226, 156, 116), rgb(110, 80, 88))
	dust.Transparency = NumberSequence.new(0.35, 1)
	dust.Lifetime = NumberRange.new(1.1, 2.1)
	dust.SpreadAngle = Vector2.new(65, 65)
	dust.Drag = 2.5
	local sparks = emitter("sparkles_main.dds", base)
	sparks.Color = ColorSequence.new(HOT, FIRE)
	sparks.LightEmission = 0.9
	sparks.Lifetime = NumberRange.new(0.5, 1)
	sparks.SpreadAngle = Vector2.new(60, 60)
	sparks.Acceleration = Vector3.new(0, -50, 0)
	local glow = emitter("sparkles_main.dds", base)
	glow.Color = ColorSequence.new(rgb(255, 190, 100))
	glow.LightEmission = 1
	glow.Transparency = NumberSequence.new(0.35, 1)
	glow.Lifetime = NumberRange.new(FLASH)
	glow.Speed = NumberRange.new(0)
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 150, 70)
	light.Enabled = false
	light.Parent = base
	local stones = Instance.new("Model")
	stones.Name = "Chunks"
	local chunks: { Part } = {}
	for index in CHUNK_WAYS do
		chunks[index] = piece("Chunk", if index % 2 == 0 then ROCK_LOW else ROCK, nil, stones)
	end
	return {
		Busy = false, Lit = false, Base = base, Dust = dust, Sparks = sparks, Glow = glow, Light = light,
		Stones = stones, Chunks = chunks, Spot = Vector3.zero, Radius = 1, Born = 0,
	}
end

local function impact(m: Meteor, now: number, quiet: boolean)
	local radius = m.Crater
	addCrater(m.To, radius, m.Near, now)
	local puff = puffs[nextPuff]
	nextPuff = nextPuff % PUFFS + 1
	puff.Busy, puff.Spot, puff.Radius, puff.Born = true, m.To + Vector3.new(0, FLOOR, 0), radius, now
	puff.Base.CFrame = CFrame.new(puff.Spot)
	puff.Dust.Size = NumberSequence.new(radius * 0.7, radius * 2.1)
	puff.Dust.Speed = NumberRange.new(radius * 1.5, radius * 5)
	puff.Dust:Emit(math.ceil(12 * detail))
	puff.Sparks.Size = NumberSequence.new(radius * 0.28, 0)
	puff.Sparks.Speed = NumberRange.new(radius * 3, radius * 8)
	puff.Sparks:Emit(math.ceil(14 * detail))
	for index, p in puff.Chunks do
		p.Size = Vector3.new(0.3, 0.22, 0.26) * radius * (0.8 + index % 3 * 0.25)
	end
	puff.Stones.Parent = folder

	local clock = os.clock()
	puff.Lit = not calm and clock - lastFlash > FLASH_GAP
	puff.Light.Enabled = puff.Lit
	if puff.Lit then
		lastFlash = clock
		puff.Light.Range = math.min(radius * 6, 55)
		puff.Light.Brightness = 3
		puff.Glow.Size = NumberSequence.new(radius * 3.2, radius * 4.4)
		puff.Glow:Emit(1)
	end

	local distance = ((workspace.CurrentCamera :: Camera).CFrame.Position - m.To).Magnitude
	if not quiet and distance < HEARD and clock - lastSound > 0.25 then
		lastSound = clock
		Audio.play("Land", 0.62 - m.Radius * 0.035, 0.4 * (1 - distance / HEARD) ^ 1.3)
	end
end

-- EVERY FRAME ------------------------------------------------------------------
local function moveMeteors(now: number, quiet: boolean)
	for _, m in meteors do
		if m.Busy then
			local age = now - m.T0
			local after = age - m.Time
			if after < 0 then
				local s = math.max(age / m.Time, 0)
				m.Root.CFrame = (m.Way * CFrame.Angles(0, 0, age * m.Spin)) + m.From:Lerp(m.To, s)
				setTail(m, math.clamp(age / 0.5, 0.02, 1))
			elseif not m.Hit then
				m.Hit = true
				m.Root.CFrame = m.Way + m.To
				m.Sparks.Enabled = false
				for _, p in m.Rocks do
					p.Transparency = 1
				end
				impact(m, now, quiet)
			elseif after < REST then
				local left = math.clamp(1 - after / TAIL_OUT, 0, 1)
				setTail(m, left)
				m.Flames[1].Width0, m.Flames[2].Width0 = m.Radius * 2.7 * left, m.Radius * 1.6 * left
			else
				m.Busy = false
				m.Model.Parent = nil
			end
		end
	end
end

local function movePuffs(now: number)
	for _, puff in puffs do
		if puff.Busy then
			local age = now - puff.Born
			if puff.Lit then
				puff.Light.Brightness = 3 * math.max(1 - age / FLASH, 0) ^ 2
				if age >= FLASH then
					puff.Lit, puff.Light.Enabled = false, false
				end
			end
			if age < CHUNK_LIFE then
				-- They drop back into the hill, which hides them.
				local reach = puff.Radius * 3.2 * age
				local fall = Vector3.new(0, 32 * age * age, 0)
				for index, p in puff.Chunks do
					local roll = age * (4 + index)
					p.CFrame = CFrame.new(puff.Spot + CHUNK_WAYS[index] * reach - fall) * CFrame.Angles(roll, roll * 0.6, index)
				end
			elseif puff.Stones.Parent then
				puff.Stones.Parent = nil
			end
			puff.Busy = age < PUFF_LIFE
		end
	end
end

local nextCool = 0
local function coolCraters(now: number)
	local clock = os.clock()
	if clock < nextCool then
		return
	end
	nextCool = clock + 0.1
	for _, crater in craters do
		if crater.Busy then
			local age = now - crater.Born
			if age < CRATER_LIFE then
				coolCrater(crater, age)
			else
				crater.Busy = false
				crater.Model.Parent = nil
			end
		end
	end
end

local handled: { [number]: number } = {} -- the last meteor of each stretch seen to
local lastX, pace = 0, 0
local function spawnMeteors(from: number, now: number, camera: CFrame)
	-- An egg covers hundreds of studs while a meteor falls, so aim ahead of it.
	local focus = camera.X + camera.LookVector.X * 100 + pace * 1.2
	local middle = math.floor(focus / CELL)
	for cell = middle - 1, middle + 1 do
		local offset = 0.6 + cell % 3 * PERIOD / 3
		local index = math.floor((now - from - offset) / PERIOD)
		if index >= 0 and handled[cell] ~= index then
			handled[cell] = index
			-- Half as many with reduced motion
			if not calm or index % 2 == 0 then
				launch(from, cell, index, from + offset + index * PERIOD, now)
			end
		end
	end
end

-- COUNTDOWN --------------------------------------------------------------------
-- Under the offer card and the banner (both end at y 96), over the callouts, and
-- narrow enough to fit between a phone's stats and the launch bar.
local SMALL, BIG = UDim2.fromOffset(128, 42), UDim2.fromOffset(268, 94)
local CALM_COLOR, SOON_COLOR, HOT_COLOR = rgb(92, 72, 190), rgb(214, 84, 70), rgb(255, 112, 20)
local SOON = 30

-- A rock with its flame, falling to the left. Outlines first, colours on top.
local function meteorIcon(parent: Instance): (Frame, UIScale)
	local host = Kit.make("Frame", { Name = "Icon", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(48, 48), ZIndex = 3 }, parent)
	for pass = 1, 2 do
		for _, bar in { { 31, 17, 34, 17, -45, rgb(255, 70, 40) }, { 27, 13, 24, 9, -45, rgb(255, 160, 40) }, { 30, 24, 22, 8, -45, rgb(255, 214, 80) }, { 18, 30, 25, 25, 18, ROCK_LOW }, { 16, 29, 17, 17, 40, ROCK_TOP }, { 13, 34, 9, 8, 18, HOT } } :: { { any } } do
			local grow = if pass == 1 then 7 else 0
			local item = Kit.make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(bar[1], bar[2]), Size = UDim2.fromOffset(bar[3] + grow, bar[4] + grow),
				Rotation = bar[5], BackgroundColor3 = if pass == 1 then Kit.INK else bar[6], BorderSizePixel = 0, Active = false, ZIndex = pass,
			}, host)
			Kit.round(item, 5)
		end
	end
	return host, Kit.make("UIScale", {}, host)
end

-- Returns show(visible, active, seconds).
local function buildCountdown(ui: any): (boolean, boolean, number) -> ()
	local pill = Kit.make("Frame", { Name = "MeteorCountdown", Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 24, 0, 104), Size = BIG, Active = false, ZIndex = 4 }, ui.Screen)
	Kit.round(pill, 12)
	Kit.outline(pill, 5)
	local paint = Kit.shade(pill, CALM_COLOR)
	Kit.stripes(pill, WHITE, 0.12, 12, 45)
	Kit.rim(pill, 12)
	local spring = Kit.spring(pill)
	local icon, iconScale = meteorIcon(pill)
	local title = Kit.plain(pill, 22, { Text = "METEOR SHOWER", Position = UDim2.fromOffset(42, 7), Size = UDim2.new(1, -50, 0, 27), ZIndex = 4 }, 3)
	-- As large as fits the width.
	local boost = Kit.text(pill, { Text = `LUCK x{GameConfig.Meteor.Boost} - DISTANCE x{GameConfig.Meteor.Distance}`, Position = UDim2.fromOffset(10, 37), Size = UDim2.new(1, -20, 0, 22), TextColor3 = rgb(255, 238, 90), ZIndex = 4 }, 3)
	local timer = Kit.plain(pill, 26, { Text = "", ZIndex = 4 }, 4)

	local shown, mode, last = false, "", -1
	return function(visible: boolean, active: boolean, seconds: number)
		if visible ~= shown then
			shown, pill.Visible = visible, visible
			if visible then
				Kit.springFrom(spring, 0.6)
			end
		end
		if not visible then
			return
		end
		local left = math.ceil(seconds)
		local wanted = if active then "On" elseif left <= SOON then "Soon" else "Wait"
		if wanted ~= mode then
			mode = wanted
			local color = if active then HOT_COLOR elseif mode == "Soon" then SOON_COLOR else CALM_COLOR
			paint.Color = ColorSequence.new(color:Lerp(WHITE, 0.3), color:Lerp(Color3.new(), 0.08))
			pill.Size = if active then BIG else SMALL
			title.Visible, boost.Visible = active, active
			icon.Position = if active then UDim2.fromOffset(16, 22) else UDim2.new(0, 16, 0.5, 0)
			iconScale.Scale = if active then 1.35 else 1
			timer.Position = if active then UDim2.fromOffset(0, 61) else UDim2.fromOffset(38, 0)
			timer.Size = if active then UDim2.new(1, 0, 0, 28) else UDim2.new(1, -44, 1, 0)
			Kit.springFrom(spring, 0.6)
		end
		if left ~= last then
			last = left
			timer.Text = string.format("%d:%02d", left // 60, left % 60)
			if left <= SOON then
				Kit.punch(spring, if active then 0.05 else 0.12) -- one beat a second
			end
		end
	end
end

-- START ------------------------------------------------------------------------
local MOOD = "MeteorShower"

local function music(name: string)
	if Audio.music then
		Audio.music(name)
	end
end

-- Weak devices get half the particles.
local function readDevice()
	calm = VFX.calm()
	local ok, level = pcall(function(): number
		return (UserSettings() :: any):GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	local weak = if ok and level > 0 then level <= 3 else UserInputService.PreferredInput == Enum.PreferredInput.Touch
	detail = if weak or calm then 0.5 else 1
end

local started = false
function MeteorShower.start(ui: any)
	if started then
		return
	end
	started = true
	folder.Parent = workspace
	for index = 1, METEORS do
		meteors[index] = newMeteor()
	end
	for index = 1, CRATERS do
		craters[index] = newCrater()
	end
	for index = 1, PUFFS do
		puffs[index] = newPuff()
	end
	local showCountdown = buildCountdown(ui)

	local wasActive = (GameConfig.getMeteor())
	music(if wasActive then "Meteor" else "Hub")
	local nextLook = 0 -- when to look at the device and refresh the sky again
	local wasResting = false

	RunService.RenderStepped:Connect(function(dt: number)
		local camera = workspace.CurrentCamera
		local from = workspace:GetAttribute("MeteorStart")
		if not camera or type(from) ~= "number" then
			return
		end
		local view, now, clock = camera.CFrame, workspace:GetServerTimeNow(), os.clock()
		local active, seconds = GameConfig.getMeteor()
		-- Our own launch owns the top of the screen from start to end. Its flight
		-- (the distance shows) keeps the dusk; the die and the hatch bring their own sky.
		local mine = Flight.active
		local resting = mine and not ui.Distance.Visible

		if active ~= wasActive then
			wasActive = active
			nextLook = 0
			table.clear(handled)
			music(if active then "Meteor" else "Hub")
			if not mine then
				ui.callout(if active then "METEOR SHOWER!" else "SHOWER OVER!", if active then rgb(255, 150, 50) else rgb(190, 180, 255), 1.6)
			end
		end
		if resting ~= wasResting then
			wasResting = resting
			nextLook = 0
		end
		if clock >= nextLook then
			nextLook = clock + 1
			readDevice()
			if active and not resting then
				-- Space is dark already.
				local night = GameConfig.Biomes[GameConfig.getBiomeIndex(view.X * GameConfig.MetersPerStud)].Name == "Cosmic"
				BiomeView.setMood(MOOD, { Color = rgb(150, 62, 104), Tint = 0.6, Dark = if night then 0.15 else 0.55, Dome = 1, Seconds = 3 })
			else
				BiomeView.setMood(MOOD, nil)
			end
		end
		showCountdown(not mine and ui.OpenPanel == nil, active, seconds)

		local speed = math.clamp((view.X - lastX) / math.max(dt, 1 / 240), -500, 500)
		lastX = view.X
		pace += (speed - pace) * (1 - math.exp(-dt * 5))
		if active then
			spawnMeteors(from, now, view)
		end
		-- After the end, what is still in the air comes down and cools.
		moveMeteors(now, resting)
		movePuffs(now)
		coolCraters(now)
	end)
end

return MeteorShower
