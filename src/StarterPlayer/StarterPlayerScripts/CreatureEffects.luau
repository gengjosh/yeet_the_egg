--!strict
-- CreatureEffects: what flows, orbits and glows around the special creatures, on every
-- player's own screen: in the pens, in somebody's hands and as they hatch. The designs
-- and all numbers are in EffectLooks.
--
-- Twice a second it looks who is near. The nearest few Legendary and rarer creatures get
-- everything: a ribbon of parts that travel along a path around the body (EffectPath),
-- things in orbit, light, sparkles and the ground. The others get a simple version that
-- costs next to nothing: beams that hang on one part. Epics only shimmer. All parts and
-- beams are used again and again.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Looks = require(Modules:WaitForChild("EffectLooks"))
local EffectPath = require(script.Parent:WaitForChild("EffectPath"))
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local prop = require(script.Parent:WaitForChild("HatchProp"))

local CreatureEffects = {}

local WHITE = Color3.new(1, 1, 1)
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local FLAT = Vector3.new(1, 0, 1)
local TAU = math.pi * 2
local FLAT_BEAM = CFrame.Angles(math.pi / 2, 0, 0)
local STEPS = EffectPath.Steps
local SHAPES: { [string]: Enum.PartType } = { Block = Enum.PartType.Block, Wedge = Enum.PartType.Wedge, Ball = Enum.PartType.Ball, Disc = Enum.PartType.Cylinder }
local TEXTURES = {
	Spark = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
	Square = "rbxasset://textures/particles/SquareParticle.png",
}
local EPIC, LEGENDARY, MYTHIC = 4, 5, 6 -- ranks
local ARCS, VEILS, SIMPLE_VEILS = 4, 8, 4 -- beams of the ring on the ground, and of the ribbon's light
local ARC_CURVE = 4 / 3 * math.tan(math.pi / 2 / ARCS) -- what makes them a circle, in radii

-- One strand of a design while it is played.
type Strand = {
	Places: { CFrame }, Length: number, Open: boolean, Ground: boolean,
	Flow: number, Phase: number, Jump: number, Hop: number, Time: number,
	Wave: number, Count: number, Rate: number, -- Wave in studs
}
type Piece = { Part: BasePart, Strand: Strand, S: number, Offset: CFrame, Spin: number, Clear: number, Drawn: number, Big: number, Index: number }
type Glow = { Beam: Beam, From: Attachment, To: Attachment, Clear: number, Used: boolean }
type Slot = {
	Model: Model?, Root: BasePart, Mode: string, Rank: number, Look: any, Hatch: boolean,
	Holder: BasePart, Back: BasePart, Motes: ParticleEmitter, Rate: number,
	Glows: { [string]: Glow }, Pieces: { Piece }, Strands: { Strand },
	Turn: CFrame, Height: number, Feet: number, Wide: number, Deep: number, Middle: number, Behind: number,
	Tight: number, TightGoal: number, Shown: number, Goal: number, Drawn: number, Age: number, Leaving: boolean, Odd: boolean,
	Guard: Vector3?, -- the face, from the root: nothing may come between it and the camera (the intro)
}
-- A creature that may get an effect, as of the last look. These are used again.
type Entry = { Model: Model, Root: BasePart, Rank: number, Away: number, Mode: string, Hatch: boolean }

local folder = Instance.new("Folder")
folder.Name = "CreatureEffects"
local slots: { Slot }, spareSlots: { Slot }, sparePieces: { Piece } = {}, {}, {}
local moving: { BasePart }, goals: { CFrame } = {}, {} -- everything that moves this frame
-- Creatures that hatch have no effect until they stand revealed: when that was, and whose.
local revealed: { [Model]: { At: number, Mine: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local lookNow = false

-- POOLS ----------------------------------------------------------------------------------
local function newHolder(): BasePart
	local part = prop(Vector3.one, WHITE, PLASTIC)
	part.Transparency = 1
	return part
end

local function newSlot(root: BasePart): Slot
	local holder, back = newHolder(), newHolder()
	local motes = Instance.new("ParticleEmitter")
	motes.LightInfluence = 0
	motes.EmissionDirection = Enum.NormalId.Top
	motes.SpreadAngle = Vector2.new(12, 12)
	motes.Rotation = NumberRange.new(0, 360)
	motes.Enabled = false
	motes.Parent = holder
	return {
		Model = nil, Root = root, Mode = "", Rank = 0, Look = nil, Hatch = false,
		Holder = holder, Back = back, Motes = motes, Rate = 0,
		Glows = {}, Pieces = {}, Strands = {},
		Turn = CFrame.identity, Height = 1, Feet = 0, Wide = 1, Deep = 1, Middle = 0, Behind = 0,
		Tight = 1, TightGoal = 1, Shown = 0, Goal = 1, Drawn = -1, Age = 0, Leaving = false, Odd = false,
		Guard = nil,
	}
end

-- A beam of this slot. Most are not turned to the camera: X of an attachment runs along
-- the beam and Y across it, so a beam that lies on the ground has them turned by FLAT_BEAM.
local function glowOf(slot: Slot, name: string, part: BasePart): Glow
	local glow = slot.Glows[name]
	if not glow then
		local from, to, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		from.Parent, to.Parent = part, part
		beam.Attachment0, beam.Attachment1 = from, to
		-- Little emission: on bright grass light alone would vanish, a colour does not.
		beam.LightEmission, beam.LightInfluence = 0.25, 0
		beam.Segments, beam.FaceCamera, beam.Enabled = 1, false, false
		beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Enum.TextureMode.Stretch, 1, 0
		beam.Parent = part
		glow = { Beam = beam, From = from, To = to, Clear = 0, Used = false }
		slot.Glows[name] = glow
	end
	glow.Used = true
	return glow
end

local function takePiece(strand: Strand): Piece
	local piece = table.remove(sparePieces)
	if piece then
		piece.Strand = strand
		return piece
	end
	return { Part = prop(Vector3.one, WHITE, PLASTIC), Strand = strand, S = 0, Offset = CFrame.identity, Spin = 0, Clear = 0, Drawn = 1, Big = 1, Index = 0 }
end

local function release(slot: Slot)
	slot.Model = nil
	slot.Motes.Enabled = false
	slot.Motes:Clear()
	for _, glow in slot.Glows do
		glow.Beam.Enabled, glow.Used = false, false
	end
	for _, piece in slot.Pieces do
		piece.Part.Parent = nil
		table.insert(sparePieces, piece)
	end
	table.clear(slot.Pieces)
	table.clear(slot.Strands)
	slot.Holder.Parent, slot.Back.Parent = nil, nil
	local index = table.find(slots, slot)
	if index then
		table.remove(slots, index)
	end
	table.insert(spareSlots, slot)
end

-- DRESSING A CREATURE ---------------------------------------------------------------------
-- How big it is, the same whether it stands still, flaps its wings or is still growing.
local function measure(slot: Slot, model: Model, root: BasePart)
	local height: number = model:GetAttribute("Height") or 10
	local width, depth, front = model:GetAttribute("Width"), model:GetAttribute("Depth"), model:GetAttribute("Front")
	if not width or not depth or not front then
		local box, size = model:GetBoundingBox()
		local grown = height / math.max(size.Y, 0.1)
		width, depth = size.X * grown, size.Z * grown
		front = (depth :: number) / 2 - root.CFrame:PointToObjectSpace(box.Position).Z * grown
	end
	local Reach = Looks.Reach
	slot.Height, slot.Feet = height, model:GetAttribute("Feet") or height / 2
	slot.Wide = math.clamp((width :: number) / 2, height * Reach.Low, height * Reach.High)
	slot.Deep = math.clamp((depth :: number) / 2, height * Reach.Low, height * Reach.High)
	slot.Middle = math.clamp((depth :: number) / 2 - (front :: number), -height * 0.25, height * 0.25)
	slot.Behind = slot.Deep * Looks.Halo.Behind
end

local function dressMotes(slot: Slot, look: any, detail: number)
	local motes, given, height = slot.Motes, look.Motes, slot.Height
	local dense = given.Texture == "Smoke"
	local size = given.Size * height
	motes.Texture = TEXTURES[given.Texture]
	motes.Color = ColorSequence.new(look.Glow:Lerp(WHITE, 0.45), look.Glow)
	motes.LightEmission = if dense then 0.1 else 0.5
	motes.Transparency = if dense then NumberSequence.new(0.6, 1) else NumberSequence.new(0.1, 0.5)
	motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, 0) })
	motes.Lifetime = NumberRange.new(2, 3.2)
	local up = given.Up * height -- below 0 they fall
	motes.Speed = NumberRange.new(math.min(up, up * 0.6), math.max(up, up * 0.6))
	slot.Rate = math.min(given.Rate, Looks.MostMotes) * detail
	motes.Rate = slot.Rate
	-- They rise from all around it, or fall from its height.
	slot.Holder.Size = Vector3.new(slot.Wide * 2.1, 0.2, slot.Deep * 2.1)
	motes.EmissionDirection = Enum.NormalId.Top
end

-- The light along the ribbon: `count` beams over the paths it goes along. They hang on the
-- holder, so they cost nothing while it moves.
local function dressVeil(slot: Slot, look: any, count: number, clear: number)
	local veil = look.Veil or { Wide = 0.14, Colors = { look.Glow }, Clear = 0.5 }
	local of: { number } = veil.Of or { 1 }
	local colors: { Color3 } = veil.Colors
	local each = math.max(math.floor(count / #of), 1)
	local squeeze = Vector3.new(slot.Tight, 1, slot.Tight)
	local middle = Vector3.zAxis * slot.Middle
	local index = 0
	for _, which in of do
		local strand = slot.Strands[which]
		for part = 1, each do
			index += 1
			local glow = glowOf(slot, "Veil" .. index, slot.Holder)
			local a, b = strand.Places[math.floor((part - 1) / each * STEPS + 0.5) + 1], strand.Places[math.floor(part / each * STEPS + 0.5) + 1]
			local function hang(point: Attachment, place: CFrame)
				point.CFrame = CFrame.fromMatrix((place.Position - middle) * squeeze + middle, -place.XVector, place.YVector, -place.ZVector)
			end
			hang(glow.From, a)
			hang(glow.To, b)
			local curve = strand.Length / each / 3 * slot.Tight
			-- A half circle needs more than a third of its length to be round.
			curve *= if each < 6 then 1.12 else 1
			local beam = glow.Beam
			beam.CurveSize0, beam.CurveSize1, beam.Segments = curve, curve, if each < 6 then 14 else 9
			beam.Width0, beam.Width1 = veil.Wide * slot.Height, veil.Wide * slot.Height
			beam.Color = ColorSequence.new(colors[(index - 1) % #colors + 1], colors[index % #colors + 1])
			beam.Texture = ""
			glow.Clear = clear
		end
	end
end

local function dressGround(slot: Slot, look: any, ring: boolean)
	local Ground, height = Looks.Ground, slot.Height
	local reach = math.max(slot.Wide, slot.Deep) * Ground.Reach * slot.Tight
	local turn = CFrame.new(0, 0, slot.Middle)
	if ring then
		for index = 1, ARCS do
			local glow = glowOf(slot, "Arc" .. index, slot.Holder)
			local out = CFrame.new(0, Ground.Lift, -reach) * FLAT_BEAM
			glow.From.CFrame = turn * CFrame.Angles(0, -index / ARCS * TAU, 0) * out
			glow.To.CFrame = turn * CFrame.Angles(0, -(index + 1) / ARCS * TAU, 0) * out
			local beam = glow.Beam
			beam.CurveSize0, beam.CurveSize1, beam.Segments = reach * ARC_CURVE, reach * ARC_CURVE, 10
			beam.Width0, beam.Width1 = Ground.Ring * reach, Ground.Ring * reach
			beam.Color = ColorSequence.new(look.Glow:Lerp(WHITE, 0.3), look.Glow)
			glow.Clear = Ground.RingClear
		end
	end
	-- A soft round light under it: one flat cloud.
	local light = glowOf(slot, "Light", slot.Holder)
	local half = reach * Ground.Light / 2
	light.From.CFrame, light.To.CFrame = CFrame.new(-half, Ground.Lift * 0.6, slot.Middle) * FLAT_BEAM, CFrame.new(half, Ground.Lift * 0.6, slot.Middle) * FLAT_BEAM
	light.Beam.Texture, light.Beam.Color = TEXTURES.Smoke, ColorSequence.new(look.Glow)
	light.Beam.Width0, light.Beam.Width1 = half * 2, half * 2
	light.Clear = Ground.LightClear
end

local function dressHalo(slot: Slot, look: any)
	local Halo, height = Looks.Halo, slot.Height
	local size = height * Halo.Size
	local halo = glowOf(slot, "Halo", slot.Back)
	halo.From.CFrame, halo.To.CFrame = CFrame.new(0, height * 0.5 - size / 2, 0), CFrame.new(0, height * 0.5 + size / 2, 0)
	halo.Beam.FaceCamera = true
	halo.Beam.Texture, halo.Beam.Color = TEXTURES.Smoke, ColorSequence.new(look.Glow)
	halo.Beam.Width0, halo.Beam.Width1 = size, size
	halo.Clear = look.Halo or Halo.Clear
end

-- The parts of one strand. few: phones, and the simple version of a Legendary.
local function dressStrand(slot: Slot, given: any, strand: Strand, few: boolean, most: number)
	local height = slot.Height
	local links: number = if few then math.ceil(given.Links / 2) else given.Links
	local share: number = given.Share or 1
	local long = strand.Length * share / links
	local taper = given.Taper
	local variant = if height > 90 then "Stud16" elseif height > 40 then "Stud8" elseif height > 15 then "Stud4" else "Stud"
	for link = 1, links do
		local size = if taper then taper[1] + (taper[2] - taper[1]) * (link - 1) / math.max(links - 1, 1) else 1
		for _, item in given.Items do
			if #slot.Pieces >= most then
				return
			end
			local piece = takePiece(strand)
			local part = piece.Part :: Part
			local extent: Vector3 = item.Size * height * size
			if item.Fill and item.Shape == "Wedge" then
				extent = Vector3.new(extent.X, extent.Y, item.Fill * long)
			elseif item.Fill then
				extent = Vector3.new(item.Fill * long, extent.Y, extent.Z)
			end
			part.Shape = SHAPES[item.Shape]
			part.Size = extent
			part.Color = if item.Colors then item.Colors[(link - 1) % #item.Colors + 1] else item.Color
			part.Material = if item.Neon then NEON else PLASTIC
			part.MaterialVariant = if item.Neon then "" else variant
			part.Transparency = 1
			local at: Vector3, turn: Vector3 = (item.At or Vector3.zero) * height * size, item.Turn or Vector3.zero
			piece.Offset = CFrame.new(at) * CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z))
			local step = ((item.Step or 0) + (if strand.Open then link - 0.5 else 1 - link)) / links * share
			piece.S = if strand.Open then math.clamp(step, 0, 1) else step
			piece.Spin, piece.Clear, piece.Drawn = (item.Spin or 0) * TAU, item.Clear or 0, 1
			piece.Big = math.max(extent.X, extent.Y, extent.Z) / 2
			piece.Index = link
			part.Parent = folder
			table.insert(slot.Pieces, piece)
		end
	end
end

local function give(entry: Entry, tight: number, detail: number)
	local model, root, mode = entry.Model, entry.Root, entry.Mode
	local slot = table.remove(spareSlots) or newSlot(root)
	table.insert(slots, slot)
	local tier = GameConfig.Tiers[GameConfig.TierOrder[entry.Rank] or "Mythic"]
	local look = Looks.get(model.Name, entry.Rank, tier.Color)
	slot.Model, slot.Root, slot.Mode, slot.Rank, slot.Look, slot.Hatch = model, root, mode, entry.Rank, look, entry.Hatch
	slot.Tight, slot.TightGoal, slot.Shown, slot.Drawn, slot.Age, slot.Leaving = tight, tight, 0, -1, 0, false
	slot.Guard = model:GetAttribute("Guard")
	measure(slot, model, root)
	local ahead = root.CFrame.LookVector * FLAT
	slot.Turn = if ahead.Magnitude > 0.01 then CFrame.lookAt(Vector3.zero, ahead) else CFrame.identity
	slot.Rate = 0
	if mode == "Shimmer" then
		dressMotes(slot, { Glow = tier.Color, Motes = { Texture = "Spark", Rate = Looks.Shimmer.Rate, Size = Looks.Shimmer.Size, Up = Looks.Shimmer.Up } }, detail)
	else
		local few = detail < 0.7
		local full = mode == "Full"
		for index, given in look.Strands do
			local places, length = EffectPath.new(given, slot.Wide, slot.Deep, slot.Height, slot.Middle)
			local wave = given.Wave
			slot.Strands[index] = {
				Places = places, Length = length, Open = given.Open == true, Ground = given.Kind == "Ground",
				Flow = given.Flow or 0, Phase = 0, Jump = given.Jump or 0, Hop = 0, Time = (index * 7.3) % 10,
				Wave = if wave then wave.Size * slot.Height else 0, Count = if wave then wave.Count * TAU else 0, Rate = if wave then wave.Rate else 0,
			}
		end
		if full then
			for index, given in look.Strands do
				dressStrand(slot, given, slot.Strands[index], few, 58)
			end
			dressMotes(slot, look, detail)
			if slot.Guard then
				slot.Rate = 0 -- they rise all around it, also in front of the face
			end
		elseif entry.Rank == LEGENDARY then
			dressStrand(slot, look.Strands[1], slot.Strands[1], true, 5)
		end
		if entry.Rank >= MYTHIC then
			if not entry.Hatch then
				dressHalo(slot, look) -- the hatch has its own light behind it
			end
			if full then
				dressGround(slot, look, true)
				if look.Veil and not few then
					dressVeil(slot, look, VEILS, look.Veil.Clear)
				end
			else
				dressGround(slot, look, false)
				-- Here it is all there is of the ribbon, so it is easier to see.
				dressVeil(slot, look, SIMPLE_VEILS, (if look.Veil then look.Veil.Clear else 0.5) * 0.6)
			end
		else
			dressGround(slot, look, false)
		end
	end
	slot.Holder.Parent, slot.Back.Parent = folder, folder
	if entry.Hatch and mode == "Full" and slot.Rate > 0 then
		slot.Holder.CFrame = CFrame.new(root.Position)
		slot.Motes:Emit(math.floor(Looks.Burst.Motes * detail))
	end
end

-- WHO IS NEAR -----------------------------------------------------------------------------
local entries: { Entry } = {} -- used again: the first `found` count
local found = 0

-- nil: no effect. Otherwise how far it counts as being away.
local function consider(model: Model, eye: Vector3, others: string): (number?, boolean, boolean)
	local rank: number = model:GetAttribute("Rank") or 0
	local root = model.PrimaryPart
	if rank < EPIC or not root or not model:IsDescendantOf(workspace) then
		return nil, false, false
	end
	local reveal = revealed[model]
	if model:GetAttribute("NoPop") and not reveal then
		return nil, false, false -- still hatching
	end
	local owner = model:GetAttribute("HeldBy") or model:GetAttribute("OwnerUserId")
	local mine = if reveal then reveal.Mine else owner == Players.LocalPlayer.UserId
	if not mine and others == "Off" then
		return nil, false, false
	end
	local away = (root.Position - eye).Magnitude
	local Range = Looks.Range
	if away > (if rank == EPIC then Range.Epic elseif rank == LEGENDARY then Range.Legendary else Range.Simple) then
		return nil, false, false
	end
	if reveal and mine then
		away = 0 -- the star of the show
	end
	return away, mine, reveal ~= nil
end

local function slotOf(model: Model, mode: string): Slot?
	for _, slot in slots do
		if slot.Model == model and slot.Mode == mode and not slot.Leaving then
			return slot
		end
	end
	return nil
end

-- How far a loop has to shrink so it ends where the one of its nearest neighbour begins.
local function tightnessOf(entry: Entry, slot: Slot?): number
	local own = if slot then math.max(slot.Wide, slot.Deep) else (entry.Model:GetAttribute("Height") or 10) * Looks.Reach.High
	local least = 1
	for index = 1, found do
		local other = entries[index]
		if other ~= entry and other.Rank >= LEGENDARY then
			local reach = (other.Model:GetAttribute("Height") or 10) * Looks.Reach.High
			local apart = ((other.Root.Position - entry.Root.Position) * FLAT).Magnitude
			least = math.min(least, apart / ((own + reach) * 1.12))
		end
	end
	return math.max(least, Looks.Tight.Least)
end

local function look(eye: Vector3)
	local detail = HatchCamera.detail()
	local others: string = Players.LocalPlayer:GetAttribute("OthersEffects") or "Full"
	found = 0
	for _, item in CollectionService:GetTagged("Pet") do
		if item:IsA("Model") then
			local away, mine, hatch = consider(item, eye, others)
			if away then
				local rank: number = item:GetAttribute("Rank")
				local mode = if rank == EPIC then "Shimmer" elseif not mine and others == "Low" then "Simple" else "Full"
				if mode == "Full" and slotOf(item, "Full") then
					away *= Looks.Keep
				end
				if mode == "Full" and away > Looks.Range.Full then
					mode = "Simple"
				end
				-- In its place, nearest first.
				found += 1
				local entry: Entry = entries[found] or {} :: any
				local spot = found
				while spot > 1 and entries[spot - 1].Away > away do
					entries[spot] = entries[spot - 1]
					spot -= 1
				end
				entries[spot] = entry
				entry.Model, entry.Root, entry.Rank, entry.Away, entry.Mode, entry.Hatch = item, item.PrimaryPart :: BasePart, rank, away, mode, hatch
			end
		end
	end
	local full, simple, shimmer = 0, 0, 0
	for index = 1, found do
		local entry = entries[index]
		if entry.Mode == "Full" then
			full += 1
			if full > Looks.Full then
				entry.Mode = "Simple"
			end
		end
		if entry.Mode == "Shimmer" then
			shimmer += 1
			entry.Mode = if shimmer <= Looks.MostShimmer then "Shimmer" else ""
		elseif entry.Mode == "Simple" then
			simple += 1
			entry.Mode = if simple <= Looks.Most then "Simple" else ""
		end
	end
	-- Who keeps what it has, who loses it, who gets something new.
	for _, slot in slots do
		local keep = false
		for index = 1, found do
			local entry = entries[index]
			if entry.Model == slot.Model and entry.Mode == slot.Mode and entry.Root == slot.Root then
				keep = true
				break
			end
		end
		if not keep then
			slot.Leaving = true
		end
	end
	for index = 1, found do
		local entry = entries[index]
		if entry.Mode ~= "" then
			local slot = slotOf(entry.Model, entry.Mode)
			local tight = if entry.Mode == "Shimmer" or entry.Hatch then 1 else tightnessOf(entry, slot)
			if slot then
				slot.TightGoal = tight
			else
				give(entry, tight, detail)
			end
		end
	end
end

-- EVERY FRAME -----------------------------------------------------------------------------
local function ramp(value: number, from: number, to: number): number
	return math.clamp((value - from) / (to - from), 0, 1)
end

-- How far everything is out of the creature, seconds after it stood revealed.
local function burstAt(age: number, calm: boolean): number
	local left = math.clamp(1 - age / Looks.Burst.Time, 0, 1)
	if calm then
		return 1 - left ^ 3 -- straight to its place
	end
	return 1 - 4 * left ^ 3 + 3 * left ^ 2
end

local function draw(slot: Slot, shown: number)
	slot.Drawn = shown
	for _, glow in slot.Glows do
		if glow.Used then
			glow.Beam.Enabled = shown > 0.03
			glow.Beam.Transparency = NumberSequence.new(1 - (1 - glow.Clear) * shown)
		end
	end
	slot.Motes.Enabled = slot.Rate > 0 and shown > 0.5 and not slot.Leaving
end

local count = 0 -- parts that move this frame
local function move(part: BasePart, place: CFrame)
	count += 1
	moving[count], goals[count] = part, place
end

local function step(slot: Slot, dt: number, eye: Vector3, calm: boolean)
	local root, height = slot.Root, slot.Height
	slot.Age += dt
	local ahead = root.CFrame.LookVector * FLAT
	if ahead.Magnitude > 0.01 then
		slot.Turn = slot.Turn:Lerp(CFrame.lookAt(Vector3.zero, ahead), 1 - math.exp(-dt * Looks.Turn))
	end
	local ground = root.Position - Vector3.yAxis * slot.Feet
	local base = slot.Turn + ground
	local reach = math.max(slot.Wide, slot.Deep) * slot.Tight
	local away = (ground + Vector3.yAxis * height * 0.45 - eye).Magnitude
	local Near = Looks.Near

	slot.Goal = if slot.Leaving then 0 elseif slot.Mode == "Shimmer" then 1 else ramp(away, reach * Near.Gone, reach * Near.Whole)
	local change = dt / Looks.FadeTime
	slot.Shown += math.clamp(slot.Goal - slot.Shown, -change, change)
	local shown = slot.Shown
	if math.abs(shown - slot.Drawn) > 0.06 or (shown ~= slot.Drawn and (shown == slot.Goal or shown <= 0)) then
		draw(slot, shown)
	end
	move(slot.Holder, base)
	if slot.Glows.Halo and slot.Glows.Halo.Used then
		local way = (ground - eye) * FLAT
		move(slot.Back, CFrame.new(ground + way / math.max(way.Magnitude, 1) * slot.Behind))
	end
	if #slot.Pieces == 0 then
		return
	end

	-- THE PARTS
	local far = away > Looks.Range.Calm
	slot.Motes.Rate = if far then 0 else slot.Rate
	local speed = if calm then Looks.Calm else 1
	local out, rush = 1, 1
	local reveal = if slot.Hatch and slot.Model then revealed[slot.Model] else nil
	if reveal then
		out = burstAt(slot.Age, calm)
		rush = if calm then 1 else 1 + Looks.Burst.Spin * math.clamp(1 - slot.Age / Looks.Burst.Time, 0, 1)
	end
	for _, strand in slot.Strands do
		strand.Time += dt * speed
		if strand.Jump > 0 and not calm then
			strand.Hop = math.floor(strand.Time / strand.Jump)
			strand.Phase = strand.Hop * strand.Jump * strand.Flow
		else
			strand.Hop = 0
			strand.Phase = (strand.Phase + dt * speed * rush * strand.Flow) % 1
		end
	end
	local tight = slot.Tight
	local middle = Vector3.new(0, height * 0.45, slot.Middle)
	local squeeze, flat = Vector3.new(tight * out, out, tight * out), Vector3.new(tight * out, 1, tight * out)
	local close = away < reach * 3 + 20 -- only then a part can be right in front of the camera
	local guard = slot.Guard
	local sight = if guard then root.CFrame:PointToWorldSpace(guard) - eye else Vector3.zero
	for _, piece in slot.Pieces do
		local strand = piece.Strand
		local s = piece.S
		if not strand.Open then
			s = (s + strand.Phase) % 1
		end
		local along = s * STEPS
		local index = math.min(math.floor(along), STEPS - 1)
		local place = strand.Places[index + 1]:Lerp(strand.Places[index + 2], along - index)
		local position = place.Position
		if strand.Wave > 0 then
			-- An arm is still at its foot and sways most at its tip.
			position += place.UpVector * (math.sin(s * strand.Count - strand.Time * strand.Rate) * strand.Wave * (if strand.Open then s else 1))
		end
		if strand.Hop > 0 and (piece.Index * 7 + strand.Hop * 5) % 9 == 0 then
			position += place.ZVector * height * 0.08 -- a link that is out of place
		end
		place = base * (place.Rotation + ((position - middle) * (if strand.Ground then flat else squeeze) + middle)) * piece.Offset
		if piece.Spin ~= 0 then
			place *= CFrame.Angles(0, strand.Time * piece.Spin, 0)
		end
		move(piece.Part, place)
		local visible = shown
		if close then
			local gap = (place.Position - eye).Magnitude - piece.Big
			visible *= ramp(gap, Near.PartGone, Near.PartWhole)
		end
		if guard then
			local from = place.Position - eye
			local s = from:Dot(sight) / math.max(sight:Dot(sight), 1)
			if s > 0 and s < 1 then
				local wide = 0.05 + 0.13 * s -- in heights; the view of the face is a cone
				visible *= ramp((from - sight * s).Magnitude / height, wide, wide + 0.04)
			end
		end
		local clear = 1 - (1 - piece.Clear) * visible
		if math.abs(clear - piece.Drawn) > 0.05 or (clear ~= piece.Drawn and (visible <= 0 or visible >= 1)) then
			piece.Drawn = clear
			piece.Part.Transparency = clear
		end
	end
end

-- PUBLIC ----------------------------------------------------------------------------------
-- A hatched creature stands revealed: its effect bursts out of it. mine: our own hatch.
-- It never errors and never yields.
function CreatureEffects.burst(model: Model, mine: boolean?)
	revealed[model] = { At = os.clock(), Mine = mine ~= false }
	lookNow = true
end

function CreatureEffects.start()
	folder.Parent = workspace
	local nextLook = 0
	Players.LocalPlayer:GetAttributeChangedSignal("OthersEffects"):Connect(function()
		lookNow = true
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye, calm = camera.CFrame.Position, HatchCamera.isCalm()
		nextLook -= dt
		if nextLook <= 0 or lookNow then
			nextLook, lookNow = Looks.LookEvery, false
			look(eye)
			for _, slot in slots do
				local gap = slot.TightGoal - slot.Tight
				if math.abs(gap) > 0.02 and slot.Mode ~= "Shimmer" then
					slot.Tight += math.clamp(gap, -Looks.Tight.Step, Looks.Tight.Step)
					if slot.Rank >= MYTHIC then
						dressGround(slot, slot.Look, slot.Mode == "Full")
						if slot.Glows.Veil1 and slot.Glows.Veil1.Used then
							dressVeil(slot, slot.Look, if slot.Mode == "Full" then VEILS else SIMPLE_VEILS, slot.Glows.Veil1.Clear)
						end
					end
				end
			end
		end
		count = 0
		for index = #slots, 1, -1 do
			local slot = slots[index]
			local model, root = slot.Model, slot.Root
			if not model or not root.Parent or not model:IsDescendantOf(workspace) or (slot.Leaving and slot.Shown <= 0) then
				release(slot)
			else
				-- Far away and simple ones move every second frame.
				local lazy = slot.Mode ~= "Full" or (root.Position - eye).Magnitude > Looks.Range.Calm
				slot.Odd = lazy and not slot.Odd
				if not slot.Odd then
					step(slot, if lazy then dt * 2 else dt, eye, calm)
				end
			end
		end
		for index = #moving, count + 1, -1 do
			moving[index], goals[index] = nil, nil
		end
		if count > 0 then
			workspace:BulkMoveTo(moving, goals, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return CreatureEffects
