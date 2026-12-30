--!strict
-- IntroEggKit: what the effects of IntroEgg are made of. Parts and circles of light are built once,
-- parked out of sight and moved. Everything follows from the clock it is given, so the intro can
-- start anywhere and stand still.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local prop = require(script.Parent:WaitForChild("HatchProp"))
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

local Kit = {}
Kit.quality = 1 -- share of the particles and loose pieces this device gets
Kit.calm = false -- "Reduce shake and flashes"

local CHUNKS = 70 -- loose pieces at a time, on a strong device
local CIRCLES = 9 -- shock rings at a time
local KAPPA = 0.5523 -- handle length that makes a quarter circle
local AWAY = CFrame.new(0, -400, 0)
local WHITE = Color3.new(1, 1, 1)
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local TEXTURES = {
	Spark = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
}

export type Group = { Root: BasePart }
export type Circle = { Points: { Attachment }, Beams: { Beam }, On: boolean, Color: Color3?, Clear: number }
-- A shock ring: grows to Radius in Time seconds around the up axis of Place.
export type Wave = { At: number, Place: CFrame, Radius: number, Time: number, Width: number, Color: Color3 }
-- Pieces thrown out of From. Drift is added to every speed. Flat ones are tiles.
-- Hole: none starts closer to the line of flight than this, so the egg stays in sight.
export type Spray = {
	At: number, From: Vector3, Count: number, Colors: { Color3 }, Size: number, Speed: number, Life: number,
	Drift: Vector3?, Gravity: number?, Spread: Vector3?, Hole: number?, Flat: boolean?, Up: boolean?,
	Pool: string?, -- pieces of another kind than plain blocks; see Kit.pool
	Neon: boolean?,
}

local folder: Folder? = nil
local holder: Part? = nil -- carries every attachment; it stays at the origin
local moving: { BasePart }, goals: { CFrame } = {}, {}
local shown: { [BasePart]: boolean } = {}
local emitters: { ParticleEmitter } = {}
local still = false
local circles: { Circle } = {}
local waves: { any } = {}
local pools: { [string]: { BasePart } } = {} -- by kind, the pieces nobody uses now
local fixed: { [string]: boolean } = {} -- kinds made of several parts: they keep their size and colors
local planned = 0
local sprays: { any } = {}
local puffs: { [string]: { Part: BasePart, Emitter: ParticleEmitter } } = {}

function Kit.folder(): Folder?
	return folder
end
function Kit.smooth(s: number): number
	s = math.clamp(s, 0, 1)
	return s * s * (3 - 2 * s)
end
-- Fast at first, then it settles.
function Kit.out(s: number): number
	return 1 - (1 - math.clamp(s, 0, 1)) ^ 3
end
-- Pops a little past its size.
function Kit.pop(s: number): number
	s = math.clamp(s, 0, 1) - 1
	return 1 + 2.7 * s * s * s + 1.7 * s * s
end

-- PARTS ------------------------------------------------------------------------------
function Kit.part(size: Vector3, color: Color3, material: Enum.Material?, shape: string?): BasePart
	local item = prop(size, color, material or PLASTIC, shape == "Wedge")
	if shape == "Ball" then
		(item :: Part).Shape = Enum.PartType.Ball
		item.MaterialVariant = ""
	elseif shape == "Cylinder" then
		(item :: Part).Shape = Enum.PartType.Cylinder
	end
	item.CFrame = AWAY
	item.Parent = folder
	return item
end
-- Several parts that move as one: only the root is moved.
function Kit.group(): Group
	local root = Kit.part(Vector3.one * 0.2, WHITE)
	root.Transparency = 1
	return { Root = root }
end
function Kit.add(group: Group, size: Vector3, color: Color3, at: CFrame, material: Enum.Material?, shape: string?): BasePart
	local item = Kit.part(size, color, material, shape)
	item.Parent = nil
	item.Anchored, item.Massless = false, true
	item.CFrame = group.Root.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = group.Root, item, at
	weld.Parent = item
	item.Parent = group.Root
	return item
end
-- A triangle standing on `at`, its tip along +Y, flat towards +X and -X.
function Kit.triangle(group: Group, at: CFrame, high: number, wide: number, thick: number, color: Color3, material: Enum.Material?)
	for side = 0, 1 do
		local shade = if side == 0 or material == NEON then color else color:Lerp(Color3.new(), 0.14)
		Kit.add(group, Vector3.new(thick, high, wide / 2), shade, at * CFrame.Angles(0, side * math.pi, 0) * CFrame.new(0, high / 2, -wide / 4), material, "Wedge")
	end
end
-- A five-pointed star, flat towards +X and -X.
function Kit.star(group: Group, at: CFrame, radius: number, thick: number, color: Color3, hub: Color3)
	local inner = radius * 0.46
	for index = 0, 4 do
		local foot = at * CFrame.Angles(index / 5 * math.pi * 2, 0, 0) * CFrame.new(0, inner * 0.72, 0)
		Kit.triangle(group, foot, radius - inner * 0.72, inner * 1.36, thick, color)
	end
	Kit.add(group, Vector3.new(thick * 1.25, inner * 1.6, inner * 1.6), hub, at, nil, "Cylinder")
end

function Kit.move(part: BasePart, goal: CFrame)
	table.insert(moving, part)
	table.insert(goals, goal)
	shown[part] = true
end
function Kit.hide(part: BasePart)
	if shown[part] then
		shown[part] = nil
		table.insert(moving, part)
		table.insert(goals, AWAY)
	end
end

-- PARTICLES --------------------------------------------------------------------------
function Kit.fade(size: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5), NumberSequenceKeypoint.new(0.2, size), NumberSequenceKeypoint.new(1, 0) })
end
function Kit.emitter(parent: Instance, texture: string, props: { [string]: any }): ParticleEmitter
	local item = Instance.new("ParticleEmitter")
	item.Texture = TEXTURES[texture]
	item.Rotation, item.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-160, 160)
	item.Enabled = false
	for name, value in props do
		(item :: any)[name] = value
	end
	item.TimeScale = if still then 0 else 1
	item.Parent = parent
	table.insert(emitters, item)
	return item
end
-- Stops every particle where it is, or lets them go on.
function Kit.still(stop: boolean)
	if still ~= stop then
		still = stop
		for _, item in emitters do
			item.TimeScale = if stop then 0 else 1
		end
	end
end
-- One burst of particles, right now.
function Kit.puff(texture: string, from: Vector3, color: Color3, count: number, speed: number, size: number, life: number?)
	local puff = puffs[texture]
	if not puff then
		return
	end
	local item, long = puff.Emitter, life or 0.8
	puff.Part.CFrame = CFrame.new(from)
	item.Color = if texture == "Smoke" then ColorSequence.new(color) else ColorSequence.new(color:Lerp(WHITE, 0.35), color)
	item.Size = if texture == "Smoke" then NumberSequence.new(size, size * 2.2) else Kit.fade(size)
	item.Speed = NumberRange.new(speed * 0.3, speed)
	item.Lifetime = NumberRange.new(long * 0.5, long)
	item:Emit(math.max(math.floor(count * Kit.quality), 1))
end

-- BEAMS AND CIRCLES --------------------------------------------------------------------
function Kit.point(): Attachment
	local item = Instance.new("Attachment")
	item.Parent = holder
	return item
end
function Kit.beam(from: Attachment, to: Attachment, props: { [string]: any }): Beam
	local item = Instance.new("Beam")
	item.Attachment0, item.Attachment1 = from, to
	-- Mostly its own colour: added light would turn white in front of a bright sky.
	item.LightEmission, item.LightInfluence, item.Brightness = 0.25, 0, 1.4
	item.FaceCamera = true
	item.Enabled = false
	for name, value in props do
		(item :: any)[name] = value
	end
	item.Parent = holder
	return item
end
-- A frame at `at` whose up axis is `way`.
function Kit.facing(at: Vector3, way: Vector3): CFrame
	local side = way:Cross(Vector3.yAxis)
	side = if side.Magnitude < 0.01 then Vector3.xAxis else side.Unit
	return CFrame.fromMatrix(at, side, way)
end
function Kit.circle(): Circle
	local points, beams = {}, {}
	for index = 1, 4 do
		points[index] = Kit.point()
	end
	for index = 1, 4 do
		beams[index] = Kit.beam(points[index], points[index % 4 + 1], { Segments = 12 })
	end
	return { Points = points, Beams = beams, On = false, Clear = -1 }
end
function Kit.setCircle(circle: Circle, place: CFrame, radius: number, width: number, color: Color3, clear: number)
	for index, point in circle.Points do
		local angle = index * math.pi / 2
		local c, s = math.cos(angle), math.sin(angle)
		point.CFrame = place * CFrame.fromMatrix(Vector3.new(c * radius, 0, s * radius), Vector3.new(-s, 0, c), Vector3.yAxis)
	end
	local tint = circle.Color ~= color
	local fade = math.abs(circle.Clear - clear) > 0.02
	for _, beam in circle.Beams do
		beam.CurveSize0, beam.CurveSize1 = radius * KAPPA, radius * KAPPA
		beam.Width0, beam.Width1 = width, width
		if tint then
			beam.Color = ColorSequence.new(color)
		end
		if fade then
			beam.Transparency = NumberSequence.new(math.clamp(clear, 0, 1))
		end
		beam.Enabled = true
	end
	if fade then
		circle.Clear = clear
	end
	circle.Color, circle.On = color, true
end
function Kit.hideCircle(circle: Circle)
	if circle.On then
		circle.On = false
		for _, beam in circle.Beams do
			beam.Enabled = false
		end
	end
end
-- once: it isn't part of the plan, so it is forgotten when it is over.
function Kit.wave(wave: Wave, once: boolean?)
	table.insert(waves, { Wave = wave, Once = once })
end

-- LOOSE PIECES --------------------------------------------------------------------------
-- Makes `count` pieces of a kind of their own. whole: they are groups, so they can't be resized.
function Kit.pool(kind: string, count: number, whole: boolean, make: (index: number) -> BasePart)
	local list = {}
	for index = 1, math.ceil(count * Kit.quality) do
		list[index] = make(index)
	end
	pools[kind], fixed[kind] = list, whole
end
-- once: it isn't part of the plan, so it is forgotten when it is over.
function Kit.spray(spray: Spray, once: boolean?)
	planned += 1
	table.insert(sprays, { Spray = spray, Seed = planned, Once = once })
end
local function startSpray(item: any)
	local spray: Spray = item.Spray
	local random = Random.new(item.Seed)
	local spread = spray.Spread or Vector3.zero
	item.Pieces = {}
	local kind = spray.Pool or "Block"
	local pool, whole = pools[kind], fixed[kind]
	for index = 1, math.min(math.ceil(spray.Count * Kit.quality), #pool) do
		local part = table.remove(pool) :: BasePart
		local way = random:NextUnitVector()
		if spray.Up then
			way = Vector3.new(way.X * 0.35, 0.5 + math.abs(way.Y) * 0.5, way.Z * 0.35)
		end
		local size = (Vector3.new(random:NextNumber(), random:NextNumber(), random:NextNumber()) * 0.7 + Vector3.one * 0.5) * spray.Size
		if spray.Flat then
			size = Vector3.new(size.X * 0.25, size.Y, size.Z)
		end
		local off = Vector3.new(random:NextNumber(-0.5, 0.5) * spread.X, random:NextNumber(-0.5, 0.5) * spread.Y, random:NextNumber(-0.5, 0.5) * spread.Z)
		local aside = Vector3.new(0, off.Y, off.Z)
		if spray.Hole and aside.Magnitude < spray.Hole and aside.Magnitude > 0 then
			off = Vector3.new(off.X, 0, 0) + aside.Unit * spray.Hole
			way = (way + aside.Unit * 1.5).Unit -- and flies away from it
		end
		if not whole then
			part.Size, part.Color = size, spray.Colors[(index + item.Seed) % #spray.Colors + 1]
			part.Material = if spray.Neon then NEON else PLASTIC
		end
		item.Pieces[index] = {
			Part = part, Size = size, Speed = way * spray.Speed * random:NextNumber(0.45, 1) + (spray.Drift or Vector3.zero) * random:NextNumber(0.6, 1.1),
			From = spray.From + off,
			Turn = random:NextUnitVector(), Spin = random:NextNumber(3, 10), Life = spray.Life * random:NextNumber(0.7, 1),
		}
	end
end
local function stepSpray(item: any, clock: number)
	local spray: Spray = item.Spray
	local age = clock - spray.At
	if age < 0 or age > spray.Life then
		if item.Pieces then
			for _, piece in item.Pieces do
				Kit.hide(piece.Part)
				table.insert(pools[spray.Pool or "Block"], piece.Part)
			end
			item.Pieces = nil
		end
		return
	end
	if not item.Pieces then
		startSpray(item)
	end
	local fall = (spray.Gravity or 40) * 0.5 * age * age
	for _, piece in item.Pieces do
		local left = (piece.Life - age) / piece.Life
		if left <= 0 then
			Kit.hide(piece.Part)
		else
			local at = piece.From + piece.Speed * age - Vector3.new(0, fall, 0)
			at = Vector3.new(at.X, math.max(at.Y, GameConfig.getGroundY(at.X) + 0.3), at.Z)
			if left < 0.4 and not fixed[spray.Pool or "Block"] then
				piece.Part.Size = piece.Size * math.max(left / 0.4, 0.05)
			end
			Kit.move(piece.Part, CFrame.new(at) * CFrame.fromAxisAngle(piece.Turn, piece.Spin * age))
		end
	end
end

-- EVERY FRAME ------------------------------------------------------------------------------
-- First the planned rings and pieces, then everything that was moved goes to its place at once.
function Kit.step(clock: number)
	local used = 0
	for index = #waves, 1, -1 do
		local wave: Wave = waves[index].Wave
		local s = (clock - wave.At) / wave.Time
		if s >= 0 and s < 1 then
			if used < #circles then
				used += 1
				Kit.setCircle(circles[used], wave.Place, math.max(wave.Radius * Kit.out(s), 0.1), wave.Width * (1 - s), wave.Color, 0.2 + 0.8 * s)
			end
		elseif waves[index].Once then
			table.remove(waves, index)
		end
	end
	for index = used + 1, #circles do
		Kit.hideCircle(circles[index])
	end
	for index = #sprays, 1, -1 do
		local item = sprays[index]
		stepSpray(item, clock)
		if item.Once and not item.Pieces then
			table.remove(sprays, index)
		end
	end
	if #moving > 0 then
		workspace:BulkMoveTo(moving, goals, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moving)
		table.clear(goals)
	end
end

function Kit.build(stage: Instance)
	Kit.stop()
	Kit.quality, Kit.calm = HatchCamera.detail(), VFX.calm()
	local new = Instance.new("Folder")
	new.Name = "IntroEgg"
	new.Parent = stage
	folder = new
	local carrier = Kit.part(Vector3.one, WHITE) :: Part
	carrier.Transparency = 1
	carrier.CFrame = CFrame.identity
	holder = carrier
	for _ = 1, CIRCLES do
		table.insert(circles, Kit.circle())
	end
	Kit.pool("Block", CHUNKS, false, function()
		return Kit.part(Vector3.one, WHITE)
	end)
	for name in TEXTURES do
		local part = Kit.part(Vector3.one, WHITE)
		part.Transparency = 1
		puffs[name] = { Part = part, Emitter = Kit.emitter(part, name, {
			SpreadAngle = Vector2.new(180, 180), Drag = 2.5, LightEmission = if name == "Smoke" then 0 else 0.5,
			Transparency = if name == "Smoke" then NumberSequence.new(0.25, 1) else NumberSequence.new(0, 0.3),
		}) }
	end
end

function Kit.stop()
	if folder then
		folder:Destroy()
	end
	folder, holder, still = nil, nil, false
	table.clear(moving)
	table.clear(goals)
	table.clear(shown)
	table.clear(emitters)
	table.clear(circles)
	table.clear(waves)
	table.clear(pools)
	table.clear(fixed)
	planned = 0
	table.clear(sprays)
	table.clear(puffs)
end

return Kit
