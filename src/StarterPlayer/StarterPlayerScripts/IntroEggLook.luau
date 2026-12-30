--!strict
-- IntroEggLook: the flying egg of the intro and everything it wears. Every biome of the tour
-- leaves its mark on it: petals and wind, leaves, golden dust, ice crystals, a rainbow trail, stars,
-- cracks full of lava, water, and at last the sun behind it. Older marks go or get thin as new ones
-- come. How much there is of each follows from the clock alone; Config.Tour says from when.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("IntroConfig"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))
local HatchLook = require(script.Parent:WaitForChild("HatchLook"))
local Kit = require(script.Parent:WaitForChild("IntroEggKit"))

local IntroEggLook = {}

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local GOLDEN = 2.399 -- the angle that spreads any number of things evenly
local GROW = 0.22 -- seconds a new mark takes to appear

local SPIN = { Slow = 1.6, Fast = 9, Best = 3.5, Around = 0.22 } -- radians a second: slow motion, flight, and this long around the best moments
-- The shell and its pattern once the egg wears the mark of that biome.
local SHELL: { [number]: { Shell: Color3, Pattern: Color3 } } = {
	[1] = { Shell = rgb(255, 236, 190), Pattern = rgb(255, 110, 160) },
	[2] = { Shell = rgb(196, 240, 130), Pattern = rgb(40, 160, 80) },
	[3] = { Shell = rgb(255, 214, 110), Pattern = rgb(236, 130, 40) },
	[4] = { Shell = rgb(140, 214, 255), Pattern = rgb(40, 130, 240) },
	[6] = { Shell = rgb(150, 110, 250), Pattern = rgb(255, 214, 60) },
	[7] = { Shell = rgb(224, 84, 44), Pattern = rgb(255, 200, 50) },
	[8] = { Shell = rgb(40, 196, 220), Pattern = rgb(255, 224, 110) },
	[9] = { Shell = rgb(255, 204, 50), Pattern = rgb(255, 250, 200) },
}
-- What flies around behind the egg, from mark to mark. Of the later marks, the ones that are not
-- here have something of their own instead.
local SWARM_COUNT = 12
local SWARM: { [number]: { Colors: { Color3 }, Size: Vector3, Turn: number, Till: number } } = {
	[1] = { Colors = { rgb(255, 110, 160), rgb(255, 214, 60), rgb(255, 160, 200) }, Size = Vector3.new(1, 0.25, 0.8), Turn = 5, Till = 2 },
	[2] = { Colors = { rgb(80, 196, 70), rgb(170, 222, 60), rgb(255, 170, 50) }, Size = Vector3.new(1.6, 0.25, 0.9), Turn = 7, Till = 3 },
	[3] = { Colors = { rgb(255, 206, 70), rgb(255, 230, 130), rgb(240, 160, 50) }, Size = Vector3.new(0.7, 0.7, 0.7), Turn = 6, Till = 4 },
	[4] = { Colors = { rgb(120, 214, 255), rgb(190, 240, 255), rgb(70, 160, 250) }, Size = Vector3.new(1.1, 0.3, 1.1), Turn = 5, Till = 6 },
	[8] = { Colors = { rgb(90, 206, 250), rgb(150, 232, 255), rgb(60, 170, 240) }, Size = Vector3.new(1.1, 1.1, 1.1), Turn = 8, Till = 9 },
}
local RINGS = { Count = 3, Color = rgb(150, 255, 210), Width = 0.045 }
local CRYSTALS = { Count = 10, Tall = 0.26, Wide = 0.22, Light = rgb(150, 226, 255), Deep = rgb(56, 156, 250) }
local STARS = { Count = 5, Size = 1.35, Reach = 1.0, Turn = 2.6, Color = rgb(255, 214, 40), Hub = rgb(255, 236, 130) }
local CRACKS = { Count = 7, Joints = 4, Wide = 0.07, Glow = rgb(255, 120, 20), Gold = rgb(255, 226, 110), Edge = rgb(74, 26, 30) }
local RAYS = { Count = 10, Long = 2.6, Wide = 0.75, Color = rgb(255, 214, 80), Clear = 0.35 }
local LIGHT = { First = 0.4, Last = 3, Range = 34 } -- the egg gets brighter all the way
-- The trail: seconds of flight it is long and its longest, at the start and at the end of the
-- tour. Streaks are the thin lines around it.
local TRAIL = { Seconds = { 0.16, 0.3 }, Longest = { 120, 330 }, Shortest = 3, Width = 0.5, Streaks = 4 }
local TRAIL_COLORS = { rgb(255, 170, 200), rgb(130, 220, 90), rgb(255, 200, 80), rgb(110, 200, 255), rgb(255, 120, 200), rgb(170, 120, 255), rgb(255, 110, 30), rgb(70, 200, 240), rgb(255, 210, 70) }
local RIBBONS = { Count = 6, Width = 0.3, Long = 1.4, Wave = 0.5 }

local egg: BasePart? = nil
local pattern: BasePart? = nil
local natural, patternSize, patternAt = Vector3.one, Vector3.one, CFrame.identity
local baseShell, basePattern = WHITE, WHITE
local sized = 0 -- the size the parts have now
local crystals: { any } = {}
local cracks: { any } = {}
local swarm: { BasePart } = {}
local swarmOf = 0
local stars: { Kit.Group } = {}
local rings: { Kit.Circle } = {}
local rays: { any } = {}
local middle: Attachment? = nil -- where the rays start
local lines: { any } = {} -- the trail, its streaks and the ribbons
local cloud: BasePart? = nil -- carries the particles, a disc across the flight
local dust: { any } = {}
local lamp: PointLight? = nil
local length = 0
local painted = -1
local visible = false

-- How much of the mark of biome `index` the egg wears: 0 to 1. till: the mark that takes it away
-- again, down to `rest`.
local function level(index: number, clock: number, till: number?, rest: number?): number
	local on = math.clamp((clock - Config.Tour[index].Mark) / GROW, 0, 1)
	if till and on > 0 then
		on *= 1 - (1 - (rest or 0)) * math.clamp((clock - Config.Tour[till].Mark) / GROW, 0, 1)
	end
	return on
end
-- 0 at the start of the tour, 1 at its end.
local function along(clock: number): number
	return math.clamp((clock - Config.Events.Snap) / (Config.Events.Impact - Config.Events.Snap), 0, 1)
end

-- How far it has turned: slowly in slow motion and around the best moment of each biome.
local function turned(clock: number): number
	local Events = Config.Events
	local angle = math.clamp(clock - Events.Release, 0, Events.Snap - Events.Release) * SPIN.Slow
	angle += math.max(clock - Events.Snap, 0) * SPIN.Fast
	for _, stop in Config.Tour do
		angle -= math.clamp(clock - stop.Best + SPIN.Around, 0, SPIN.Around * 2) * (SPIN.Fast - SPIN.Best)
	end
	return angle
end

-- A frame on the shell of an egg of its natural size, Y pointing straight out of it.
local function onShell(t: number, angle: number): CFrame
	local half = natural / 2
	local function at(height: number): Vector3
		local r = HatchLook.shellRadius(height)
		return Vector3.new(math.cos(angle) * r * half.X, height * half.Y, math.sin(angle) * r * half.Z)
	end
	local up = (at(math.min(t + 0.05, 1)) - at(math.max(t - 0.05, -1))).Unit
	local around = Vector3.new(-math.sin(angle), 0, math.cos(angle))
	local out = up:Cross(around)
	if out.X * math.cos(angle) + out.Z * math.sin(angle) + out.Y * t < 0 then
		out = -out
	end
	return CFrame.fromMatrix(at(t), out:Cross(up).Unit, out.Unit)
end

local function buildEgg()
	local new: BasePart = PetFactory.createEgg(GameConfig.Biomes[1].Egg, 1)
	new.CastShadow = false
	natural, baseShell = new.Size, new.Color
	local layer = new:FindFirstChild("Glow") :: BasePart?
	if layer then
		-- Moved and sized on its own, so it can grow with the shell.
		local weld = layer:FindFirstChildOfClass("Weld")
		patternAt = if weld then weld.C0 else CFrame.identity
		if weld then
			weld:Destroy()
		end
		layer.Anchored, layer.CastShadow = true, false
		patternSize, basePattern = layer.Size, layer.Color
		layer.CFrame = CFrame.new(0, -400, 0)
	end
	new.CFrame = CFrame.new(0, -400, 0)
	new.Parent = Kit.folder()
	egg, pattern = new, layer
end

local function buildCrystals()
	local tall = natural.Y
	local count = math.max(math.ceil(CRYSTALS.Count * Kit.quality), 6)
	for index = 1, count do
		local foot = onShell(((index - 0.5) / count * 2 - 1) * 0.74, index * GOLDEN)
		local high = CRYSTALS.Tall * tall * (if index % 2 == 0 then 0.68 else 1)
		local wide = CRYSTALS.Wide * tall * (if index % 3 == 0 then 0.75 else 1)
		for side = 0, 1 do
			local size = Vector3.new(wide, high, wide * 0.6)
			local color = if side == 0 then CRYSTALS.Light else CRYSTALS.Deep
			table.insert(crystals, {
				Part = Kit.part(size, color, nil, "Wedge"), Full = size, Color = color, Side = side, Index = index, Grown = -1,
				At = foot * CFrame.Angles(0, side * math.pi, 0) * CFrame.new(0, high * 0.36, -wide * 0.3),
			})
		end
	end
end

-- Zigzags of lava from the tip and the foot of the shell to its middle.
local function buildCracks()
	for index = 1, math.max(math.ceil(CRACKS.Count * Kit.quality), 4) do
		local t, angle = (if index % 2 == 0 then -0.72 else 0.78), index / CRACKS.Count * math.pi * 2
		local from = onShell(t, angle)
		for joint = 1, CRACKS.Joints do
			t -= math.sign(t + 0.001 * joint) * (if index % 2 == 0 then 0.3 else 0.33)
			angle += (if joint % 2 == 0 then 1 else -1) * (0.3 + 0.12 * (index % 3))
			local to = onShell(math.clamp(t, -0.8, 0.85), angle)
			local a, b = from.Position, to.Position
			local out = (from.UpVector + to.UpVector).Unit
			-- The shell bends between the two ends, so the strip lies a little deeper there.
			local place = CFrame.lookAt((a + b) / 2, b, out)
			local long = (b - a).Magnitude * 1.08
			-- A dark edge with the glow in it, moved as one.
			local wide = CRACKS.Wide * natural.Y * (1.15 - joint * 0.15)
			local edge, lava = Vector3.new(wide * 1.9, natural.Y * 0.05, long), Vector3.new(wide, natural.Y * 0.075, long)
			local group = Kit.group()
			local dark = Kit.add(group, edge, CRACKS.Edge, CFrame.identity)
			local glow = Kit.add(group, lava, CRACKS.Glow, CFrame.identity, Enum.Material.Neon)
			table.insert(cracks, { Root = group.Root, Dark = dark, Glow = glow, Edge = edge, Lava = lava, At = place, Joint = joint, Grown = -1 })
			from = to
		end
	end
end

local function line(props: any): any
	local from, to = Kit.point(), Kit.point()
	props.From, props.To = from, to
	props.Beam = Kit.beam(from, to, { Segments = 10, Color = ColorSequence.new(props.Color), Transparency = props.Clear })
	table.insert(lines, props)
	return props
end

function IntroEggLook.build()
	sized, length, painted, visible, swarmOf = 0, 0, -1, false, 0
	buildEgg()
	buildCrystals()
	buildCracks()
	for index = 1, math.max(math.ceil(SWARM_COUNT * Kit.quality), 6) do
		swarm[index] = Kit.part(Vector3.one, WHITE)
	end
	for _ = 1, STARS.Count do
		local star = Kit.group()
		Kit.star(star, CFrame.identity, STARS.Size, 0.5, STARS.Color, STARS.Hub)
		table.insert(stars, star)
	end
	for _ = 1, RINGS.Count do
		table.insert(rings, Kit.circle())
	end
	middle = Kit.point()
	for index = 1, RAYS.Count do
		local tip = Kit.point()
		table.insert(rays, { Tip = tip, Long = if index % 2 == 0 then 1 else 0.7, Beam = Kit.beam(middle :: Attachment, tip, {
			Segments = 1, Color = ColorSequence.new(RAYS.Color), Transparency = NumberSequence.new(RAYS.Clear, 1), Width0 = 0,
		}) })
	end

	-- Clear at the egg, so its back stays in sight from behind.
	local soft = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.95), NumberSequenceKeypoint.new(0.14, 0.3), NumberSequenceKeypoint.new(1, 1) })
	local crisp = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.1, 0.1), NumberSequenceKeypoint.new(0.7, 0.35), NumberSequenceKeypoint.new(1, 1) })
	line({ Kind = "Trail", Color = WHITE, Clear = soft, Width = TRAIL.Width, Turn = 0, Out = 0 })
	for index = 1, TRAIL.Streaks do
		line({ Kind = "Streak", Color = WHITE, Clear = crisp, Width = 0.06, Turn = (index + 0.5) / TRAIL.Streaks * math.pi * 2, Out = 0.62 })
	end
	for index = 1, RIBBONS.Count do
		-- Three on either side, like a cape: the egg stays free in the middle.
		local side = if index <= RIBBONS.Count / 2 then -1 else 1
		local row = (index - 1) % (RIBBONS.Count / 2)
		line({ Kind = "Ribbon", Color = Color3.fromHSV((index - 1) / RIBBONS.Count, 0.85, 1), Clear = crisp, Width = RIBBONS.Width, Turn = side * math.rad(62 + row * 34), Out = 0.6 + row * 0.08, Seed = index })
	end

	local disc = Kit.part(Vector3.one, WHITE)
	disc.Transparency = 1
	cloud = disc
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Enabled = LIGHT.Range, 0, false
	light.Parent = disc
	lamp = light
	-- Particles leave the rim of the disc, so none of them lies over the egg.
	local rim = {
		Shape = Enum.ParticleEmitterShape.Disc, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, ShapePartial = 0.8,
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(14, 14), LockedToPart = true,
	}
	-- From mark `first` until mark `till`.
	local function add(first: number, till: number?, texture: string, rate: number, size: number, speed: number, life: number, from: Color3, to: Color3, glow: number)
		local item = Kit.emitter(disc, texture, rim)
		item.Rate, item.Size, item.LightEmission = rate * Kit.quality, Kit.fade(size), glow
		item.Speed, item.Lifetime = NumberRange.new(speed * 0.6, speed), NumberRange.new(life * 0.6, life)
		item.Color = ColorSequence.new(from, to)
		if texture == "Smoke" then
			item.Transparency = NumberSequence.new(0.5, 1)
		end
		table.insert(dust, { Emitter = item, First = first, Till = till })
	end
	add(3, 4, "Smoke", 34, 2.6, 34, 0.7, rgb(255, 222, 130), rgb(236, 170, 70), 0.2)
	add(4, 6, "Spark", 30, 1.3, 30, 0.7, rgb(190, 236, 255), rgb(100, 190, 255), 0.4)
	add(6, 8, "Spark", 34, 1.5, 34, 0.7, rgb(255, 236, 150), rgb(170, 120, 255), 0.5)
	add(7, 8, "Spark", 46, 1.5, 44, 0.6, rgb(255, 180, 50), rgb(236, 50, 16), 0.5)
	add(8, 9, "Spark", 50, 1.8, 40, 0.7, rgb(170, 236, 255), rgb(50, 170, 240), 0.3)
	add(9, nil, "Spark", 60, 2, 52, 0.8, rgb(255, 240, 160), rgb(255, 180, 40), 0.6)
end

local function hideAll()
	if not visible then
		return
	end
	visible = false
	if egg then
		Kit.hide(egg)
	end
	if pattern then
		Kit.hide(pattern)
	end
	for _, item in crystals do
		Kit.hide(item.Part)
	end
	for _, item in cracks do
		Kit.hide(item.Root)
	end
	for _, item in swarm do
		Kit.hide(item)
	end
	for _, item in stars do
		Kit.hide(item.Root)
	end
	for _, ring in rings do
		Kit.hideCircle(ring)
	end
	for _, item in rays do
		item.Beam.Enabled = false
	end
	for _, item in lines do
		item.Beam.Enabled = false
	end
	if lamp then
		lamp.Enabled = false
	end
	for _, item in dust do
		item.Emitter.Enabled = false
		item.Emitter:Clear()
	end
end

-- Colors: ten times a second is plenty.
local function paint(shell: BasePart, clock: number)
	local step = math.floor(clock * 10)
	if step == painted then
		return
	end
	painted = step
	local main, marks = baseShell, basePattern
	for index = 1, #Config.Tour do
		local look = SHELL[index]
		if look then
			local s = level(index, clock)
			main, marks = main:Lerp(look.Shell, s), marks:Lerp(look.Pattern, s)
		end
	end
	shell.Color, shell.Reflectance = main, 0.1 * level(9, clock)
	if pattern then
		pattern.Color = marks
	end
	-- The last sun turns the lava in the cracks to gold.
	local lava = CRACKS.Glow:Lerp(CRACKS.Gold, level(9, clock))
	for _, item in cracks do
		item.Glow.Color = lava
	end
	-- The trail takes the color of the newest mark.
	local trail = rgb(255, 236, 200)
	for index, color in TRAIL_COLORS do
		trail = trail:Lerp(color, level(index, clock))
	end
	local both = ColorSequence.new(trail:Lerp(WHITE, 0.25), trail)
	for _, item in lines do
		if item.Kind ~= "Ribbon" then
			item.Beam.Color = both
		end
	end
	if lamp then
		lamp.Color = trail
	end
end

-- How long a trail may be before it reaches a camera close behind the egg, and which side of the
-- egg the camera sees (longer than 0.5 only when it looks from the side).
local function getRoom(at: Vector3, way: Vector3): (number, Vector3)
	local camera = workspace.CurrentCamera
	if not camera then
		return math.huge, Vector3.zero
	end
	local toEye = camera.CFrame.Position - at
	local behind = -toEye:Dot(way)
	local across = toEye + way * behind
	local aside = across.Magnitude
	local seen = if aside > 0.1 then across.Unit * math.clamp((aside - 7) / 8, 0, 1) else Vector3.zero
	if behind <= 0 then
		return math.huge, seen
	end
	return behind * 0.65 + math.max(aside - 10, 0) * 8, seen
end

-- at: the middle of the egg, or nil while there is none. way: where it flies. speed: studs a
-- second. moving: false while the clock stands still, so the trail stays as it is.
function IntroEggLook.step(dt: number, clock: number, at: Vector3?, size: number, way: Vector3, speed: number, moving: boolean)
	local shell = egg
	if not at or not shell then
		hideAll()
		return
	end
	visible = true
	local scale = size / natural.Y
	paint(shell, clock)

	-- THE EGG. Sizes change in small steps, positions always.
	local resize = math.abs(size - sized) > sized * 0.012
	if resize then
		sized = size
		shell.Size = natural * scale
		if pattern then
			pattern.Size = patternSize * scale
		end
	end
	-- Any two directions across the flight; steady, because it never points straight along Z.
	local up = Vector3.zAxis:Cross(way)
	up = if up.Magnitude > 0.05 then up.Unit else Vector3.yAxis
	local angle = turned(clock)
	local place = CFrame.new(at) * CFrame.Angles(angle * 0.23, 0, -angle)
	Kit.move(shell, place)
	if pattern then
		Kit.move(pattern, place * CFrame.new(patternAt.Position * scale) * patternAt.Rotation)
	end

	-- X along the flight, so everything around the egg turns with its way.
	local frame = CFrame.fromMatrix(at, way, up)
	local pace = if Kit.calm then 0.5 else 1

	-- SNOW: crystals push out of the shell, one after the other. The lava melts them.
	local frostAge, melt = clock - Config.Tour[4].Mark, 1 - level(7, clock)
	for _, item in crystals do
		local grown = if frostAge > 0 then Kit.pop((frostAge - item.Index * 0.025) / 0.28) * melt else 0
		if grown <= 0.02 then
			Kit.hide(item.Part)
		else
			if resize or grown ~= item.Grown then
				item.Grown = grown
				item.Part.Size = item.Full * scale * grown
			end
			Kit.move(item.Part, place * CFrame.new(item.At.Position * scale * (0.75 + 0.25 * grown)) * item.At.Rotation)
		end
	end

	-- VOLCANO: cracks run over the shell.
	local hot = math.max(clock - Config.Tour[7].Mark, 0)
	for _, item in cracks do
		local grown = Kit.out((hot - (item.Joint - 1) * 0.07) / 0.12)
		if grown <= 0 then
			Kit.hide(item.Root)
		else
			if resize or grown ~= item.Grown then
				item.Grown = grown
				local open = Vector3.new(grown, 1, 1) * scale
				item.Dark.Size, item.Glow.Size = item.Edge * open, item.Lava * open
			end
			Kit.move(item.Root, place * CFrame.new(item.At.Position * scale) * item.At.Rotation)
		end
	end

	-- PETALS, LEAVES, GOLD, ICE and WATER swirl behind it, one kind at a time.
	local kind, shown = 0, 0
	for index, look in SWARM do
		local s = level(index, clock, look.Till)
		if s > shown then
			kind, shown = index, s
		end
	end
	local look = SWARM[kind]
	if kind ~= swarmOf then
		swarmOf = kind
		for index, part in swarm do
			if look then
				part.Size, part.Color = look.Size, look.Colors[index % #look.Colors + 1]
			end
		end
	end
	for index, part in swarm do
		if not look then
			Kit.hide(part)
		else
			-- They start at its side and fall back in a widening screw.
			local s = (clock * 1.3 * pace + index / #swarm) % 1
			local turn = clock * look.Turn * pace + index * GOLDEN
			local far = size * (0.72 + s * 0.55) * shown
			Kit.move(part, frame * CFrame.new(size * (0.25 - s * 2.6), math.cos(turn) * far, math.sin(turn) * far) * CFrame.Angles(turn * 1.7, turn, 0))
		end
	end

	-- COSMIC: stars around it, their orbit tilted so they frame the egg from behind too.
	local gold = level(6, clock)
	for index, star in stars do
		if gold <= 0 then
			Kit.hide(star.Root)
		else
			local turn = clock * STARS.Turn * pace + index / STARS.Count * math.pi * 2
			Kit.move(star.Root, frame * CFrame.Angles(0, 0.45, 0.3) * CFrame.Angles(turn, 0, 0)
				* CFrame.new(0, size * STARS.Reach * Kit.pop(gold), 0) * CFrame.Angles(-turn * 1.6, 0, 0))
		end
	end

	-- MEADOW: rings of wind that hang around it, thinner once there is more to see.
	local wind = level(1, clock)
	local thin = level(1, clock, 4, 0.5)
	for index, ring in rings do
		if wind <= 0 then
			Kit.hideCircle(ring)
		else
			local s = (clock * 1.5 * pace + index / RINGS.Count) % 1
			Kit.setCircle(ring, Kit.facing(at + way * size * (0.5 - s * 2.4), way), size * (0.72 + s * 0.5) * wind, size * RINGS.Width * thin, RINGS.Color, 0.3 + 1.4 * math.abs(s - 0.5))
		end
	end

	-- SKY TEMPLE: the sun behind it, always on the far side from the camera.
	local sun = level(9, clock)
	local camera = workspace.CurrentCamera
	if middle and camera and sun > 0 then
		local view = at - camera.CFrame.Position
		view = if view.Magnitude > 0.1 then view.Unit else way
		local behind = Kit.facing(at + view * size * 0.8, view)
		middle.Position = behind.Position
		for index, ray in rays do
			local angle = index / RAYS.Count * math.pi * 2 + clock * 0.5 * pace
			local long = size * RAYS.Long * ray.Long * Kit.pop(sun)
			ray.Tip.Position = behind * Vector3.new(math.cos(angle) * long, 0, math.sin(angle) * long)
			ray.Beam.Width1 = size * RAYS.Wide
			ray.Beam.Enabled = true
		end
	else
		for _, ray in rays do
			ray.Beam.Enabled = false
		end
	end
	if lamp then
		local bright = along(clock)
		lamp.Enabled = clock > Config.Events.Snap
		lamp.Brightness = LIGHT.First + (LIGHT.Last - LIGHT.First) * bright
	end

	-- THE TRAIL
	if moving then
		local far = along(clock)
		local seconds = TRAIL.Seconds[1] + (TRAIL.Seconds[2] - TRAIL.Seconds[1]) * far
		local goal = math.clamp(speed * seconds, TRAIL.Shortest, TRAIL.Longest[1] + (TRAIL.Longest[2] - TRAIL.Longest[1]) * far)
		length += (goal - length) * math.min(dt * 9, 1)
	end
	local room, seen = getRoom(at, way)
	local flying = clock > Config.Events.Release + 0.05
	local side = way:Cross(up).Unit
	local rainbow = level(5, clock)
	-- The rainbow stays, but once the stars are there it gets thin and ends in points.
	local slim = level(5, clock, 6, 0.4)
	for _, item in lines do
		local power = if item.Kind == "Trail" then 1 elseif item.Kind == "Streak" then wind else rainbow
		local on = flying and power > 0
		item.Beam.Enabled = on
		if on then
			local ribbon = item.Kind == "Ribbon"
			local out = up * math.cos(item.Turn) + side * math.sin(item.Turn)
			local long = math.max(math.min(length * (if ribbon then RIBBONS.Long else 1) * power, room), 0.5)
			local sway = Vector3.zero
			if ribbon then
				sway = (up * math.noise(clock * 1.7 * pace, item.Seed * 2.1) + side * math.noise(clock * 1.4 * pace, item.Seed * 3.3)) * RIBBONS.Wave
			end
			local from = at - way * size * 0.45 + out * size * item.Out
			local to = from - way * long + (out * (if ribbon then 0.12 else 0) + sway * 0.5) * math.min(long, 60)
			item.From.CFrame = CFrame.lookAlong(from, sway - way) * CFrame.Angles(0, math.pi / 2, 0)
			item.To.CFrame = CFrame.lookAlong(to, sway * 1.6 - way) * CFrame.Angles(0, math.pi / 2, 0)
			item.Beam.CurveSize0, item.Beam.CurveSize1 = long * 0.33, long * 0.33
			-- Those between the camera and the egg get thin, so they don't cover it.
			local wide = size * item.Width * (if ribbon then slim else 1) * (if item.Kind == "Trail" then 1 else math.clamp(1.1 - out:Dot(seen) * 1.6, 0.1, 1))
			item.Beam.Width0, item.Beam.Width1 = wide, if ribbon then wide * 0.6 * slim else 0
		end
	end

	local disc = cloud
	if disc then
		if resize then
			disc.Size = Vector3.new(size * 1.25, 0.4, size * 1.25)
		end
		Kit.move(disc, Kit.facing(at - way * size * 0.2, -way))
	end
	for _, item in dust do
		item.Emitter.Enabled = level(item.First, clock) > 0 and not (item.Till and level(item.Till, clock) > 0)
	end
end

function IntroEggLook.stop()
	egg, pattern, cloud, lamp, middle, visible = nil, nil, nil, nil, nil, false
	for _, list in { crystals, cracks, swarm, stars, rings, rays, lines, dust } :: { any } do
		table.clear(list)
	end
end

return IntroEggLook
