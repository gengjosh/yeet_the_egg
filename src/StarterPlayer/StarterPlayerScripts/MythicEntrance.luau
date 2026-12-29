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
local BEHIND = math.rad(112) -- columns stand this far around to both sides from right behind it
local OPEN = math.rad(150) -- and falling pieces this far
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

	-- COLUMNS: tallest right behind the creature, lower to the sides.
	local Columns = theme.Columns
	if Columns then
		local count = some(Columns.Count)
		for index = 1, count do
			local side = 2 * (index - 0.5) / count - 1
			local angle = away + side * BEHIND
			local x, z = home.X + math.cos(angle) * reach, sideOf(home.Z + math.sin(angle) * reach)
			if x < GameConfig.PlatformEdge + 4 or x > show.WallX + 6 then
				continue
			end
			local high = tall * Columns.Tall * (1 - 0.5 * math.abs(side)) * (0.78 + 0.22 * (index % 2))
			local wide = tall * Columns.Wide * (0.8 + 0.4 * (index * GOLDEN % 1))
			local color = colors[(index - 1) % #colors + 1]
			-- Its foot; Z points away from the creature, so leaning is a turn around X.
			local foot = CFrame.new(x, floor, z) * CFrame.Angles(0, math.atan2(math.cos(angle), math.sin(angle)), 0) * CFrame.Angles(Columns.Lean * (0.8 + 0.4 * (index % 2)), 0, 0)
			local function piece(part: BasePart, offset: CFrame)
				part.Transparency = Columns.Clear or 0
				if part.Material == PLASTIC then
					part.MaterialVariant = "Stud8" -- the usual studs would be tiny on something this big
				end
				add(part, {
					Column = true, Foot = foot, Offset = offset, High = high, Phase = index * 1.3,
					Float = (Columns.Float or 0) * tall, Wave = (Columns.Wave or 0) * high, Late = (index * GOLDEN % 1) * 0.35,
				})
			end
			local material = if Columns.Neon then NEON else PLASTIC
			if Columns.Shape == "Spike" then
				-- Two wedges back to back: a lighter and a darker side.
				for half = 0, 1 do
					local tone = if half == 0 then color else color:Lerp(BLACK, 0.2)
					piece(prop(Vector3.new(wide, high, wide * 0.55), tone, material, true), CFrame.Angles(0, half * math.pi, 0) * CFrame.new(0, high / 2, -wide * 0.275))
				end
			elseif Columns.Shape == "Round" then
				local part = prop(Vector3.new(high, wide, wide), color, material) :: Part
				part.Shape = Enum.PartType.Cylinder
				piece(part, CFrame.new(0, high / 2, 0) * CFrame.Angles(0, 0, math.pi / 2))
			else
				piece(prop(Vector3.new(wide, high, if Columns.Thin then math.max(wide * 0.12, 0.4) else wide), color, material), CFrame.new(0, high / 2, 0))
				if Columns.Core then
					-- Glows out of the top of the rock.
					piece(prop(Vector3.new(wide * 0.6, high, wide * 0.6), Columns.Core, NEON), CFrame.new(0, high / 2 + wide * 0.22, 0))
				end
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
		for index, item in pieces do
			local clear = 1 - (1 - item.Clear) * shown
			if item.Column then
				-- Each comes a little later than the last.
				local s = math.clamp((up - item.Late * (1 - up)) / (1 - item.Late * (1 - up)), 0, 1)
				local lift = item.High * (s - 1) + (math.sin(age * 2.4 + item.Phase) * item.Wave + item.Float) * s
				places[index] = item.Foot * CFrame.new(0, lift - 0.5, 0) * item.Offset
				clear = item.Clear
			elseif item.Fall then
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
