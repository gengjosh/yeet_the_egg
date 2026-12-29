--!strict
-- VFX: every particle, shockwave, lightning bolt and screen effect.
-- Client only and purely cosmetic. Moving pieces share one update loop, and
-- the number of loose shards is capped so big moments stay smooth.
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("GameConfig"))

local VFX = {}

local WHITE = Color3.new(1, 1, 1)
local MAX_SHARDS = 220
local KAPPA = 0.5523 -- bezier handle length that makes a quarter circle
local TEXTURES = {
	Spark = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
	Square = "rbxasset://textures/particles/SquareParticle.png",
}

local folder = Instance.new("Folder")
folder.Name = "VFX"
folder.Parent = workspace

local bloom = Instance.new("BloomEffect")
bloom.Name = "ImpactBloom"
bloom.Intensity, bloom.Size, bloom.Threshold = 0, 40, 1.1
bloom.Enabled = false -- idle, so it never competes with the map's own bloom
bloom.Parent = Lighting

-- Update loop: each job returns true when it is finished. Walking backwards
-- makes it safe to remove jobs, or add new ones, while it runs.
local jobs: { (number) -> boolean } = {}
RunService.RenderStepped:Connect(function(dt)
	for index = #jobs, 1, -1 do
		local ok, done = pcall(jobs[index], dt)
		if not ok then
			warn("[VFX] " .. tostring(done)) -- drop only the broken effect
		end
		if not ok or done then
			table.remove(jobs, index)
		end
	end
end)
local function run(job: (number) -> boolean)
	table.insert(jobs, job)
end

function VFX.calm(): boolean
	if Players.LocalPlayer:GetAttribute("ReduceEffects") then
		return true -- "Reduce shake and flashes" in Settings
	end
	local ok, reduced = pcall(function(): boolean
		return GuiService.ReducedMotionEnabled
	end)
	return ok and reduced
end

local function ghost(size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.Neon
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return part
end

local function anchorAt(position: Vector3, life: number): Part
	local part = ghost(Vector3.one, CFrame.new(position), WHITE)
	part.Transparency = 1
	part.Parent = folder
	Debris:AddItem(part, life)
	return part
end

local function fade(size: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
end

-- PARTICLES ------------------------------------------------------------------
function VFX.burst(position: Vector3, color: Color3, count: number, speed: number, size: number, texture: string?)
	local anchor = anchorAt(position, 2.2)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = TEXTURES[texture or "Spark"]
	emitter.Color = ColorSequence.new(WHITE:Lerp(color, 0.35), color)
	emitter.LightEmission = if texture == "Smoke" then 0.1 else 0.8
	emitter.Size = if texture == "Smoke" then NumberSequence.new(size, size * 2.4) else fade(size)
	emitter.Transparency = if texture == "Smoke" then NumberSequence.new(0.45, 1) else NumberSequence.new(0, 0.2)
	emitter.Lifetime = NumberRange.new(0.5, 1.2)
	emitter.Speed = NumberRange.new(speed * 0.3, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-240, 240)
	emitter.Drag = 2.5
	emitter.Rate = 0
	emitter.Parent = anchor
	emitter:Emit(math.floor(count))
end

-- Long glowing needles thrown outward; reads as speed and force.
function VFX.streaks(position: Vector3, color: Color3, count: number, speed: number, size: number)
	local anchor = anchorAt(position, 1.2)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = TEXTURES.Spark
	emitter.Color = ColorSequence.new(WHITE, color)
	emitter.LightEmission = 1
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.Squash = NumberSequence.new(1.6)
	emitter.Size = fade(size)
	emitter.Lifetime = NumberRange.new(0.3, 0.65)
	emitter.Speed = NumberRange.new(speed * 0.6, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 4
	emitter.Rate = 0
	emitter.Parent = anchor
	emitter:Emit(math.floor(count))
end

-- A quick pop of real light on everything nearby.
function VFX.flare(position: Vector3, color: Color3, range: number, duration: number)
	if VFX.calm() then
		return
	end
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = math.min(range, 60)
	light.Brightness = 4
	light.Parent = anchorAt(position, duration + 0.1)
	TweenService:Create(light, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
end

-- A thin glowing circle that races outward. cframe.UpVector is its axis.
function VFX.shock(cframe: CFrame, color: Color3, radius: number, duration: number, width: number?)
	local anchor = anchorAt(cframe.Position, duration + 0.2)
	anchor.CFrame = cframe
	local points: { Attachment } = {}
	for index = 0, 3 do
		local point = Instance.new("Attachment")
		point.Parent = anchor
		points[index + 1] = point
	end
	local beams: { Beam } = {}
	for index = 1, 4 do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = points[index], points[index % 4 + 1]
		beam.Color = ColorSequence.new(color)
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Brightness = 3
		beam.FaceCamera = true
		beam.Segments = 14
		beam.Parent = anchor
		beams[index] = beam
	end
	local thick, age = width or radius * 0.09, 0
	run(function(dt)
		age += dt
		local s = math.min(age / duration, 1)
		local r = radius * (1 - (1 - s) ^ 3)
		for index, point in points do
			local angle = (index - 1) * math.pi / 2
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
			point.CFrame = CFrame.fromMatrix(out * r, tangent, Vector3.yAxis)
		end
		for _, beam in beams do
			beam.CurveSize0, beam.CurveSize1 = r * KAPPA, r * KAPPA
			beam.Width0, beam.Width1 = thick * (1 - s), thick * (1 - s)
			beam.Transparency = NumberSequence.new(s * s)
		end
		return s >= 1
	end)
end

-- SHARDS: loose chunks with their own simple physics --------------------------
type Shard = { Part: Part, Velocity: Vector3, Spin: Vector3, Age: number, Life: number, Size: Vector3, Gravity: number }
local shards: { Shard } = {}
run(function(dt)
	for index = #shards, 1, -1 do
		local shard = shards[index]
		shard.Age += dt
		if shard.Age >= shard.Life then
			shard.Part:Destroy()
			shards[index] = shards[#shards]
			shards[#shards] = nil
		else
			shard.Velocity -= Vector3.new(0, shard.Gravity * dt, 0)
			local position = shard.Part.Position + shard.Velocity * dt
			local floor = GameConfig.getGroundY(position.X) + 0.3
			if position.Y < floor and shard.Velocity.Y < 0 then
				position = Vector3.new(position.X, floor, position.Z)
				shard.Velocity *= Vector3.new(0.6, -0.4, 0.6)
			end
			local spin = shard.Spin * dt
			shard.Part.CFrame = CFrame.new(position) * shard.Part.CFrame.Rotation * CFrame.Angles(spin.X, spin.Y, spin.Z)
			local left = (shard.Life - shard.Age) * 3
			if left < 1 then
				shard.Part.Size = shard.Size * left
			end
		end
	end
	return false
end)

function VFX.shards(position: Vector3, colors: { Color3 }, count: number, speed: number, size: number, options: any?)
	local o = options or {}
	local drift = o.Drift or Vector3.zero
	for _ = 1, math.min(count, MAX_SHARDS - #shards) do
		local way = Vector3.new(math.random() - 0.5, math.random() * 0.9 + 0.05, math.random() - 0.5).Unit
		local dims = if o.Flat then Vector3.new(math.random(), 0.12, math.random()) + Vector3.new(0.3, 0, 0.3)
			else Vector3.new(math.random(), math.random(), math.random()) * 0.7 + Vector3.one * 0.3
		local spread = o.Spread or Vector3.zero
		local spot = position + Vector3.new((math.random() - 0.5) * spread.X, (math.random() - 0.5) * spread.Y, (math.random() - 0.5) * spread.Z)
		local part = ghost(dims * size, CFrame.new(spot) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), colors[math.random(#colors)], o.Material)
		part.Transparency = o.Transparency or 0
		part.Parent = folder
		table.insert(shards, {
			Part = part, Velocity = way * speed * (0.4 + math.random() * 0.6) + drift,
			Spin = Vector3.new(math.random(-12, 12), math.random(-12, 12), math.random(-12, 12)),
			Age = 0, Life = (o.Life or 1.3) * (0.7 + math.random() * 0.5), Size = part.Size, Gravity = o.Gravity or 70,
		})
	end
end

-- LIGHTNING AND LIGHT ---------------------------------------------------------
function VFX.lightning(from: Vector3, to: Vector3, color: Color3, width: number, wander: number?)
	if VFX.calm() then
		return -- a bolt is a flash
	end
	local steps = math.clamp(math.floor((to - from).Magnitude / 5), 3, 12)
	local previous = from
	for step = 1, steps do
		local goal = from:Lerp(to, step / steps)
		if step < steps then
			local w = wander or 3
			goal += Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * w
		end
		local length = (goal - previous).Magnitude
		if length > 0.05 then
			local bolt = ghost(Vector3.new(width, width, length), CFrame.lookAt(previous, goal) * CFrame.new(0, 0, -length / 2), color:Lerp(WHITE, 0.4))
			bolt.Parent = folder
			TweenService:Create(bolt, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1, Size = Vector3.new(0.05, 0.05, length) }):Play()
			Debris:AddItem(bolt, 0.25)
		end
		previous = goal
	end
end

function VFX.pillar(position: Vector3, color: Color3, width: number, duration: number)
	for layer = 1, 2 do
		local w = width * (if layer == 1 then 0.45 else 1)
		local pillar = ghost(Vector3.new(400, 0.2, 0.2), CFrame.new(position + Vector3.new(0, 200, 0)) * CFrame.Angles(0, 0, math.pi / 2), if layer == 1 then WHITE else color)
		pillar.Shape = Enum.PartType.Cylinder
		pillar.Transparency = if layer == 1 then 0.15 else 0.6
		pillar.Parent = folder
		TweenService:Create(pillar, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = Vector3.new(400, w, w) }):Play()
		task.delay(duration, function()
			TweenService:Create(pillar, TweenInfo.new(0.45), { Size = Vector3.new(400, 0.1, 0.1), Transparency = 1 }):Play()
		end)
		Debris:AddItem(pillar, duration + 0.5)
	end
end

local bloomToken, lastBloom = 0, -1
function VFX.bloom(strength: number, duration: number)
	-- At most three full-screen flashes a second.
	if os.clock() - lastBloom < 0.34 then
		return
	end
	lastBloom = os.clock()
	bloomToken += 1
	local token = bloomToken
	task.delay(duration, function()
		if token == bloomToken then
			bloom.Enabled = false
		end
	end)
	bloom.Enabled = true
	bloom.Intensity = if VFX.calm() then strength * 0.3 else strength
	TweenService:Create(bloom, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Intensity = 0 }):Play()
end

-- CHARGING --------------------------------------------------------------------
local charger: any = nil
local function getCharger(): any
	if charger then
		return charger
	end
	local core = ghost(Vector3.one, CFrame.new(), WHITE)
	core.Transparency = 1
	local inward = Instance.new("ParticleEmitter")
	inward.Texture = TEXTURES.Spark
	inward.Shape = Enum.ParticleEmitterShape.Sphere
	inward.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	inward.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	inward.LightEmission = 1
	inward.Size = fade(1.3)
	inward.Lifetime = NumberRange.new(0.35)
	inward.Speed = NumberRange.new(24)
	inward.Rate = 0
	inward.LockedToPart = true
	inward.Parent = core
	local light = Instance.new("PointLight")
	light.Range = 30
	light.Parent = core
	local orbs = {}
	for index = 1, 3 do
		local orb = ghost(Vector3.one * 0.7, CFrame.new(), WHITE)
		orb.Shape = Enum.PartType.Ball
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position, b.Position = Vector3.new(0, 0.35, 0), Vector3.new(0, -0.35, 0)
		a.Parent, b.Parent = orb, orb
		local ribbon = Instance.new("Trail")
		ribbon.Attachment0, ribbon.Attachment1 = a, b
		ribbon.Lifetime = 0.25
		ribbon.LightEmission = 1
		ribbon.FaceCamera = true
		ribbon.Transparency = NumberSequence.new(0, 1)
		ribbon.Parent = orb
		orbs[index] = { Part = orb, Ribbon = ribbon }
	end
	charger = { Core = core, Inward = inward, Light = light, Orbs = orbs, Angle = 0, NextRing = 0, NextBolt = 0 }
	return charger
end

function VFX.charge(position: Vector3, charge: number, overStart: number, dt: number)
	local c = getCharger()
	local over = charge >= overStart
	local color = if over then Color3.fromRGB(255, 70, 40) else Color3.fromRGB(255, 226, 90):Lerp(Color3.fromRGB(90, 255, 130), math.clamp(charge / 0.6, 0, 1))
	c.Core.Parent = folder
	c.Core.Size = Vector3.one * 16
	c.Core.CFrame = CFrame.new(position)
	c.Inward.Rate = 20 + charge * 130
	c.Inward.Color = ColorSequence.new(color)
	c.Light.Color = color
	c.Light.Brightness = 0.5 + charge * 1.3
	c.Angle += dt * (5 + charge * 16)
	for index, orb in c.Orbs do
		local angle = c.Angle + index * math.pi * 2 / 3
		local radius = 4.6 - charge * 1.4
		orb.Part.Color = color
		orb.Ribbon.Color = ColorSequence.new(color)
		orb.Part.CFrame = CFrame.new(position) * CFrame.Angles(index * 1.05, 0, 0) * CFrame.new(math.cos(angle) * radius, math.sin(angle * 0.5) * 0.8, math.sin(angle) * radius)
		orb.Part.Parent = folder -- after moving, so the ribbon can't streak in
	end
	local now = os.clock()
	if now >= c.NextRing then
		c.NextRing = now + 0.42 - charge * 0.24
		VFX.shock(CFrame.new(position.X, 1.7, position.Z), color, 7 + charge * 9, 0.4, 0.9)
	end
	if over and now >= c.NextBolt then
		c.NextBolt = now + 0.1
		local angle = math.random() * math.pi * 2
		VFX.lightning(position, Vector3.new(position.X + math.cos(angle) * 9, 1.6, position.Z + math.sin(angle) * 9), color, 0.28, 1.4)
	end
end

function VFX.chargeStop()
	if charger and charger.Core.Parent then
		charger.Core.Parent = nil
		for _, orb in charger.Orbs do
			orb.Part.Parent = nil
			orb.Ribbon:Clear()
		end
	end
end

-- LAUNCH ----------------------------------------------------------------------
function VFX.launch(origin: Vector3, color: Color3, power: number)
	local across = CFrame.new(origin) * CFrame.Angles(0, 0, math.pi / 2)
	for index = 1, 3 do
		task.delay((index - 1) * 0.06, function()
			VFX.shock(across + Vector3.new(index * 7, index * 1.5, 0), if index == 2 then WHITE else color, (10 + index * 6) * power, 0.45, 2.2)
		end)
	end
	VFX.shock(CFrame.new(origin.X, 1.7, origin.Z), WHITE, 40 * power, 0.6, 3)
	VFX.burst(origin, color, 70 * power, 60, 2.4)
	VFX.streaks(origin, color, 34 * power, 130, 3)
	VFX.flare(origin, color, 60, 0.5)
	VFX.burst(origin - Vector3.new(2, 2, 0), Color3.fromRGB(235, 230, 245), 26 * power, 32, 4, "Smoke")
	VFX.shards(origin - Vector3.new(0, 2, 0), { color, WHITE, Color3.fromRGB(255, 92, 130) }, math.floor(22 * power), 46, 1.3, { Drift = Vector3.new(14, 8, 0) })
end

-- FLIGHT WAKE: two orbiting ribbons plus particles that match the biome -------
local WAKES = {
	{ Texture = "Square", Size = 0.8, Speed = 10, Pull = -8, Colors = { Color3.fromRGB(255, 170, 210), Color3.fromRGB(150, 255, 120) } }, -- petals
	{ Texture = "Square", Size = 0.9, Speed = 12, Pull = -10, Colors = { Color3.fromRGB(120, 220, 80), Color3.fromRGB(255, 190, 70) } }, -- leaves
	{ Texture = "Smoke", Size = 2.4, Speed = 14, Pull = 4, Colors = { Color3.fromRGB(255, 226, 150), Color3.fromRGB(226, 150, 80) } }, -- dust
	{ Texture = "Spark", Size = 1.4, Speed = 16, Pull = -14, Colors = { WHITE, Color3.fromRGB(110, 190, 255) } },
	{ Texture = "Spark", Size = 1.6, Speed = 26, Pull = 0, Colors = { Color3.fromRGB(255, 130, 210), Color3.fromRGB(120, 220, 255) } },
	{ Texture = "Spark", Size = 1.8, Speed = 34, Pull = 0, Colors = { Color3.fromRGB(190, 130, 255), Color3.fromRGB(120, 235, 255) } },
}

function VFX.wake(egg: BasePart, stage: Instance, colors: { Color3 }): any
	local wake: any = { Biome = 0, Glow = colors[1], NextBoom = 0.35 }
	local emitter = Instance.new("ParticleEmitter")
	emitter.LightEmission = 0.8
	emitter.Lifetime = NumberRange.new(0.4, 0.9)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-300, 300)
	emitter.Parent = egg
	local ribbons = {}
	for index = 1, 2 do
		local orb = ghost(Vector3.one * 0.6, egg.CFrame, colors[index])
		orb.Shape = Enum.PartType.Ball
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position, b.Position = Vector3.new(0, 0.4, 0), Vector3.new(0, -0.4, 0)
		a.Parent, b.Parent = orb, orb
		local ribbon = Instance.new("Trail")
		ribbon.Attachment0, ribbon.Attachment1 = a, b
		ribbon.Color = ColorSequence.new(colors[index])
		ribbon.LightEmission, ribbon.FaceCamera, ribbon.Lifetime = 1, true, 0.4
		ribbon.Transparency = NumberSequence.new(0, 1)
		ribbon.WidthScale = NumberSequence.new(1, 0)
		ribbon.Parent = orb
		orb.Parent = stage
		ribbons[index] = { Orb = orb, Ribbon = ribbon }
	end
	function wake.setBiome(index: number, glow: Color3)
		local style = WAKES[index]
		wake.Biome, wake.Glow = index, glow
		emitter.Texture = TEXTURES[style.Texture]
		emitter.Color = ColorSequence.new(style.Colors[1], style.Colors[2])
		emitter.Size = fade(style.Size)
		emitter.Speed = NumberRange.new(style.Speed * 0.4, style.Speed)
		emitter.Acceleration = Vector3.new(0, style.Pull, 0)
		emitter.Rate = 45 + index * 18
		if index > 1 then
			ribbons[1].Ribbon.Color = ColorSequence.new(glow)
			ribbons[1].Orb.Color = glow
		end
	end
	function wake.update(position: Vector3, time: number, speed: number)
		for index, item in ribbons do
			local angle = time * 17 + index * math.pi
			local radius = 3.4 + speed * 1.6
			item.Orb.CFrame = CFrame.new(position + Vector3.new(0, math.cos(angle) * radius, math.sin(angle) * radius))
		end
		-- Sonic booms: rings left hanging in the air behind a fast egg.
		if speed > 0.45 and time >= wake.NextBoom then
			wake.NextBoom = time + 0.34 - speed * 0.12
			VFX.shock(CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2), wake.Glow, 9 + speed * 12, 0.55, 1.4)
		end
	end
	function wake.stop()
		emitter.Enabled = false
		for _, item in ribbons do
			item.Orb.Transparency = 1
			item.Ribbon.Enabled = false
		end
	end
	wake.setBiome(1, colors[1])
	return wake
end

-- Smashing through a biome gate: the energy field shatters.
function VFX.gate(position: Vector3, color: Color3, index: number, quality: number)
	local across = CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2)
	for wave = 1, 3 do
		task.delay((wave - 1) * 0.07, function()
			VFX.shock(across, if wave == 2 then WHITE else color, 30 + wave * 24, 0.55, 5)
		end)
	end
	VFX.burst(position, color, 110 * quality, 110, 3.4)
	VFX.streaks(position, color, 50 * quality, 240, 5)
	VFX.flare(position, color, 60, 0.6)
	VFX.shards(position, { color, WHITE, color:Lerp(WHITE, 0.5) }, math.floor((36 + index * 6) * quality), 70, 4.5, {
		Flat = true, Spread = Vector3.new(4, 40, 70), Drift = Vector3.new(170, 10, 0), Life = 1.1, Transparency = 0.25,
	})
	if index >= 5 then -- the last two biomes
		for side = -1, 1, 2 do
			VFX.lightning(position + Vector3.new(0, 45, side * 40), position, color, 0.9, 6)
		end
	end
end

-- HATCH -----------------------------------------------------------------------
-- Rays of light split the shell. Returns set(progress 0..1).
function VFX.crack(center: Vector3, color: Color3, stage: Instance, rays: number): (number) -> ()
	local core = ghost(Vector3.one, CFrame.new(center), WHITE)
	core.Transparency = 1
	local middle = Instance.new("Attachment")
	middle.Parent = core
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = color, 50, 0
	light.Parent = core
	local beams: { Beam } = {}
	for index = 1, rays do
		local y = 1 - 2 * (index - 0.5) / rays
		local angle = index * 2.399
		local r = math.sqrt(1 - y * y)
		local tip = Instance.new("Attachment")
		tip.Position = Vector3.new(math.cos(angle) * r, math.abs(y) * 0.8 + 0.1, math.sin(angle) * r) * 26
		tip.Parent = core
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = middle, tip
		beam.Color = ColorSequence.new(WHITE, color)
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 1, 0, 2
		beam.FaceCamera = true
		beam.Transparency = NumberSequence.new(0.2, 1)
		beam.Width0, beam.Width1 = 0, 0
		beam.Parent = core
		beams[index] = beam
	end
	core.Parent = stage
	return function(progress: number)
		core.CFrame = CFrame.new(center) * CFrame.Angles(0, progress * 4, 0)
		light.Brightness = progress * 8
		for index, beam in beams do
			local open = math.clamp(progress * 1.4 - (index / rays) * 0.6, 0, 1)
			beam.Width0, beam.Width1 = open * 0.5, open * 6
		end
	end
end

local RAINBOW = {
	Color3.fromRGB(255, 60, 120), Color3.fromRGB(255, 220, 60), Color3.fromRGB(60, 255, 140), Color3.fromRGB(60, 180, 255), Color3.fromRGB(230, 70, 255),
}

-- Comets that corkscrew up around the new pet.
local function spiral(center: Vector3, colors: { Color3 }, count: number, height: number, duration: number)
	local comets: { Part } = {}
	for index = 1, count do
		local comet = ghost(Vector3.one * 0.8, CFrame.new(center), colors[(index - 1) % #colors + 1])
		comet.Shape = Enum.PartType.Ball
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position, b.Position = Vector3.new(0, 0.5, 0), Vector3.new(0, -0.5, 0)
		a.Parent, b.Parent = comet, comet
		local ribbon = Instance.new("Trail")
		ribbon.Attachment0, ribbon.Attachment1 = a, b
		ribbon.Color = ColorSequence.new(comet.Color)
		ribbon.LightEmission, ribbon.FaceCamera, ribbon.Lifetime = 1, true, 0.45
		ribbon.Transparency = NumberSequence.new(0, 1)
		ribbon.WidthScale = NumberSequence.new(1, 0)
		ribbon.Parent = comet
		comet.Parent = folder
		Debris:AddItem(comet, duration + 0.6)
		comets[index] = comet
	end
	local age = 0
	run(function(dt)
		age += dt
		local s = math.min(age / duration, 1)
		for index, comet in comets do
			local angle = age * 9 + index * math.pi * 2 / count
			local radius = 4 + math.sin(s * math.pi) * 5
			comet.CFrame = CFrame.new(center + Vector3.new(math.cos(angle) * radius, s * height - 2, math.sin(angle) * radius))
			comet.Transparency = if s >= 1 then 1 else 0
		end
		return s >= 1
	end)
end

-- The reveal explosion. Everything scales with rarity rank (1..7).
function VFX.reveal(position: Vector3, color: Color3, rank: number, eggColor: Color3, quality: number)
	local ground = GameConfig.getGroundY(position.X)
	local flat = CFrame.new(position.X, ground + 0.7, position.Z)
	if VFX.calm() then
		VFX.shards(position, { eggColor, WHITE }, math.floor(12 * quality), 26, 1.4, { Flat = true, Material = Enum.Material.SmoothPlastic, Life = 1.6 })
		VFX.shock(flat, color, 20, 0.9, 1.6)
		return
	end
	VFX.shards(position, { eggColor, WHITE }, math.floor((14 + rank * 2) * quality), 44, 1.7, { Flat = true, Material = Enum.Material.SmoothPlastic, Life = 1.8 })
	VFX.burst(position, color, (40 + rank * 22) * quality, 40 + rank * 8, 1.6 + rank * 0.25)
	for wave = 1, math.clamp(rank - 1, 1, 5) do
		task.delay((wave - 1) * 0.1, function()
			VFX.shock(flat, if wave % 2 == 0 then WHITE else color, 18 + rank * 5 + wave * 6, 0.7, 1.6 + rank * 0.4)
		end)
	end
	VFX.streaks(position, color, (16 + rank * 9) * quality, 70 + rank * 14, 2 + rank * 0.4)
	VFX.flare(position, color, 30 + rank * 5, 0.5 + rank * 0.1)
	if rank >= 4 then
		spiral(position, if rank == 7 then RAINBOW else { color, WHITE }, if rank >= 6 then 8 else 4, 14 + rank * 3, 1.7)
		VFX.pillar(position - Vector3.new(0, 3, 0), color, 4 + rank * 1.4, 0.7 + rank * 0.12)
	end
	if rank >= 5 then
		VFX.shards(position + Vector3.new(0, 3, 0), if rank == 7 then RAINBOW else { color, WHITE, Color3.fromRGB(255, 226, 60) }, math.floor(60 * quality), 62, 0.9, { Flat = true, Gravity = 26, Life = 2.6 })
	end
	if rank >= 6 then
		for strike = 1, 5 do
			-- Spaced out so it never strobes.
			task.delay((strike - 1) * 0.34, function()
				local angle = strike * 2.5 + math.random() * 0.5
				local spot = Vector3.new(position.X + math.cos(angle) * 17, ground + 0.4, position.Z + math.sin(angle) * 17)
				local bolt = if rank == 7 then RAINBOW[strike % #RAINBOW + 1] else color
				VFX.lightning(spot + Vector3.new(0, 90, 0), spot, bolt, 0.9, 5)
				VFX.shock(CFrame.new(spot), bolt, 11, 0.35, 1.6)
				VFX.burst(spot, bolt, 18 * quality, 34, 1.6)
			end)
		end
	end
end

-- SCREEN EFFECTS ---------------------------------------------------------------
local screen = Instance.new("ScreenGui")
screen.Name = "YeetScreenFX"
screen.IgnoreGuiInset = true
screen.ResetOnSpawn = false
screen.DisplayOrder = -2
screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local LINES = 26
local lines: { any } = {}
for index = 1, LINES do
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.BorderSizePixel = 0
	line.BackgroundColor3 = WHITE
	line.Visible = false
	line.Parent = screen
	lines[index] = { Frame = line, Angle = index / LINES * math.pi * 2, Phase = math.random() }
end

local linesShown = false
-- Anime speed lines around the edge of the view. amount is 0..1.
function VFX.speedLines(amount: number, color: Color3, dt: number)
	local show = amount > 0.12 and not VFX.calm()
	if not show and not linesShown then
		return
	end
	linesShown = show
	for _, line in lines do
		line.Frame.Visible = show
		if show then
			line.Phase += dt * (2.2 + amount * 3)
			if line.Phase >= 1 then
				line.Phase = 0
				line.Angle = math.random() * math.pi * 2
			end
			local reach = 0.42 + line.Phase * 0.5
			line.Frame.Position = UDim2.fromScale(0.5 + math.cos(line.Angle) * reach, 0.5 + math.sin(line.Angle) * reach)
			-- Aim along the pixel direction so lines still converge on wide screens.
			local size = screen.AbsoluteSize
			line.Frame.Rotation = math.deg(math.atan2(math.sin(line.Angle) * size.Y, math.cos(line.Angle) * size.X))
			line.Frame.Size = UDim2.new(0.1 + amount * 0.12, 0, 0, 2 + line.Phase * 4)
			line.Frame.BackgroundColor3 = color:Lerp(WHITE, 0.6)
			line.Frame.BackgroundTransparency = 1 - amount * 0.55 * math.sin(line.Phase * math.pi)
		end
	end
end

-- Torn bars of colour for Secret hatches.
function VFX.glitch(duration: number)
	if VFX.calm() then
		return
	end
	local bars: { Frame } = {}
	for index = 1, 12 do
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.Parent = screen
		bars[index] = bar
	end
	local age, nextJump = 0, 0
	run(function(dt)
		age += dt
		if age >= nextJump then
			nextJump = age + 0.34 -- under three changes a second, so it never strobes
			for _, bar in bars do
				bar.Position = UDim2.fromScale(math.random() * 0.8 - 0.1, math.random())
				bar.Size = UDim2.fromScale(0.15 + math.random() * 0.5, 0.004 + math.random() * 0.03)
				bar.BackgroundColor3 = if math.random() < 0.5 then Color3.fromRGB(255, 0, 200) else Color3.fromRGB(0, 255, 220)
				bar.BackgroundTransparency = 0.35 + math.random() * 0.4
			end
		end
		for index, bar in bars do -- tear sideways between jumps
			bar.Position += UDim2.fromScale((if index % 2 == 0 then 0.5 else -0.5) * dt, 0)
		end
		if age >= duration then
			for _, bar in bars do
				bar:Destroy()
			end
			return true
		end
		return false
	end)
end

return VFX
