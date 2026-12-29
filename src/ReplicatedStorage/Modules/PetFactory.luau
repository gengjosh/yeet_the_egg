--!strict
-- PetFactory: builds jointed pets, their labels and the eggs.
--
-- A pet is an invisible anchored Root (the PrimaryPart) with every visible
-- part held on by a Weld named "Joint". Each joint has a "Pivot" attribute, in
-- the space of its Part0, that Animator swings the part around.
--
-- Pets are built at a natural size (4 to 18 studs tall), measured, then scaled
-- to the height in GameConfig.Heights. "Pivot" stays in natural studs, so
-- multiply it by the model's "Scale" attribute.
--
-- Blender models drop in without code changes:
--   ReplicatedStorage.Assets.Pets.<NameWithoutSpacesOrUnderscores>
--     MeshParts named Body, Head, WingL... with Vector3 attributes Offset and
--     Pivot (from the asset's origin) and an optional bool attribute Glow
--   ReplicatedStorage.Assets.Eggs.<EggBackyard, EggNeonCity...>
--     MeshParts Shell and (optional) Glow
-- Anything missing falls back to the part-built version below. That goes for the
-- custom giants too: add CosmicStag, FrostquakeMammoth, HellwingDragon or
-- StormfeatherPhoenix to Assets.Pets, at any size, and it replaces the version
-- in MythicLooks. It is scaled to the same height.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(script.Parent.GameConfig)
local MythicLooks = require(script.Parent.MythicLooks)

local PetFactory = {}

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local INK = rgb(25, 20, 35)
local PINK = rgb(255, 130, 160)
local HEAD_AT = Vector3.new(0, 1.4, -1.2) -- head centre, from the body centre
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon

-- These ride on the head when a mesh pet has one.
local ON_HEAD = { Eyes = true, EarL = true, EarR = true, Horns = true, Beak = true }

-- MUTATIONS ------------------------------------------------------------------
-- Every mutation recolours by how light the part was, from Dark over Mid to
-- Light, so feathers, belly and studs still stand out from each other.
type Dress = { Dark: Color3, Mid: Color3, Light: Color3, Glow: Color3, Shine: number }
local DRESSES: { [string]: Dress } = {
	Golden = { Dark = rgb(112, 58, 6), Mid = rgb(240, 160, 20), Light = rgb(255, 232, 130), Glow = rgb(255, 212, 70), Shine = 0.12 },
	Frost = { Dark = rgb(38, 104, 190), Mid = rgb(140, 214, 250), Light = rgb(244, 252, 255), Glow = rgb(120, 240, 255), Shine = 0.14 },
	-- Rainbow and Cosmic also change hue from part to part, see dress.
	Rainbow = { Dark = rgb(120, 20, 70), Mid = rgb(235, 60, 110), Light = rgb(255, 210, 225), Glow = rgb(255, 245, 160), Shine = 0.05 },
	Cosmic = { Dark = rgb(22, 12, 66), Mid = rgb(96, 52, 200), Light = rgb(255, 150, 235), Glow = rgb(255, 226, 120), Shine = 0.08 },
	Diamond = { Dark = rgb(24, 84, 176), Mid = rgb(76, 194, 250), Light = rgb(226, 250, 255), Glow = rgb(150, 240, 255), Shine = 0.22 },
	Void = { Dark = rgb(14, 6, 28), Mid = rgb(50, 20, 92), Light = rgb(112, 66, 176), Glow = rgb(170, 70, 255), Shine = 0.05 },
	Glitch = { Dark = rgb(20, 10, 38), Mid = rgb(74, 40, 128), Light = rgb(226, 220, 255), Glow = rgb(0, 255, 220), Shine = 0 },
}

-- Returns the colour, material and reflectance a part should wear.
local function dress(mutation: string, color: Color3, glows: boolean, index: number): (Color3, Enum.Material, number)
	local look = DRESSES[mutation]
	if not look then
		return color, if glows then NEON else PLASTIC, 0
	elseif mutation == "Glitch" and (glows or index % 6 == 3) then
		return if index % 2 == 0 then look.Glow else rgb(255, 0, 200), NEON, 0
	elseif glows then
		return look.Glow, NEON, 0
	end
	local light = color.R * 0.3 + color.G * 0.59 + color.B * 0.11
	local tone = if light < 0.45 then look.Dark:Lerp(look.Mid, light / 0.45) else look.Mid:Lerp(look.Light, math.min((light - 0.45) / 0.45, 1))
	if mutation == "Rainbow" then
		local _, saturation, value = tone:ToHSV()
		tone = Color3.fromHSV(index * 0.137 % 1, saturation, value)
	elseif mutation == "Cosmic" and index % 5 == 2 then
		tone = tone:Lerp(rgb(40, 190, 255), 0.55)
	end
	return tone, PLASTIC, look.Shine
end

-- What each part of the newest model looked like before it was dressed.
type Paint = { Part: BasePart, Color: Color3, Glows: boolean, Index: number }
local paints: { Paint } = {}
local function wear(part: BasePart, mutation: string, color: Color3, glows: boolean, index: number)
	part.Color, part.Material, part.Reflectance = dress(mutation, color, glows, index)
	table.insert(paints, { Part = part, Color = color, Glows = glows, Index = index })
end

-- Call it right after createPet: returns a function that repaints that model in
-- any skin, as often as you like. Its particles stay as they were.
function PetFactory.getPainter(): (string) -> ()
	local own = paints
	return function(mutation: string)
		for _, paint in own do
			local color, _, shine = dress(mutation, paint.Color, paint.Glows, paint.Index)
			paint.Part.Color, paint.Part.Reflectance = color, shine
		end
	end
end

-- `s` is the pet's scale. Sparkles stop growing before they hide a giant.
local function particles(parent: BasePart, s: number, props: any)
	local size = math.min(s, 8)
	local emitter = Instance.new("ParticleEmitter")
	emitter.LightEmission = 0.8
	emitter.Lifetime = NumberRange.new(0.6, 1.2)
	emitter.Speed = NumberRange.new(1.5 * size, 4 * size)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5 * size), NumberSequenceKeypoint.new(1, 0) })
	for key, value in props do
		(emitter :: any)[key] = value
	end
	emitter.Parent = parent
end

-- Added after the model is scaled, so every value here is a final size.
local function addAura(body: BasePart, pet: any, tier: any, s: number, giant: boolean)
	local size = math.min(s, 8)
	if tier.Rank >= 5 then
		particles(body, s, { Color = ColorSequence.new(WHITE, tier.Color), Rate = 3 })
	end
	if pet.Mutation == "Golden" then
		particles(body, s, { Color = ColorSequence.new(rgb(255, 250, 190), rgb(255, 190, 30)), Rate = 8, Acceleration = Vector3.new(0, 3 * size, 0) })
	elseif pet.Mutation == "Rainbow" then
		for hue = 0, 2 do
			particles(body, s, { Color = ColorSequence.new(Color3.fromHSV(hue / 3, 0.7, 1), Color3.fromHSV(hue / 3 + 0.17, 0.7, 1)), Rate = 4, Acceleration = Vector3.new(0, 2 * size, 0) })
		end
	elseif pet.Mutation == "Cosmic" then
		particles(body, s, { Color = ColorSequence.new(rgb(255, 235, 150), rgb(190, 110, 255)), Rate = 10, Lifetime = NumberRange.new(0.9, 1.6), Speed = NumberRange.new(0.5 * size, 2 * size), RotSpeed = NumberRange.new(-120, 120),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.9 * size), NumberSequenceKeypoint.new(1, 0) }) })
	elseif pet.Mutation == "Diamond" or pet.Mutation == "Frost" then
		particles(body, s, { Color = ColorSequence.new(WHITE, rgb(130, 235, 255)), Rate = 6, Speed = NumberRange.new(0.5 * size, 1.5 * size), RotSpeed = NumberRange.new(-90, 90),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 1.1 * size), NumberSequenceKeypoint.new(1, 0) }) })
	elseif pet.Mutation == "Void" then
		particles(body, s, { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(rgb(120, 40, 220), rgb(15, 5, 30)), LightEmission = 0.2, Rate = 9,
			Lifetime = NumberRange.new(0.9, 1.6), Speed = NumberRange.new(0.5 * size, 1.5 * size), Acceleration = Vector3.new(0, 4 * size, 0),
			Size = NumberSequence.new(math.min(1.4 * size, 5), math.min(3 * size, 10)), Transparency = NumberSequence.new(0.45, 1) })
	elseif pet.Mutation == "Glitch" then
		particles(body, s, { Texture = "rbxasset://textures/particles/SquareParticle.png", Color = ColorSequence.new(rgb(255, 0, 200), rgb(0, 255, 220)), Rate = 12,
			Lifetime = NumberRange.new(0.2, 0.6), Speed = NumberRange.new(3 * size, 8 * size) })
	end
	if giant and (tier.Rank >= 6 or pet.Mutation == "Cosmic" or pet.Mutation == "Void" or pet.Mutation == "Glitch") then
		local light = Instance.new("PointLight")
		light.Color = if pet.Mutation == "Normal" then tier.Color else GameConfig.findByName(GameConfig.Mutations, pet.Mutation).Color
		light.Range = math.min(6 * s, 24)
		light.Brightness = 1.2
		light.Parent = body
	end
end

-- Parts a look names "Spark" shed a few sparkles in their own colour.
local function addSparks(model: Model, s: number)
	local count = 0
	for _, part in model:GetChildren() do
		if part.Name == "Spark" and part:IsA("BasePart") and count < 3 then
			count += 1
			particles(part, s * 0.6, { Color = ColorSequence.new(WHITE, part.Color), Rate = 4 })
		end
	end
end

-- BUILDER --------------------------------------------------------------------
local function prepare(part: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function join(model: Model, part0: BasePart, part: BasePart, offset: CFrame, pivot: Vector3)
	part.CFrame = part0.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Name = "Joint"
	weld.Part0, weld.Part1 = part0, part
	weld.C0 = offset
	weld:SetAttribute("Pivot", pivot)
	weld.Parent = part
	part.Parent = model
	model:SetAttribute("Joints", (model:GetAttribute("Joints") or 0) + 1)
end

type Kit = { [string]: any }

-- Sizes and positions are in natural studs.
-- Shapes: Ball (squashable), Block, Wedge, CornerWedge, Tube (long axis X).
-- `on` is "Root", or the key of any part stored in the kit (k.Body, k.Neck...).
local function newKit(model: Model, root: BasePart, pet: any, look: any): Kit
	local kit: Kit = { Count = 0, Body = nil, Head = nil, Look = look }

	-- `color` is a Color3, or "Main" / "Accent" / "Detail" / "Glow" from the look.
	function kit.add(on: string, name: string, shape: string, size: Vector3, at: Vector3, color: any, turn: Vector3?, pivot: Vector3?): Part
		kit.Count += 1
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		if shape == "Ball" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		elseif shape == "Wedge" then
			part.Shape = Enum.PartType.Wedge
		elseif shape == "CornerWedge" then
			part.Shape = Enum.PartType.CornerWedge
		elseif shape == "Tube" then
			part.Shape = Enum.PartType.Cylinder
		end
		local paint = if typeof(color) == "Color3" then color else look[color]
		if name == "Eyes" then
			-- Eyes stay readable on every mutation.
			part.Color, part.Material = paint, if color == "Glow" or paint == WHITE then NEON else PLASTIC
			if pet.Mutation == "Void" and paint == INK then
				part.Color, part.Material = rgb(200, 120, 255), NEON
			end
		else
			wear(part, pet.Mutation, paint, color == "Glow", kit.Count)
		end
		prepare(part)
		local offset = CFrame.new(at)
		if turn then
			offset *= CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z))
		end
		local base = if on == "Root" then root else kit[on]
		if typeof(base) ~= "Instance" then
			error(`{pet.Name}: "{name}" is built on "{on}", which does not exist yet`)
		end
		join(model, base, part, offset, pivot or at)
		return part
	end

	-- Mirrored left and right copies. Ear, Wing and Foot get an L or R suffix.
	function kit.pair(on: string, name: string, shape: string, size: Vector3, at: Vector3, color: any, turn: Vector3?, pivot: Vector3?)
		for _, side in { -1, 1 } do
			local flip = Vector3.new(side, 1, 1)
			local full = if name == "Ear" or name == "Wing" or name == "Foot" then name .. (if side < 0 then "L" else "R") else name
			kit.add(on, full, shape, size, at * flip, color, if turn then turn * Vector3.new(1, side, side) else nil, if pivot then pivot * flip else nil)
		end
	end
	return kit
end

local v = Vector3.new

-- SHARED PIECES --------------------------------------------------------------
local function eyes(k: Kit, x: number, y: number, z: number, size: number)
	k.pair("Head", "Eyes", "Ball", v(0.55, 0.75, 0.3) * size, v(x, y, z), INK)
	k.pair("Head", "Eyes", "Ball", v(0.2, 0.25, 0.15) * size, v(x + 0.08, y + 0.16 * size, z - 0.12 * size), WHITE)
end
local function snout(k: Kit, color: any)
	k.add("Head", "Beak", "Ball", v(1.15, 0.8, 0.9), v(0, -0.35, -1.1), color)
	k.add("Head", "Beak", "Ball", v(0.42, 0.3, 0.3), v(0, -0.1, -1.55), INK)
end
local function beak(k: Kit, size: number)
	k.add("Head", "Beak", "Ball", v(0.7, 0.45, 0.8) * size, v(0, -0.25, -1.3), "Detail")
end
local function pointyEars(k: Kit, height: number)
	k.pair("Head", "Ear", "Wedge", v(0.4, height, 0.95), v(0.8, 0.95 + height * 0.35, 0.05), "Main", v(0, 90, -14), v(0.75, 0.85, 0.05))
end
local function dragonWings(k: Kit, size: number, membrane: any)
	local shoulder = v(1.1, 0.7, 0.5)
	k.pair("Body", "Wing", "Ball", v(3.2, 0.35, 0.5) * size, v(1.1 + 1.4 * size, 0.9 + 0.6 * size, 0.3), "Detail", v(0, 0, 24), shoulder)
	k.pair("Body", "Wing", "Wedge", v(0.18, 1.7, 2.7) * size, v(1.1 + 1.45 * size, 0.55 + 0.2 * size, 0.55), membrane, v(0, 90, 18), shoulder)
end
local function lightWings(k: Kit, size: number)
	k.pair("Body", "Wing", "Ball", v(2.8, 0.25, 1.5) * size, v(1.2 + 1.2 * size, 1, 0.5), "Glow", v(0, 16, 28), v(1.1, 0.6, 0.5))
end
local function halo(k: Kit, count: number, shape: string, size: number)
	for index = 1, count do
		local angle = index / count * math.pi * 2
		k.add("Body", "Halo", shape, v(size, size, size), v(math.cos(angle) * 3.3, 0.5 + math.sin(angle * 2) * 0.5, math.sin(angle) * 3.3), "Glow", v(35, index * 50, 20), Vector3.zero)
	end
end

-- THE 20 PETS ----------------------------------------------------------------
-- Main, Accent, Detail and Glow are the pet's palette. NoFeet, NoEyes and
-- HeadColor switch off or change the shared base; Build adds what makes it unique.
-- Custom looks (see MythicLooks) skip that base: their Build makes everything and
-- has to set k.Body.
local LOOKS: { [string]: any } = {
	["Yolk Chick"] = { Main = rgb(255, 222, 74), Accent = rgb(255, 246, 200), Detail = rgb(255, 150, 40), Glow = rgb(255, 240, 140), Build = function(k: Kit)
		beak(k, 1)
		k.pair("Body", "Wing", "Ball", v(0.5, 1.3, 1.7), v(1.5, 0, 0.1), "Main", v(0, 0, 14), v(1.4, 0.6, 0.1))
		k.add("Head", "Extra", "Ball", v(2.3, 1.1, 2.2), v(0, 0.95, 0.1), rgb(255, 252, 240)) -- eggshell hat
		for index = -1, 1 do
			k.add("Head", "Extra", "Wedge", v(0.5, 0.5, 0.3), v(index * 0.62, 0.72, -0.98 + math.abs(index) * 0.18), rgb(255, 252, 240), v(180, index * -25, 0))
		end
		k.add("Body", "Tail", "Ball", v(0.7, 1, 1), v(0, 0.6, 1.6), "Accent", v(-35, 0, 0), v(0, 0.3, 1.3))
	end },
	["Egg Bunny"] = { Main = rgb(250, 240, 250), Accent = rgb(255, 180, 210), Detail = rgb(150, 220, 255), Glow = rgb(255, 210, 230), Build = function(k: Kit)
		k.pair("Head", "Ear", "Ball", v(0.6, 2.7, 0.5), v(0.6, 2.1, 0.15), "Main", v(0, 0, -10), v(0.5, 0.95, 0.1))
		k.pair("Head", "Ear", "Ball", v(0.34, 2, 0.3), v(0.6, 2.1, -0.05), "Accent", v(0, 0, -10), v(0.5, 0.95, 0.1))
		k.add("Head", "Beak", "Ball", v(0.4, 0.3, 0.3), v(0, -0.15, -1.22), "Accent")
		k.add("Head", "Beak", "Block", v(0.42, 0.42, 0.14), v(0, -0.58, -1.12), WHITE)
		k.add("Body", "Tail", "Ball", v(1.2, 1.2, 1.2), v(0, 0.1, 1.75), WHITE, nil, v(0, 0.1, 1.4))
		for index, spot in { v(1.15, 0.75, 0.3), v(-1.2, 0.6, 0.6), v(0.4, 1.12, 0.7) } do
			k.add("Body", "Extra", "Ball", v(0.75, 0.75, 0.75), spot, if index % 2 == 0 then "Accent" else "Detail")
		end
	end },
	["Puddle Pup"] = { Main = rgb(120, 190, 240), Accent = rgb(214, 240, 255), Detail = rgb(60, 120, 200), Glow = rgb(170, 230, 255), Build = function(k: Kit)
		k.pair("Head", "Ear", "Ball", v(0.5, 1.7, 1), v(1.3, 0.1, 0.1), "Detail", v(0, 0, 12), v(1.05, 0.8, 0.1))
		snout(k, "Accent")
		k.add("Head", "Beak", "Ball", v(0.4, 0.6, 0.18), v(0.1, -0.82, -1.3), PINK, v(15, 0, 0))
		k.add("Body", "Tail", "Ball", v(0.5, 1.6, 0.5), v(0, 0.9, 1.7), "Main", v(30, 0, 0), v(0, 0.3, 1.4))
		k.add("Head", "Extra", "Ball", v(0.6, 0.9, 0.6), v(0, 1.5, 0), "Glow") -- droplet
		k.add("Body", "Extra", "Ball", v(1.4, 0.8, 1.4), v(0.6, 0.95, 0.5), "Detail")
	end },
	["Scramble Cat"] = { Main = rgb(255, 176, 84), Accent = rgb(255, 238, 205), Detail = rgb(214, 110, 44), Glow = rgb(255, 214, 40), Build = function(k: Kit)
		pointyEars(k, 1.1)
		snout(k, "Accent")
		k.pair("Head", "Extra", "Block", v(1.1, 0.07, 0.07), v(1.2, -0.3, -0.95), WHITE, v(0, 20, 8))
		k.add("Body", "Extra", "Ball", v(2.3, 0.5, 2.1), v(0, 1.15, 0.5), WHITE) -- fried egg
		k.add("Body", "Extra", "Ball", v(1, 0.7, 1), v(0, 1.4, 0.5), "Glow")
		k.add("Body", "Tail", "Ball", v(0.5, 0.5, 1.7), v(0, 0.3, 2), "Main", v(25, 0, 0), v(0, 0, 1.4))
		k.add("Body", "Tail", "Ball", v(0.5, 1.5, 0.5), v(0, 1.1, 2.6), "Detail", nil, v(0, 0, 1.4))
		k.pair("Body", "Extra", "Ball", v(0.3, 1.5, 0.5), v(1.4, 0.3, 0.7), "Detail")
	end },
	["Clover Fox"] = { Main = rgb(255, 126, 48), Accent = rgb(255, 244, 226), Detail = rgb(70, 44, 44), Glow = rgb(90, 230, 90), Build = function(k: Kit)
		pointyEars(k, 1.5)
		k.pair("Head", "Ear", "Ball", v(0.4, 0.55, 0.4), v(0.98, 1.95, 0.05), "Detail", nil, v(0.75, 0.85, 0.05))
		snout(k, "Accent")
		k.pair("Head", "Extra", "Ball", v(0.8, 0.9, 0.9), v(1, -0.45, -0.4), "Accent")
		k.add("Body", "Tail", "Ball", v(1.5, 1.5, 2.6), v(0, 0.7, 2.4), "Main", v(30, 0, 0), v(0, 0, 1.4))
		k.add("Body", "Tail", "Ball", v(1.1, 1.1, 1.3), v(0, 1.4, 3.4), "Accent", v(30, 0, 0), v(0, 0, 1.4))
		for index = 0, 3 do -- four-leaf clover
			local angle = index * math.pi / 2 + math.pi / 4
			k.add("Head", "Extra", "Ball", v(0.65, 0.25, 0.65), v(math.cos(angle) * 0.4, 1.32, math.sin(angle) * 0.4), rgb(70, 205, 80))
		end
	end },
	["Moss Frog"] = { Main = rgb(98, 196, 78), Accent = rgb(226, 240, 160), Detail = rgb(52, 128, 60), Glow = rgb(190, 255, 110), NoEyes = true, Build = function(k: Kit)
		k.pair("Head", "Extra", "Ball", v(1.15, 1.15, 1.1), v(0.8, 1.05, -0.2), "Main") -- bulging eyes
		eyes(k, 0.8, 1.15, -0.72, 1.1)
		k.add("Head", "Beak", "Ball", v(1.9, 0.22, 0.4), v(0, -0.35, -1.05), "Detail")
		k.pair("Body", "Foot", "Ball", v(1, 0.5, 1.6), v(1.5, -1.6, -0.6), "Main", v(0, -25, 0), v(1.3, -1.1, 0))
		k.add("Body", "Extra", "Ball", v(1.7, 0.7, 1.6), v(-0.4, 1.05, 0.6), "Detail")
		for _, at in { v(0.6, 1.2, 0.5), v(-0.5, 1.3, 0.9) } do -- mushrooms
			k.add("Body", "Extra", "Ball", v(0.3, 0.9, 0.3), at + v(0, 0.2, 0), "Accent")
			k.add("Body", "Extra", "Ball", v(0.95, 0.55, 0.95), at + v(0, 0.65, 0), rgb(255, 84, 84))
		end
	end },
	["Neon Panda"] = { Main = rgb(246, 248, 255), Accent = rgb(226, 232, 250), Detail = rgb(34, 30, 56), Glow = rgb(0, 235, 255), Build = function(k: Kit)
		k.pair("Head", "Ear", "Ball", v(1, 1, 0.6), v(0.95, 1.1, 0.1), "Detail", nil, v(0.75, 0.8, 0.1))
		k.pair("Head", "Ear", "Ball", v(0.55, 0.55, 0.3), v(0.95, 1.1, -0.2), "Glow", nil, v(0.75, 0.8, 0.1))
		k.pair("Head", "Extra", "Ball", v(0.95, 1.1, 0.4), v(0.62, 0.15, -0.95), "Detail", v(0, 0, 18))
		k.add("Head", "Beak", "Ball", v(0.45, 0.3, 0.3), v(0, -0.3, -1.2), INK)
		k.pair("Body", "Extra", "Ball", v(0.8, 1.7, 0.9), v(1.45, 0, -0.5), "Detail", v(0, 0, 18))
		k.add("Body", "Extra", "Ball", v(3.08, 0.3, 3.28), v(0, 0.35, 0), "Glow")
		k.add("Body", "Tail", "Ball", v(0.9, 0.9, 0.9), v(0, 0, 1.7), "Detail", nil, v(0, 0, 1.4))
	end },
	["Turbo Turtle"] = { Main = rgb(94, 208, 160), Accent = rgb(230, 250, 205), Detail = rgb(40, 96, 200), Glow = rgb(255, 170, 30), Build = function(k: Kit)
		k.add("Body", "Extra", "Ball", v(3.9, 2.9, 3.7), v(0, 0.55, 0.5), "Detail") -- shell
		k.add("Body", "Extra", "Ball", v(4.2, 0.6, 4), v(0, -0.2, 0.5), rgb(255, 214, 70))
		k.add("Body", "Glow", "Block", v(0.5, 0.2, 2.6), v(0, 1.98, 0.6), "Glow") -- racing stripe
		k.pair("Body", "Extra", "Tube", v(1.7, 0.8, 0.8), v(1.2, 0.7, 2.1), rgb(90, 95, 120), v(0, 90, 0))
		k.pair("Body", "Glow", "Ball", v(0.62, 0.62, 0.8), v(1.2, 0.7, 3), "Glow")
		k.add("Head", "Beak", "Ball", v(1, 0.35, 0.4), v(0, -0.35, -1.12), "Accent")
		k.add("Head", "Extra", "Block", v(2.7, 0.35, 2.3), v(0, 0.75, 0), "Glow") -- headband
		k.add("Body", "Tail", "Ball", v(0.5, 0.5, 1), v(0, -0.7, 2.1), "Main", nil, v(0, -0.7, 1.6))
	end },
	["Circuit Owl"] = { Main = rgb(70, 86, 190), Accent = rgb(190, 214, 255), Detail = rgb(255, 176, 50), Glow = rgb(70, 220, 255), NoEyes = true, Build = function(k: Kit)
		k.pair("Head", "Extra", "Ball", v(1.3, 1.3, 0.4), v(0.62, 0.15, -0.98), "Glow")
		k.pair("Head", "Eyes", "Ball", v(0.75, 0.85, 0.3), v(0.6, 0.15, -1.18), INK)
		k.pair("Head", "Eyes", "Ball", v(0.25, 0.3, 0.15), v(0.72, 0.35, -1.32), WHITE)
		beak(k, 0.9)
		k.pair("Head", "Ear", "Wedge", v(0.35, 1.1, 0.8), v(0.95, 1.2, 0), "Main", v(0, 90, -32), v(0.8, 0.8, 0))
		k.pair("Body", "Wing", "Ball", v(0.6, 2.1, 2.2), v(1.6, 0.1, 0.3), "Main", v(0, 0, 12), v(1.4, 0.9, 0.3))
		k.pair("Body", "Wing", "Block", v(0.12, 1.2, 0.18), v(1.92, 0, 0.3), "Glow", v(0, 0, 12), v(1.4, 0.9, 0.3))
		for index = -1, 1 do
			k.add("Body", "Glow", "Block", v(0.14, 0.9 - math.abs(index) * 0.25, 0.12), v(index * 0.45, -0.25, -1.78 + math.abs(index) * 0.08), "Glow")
		end
		k.add("Body", "Tail", "Wedge", v(1.5, 0.3, 1.4), v(0, -0.5, 2), "Main", v(-15, 180, 0), v(0, -0.3, 1.4))
	end },
	["Hologram Hydra"] = { Main = rgb(60, 190, 220), Accent = rgb(190, 250, 255), Detail = rgb(120, 70, 230), Glow = rgb(110, 255, 245), Build = function(k: Kit)
		k.add("Head", "Beak", "Ball", v(1.3, 0.8, 1), v(0, -0.4, -1.05), "Accent")
		for _, side in { -1, 1 } do -- the other two heads
			k.add("Body", "Extra", "Ball", v(0.8, 2.2, 0.8), v(1.5 * side, 1.3, -0.4), "Main", v(-10, 0, -26 * side))
			k.add("Body", "Extra", "Ball", v(1.6, 1.4, 1.6), v(2 * side, 2.4, -0.8), "Main")
			k.add("Body", "Extra", "Ball", v(0.8, 0.5, 0.7), v(2 * side, 2.15, -1.55), "Accent")
			k.add("Body", "Eyes", "Ball", v(0.3, 0.42, 0.2), v(1.72 * side, 2.6, -1.5), INK)
			k.add("Body", "Eyes", "Ball", v(0.3, 0.42, 0.2), v(2.3 * side, 2.6, -1.48), INK)
		end
		k.pair("Head", "Horns", "Ball", v(0.3, 1.3, 0.45), v(0.6, 1.4, 0.2), "Glow", v(20, 0, -18))
		lightWings(k, 0.9)
		k.add("Body", "Tail", "Ball", v(1, 0.9, 2.4), v(0, -0.5, 2.3), "Main", v(12, 0, 0), v(0, -0.3, 1.4))
		k.add("Body", "Tail", "Wedge", v(0.25, 1.1, 1.1), v(0, 0.1, 3.4), "Glow", nil, v(0, -0.3, 1.4))
	end },
	["Laser Lynx"] = { Main = rgb(150, 92, 230), Accent = rgb(236, 220, 255), Detail = rgb(62, 36, 110), Glow = rgb(255, 60, 90), NoEyes = true, Build = function(k: Kit)
		pointyEars(k, 1.6)
		k.pair("Head", "Ear", "Block", v(0.12, 0.8, 0.12), v(1.12, 2.35, 0.05), "Glow", v(0, 0, -14), v(0.75, 0.85, 0.05))
		k.add("Head", "Eyes", "Block", v(2.3, 0.62, 0.6), v(0, 0.2, -1), INK) -- visor
		k.add("Head", "Eyes", "Block", v(2, 0.22, 0.2), v(0, 0.2, -1.26), "Glow")
		snout(k, "Accent")
		k.pair("Head", "Extra", "Wedge", v(0.5, 1.1, 0.8), v(1.25, -0.5, -0.2), "Accent", v(180, 90, 20))
		for index = 0, 2 do
			k.add("Body", "Glow", "Ball", v(2.7 - index * 0.35, 2.35 - index * 0.2, 0.22), v(0, 0.24, 0.2 + index * 0.5), "Glow")
		end
		k.pair("Body", "Wing", "Wedge", v(0.15, 1.1, 2.6), v(2.2, 1.2, 0.8), "Glow", v(0, 60, 26), v(1.1, 0.7, 0.5))
		k.add("Body", "Tail", "Ball", v(0.8, 0.8, 1.2), v(0, 0.4, 1.9), "Detail", v(30, 0, 0), v(0, 0.1, 1.4))
	end },
	["Synth Serpent"] = { Main = rgb(206, 60, 200), Accent = rgb(255, 190, 245), Detail = rgb(76, 30, 130), Glow = rgb(0, 240, 255), NoFeet = true, Build = function(k: Kit)
		k.add("Body", "Extra", "Ball", v(4.4, 1.3, 4.4), v(0, -1.25, 0.2), "Main") -- coils
		k.add("Body", "Extra", "Ball", v(3.7, 1.1, 3.7), v(0, -0.5, 0.2), "Detail")
		k.pair("Head", "Ear", "Ball", v(1.5, 2.3, 0.4), v(1.4, -0.1, 0.4), "Detail", v(0, 14, 10), v(0.8, 0, 0.3)) -- hood
		k.pair("Head", "Ear", "Ball", v(0.7, 1.3, 0.3), v(1.5, 0, 0.16), "Glow", v(0, 14, 10), v(0.8, 0, 0.3))
		k.pair("Head", "Beak", "Wedge", v(0.16, 0.5, 0.2), v(0.35, -0.85, -0.95), WHITE, v(180, 0, 0))
		k.add("Head", "Beak", "Block", v(0.16, 0.06, 0.9), v(0, -0.5, -1.5), rgb(255, 60, 90))
		for index = 1, 4 do -- equaliser bars
			k.add("Body", "Glow", "Block", v(0.4, 0.5 + (index % 3) * 0.45, 0.25), v(-1.25 + index * 0.5, 1.4, 0.75), "Glow")
		end
		lightWings(k, 0.8)
		k.add("Body", "Tail", "Ball", v(0.8, 0.8, 2.2), v(0.8, -1, 2.9), "Main", v(18, 20, 0), v(0.4, -1.2, 1.9))
		k.add("Body", "Tail", "Ball", v(0.6, 0.9, 0.6), v(1.15, -0.55, 3.85), "Glow", nil, v(0.4, -1.2, 1.9))
	end },
	["Magma Dragon"] = { Main = rgb(196, 50, 34), Accent = rgb(255, 196, 90), Detail = rgb(66, 34, 38), Glow = rgb(255, 130, 20), Build = function(k: Kit)
		k.add("Head", "Beak", "Ball", v(1.5, 0.95, 1.2), v(0, -0.35, -1.1), "Main")
		k.pair("Head", "Horns", "Ball", v(0.45, 1.8, 0.5), v(0.8, 1.45, 0.4), "Detail", v(32, 0, -16))
		dragonWings(k, 1.1, "Glow")
		for index = 0, 2 do
			k.add("Body", "Glow", "Wedge", v(0.3, 1 - index * 0.18, 0.9), v(0, 1.55 - index * 0.35, 0.3 + index * 0.72), "Glow", v(index * -18, 0, 0))
		end
		k.add("Body", "Tail", "Ball", v(1.1, 1, 2.6), v(0, -0.4, 2.4), "Main", v(10, 0, 0), v(0, -0.2, 1.4))
		k.add("Body", "Tail", "Ball", v(0.9, 1.3, 0.9), v(0, 0.2, 3.7), "Glow", nil, v(0, -0.2, 1.4))
		k.pair("Body", "Glow", "Ball", v(0.2, 1.1, 0.25), v(1.45, 0.1, -0.2), "Glow", v(30, 0, 10))
		halo(k, 5, "Ball", 0.5)
	end },
	["Golden Gryphon"] = { Main = rgb(222, 160, 52), Accent = rgb(255, 248, 226), Detail = rgb(255, 176, 30), Glow = rgb(255, 226, 90), HeadColor = "Accent", Build = function(k: Kit)
		beak(k, 1.4)
		k.add("Head", "Beak", "Wedge", v(0.4, 0.5, 0.4), v(0, -0.55, -1.65), "Detail", v(180, 0, 0))
		k.pair("Head", "Ear", "Wedge", v(0.35, 1.1, 0.7), v(0.85, 1.3, 0.1), "Accent", v(0, 90, -18), v(0.75, 0.85, 0.1))
		k.add("Body", "Extra", "Ball", v(2.9, 1.5, 2.1), v(0, 0.75, -0.7), "Accent") -- ruff
		for feather = 0, 2 do
			k.pair("Body", "Wing", "Ball", v(3.3 - feather * 0.6, 0.25, 0.9), v(2.6 - feather * 0.3, 1.6 - feather * 0.45, 0.4 + feather * 0.6), if feather == 1 then "Main" else "Accent", v(0, -12 * feather, 28 - feather * 8), v(1.1, 0.7, 0.5))
		end
		k.add("Body", "Tail", "Ball", v(0.4, 0.4, 2.4), v(0, 0.2, 2.5), "Main", v(18, 0, 0), v(0, -0.1, 1.4))
		k.add("Body", "Tail", "Ball", v(0.9, 0.9, 1.1), v(0, 0.65, 3.7), "Glow", nil, v(0, -0.1, 1.4))
		halo(k, 5, "Ball", 0.5)
	end },
	["Inferno Ram"] = { Main = rgb(92, 44, 50), Accent = rgb(255, 150, 60), Detail = rgb(255, 222, 170), Glow = rgb(255, 96, 20), Build = function(k: Kit)
		k.add("Head", "Beak", "Ball", v(1.2, 0.9, 0.9), v(0, -0.4, -1.05), "Accent")
		k.pair("Head", "Horns", "Ball", v(0.8, 0.9, 1.2), v(1.05, 0.95, 0.3), "Detail", v(-30, 0, 0)) -- curled horns
		k.pair("Head", "Horns", "Ball", v(0.7, 1.1, 0.75), v(1.55, 0.4, 0.6), "Detail")
		k.pair("Head", "Horns", "Ball", v(0.55, 0.6, 1.1), v(1.75, -0.35, 0), "Detail", v(14, 0, 0))
		for index, at in { v(0, 1.2, 0.5), v(1, 0.75, 0.6), v(-1, 0.75, 0.6), v(0, 0.75, 1.35) } do -- burning wool
			k.add("Body", "Glow", "Ball", v(1.6, 1.3, 1.6), at, if index % 2 == 0 then "Glow" else rgb(255, 170, 40))
		end
		lightWings(k, 0.85)
		k.add("Body", "Tail", "Ball", v(0.7, 1.3, 0.7), v(0, 0.3, 2.1), "Glow", v(30, 0, 0), v(0, 0, 1.5))
		halo(k, 5, "Ball", 0.5)
	end },
	["Omega Yolk Dragon"] = { Main = rgb(255, 196, 20), Accent = rgb(255, 250, 232), Detail = rgb(255, 96, 50), Glow = rgb(255, 60, 130), Build = function(k: Kit)
		k.add("Head", "Beak", "Ball", v(1.5, 0.95, 1.2), v(0, -0.35, -1.1), "Main")
		k.pair("Head", "Horns", "Ball", v(0.5, 2.1, 0.6), v(1, 1.35, 0.5), "Accent", v(38, 0, -28))
		for index = -1, 1 do -- crown
			k.add("Head", "Horns", "Wedge", v(0.35, 1.1 - math.abs(index) * 0.3, 0.5), v(index * 0.55, 1.55, -0.3), "Glow", v(0, 90, 0))
		end
		dragonWings(k, 1.35, "Accent")
		k.add("Body", "Extra", "Ball", v(3.2, 1.7, 3.4), v(0, -0.65, 0), "Accent") -- lower eggshell
		k.add("Body", "Tail", "Ball", v(1.2, 1.1, 2.6), v(0, -0.2, 2.5), "Main", v(14, 0, 0), v(0, -0.2, 1.4))
		k.add("Body", "Tail", "Ball", v(1.3, 1.7, 1.3), v(0, 0.55, 3.9), "Accent", nil, v(0, -0.2, 1.4))
		halo(k, 6, "Ball", 0.6)
	end },
	["Cryo Leviathan"] = { Main = rgb(66, 140, 235), Accent = rgb(208, 242, 255), Detail = rgb(34, 70, 160), Glow = rgb(140, 240, 255), Build = function(k: Kit)
		k.add("Head", "Beak", "Ball", v(1.9, 0.8, 1.4), v(0, -0.55, -0.95), "Accent")
		k.pair("Head", "Horns", "Wedge", v(0.4, 1.9, 0.8), v(0.9, 1.5, 0.4), "Glow", v(-14, 0, -24))
		for index = 0, 4 do -- ice spines
			k.add("Body", "Glow", "Wedge", v(0.35, 1.7 - index * 0.25, 0.7), v(0, 1.75 - index * 0.32, -0.1 + index * 0.55), "Glow", v(index * -12, 0, 0))
		end
		k.pair("Body", "Wing", "Wedge", v(0.25, 2.2, 3.6), v(2.7, 0.5, 0.6), "Detail", v(0, 70, 22), v(1.2, 0.2, 0.3))
		k.pair("Body", "Wing", "Ball", v(3, 0.3, 0.45), v(2.5, 0.95, 0.1), "Glow", v(0, -8, 22), v(1.2, 0.2, 0.3))
		k.add("Body", "Tail", "Ball", v(1.2, 1.1, 3), v(0, -0.3, 2.6), "Main", v(8, 0, 0), v(0, -0.2, 1.4))
		for _, side in { -1, 1 } do
			k.add("Body", "Tail", "Ball", v(1.9, 0.3, 1), v(0.8 * side, 0.1, 4.1), "Accent", v(0, -30 * side, 10 * side), v(0, -0.2, 1.4))
		end
		halo(k, 5, "Block", 0.55)
	end },
	["Eggsistential Dread"] = { Main = rgb(44, 26, 66), Accent = rgb(96, 60, 130), Detail = rgb(236, 226, 214), Glow = rgb(255, 40, 120), NoEyes = true, NoFeet = true, Build = function(k: Kit)
		k.add("Head", "Eyes", "Ball", v(1.9, 1.9, 0.8), v(0, 0.05, -0.95), rgb(250, 244, 240)) -- one enormous eye
		k.add("Head", "Eyes", "Ball", v(1.1, 1.1, 0.4), v(0, 0.05, -1.25), "Glow")
		k.add("Head", "Eyes", "Ball", v(0.3, 0.85, 0.2), v(0, 0.05, -1.43), INK)
		k.add("Head", "Eyes", "Ball", v(0.25, 0.25, 0.15), v(0.3, 0.38, -1.42), WHITE)
		k.add("Head", "Extra", "Ball", v(2.75, 1.5, 2.55), v(0, 0.75, 0.1), "Detail") -- cracked shell
		for index = -1, 1 do
			k.add("Head", "Horns", "Wedge", v(0.4, 1.5 - math.abs(index) * 0.4, 0.6), v(index * 0.8, 1.75 - math.abs(index) * 0.2, 0.1), "Main", v(0, 90, index * -20))
		end
		for _, x in { -1.1, 1.1 } do -- tendrils it stands on
			k.add("Body", if x < 0 then "FootL" else "FootR", "Ball", v(0.7, 1.5, 0.7), v(x, -1.15, -0.8), "Main", v(-12, 0, 0), v(x, -0.5, -0.6))
			k.add("Body", if x < 0 then "FootR" else "FootL", "Ball", v(0.7, 1.5, 0.7), v(x, -1.15, 0.9), "Main", v(12, 0, 0), v(x, -0.5, 0.6))
		end
		dragonWings(k, 1.25, "Accent")
		k.add("Body", "Glow", "Ball", v(3.06, 0.25, 3.26), v(0, 0.1, 0), "Glow")
		halo(k, 6, "Ball", 0.55)
	end },
	["ERR_EGG_NOT_FOUND"] = { Main = rgb(40, 40, 60), Accent = rgb(255, 0, 200), Detail = rgb(236, 240, 255), Glow = rgb(0, 255, 220), NoEyes = true, Build = function(k: Kit)
		k.add("Head", "Eyes", "Block", v(0.75, 0.75, 0.3), v(-0.62, 0.2, -1.1), "Glow") -- mismatched eyes
		k.add("Head", "Eyes", "Block", v(0.95, 0.2, 0.3), v(0.62, 0.2, -1.1), rgb(255, 0, 200), v(0, 0, 45))
		k.add("Head", "Eyes", "Block", v(0.95, 0.2, 0.3), v(0.62, 0.2, -1.1), rgb(255, 0, 200), v(0, 0, -45))
		k.add("Head", "Beak", "Block", v(1.3, 0.2, 0.3), v(0.15, -0.55, -1.08), "Detail")
		k.add("Head", "Extra", "Block", v(2.7, 0.45, 2.2), v(0.5, 0.75, 0), "Accent") -- slipped slices
		k.add("Body", "Extra", "Block", v(3.2, 0.4, 2.8), v(-0.5, 0.1, 0.1), "Glow")
		k.add("Head", "Extra", "Block", v(0.18, 1.4, 0.18), v(-0.5, 1.75, 0), "Detail")
		k.add("Head", "Extra", "Block", v(0.6, 0.6, 0.6), v(-0.5, 2.6, 0), "Glow", v(45, 45, 0))
		k.pair("Body", "Wing", "Block", v(1.5, 0.9, 0.3), v(2.3, 1, 0.5), "Accent", v(0, 0, 20), v(1.1, 0.6, 0.5))
		k.pair("Body", "Wing", "Block", v(1.1, 0.6, 0.3), v(3.6, 1.7, 0.6), "Glow", v(0, 0, 20), v(1.1, 0.6, 0.5))
		k.add("Body", "Tail", "Block", v(0.8, 0.8, 0.8), v(0, 0.2, 2.2), "Accent", v(20, 30, 0), v(0, 0, 1.4))
		k.add("Body", "Tail", "Block", v(0.5, 0.5, 0.5), v(0.2, 0.8, 3.1), "Glow", v(40, 10, 0), v(0, 0, 1.4))
		halo(k, 7, "Block", 0.6)
	end },
	["The Zeroth Hatchling"] = { Main = rgb(250, 250, 255), Accent = rgb(196, 226, 255), Detail = rgb(255, 214, 90), Glow = rgb(170, 140, 255), Build = function(k: Kit)
		beak(k, 0.9)
		k.add("Head", "Extra", "Ball", v(2.6, 1.3, 2.5), v(0, 2.4, 0.1), "Detail", v(0, 0, 12)) -- shell cap floats above
		k.add("Head", "Glow", "Ball", v(1.7, 0.25, 1.7), v(0, 1.65, 0.05), "Glow", v(0, 0, 8))
		k.add("Body", "Extra", "Ball", v(3.5, 1.6, 3.7), v(0, -0.8, 0), "Detail")
		k.add("Body", "Glow", "Ball", v(3.55, 0.25, 3.75), v(0, -0.2, 0), "Glow")
		k.add("Body", "Glow", "Ball", v(0.8, 0.8, 0.4), v(0, 0.2, -1.75), INK) -- the void inside
		for tier = 0, 1 do
			k.pair("Body", "Wing", "Ball", v(3.4 - tier, 0.25, 1.1), v(2.7 - tier * 0.4, 1.7 - tier * 0.9, 0.5 + tier * 0.4), if tier == 0 then "Glow" else "Accent", v(0, -10, 34 - tier * 20), v(1.1, 0.6, 0.5))
		end
		k.add("Body", "Tail", "Ball", v(0.6, 0.6, 1.8), v(0, 0.3, 2.3), "Glow", v(25, 0, 0), v(0, 0, 1.4))
		for index = 0, 6 do -- one orb per rarity
			local angle = index / 7 * math.pi * 2
			k.add("Body", "Halo", "Ball", v(0.6, 0.6, 0.6), v(math.cos(angle) * 3.5, 0.6 + math.sin(angle * 2) * 0.7, math.sin(angle) * 3.5), GameConfig.Tiers[GameConfig.TierOrder[index + 1]].Color, nil, Vector3.zero)
		end
	end },
}

for name, look in MythicLooks :: { [string]: any } do
	LOOKS[name] = look
end

local function buildFromParts(model: Model, root: BasePart, pet: any): BasePart
	local tier = GameConfig.Tiers[pet.Tier]
	local look = LOOKS[pet.Name] or { Main = tier.Color, Accent = tier.Color:Lerp(WHITE, 0.45), Detail = rgb(255, 165, 50), Glow = tier.Color, Build = function(k: Kit)
		pointyEars(k, 1.1)
		beak(k, 1)
	end }
	local k = newKit(model, root, pet, look)
	if look.Custom then
		local ok, problem = pcall(look.Build, k)
		if not ok or not k.Body then
			warn(`[PetFactory] {pet.Name}: {if ok then "Build did not set k.Body" else problem}`)
		end
		return k.Body or k.add("Root", "Body", "Ball", v(3, 2.6, 3.2), Vector3.zero, tier.Color)
	end
	k.Body = k.add("Root", "Body", "Ball", v(3, 2.6, 3.2), Vector3.zero, "Main")
	k.Head = k.add("Body", "Head", "Ball", v(2.6, 2.4, 2.4), HEAD_AT, look.HeadColor or "Main", nil, v(0, 0.6, -0.8))
	k.add("Body", "Belly", "Ball", v(2.1, 1.9, 1.2), v(0, -0.2, -1.15), "Accent")
	if not look.NoEyes then
		eyes(k, 0.6, 0.2, -1.1, 1)
	end
	if not look.NoFeet then
		k.pair("Body", "Foot", "Ball", v(1, 0.8, 1.4), v(0.8, -1.5, -0.4), if pet.Tier == "Common" then "Detail" else "Accent", nil, v(0.8, -1, -0.2))
	end
	look.Build(k)
	return k.Body
end

-- MESHES ---------------------------------------------------------------------
local function findAsset(kind: string, name: string): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local group = assets and assets:FindFirstChild(kind)
	return group and group:FindFirstChild((string.gsub(name, "[%s_]", "")))
end

-- Returns nil when there is no usable mesh for this pet.
local function buildFromMesh(model: Model, root: BasePart, pet: any): BasePart?
	local asset = findAsset("Pets", pet.Name)
	local bodyTemplate = asset and asset:FindFirstChild("Body")
	if not asset or not bodyTemplate or not bodyTemplate:IsA("BasePart") then
		return nil
	end
	local index = 0
	-- `core` puts the mesh on a hidden, unturned part. Joints below it are
	-- animated in its space, so a mesh stored turned would swing them backwards.
	local function copy(template: BasePart, part0: BasePart, part0At: CFrame, core: boolean?): (BasePart, CFrame)
		index += 1
		local offset = template:GetAttribute("Offset") or Vector3.zero
		local pivot = template:GetAttribute("Pivot") or offset
		-- Rotation is set when Roblox stored the mesh turned.
		local at = CFrame.new(offset) * (template:GetAttribute("Rotation") or CFrame.identity)
		local part = template:Clone()
		if template.Name == "Eyes" or template:GetAttribute("Eye") then
			part.Material = PLASTIC
			if pet.Mutation == "Void" and template.Name == "Eyes" then
				part.Color, part.Material = rgb(200, 120, 255), NEON
			end
		else
			wear(part, pet.Mutation, template.Color, template:GetAttribute("Glow") == true, index)
		end
		part.MaterialVariant = if part.Material == PLASTIC and template:GetAttribute("Stud") then "Stud" else ""
		prepare(part)
		if core then
			local hidden = Instance.new("Part")
			hidden.Name = template.Name
			hidden.Size = part.Size
			hidden.Transparency = 1
			hidden.CastShadow = false
			prepare(hidden)
			local straight = CFrame.new(at.Position)
			join(model, part0, hidden, part0At:ToObjectSpace(straight), part0At:PointToObjectSpace(pivot))
			part.Name = template.Name .. "Skin"
			part.CFrame = hidden.CFrame * at.Rotation
			local weld = Instance.new("Weld")
			weld.Name = "Skin"
			weld.Part0, weld.Part1, weld.C0 = hidden, part, at.Rotation
			weld.Parent = part
			part.Parent = model
			return hidden, straight
		end
		join(model, part0, part, part0At:ToObjectSpace(at), part0At:PointToObjectSpace(pivot))
		return part, at
	end

	local body, bodyAt = copy(bodyTemplate, root, CFrame.identity, true)
	local headTemplate = asset:FindFirstChild("Head")
	local head, headAt = body, bodyAt
	if headTemplate and headTemplate:IsA("BasePart") then
		head, headAt = copy(headTemplate, body, bodyAt, true)
	end
	for _, template in asset:GetChildren() do
		if template:IsA("BasePart") and template ~= bodyTemplate and template ~= headTemplate then
			-- OnHead comes from the importer; Glow and Extra differ from pet to pet.
			if ON_HEAD[template.Name] or template:GetAttribute("OnHead") then
				copy(template, head, headAt)
			else
				copy(template, body, bodyAt)
			end
		end
	end
	return body
end

-- MEASURING ------------------------------------------------------------------
type Bounds = { Min: Vector3, Max: Vector3 }
local boundsByName: { [string]: Bounds } = {}

-- Corners a wedge does not have, in units of half its size.
local function isCutOff(part: BasePart, corner: Vector3): boolean
	if not part:IsA("Part") or corner.Y < 0 then
		return false
	elseif part.Shape == Enum.PartType.Wedge then
		return corner.Z < 0
	elseif part.Shape == Enum.PartType.CornerWedge then
		return corner.X < 0 or corner.Z > 0
	end
	return false
end

-- The box this part really fills. A turned ball fills less than its corners do.
local function measurePart(part: BasePart): Bounds
	local at, half = part.CFrame, part.Size / 2
	local x, y, z = at.XVector * half.X, at.YVector * half.Y, at.ZVector * half.Z
	local isBall = part:FindFirstChildOfClass("SpecialMesh") ~= nil
	local isTube = part:IsA("Part") and part.Shape == Enum.PartType.Cylinder
	if isBall or isTube then
		local function round(a: number, b: number, c: number): number
			return if isTube then math.abs(a) + math.sqrt(b * b + c * c) else math.sqrt(a * a + b * b + c * c)
		end
		local spread = v(round(x.X, y.X, z.X), round(x.Y, y.Y, z.Y), round(x.Z, y.Z, z.Z))
		return { Min = at.Position - spread, Max = at.Position + spread }
	end
	local low, high = v(math.huge, math.huge, math.huge), v(-math.huge, -math.huge, -math.huge)
	for index = 0, 7 do
		local corner = v(if index % 2 == 0 then -1 else 1, if index % 4 < 2 then -1 else 1, if index < 4 then -1 else 1)
		if not isCutOff(part, corner) then
			local point = at.Position + x * corner.X + y * corner.Y + z * corner.Z
			low, high = low:Min(point), high:Max(point)
		end
	end
	return { Min = low, Max = high }
end

-- Only for a model that is still at the origin and at its natural size.
local function measure(model: Model): Bounds
	local low, high = v(math.huge, math.huge, math.huge), v(-math.huge, -math.huge, -math.huge)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part.Transparency < 1 and part.Name ~= "Halo" and part.Name ~= "Spark" then
			local bounds = measurePart(part)
			low, high = low:Min(bounds.Min), high:Max(bounds.Max)
		end
	end
	return { Min = low, Max = high }
end

-- Custom looks are drawn from the feet up. This moves the root to mid-height,
-- where every other pet has it.
local function centreRoot(model: Model, root: BasePart)
	local bounds = measure(model)
	local drop = v(0, (bounds.Min.Y + bounds.Max.Y) / 2, 0)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part ~= root then
			part.CFrame -= drop
			local weld = part:FindFirstChild("Joint")
			if weld and weld:IsA("Weld") and weld.Part0 == root then
				weld.C0 -= drop
				weld:SetAttribute("Pivot", weld:GetAttribute("Pivot") - drop)
			end
		end
	end
end

-- PUBLIC ---------------------------------------------------------------------
export type Form = "Full" | "Small"

local function assemble(pet: any): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = pet.Name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = v(3, 2.6, 3.2)
	root.CFrame = CFrame.identity
	root.Transparency = 1
	root.CastShadow = false
	prepare(root)
	root.Anchored = true
	root.Parent = model
	model.PrimaryPart = root

	local body = buildFromMesh(model, root, pet)
	if not body then
		body = buildFromParts(model, root, pet)
		if LOOKS[pet.Name] and LOOKS[pet.Name].Custom then
			centreRoot(model, root)
		end
	end
	if not boundsByName[pet.Name] then
		boundsByName[pet.Name] = measure(model)
	end
	return model, body :: BasePart
end

local function getBounds(pet: any): Bounds
	if not boundsByName[pet.Name] then
		assemble(pet):Destroy()
	end
	return boundsByName[pet.Name]
end

local function getScale(pet: any, form: Form?): number
	local height = GameConfig.getPetHeight(pet)
	if form == "Small" then
		height = math.min(height, GameConfig.CarryHeight)
	end
	local bounds = getBounds(pet)
	return height / (bounds.Max.Y - bounds.Min.Y)
end

-- Distance from the centre of the PrimaryPart down to the feet.
function PetFactory.getHeight(pet: any, form: Form?): number
	return -getBounds(pet).Min.Y * getScale(pet, form)
end

-- Width, depth and height at Full size, then how far the pet reaches in front
-- of its PrimaryPart (the rest of the depth is behind it).
function PetFactory.getFootprint(pet: any): (number, number, number, number)
	local bounds, scale = getBounds(pet), getScale(pet, "Full")
	local size = (bounds.Max - bounds.Min) * scale
	return size.X, size.Z, size.Y, -bounds.Min.Z * scale
end

-- Stands the pet with its feet on ground.Position, facing the way ground does.
function PetFactory.placeOnGround(model: Model, ground: CFrame)
	model:PivotTo(ground * CFrame.new(0, model:GetAttribute("Feet") or 0, 0))
end

-- Part names that cast a shadow, from what size (longest side, natural studs).
local GIANT_SHADOWS: { [string]: number } = { Body = 1, BodySkin = 1, Head = 1, HeadSkin = 1, Leg = 1, FootL = 1, FootR = 1, LegFL = 1, LegFR = 1, LegBL = 1, LegBR = 1, Tail = 1, WingL = 1, WingR = 1, WingPart = 3, Extra = 3 }
local SMALL_SHADOWS: { [string]: number } = { Body = 0, BodySkin = 0 }

-- Attributes: Scale, Height, Feet (all final), Giant, Rank, Mutation, Joints.
function PetFactory.createPet(pet: any, form: Form?): Model
	paints = {}
	local tier = GameConfig.Tiers[pet.Tier]
	local model, body = assemble(pet)
	local bounds, scale = getBounds(pet), getScale(pet, form)
	local giant = form ~= "Small" and GameConfig.isGiant(pet)

	local shadows = if giant then GIANT_SHADOWS else SMALL_SHADOWS
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local size = part.Size
			part.CastShadow = part.Transparency < 1 and math.max(size.X, size.Y, size.Z) >= (shadows[part.Name] or math.huge)
		end
	end
	model:ScaleTo(scale)
	-- The stud pattern keeps its size when a part grows, so giants wear a larger one.
	local stud = if scale < 2.5 then "Stud" elseif scale < 6 then "Stud4" elseif scale < 12 then "Stud8" else "Stud16"
	if stud ~= "Stud" then
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") and part.MaterialVariant == "Stud" then
				part.MaterialVariant = stud
			end
		end
	end
	-- Custom looks are drawn larger than the rest, so go by height for those.
	local height = (bounds.Max.Y - bounds.Min.Y) * scale
	local effects = math.max(scale, height / 6)
	addAura(body, pet, tier, effects, giant)
	addSparks(model, effects)

	model:SetAttribute("Scale", scale)
	model:SetAttribute("Height", height)
	model:SetAttribute("Feet", -bounds.Min.Y * scale)
	model:SetAttribute("Giant", giant)
	model:SetAttribute("Rank", tier.Rank)
	model:SetAttribute("Mutation", pet.Mutation)
	-- Giants are landmarks: everyone keeps them loaded from anywhere on the map.
	model.ModelStreamingMode = if giant then Enum.ModelStreamingMode.Persistent else Enum.ModelStreamingMode.Atomic
	model:AddTag("Pet")
	return model
end

function PetFactory.addLabel(model: Model, pet: any, earning: boolean)
	local root = model.PrimaryPart :: BasePart
	local height: number = model:GetAttribute("Height") or 5
	local top = height - (model:GetAttribute("Feet") or 0) -- from the PrimaryPart
	local gui = Instance.new("BillboardGui")
	gui.Name = "PetLabel"
	if model:GetAttribute("Giant") then
		local width = math.clamp(height * 0.55, 12, 50)
		gui.Size = UDim2.fromScale(width, width * 0.4)
		gui.StudsOffsetWorldSpace = Vector3.new(0, top + width * 0.25 + 1, 0)
		gui.MaxDistance = 300
		-- Stops growing on screen up close, and stops shrinking far away.
		gui.DistanceLowerLimit = width * 3.5
		gui.DistanceUpperLimit = width * 6
	else
		gui.Size = UDim2.fromScale(9, 3.6)
		gui.StudsOffsetWorldSpace = Vector3.new(0, top + 2.8, 0)
		gui.MaxDistance = 45 -- in a full pen, only the nearest few
		gui.DistanceLowerLimit = 24
	end
	gui.LightInfluence = 0

	local function line(order: number, text: string, color: Color3)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1 / 3)
		label.Position = UDim2.fromScale(0, (order - 1) / 3)
		label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
		label.TextScaled = true
		label.Text = text
		label.TextColor3 = color
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Color = Color3.fromRGB(25, 18, 40)
		stroke.Parent = label
		label.Parent = gui
	end

	local prefix = ""
	if pet.Size ~= "Normal" then
		prefix ..= pet.Size .. " "
	end
	if pet.Mutation ~= "Normal" then
		prefix ..= pet.Mutation .. " "
	end
	line(1, prefix .. pet.Name, Color3.new(1, 1, 1))
	line(2, pet.Tier, GameConfig.Tiers[pet.Tier].Color)
	if earning then
		line(3, "$" .. GameConfig.format(GameConfig.getPetIncome(pet)) .. "/sec", Color3.fromRGB(110, 255, 120))
	else
		line(3, "$0/sec - carry to pen!", Color3.fromRGB(255, 120, 120))
	end
	gui.Parent = root
end

local function eggParts(biomeIndex: number): (MeshPart?, MeshPart?)
	local biome = GameConfig.Biomes[biomeIndex]
	local asset = findAsset("Eggs", biome.EggAsset or "Egg" .. biome.Name)
	local shell, glow = asset and asset:FindFirstChild("Shell"), asset and asset:FindFirstChild("Glow")
	return if shell and shell:IsA("MeshPart") then shell else nil, if glow and glow:IsA("MeshPart") then glow else nil
end

local function eggAt(part: BasePart): CFrame
	return CFrame.new(part:GetAttribute("Offset") or Vector3.zero) * (part:GetAttribute("Rotation") or CFrame.identity)
end

-- Turns a flying egg into another biome's egg, keeping its trail and lights.
function PetFactory.setEggBiome(egg: BasePart, biomeIndex: number)
	local shell, glow = eggParts(biomeIndex)
	local layer = egg:FindFirstChild("Glow")
	local weld = layer and layer:FindFirstChildOfClass("Weld")
	if not shell or not glow or not egg:IsA("MeshPart") or not layer or not layer:IsA("MeshPart") or not weld then
		egg.Color = GameConfig.Biomes[biomeIndex].Egg
		return
	end
	egg:ApplyMesh(shell)
	egg.Size, egg.Color = shell.Size, GameConfig.Biomes[biomeIndex].Egg
	layer:ApplyMesh(glow)
	layer.Size, layer.Color, layer.Material = glow.Size, glow.Color, glow.Material
	weld.C0 = eggAt(shell):ToObjectSpace(eggAt(glow))
end

-- One BasePart the client can recolour and move. A mesh egg's Glow layer is
-- welded on, so it follows the shell.
function PetFactory.createEgg(color: Color3, biomeIndex: number?): Part
	local shell, glow = eggParts(biomeIndex or 1)
	local egg: BasePart
	if shell then
		egg = shell:Clone()
		prepare(egg)
		egg.Material = PLASTIC
		egg.MaterialVariant = "Stud"
		egg.CFrame = CFrame.new()
		if glow then
			local copy = glow:Clone()
			prepare(copy)
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = egg, copy
			weld.C0 = eggAt(shell):ToObjectSpace(eggAt(glow))
			copy.CFrame = weld.C0
			weld.Parent = copy
			copy.Parent = egg
		end
	else
		egg = Instance.new("Part")
		prepare(egg)
		egg.Size = Vector3.new(3.4, 4.4, 3.4)
		egg.Material = PLASTIC
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = egg
	end
	egg.Name = "Egg"
	egg.Color = color
	egg.Anchored = true
	return egg :: any
end

return PetFactory
