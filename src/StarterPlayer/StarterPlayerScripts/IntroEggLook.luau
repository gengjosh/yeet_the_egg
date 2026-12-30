--!strict
-- IntroEggLook: the flying egg of the intro and everything it wears. Each portal it has passed adds
-- one more thing: wind rings, ice crystals, gold and stars, flames, and at last the whole rainbow
-- with lightning and giant ribbons. How much of each follows from the clock alone.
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
local GROW = 0.22 -- seconds a new power takes to appear

local SPIN = { Slow = 1.6, Fast = 9, Portal = 3 } -- radians a second: slow motion, flight, inside a portal
-- The shell and its pattern from each portal on. The last one is the rainbow.
local SHELL = {
	{ Shell = rgb(196, 255, 176), Pattern = rgb(40, 214, 120) },
	{ Shell = rgb(150, 220, 255), Pattern = rgb(40, 130, 240) },
	{ Shell = rgb(255, 190, 30), Pattern = rgb(255, 240, 150) },
	{ Shell = rgb(255, 150, 24), Pattern = rgb(226, 40, 16) },
}
local RAINBOW = { Turn = 0.55, CalmTurn = 0.2, Strong = 0.72 } -- rounds of the color wheel a second
local RINGS = { Count = 3, Color = rgb(150, 255, 210), Width = 0.055 }
local CRYSTALS = { Count = 11, Tall = 0.28, Wide = 0.22, Light = rgb(214, 246, 255), Deep = rgb(70, 170, 250) }
local STARS = { Count = 5, Size = 1.35, Reach = 1.0, Turn = 2.6, Color = rgb(255, 214, 40), Hub = rgb(255, 246, 190) }
local FLAMES = { Count = 9, Tall = 8, Wide = 3.8, Outer = rgb(240, 66, 16), Inner = rgb(255, 176, 24), Turn = 1.3 }
local ARCS = { Count = 3, Joints = 4, Color = rgb(196, 236, 255), Width = 0.55 }
-- The trail: seconds of flight it is long, and its longest. Streaks are the thin lines around it.
local TRAIL = { Seconds = 0.2, Longest = 190, Shortest = 3, Width = 0.5, Streaks = 4, StreakColor = rgb(214, 255, 232) }
local TRAIL_COLORS = { rgb(120, 245, 150), rgb(110, 200, 255), rgb(255, 200, 40), rgb(255, 96, 20), rgb(255, 90, 220) }
local RIBBONS = { Count = 6, Width = 0.34, Long = 1.5, Wave = 0.5 }

local egg: BasePart? = nil
local pattern: BasePart? = nil
local natural, patternSize, patternAt = Vector3.one, Vector3.one, CFrame.identity
local baseShell, basePattern = WHITE, WHITE
local sized = 0 -- the size the parts have now
local crystals: { any } = {}
local stars: { Kit.Group }, flames: { Kit.Group } = {}, {}
local rings: { Kit.Circle } = {}
local arcs: { any } = {}
local lines: { any } = {} -- the trail, its streaks and the ribbons
local cloud: BasePart? = nil -- carries the particles, a disc across the flight
local dust: { ParticleEmitter } = {}
local length = 0
local painted = -1
local visible = false

-- How much of what portal `index` gives the egg wears: 0 to 1.
local function level(index: number, clock: number): number
	local portal = Config.Portals[index]
	return if portal then math.clamp((clock - portal.At) / GROW, 0, 1) else 0
end

-- How far it has turned. It turns slowly in slow motion and inside a portal.
local function turned(clock: number): number
	local Events, Slow = Config.Events, Config.Slow
	local angle = math.clamp(clock - Events.Release, 0, Events.Snap - Events.Release) * SPIN.Slow
	angle += math.max(clock - Events.Snap, 0) * SPIN.Fast
	for _, portal in Config.Portals do
		angle -= math.clamp(clock - portal.At + Slow.Before, 0, Slow.Before + Slow.After) * (SPIN.Fast - SPIN.Portal)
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

local function line(props: any): any
	local from, to = Kit.point(), Kit.point()
	props.From, props.To = from, to
	props.Beam = Kit.beam(from, to, { Segments = 10, Color = ColorSequence.new(props.Color), Transparency = props.Clear })
	table.insert(lines, props)
	return props
end

function IntroEggLook.build()
	sized, length, painted, visible = 0, 0, -1, false
	buildEgg()
	buildCrystals()
	for _ = 1, STARS.Count do
		local star = Kit.group()
		Kit.star(star, CFrame.identity, STARS.Size, 0.5, STARS.Color, STARS.Hub)
		table.insert(stars, star)
	end
	for index = 1, FLAMES.Count do
		local flame = Kit.group()
		local big = if index % 2 == 0 then 0.72 else 1
		Kit.triangle(flame, CFrame.identity, FLAMES.Tall * big, FLAMES.Wide, 0.9, FLAMES.Outer)
		Kit.triangle(flame, CFrame.identity, FLAMES.Tall * big * 0.58, FLAMES.Wide * 0.56, 1.3, FLAMES.Inner, Enum.Material.Neon)
		table.insert(flames, flame)
	end
	for _ = 1, RINGS.Count do
		table.insert(rings, Kit.circle())
	end
	for index = 1, ARCS.Count do
		local arc = { Points = {}, Beams = {} }
		for joint = 1, ARCS.Joints do
			arc.Points[joint] = Kit.point()
			if joint > 1 then
				local width = ARCS.Width * (1.2 - joint * 0.2)
				arc.Beams[joint - 1] = Kit.beam(arc.Points[joint - 1], arc.Points[joint], {
					Segments = 1, Color = ColorSequence.new(if index % 2 == 0 then rgb(255, 170, 250) else ARCS.Color), Width0 = width, Width1 = width * 0.75, LightEmission = 0.8, Brightness = 2,
				})
			end
		end
		table.insert(arcs, arc)
	end

	-- Clear at the egg, so its back stays in sight from behind.
	local soft = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.95), NumberSequenceKeypoint.new(0.14, 0.3), NumberSequenceKeypoint.new(1, 1) })
	local crisp = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.1, 0.1), NumberSequenceKeypoint.new(0.7, 0.35), NumberSequenceKeypoint.new(1, 1) })
	line({ Kind = "Trail", Color = WHITE, Clear = soft, Width = TRAIL.Width, Turn = 0, Out = 0, Shown = 0 })
	for index = 1, TRAIL.Streaks do
		line({ Kind = "Streak", Color = TRAIL.StreakColor, Clear = crisp, Width = 0.07, Turn = (index + 0.5) / TRAIL.Streaks * math.pi * 2, Out = 0.62 })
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
	-- Particles leave the rim of the disc, so none of them lies over the egg.
	local rim = {
		Shape = Enum.ParticleEmitterShape.Disc, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, ShapePartial = 0.8,
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(14, 14), LockedToPart = true,
	}
	local function add(texture: string, rate: number, size: number, speed: number, life: number, first: Color3, last: Color3, glow: number)
		local item = Kit.emitter(disc, texture, rim)
		item.Rate, item.Size, item.LightEmission = rate * Kit.quality, Kit.fade(size), glow
		item.Speed, item.Lifetime = NumberRange.new(speed * 0.6, speed), NumberRange.new(life * 0.6, life)
		item.Color = ColorSequence.new(first, last)
		table.insert(dust, item)
	end
	add("Spark", 22, 0.8, 50, 0.5, WHITE, TRAIL_COLORS[1], 0.4)
	add("Spark", 30, 1.3, 30, 0.7, WHITE, rgb(130, 210, 255), 0.4)
	add("Spark", 34, 1.5, 34, 0.7, rgb(255, 244, 190), rgb(255, 190, 30), 0.6)
	add("Fire", 60, 4.2, 40, 0.55, rgb(255, 190, 50), rgb(230, 40, 10), 0.35)
	add("Spark", 60, 2, 52, 0.8, rgb(255, 120, 220), rgb(110, 200, 255), 0.6)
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
	for _, item in stars do
		Kit.hide(item.Root)
	end
	for _, item in flames do
		Kit.hide(item.Root)
	end
	for _, ring in rings do
		Kit.hideCircle(ring)
	end
	for _, arc in arcs do
		for _, beam in arc.Beams do
			beam.Enabled = false
		end
	end
	for _, item in lines do
		item.Beam.Enabled = false
	end
	for _, item in dust do
		item.Enabled = false
		item:Clear()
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
	for index, look in SHELL do
		local s = level(index, clock)
		main, marks = main:Lerp(look.Shell, s), marks:Lerp(look.Pattern, s)
	end
	local all = level(5, clock)
	local hue = clock * (if Kit.calm then RAINBOW.CalmTurn else RAINBOW.Turn)
	if all > 0 then
		main = main:Lerp(Color3.fromHSV(hue % 1, RAINBOW.Strong, 1), all)
		marks = marks:Lerp(Color3.fromHSV((hue + 0.45) % 1, RAINBOW.Strong, 1), all)
		for _, item in crystals do
			item.Part.Color = item.Color:Lerp(Color3.fromHSV((hue + item.Index * 0.13) % 1, if item.Side == 0 then 0.55 else 0.85, 1), all)
		end
	end
	shell.Color, shell.Reflectance = main, 0.12 * level(3, clock)
	if pattern then
		pattern.Color = marks
	end
	-- The trail takes the color of the newest power.
	local trail = WHITE
	for index, color in TRAIL_COLORS do
		trail = trail:Lerp(color, level(index, clock))
	end
	lines[1].Beam.Color = ColorSequence.new(trail:Lerp(WHITE, 0.4), trail)
end

-- How long a trail may be before it reaches a camera close behind the egg, and which side of the
-- egg the camera sees (longer than 0.5 only when it looks from the side).
local function getRoom(at: Vector3, way: Vector3): (number, Vector3)
	local camera = workspace.CurrentCamera
	if not camera then
		return TRAIL.Longest, Vector3.zero
	end
	local toEye = camera.CFrame.Position - at
	local behind = -toEye:Dot(way)
	local across = toEye + way * behind
	local aside = across.Magnitude
	local seen = if aside > 0.1 then across.Unit * math.clamp((aside - 7) / 8, 0, 1) else Vector3.zero
	if behind <= 0 then
		return TRAIL.Longest, seen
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
	local angle = turned(clock)
	local place = CFrame.new(at) * CFrame.Angles(angle * 0.23, 0, -angle)
	Kit.move(shell, place)
	if pattern then
		Kit.move(pattern, place * CFrame.new(patternAt.Position * scale) * patternAt.Rotation)
	end

	-- FROST: crystals push out of the shell, one after the other.
	local frost = Config.Portals[2]
	local frostAge = if frost then clock - frost.At else -1
	for _, item in crystals do
		local grown = if frostAge > 0 then Kit.pop((frostAge - item.Index * 0.025) / 0.28) else 0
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

	-- GOLDEN: stars around it, their orbit tilted so they frame the egg from behind too.
	local gold = level(3, clock)
	local pace = if Kit.calm then 0.5 else 1
	for index, star in stars do
		if gold <= 0 then
			Kit.hide(star.Root)
		else
			local turn = clock * STARS.Turn * pace + index / STARS.Count * math.pi * 2
			Kit.move(star.Root, CFrame.new(at) * CFrame.Angles(0, 0.45, 0.3) * CFrame.Angles(turn, 0, 0)
				* CFrame.new(0, size * STARS.Reach * Kit.pop(gold), 0) * CFrame.Angles(-turn * 1.6, 0, 0))
		end
	end

	-- INFERNO: tongues of fire swept back, like a crown when you see it from behind.
	local fire = level(4, clock)
	for index, flame in flames do
		if fire <= 0 then
			Kit.hide(flame.Root)
		else
			local flicker = math.noise(clock * 5 * pace, index * 3.7)
			Kit.move(flame.Root, CFrame.new(at - way * size * 0.12) * CFrame.Angles(index / FLAMES.Count * math.pi * 2 + clock * FLAMES.Turn * pace, 0, 0)
				* CFrame.new(0, size * 0.36, 0) * CFrame.Angles(0, 0, math.rad(58) + flicker * 0.35) * CFrame.new(0, (fire - 1) * FLAMES.Tall + flicker * 1.6, 0))
		end
	end

	-- SPEED: rings of wind that hang around it.
	local wind = level(1, clock)
	for index, ring in rings do
		if wind <= 0 then
			Kit.hideCircle(ring)
		else
			local s = (clock * 1.5 * pace + index / RINGS.Count) % 1
			Kit.setCircle(ring, Kit.facing(at + way * size * (0.5 - s * 2.4), way), size * (0.72 + s * 0.5) * wind, size * RINGS.Width, RINGS.Color, 0.25 + 1.5 * math.abs(s - 0.5))
		end
	end

	-- MYTHICAL: lightning that crawls around it. It writhes and never blinks.
	local all = level(5, clock)
	for index, arc in arcs do
		if all > 0 then
			local pull = if Kit.calm then 0.6 else 3.2
			for joint, point in arc.Points do
				local around = index / ARCS.Count * math.pi * 2 + joint * 0.55 + clock * 1.1 * pace
				local out = size * (0.78 + 0.32 * math.noise(clock * pull, index * 5.1, joint * 2.3)) * all
				point.Position = at + Vector3.new(size * (0.45 - joint * 0.42 + 0.3 * math.noise(clock * pull, joint * 4.7, index)), math.cos(around) * out, math.sin(around) * out)
			end
		end
		for _, beam in arc.Beams do
			beam.Enabled = all > 0
		end
	end

	-- THE TRAIL
	if moving then
		local goal = math.clamp(speed * TRAIL.Seconds, TRAIL.Shortest, TRAIL.Longest)
		length += (goal - length) * math.min(dt * 9, 1)
	end
	local room, seen = getRoom(at, way)
	local flying = clock > Config.Events.Release + 0.05
	local up = way:Cross(Vector3.zAxis).Unit
	local side = way:Cross(up).Unit
	for _, item in lines do
		local power = if item.Kind == "Trail" then 1 elseif item.Kind == "Streak" then wind else all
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
			local from = at - way * size * 0.25 + out * size * item.Out
			local to = from - way * long + (out * (if ribbon then 0.12 else 0) + sway * 0.5) * math.min(long, 60)
			item.From.CFrame = CFrame.lookAlong(from, sway - way) * CFrame.Angles(0, math.pi / 2, 0)
			item.To.CFrame = CFrame.lookAlong(to, sway * 1.6 - way) * CFrame.Angles(0, math.pi / 2, 0)
			item.Beam.CurveSize0, item.Beam.CurveSize1 = long * 0.33, long * 0.33
			-- Those between the camera and the egg get thin, so they don't cover it.
			local wide = size * item.Width * (if ribbon then math.clamp(1.1 - out:Dot(seen) * 1.6, 0.1, 1) else 1)
			item.Beam.Width0, item.Beam.Width1 = wide, if ribbon then wide * 0.6 else 0
		end
	end

	local disc = cloud
	if disc then
		if resize then
			disc.Size = Vector3.new(size * 1.25, 0.4, size * 1.25)
		end
		Kit.move(disc, Kit.facing(at - way * size * 0.2, -way))
	end
	for index, item in dust do
		-- The rainbow sparks replace the first three, so there are never too many.
		item.Enabled = level(index, clock) > 0 and (index >= 4 or all < 1)
	end
end

function IntroEggLook.stop()
	egg, pattern, cloud, visible = nil, nil, nil, false
	for _, list in { crystals, stars, flames, rings, arcs, lines, dust } :: { any } do
		table.clear(list)
	end
end

return IntroEggLook
