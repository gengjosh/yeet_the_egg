--!strict
-- HatchLook: what the egg wears at each rarity it climbs through: new colours,
-- spikes, studs, rings and bits that fly around it. What it wears is a table in
-- HatchConfig.Eggs. Everything is a loose part that follows the egg, so it works
-- with every biome's egg, squashed or stretched.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("HatchConfig"))
local prop = require(script.Parent:WaitForChild("HatchProp"))

local HatchLook = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local GROW = 0.35 -- seconds a new piece takes to pop out of the shell
local GOLDEN = 2.399 -- the angle that spreads any number of things evenly
local LOOSE = 1.3 -- seconds a piece that came loose keeps falling
-- Runes on a Mythical's egg: three strokes each { across, along, degrees, long }, in shares of the rune.
local RUNES = {
	{ { 0, 0, 0, 1 }, { 0.22, 0.2, 45, 0.6 }, { 0.22, -0.2, -45, 0.6 } },
	{ { -0.2, 0, 14, 0.9 }, { 0.2, 0, -14, 0.9 }, { 0, 0.05, 90, 0.4 } },
	{ { 0, 0, 0, 1 }, { -0.2, 0.3, 60, 0.5 }, { 0.2, -0.3, 60, 0.5 } },
}

-- Radius of the shell at height t (-1 foot, 1 tip), as a share of its widest.
-- Fitted to the egg meshes: their volume and centre of mass match it.
function HatchLook.shellRadius(t: number): number
	return math.sqrt(math.max(1 - math.abs(t) ^ 2.17, 0)) * (1 - 0.128 * t) / 1.008
end

-- A frame on the shell, Y pointing straight out of it.
local function onShell(half: Vector3, t: number, angle: number): CFrame
	local function at(height: number): Vector3
		local r = HatchLook.shellRadius(height)
		return Vector3.new(math.cos(angle) * r * half.X, height * half.Y, math.sin(angle) * r * half.Z)
	end
	local spot = at(t)
	local up = (at(math.min(t + 0.05, 1)) - at(math.max(t - 0.05, -1))).Unit
	local around = Vector3.new(-math.sin(angle), 0, math.cos(angle))
	local out = up:Cross(around)
	if out.X * math.cos(angle) + out.Z * math.sin(angle) + out.Y * t < 0 then
		out = -out
	end
	return CFrame.fromMatrix(spot, out:Cross(up).Unit, out.Unit)
end

-- Dresses `egg`. amount (0 to 1) thins out the particles.
--   look.set(name)   wear that rarity     look.step(dt)   after the egg has moved
--   look.omen(color) Mythical and up: from now on the shell is dark, its pattern and
--                    its runes glow in this colour, whatever rarity it wears
--   look.pulse(0..1) how bright they are
--   look.shed(hit)   drops what sits where hit(position) says so: a crack opened there
--   look.still()     freezes the sparkles
--   look.scatter()   the egg has burst: everything flies off
--   look.destroy()
function HatchLook.new(egg: BasePart, parent: Instance, amount: number): any
	local natural = egg.Size
	local half, tall = natural / 2, natural.Y
	local layer = egg:FindFirstChild("Glow") :: BasePart?
	local folder = Instance.new("Folder")
	folder.Name = "EggLook"
	folder.Parent = parent
	local look: any = {}
	local pieces: { any } = {}
	local parts: { BasePart }, places: { CFrame } = {}, {}
	local age = 0
	local ownShell = egg.Color
	local omen: Color3? = nil
	local runes: { BasePart } = {}

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.LightEmission = 0.8
	sparkles.Lifetime = NumberRange.new(0.8, 1.5)
	sparkles.Speed = NumberRange.new(1.5, 4)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Acceleration = Vector3.new(0, 5, 0)
	sparkles.RotSpeed = NumberRange.new(-120, 120)
	sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.75), NumberSequenceKeypoint.new(1, 0) })
	sparkles.Rate = 0
	sparkles.Parent = egg

	local function clear()
		for _, item in pieces do
			item.Part:Destroy()
		end
		table.clear(pieces)
		table.clear(parts)
		table.clear(places)
		table.clear(runes)
	end
	-- Offset is where it sits on the egg; Orbit, instead, how it flies around it.
	local function add(part: BasePart, item: any)
		item.Part, item.Full = part, part.Size
		part.Size = part.Size * 0.05
		part.CFrame = egg.CFrame
		part.Parent = folder
		table.insert(pieces, item)
		table.insert(parts, part)
	end
	-- A chunky spike: two wedges back to back, a lighter and a darker side.
	local function spike(foot: CFrame, high: number, wide: number, color: Color3)
		for side = 0, 1 do
			local part = prop(Vector3.new(wide, high, wide * 0.6), if side == 0 then color else color:Lerp(BLACK, 0.18), PLASTIC, true)
			add(part, { Offset = foot * CFrame.Angles(0, side * math.pi, 0) * CFrame.new(0, high * 0.36, -wide * 0.3) })
		end
	end
	-- A ring of spikes at height t. lean tips them up, away from straight out.
	local function crown(given: any, t: number, lean: number, shift: number)
		for index = 1, given.Count do
			local angle = (index + shift) / given.Count * math.pi * 2
			-- Every other one is shorter.
			local high = given.Tall * tall * (if index % 2 == 0 then 0.72 else 1)
			spike(onShell(half, t, angle) * CFrame.Angles(lean, 0, 0), high, given.Wide * tall, given.Color)
		end
	end
	local function stud(place: CFrame, size: number, color: Color3, neon: boolean)
		-- A cube on its corner, sunk halfway in.
		local part = prop(Vector3.one * size, color, if neon then NEON else PLASTIC)
		add(part, { Offset = place * CFrame.Angles(math.rad(45), 0, math.rad(35)) })
	end

	local function glow(color: Color3)
		if layer then
			layer.Color = color
		end
		for _, rune in runes do
			rune.Color = color
		end
	end
	function look.pulse(amount: number)
		if omen then
			glow(omen:Lerp(BLACK, Config.Mythic.Egg.Dim * (1 - amount)))
		end
	end
	local function darken(shell: Color3)
		local Omen = Config.Mythic.Egg
		egg.Color = shell:Lerp(Omen.Shell, Omen.Dark)
		if layer then
			layer.Material = NEON
		end
		local size = Omen.RuneSize * tall
		for index = 1, Omen.Runes do
			local place = onShell(half, if index % 2 == 0 then 0.3 else -0.26, index / Omen.Runes * math.pi * 2)
			for _, stroke in RUNES[(index - 1) % #RUNES + 1] do
				local part = prop(Vector3.new(size * 0.17, size * 0.2, size * stroke[4]), WHITE, NEON)
				add(part, { Offset = place * CFrame.new(stroke[1] * size, -size * 0.03, stroke[2] * size) * CFrame.Angles(0, math.rad(stroke[3]), 0) })
				table.insert(runes, part)
			end
		end
		look.pulse(0)
	end
	function look.omen(color: Color3)
		omen = color
		darken(ownShell)
		age = 0
	end

	function look.set(name: string)
		clear()
		local wear = Config.Eggs[name] or Config.Eggs.Common
		if wear.Shell then
			egg.Color = wear.Shell
		end
		if wear.Spots and layer then
			layer.Color = wear.Spots
		end
		if wear.Collar then
			crown(wear.Collar, -0.62, 0.95, 0)
		end
		if wear.Crown then
			crown(wear.Crown, 0.66, 0.5, 0.5)
		end
		local band = wear.Band
		if band then
			for index = 1, band.Count do
				stud(onShell(half, 0, index / band.Count * math.pi * 2), band.Size * tall, band.Color, true)
			end
		end
		local spikes = wear.Spikes
		if spikes then
			for index = 1, spikes.Count do
				stud(onShell(half, 0.86 - 1.5 * (index - 0.5) / spikes.Count, index * GOLDEN), spikes.Size * tall * (if index % 3 == 0 then 0.75 else 1), spikes.Color, index % 2 == 0)
			end
		end
		for _, ring in wear.Rings or {} do
			local radius = ring.Radius * tall
			local long = 2 * math.pi * radius / ring.Count * 0.72 -- gaps between the bricks
			for index = 1, ring.Count do
				local wide = tall * (if index % 2 == 0 then 0.075 else 0.05)
				local part = prop(Vector3.new(wide * 1.6, wide, long), if index % 2 == 0 then ring.Color else ring.Color:Lerp(WHITE, 0.45), if index % 2 == 0 then NEON else PLASTIC)
				add(part, { Orbit = CFrame.Angles(ring.Tilt, 0, ring.Tilt * 0.45), Radius = radius, Angle = index / ring.Count * math.pi * 2, Speed = ring.Speed, Bob = 0, Spin = 0 })
			end
		end
		local halo = wear.Halo
		if halo then
			local radius = halo.Radius * tall
			for index = 1, halo.Count do
				local part = prop(Vector3.new(tall * 0.07, tall * 0.07, 2 * math.pi * radius / halo.Count * 0.9), halo.Color, NEON)
				add(part, { Orbit = CFrame.new(0, halo.High * tall, 0) * CFrame.Angles(0.12, 0, 0), Radius = radius, Angle = index / halo.Count * math.pi * 2, Speed = 0.8, Bob = 0, Spin = 0 })
			end
		end
		local orbit = wear.Orbit
		for index = 1, orbit.Count do
			local size = orbit.Size * tall * (0.75 + 0.5 * (index * 0.618 % 1))
			local color = orbit.Colors[(index - 1) % #orbit.Colors + 1]
			local part = prop(Vector3.one * size, color, if orbit.Balls or index % 2 == 0 then PLASTIC else NEON) :: Part
			if orbit.Balls then
				part.Shape = Enum.PartType.Ball
			end
			add(part, {
				Orbit = CFrame.Angles(math.sin(index * 1.7) * 0.35, 0, math.cos(index * 2.3) * 0.35), Radius = tall * (0.72 + 0.34 * (index * 0.38 % 1)),
				Angle = index * GOLDEN, Speed = 1.3 + 0.5 * (index % 3), Bob = tall * 0.12, Spin = 2,
			})
		end
		if omen then
			darken(wear.Shell or ownShell)
		end
		sparkles.Rate, sparkles.TimeScale = wear.Sparkles * amount, 1
		sparkles.Color = ColorSequence.new(WHITE, orbit.Colors[1])
		age = 0
	end

	local function loosen(item: any, index: number, force: number)
		local out = parts[index].Position - egg.Position
		out = if out.Magnitude > 0.01 then out.Unit else Vector3.yAxis
		item.Loose = { Age = 0, Speed = (out + Vector3.yAxis * 0.5) * force * (0.7 + 0.6 * math.random()), Spin = math.random() * 14 - 7 }
	end
	function look.shed(hit: (Vector3) -> boolean)
		for index, item in pieces do
			if item.Offset and not item.Loose and hit(egg.CFrame:PointToWorldSpace(item.Offset.Position)) then
				loosen(item, index, tall * 2.5)
			end
		end
	end
	function look.still()
		sparkles.TimeScale = 0
	end
	function look.scatter()
		for index, item in pieces do
			if not item.Loose then
				loosen(item, index, 14 + tall * 4)
			end
		end
	end

	function look.step(dt: number)
		age += dt
		local scale = egg.Size / natural
		-- They pop out a little too far and settle.
		local s = math.min(age / GROW, 1) - 1
		local grown = math.max(1 + 2.7 * s ^ 3 + 1.7 * s ^ 2, 0.05)
		local growing = age - dt < GROW
		for index, item in pieces do
			if growing then
				item.Part.Size = item.Full * grown
			end
			local loose = item.Loose
			if loose then
				loose.Age += dt
				loose.Speed -= Vector3.yAxis * 70 * dt
				item.Part.Transparency = math.clamp((loose.Age - LOOSE) / 0.2, 0, 1)
				places[index] = CFrame.new(parts[index].Position + loose.Speed * dt) * CFrame.Angles(loose.Spin * dt, 0, loose.Spin * dt) * parts[index].CFrame.Rotation
			elseif item.Offset then
				places[index] = egg.CFrame * (item.Offset.Rotation + item.Offset.Position * scale)
			else
				local angle = item.Angle + age * item.Speed
				local spot = CFrame.new(math.cos(angle) * item.Radius * grown, math.sin(age * 2.2 + item.Angle * 3) * item.Bob, math.sin(angle) * item.Radius * grown)
				-- Rings lie still in the air while the egg rocks inside them.
				places[index] = CFrame.new(egg.Position) * item.Orbit * spot * CFrame.Angles(age * item.Spin, -angle, 0)
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	function look.destroy()
		clear()
		folder:Destroy()
	end
	return look
end

return HatchLook
