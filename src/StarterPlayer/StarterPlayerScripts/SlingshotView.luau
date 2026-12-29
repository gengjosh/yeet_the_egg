--!strict
-- SlingshotView: how slingshots move, sound and glow on this client.
-- Client only and cosmetic. StationBuilder tags the models "Slingshot" and gives
-- them a Lane; SlingshotModels builds them and marks the parts that move.
-- See docs/AGENTS.md.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local SlingshotModels = require(Modules:WaitForChild("SlingshotModels"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local SlingshotView = {}

local Launch = GameConfig.Launch
local EGG, HINGE = SlingshotModels.Egg, SlingshotModels.Hinge
local PULL = Launch.PullBack
local FULL = PULL.Magnitude

local LEAN = 0.09 -- radians the forks give at full charge
local CUP_TILT = 0.28 -- the cup turns up toward the bands
local EASE_BACK = 16 -- how fast an unfired sling goes slack
local SETTLE_TIME = 0.9
local OVERSHOOT, SNAP_RATE, SNAP_FADE = 0.36, 25, 6 -- the cup, as a share of PullBack
local KICK, KICK_RATE, KICK_FADE = 0.13, 19, 5 -- the forks, in radians
local IDLE_RANGE = 160 -- floating bits rest when the camera is further away
local HEAR_RANGE = 220 -- other players' launches
local OTHERS = 0.4 -- effect quality for other players' eggs
local FADE_TIME = 1.6 -- a stopped trail is gone after this

-- PARTS ----------------------------------------------------------------------
type Solid = { Part: BasePart, Rest: CFrame }
type Band = { Part: BasePart, Tie: Vector3, End: Vector3, Size: Vector3 }
type Floater = { Part: BasePart, Pivot: CFrame, Rest: CFrame, Axis: Vector3, Rate: number, Bob: number, Seed: number }
type Rig = {
	Lane: number, Base: CFrame, Link: RBXScriptConnection?,
	Forks: { Solid }, Cups: { Solid }, Bands: { Band }, Floats: { Floater },
	Moved: boolean, -- not at rest, or has parts we haven't posed yet
}
local rigs: { [Instance]: Rig } = {}

-- One per lane. Pull is where the cup is: 1 is a full charge, 0 is rest, and
-- below 0 it has shot past.
type Lane = {
	Pull: number, Lean: number,
	Age: number?, Settle: number?, -- seconds since a launch, and since the cup let go of the egg
	Charge: number, Strength: number,
	Egg: BasePart?, -- the last egg that was dressed here
}
local lanes: { Lane } = {}
for index = 1, GameConfig.MaxPlayers do
	lanes[index] = { Pull = 0, Lean = 0, Charge = 0, Strength = 0 }
end

local function consider(rig: Rig, part: Instance)
	local role = part:GetAttribute("Role")
	if not role or not part:IsA("BasePart") then
		return
	end
	local pivot = part:GetAttribute("Pivot") :: Vector3
	local rest = part:GetAttribute("Rest") :: CFrame
	if role == "Fork" then
		table.insert(rig.Forks, { Part = part, Rest = rest })
	elseif role == "Cup" then
		table.insert(rig.Cups, { Part = part, Rest = rest })
	elseif role == "Band" then
		table.insert(rig.Bands, { Part = part, Tie = pivot, End = part:GetAttribute("End") :: Vector3, Size = part:GetAttribute("Size") :: Vector3 })
	elseif role == "Float" then
		local spin = part:GetAttribute("Spin") :: Vector3
		local rate = spin.Magnitude
		table.insert(rig.Floats, {
			Part = part, Pivot = CFrame.new(pivot), Rest = CFrame.new(-pivot) * rest,
			Axis = if rate > 0 then spin.Unit else Vector3.yAxis, Rate = rate,
			-- Parts of one floating thing share a pivot, so they stay together.
			Bob = part:GetAttribute("Bob") :: number, Seed = pivot.X * 3 + pivot.Y * 5 + pivot.Z * 7,
		})
	end
	rig.Moved = true
end

-- Models may arrive, be swapped or leave at any time, and their parts may come
-- after them. A rig keeps nothing about how its lane is moving, so a new model
-- simply carries on from wherever the old one was.
local function track(model: Instance)
	local lane = model:GetAttribute("Lane")
	if rigs[model] or type(lane) ~= "number" or not lanes[lane] then
		return
	end
	local rig: Rig = {
		Lane = lane, Base = CFrame.new(0, 1, GameConfig.getLaneZ(lane)), Link = nil,
		Forks = {}, Cups = {}, Bands = {}, Floats = {}, Moved = true,
	}
	rigs[model] = rig
	rig.Link = model.DescendantAdded:Connect(function(part)
		consider(rig, part)
	end)
	for _, part in model:GetDescendants() do
		consider(rig, part)
	end
end
CollectionService:GetInstanceAddedSignal("Slingshot"):Connect(track)
CollectionService:GetInstanceRemovedSignal("Slingshot"):Connect(function(model)
	local rig = rigs[model]
	if rig then
		if rig.Link then
			rig.Link:Disconnect()
		end
		rigs[model] = nil
	end
end)
for _, model in CollectionService:GetTagged("Slingshot") do
	track(model)
end

local function laneAt(z: number): number
	local lane = math.round((z - GameConfig.getLaneZ(1)) / GameConfig.Hub.PenSpacing) + 1
	return math.clamp(lane, 1, GameConfig.MaxPlayers)
end

local function camera(): Vector3
	return (workspace.CurrentCamera :: Camera).CFrame.Position
end

-- POSES ----------------------------------------------------------------------
-- Everything goes to the engine in one batch; the two lists are reused.
local movedParts: { BasePart }, movedTo: { CFrame } = {}, {}
local moved = 0
local function move(part: BasePart, cframe: CFrame)
	moved += 1
	movedParts[moved], movedTo[moved] = part, cframe
end

local function pose(rig: Rig, lane: Lane)
	local base, pull = rig.Base, lane.Pull
	local fork = CFrame.new(HINGE) * CFrame.Angles(0, 0, lane.Lean) * CFrame.new(-HINGE)
	local cup = CFrame.new(EGG + PULL * pull) * CFrame.Angles(0, 0, CUP_TILT * pull) * CFrame.new(-EGG)
	local forkWorld, cupWorld = base * fork, base * cup
	for _, item in rig.Forks do
		move(item.Part, forkWorld * item.Rest)
	end
	for _, item in rig.Cups do
		move(item.Part, cupWorld * item.Rest)
	end
	for _, band in rig.Bands do
		local from, to = forkWorld * band.Tie, cupWorld * band.End
		local length = (to - from).Magnitude
		-- Rubber keeps its volume: the longer, the thinner.
		local thin = math.clamp(math.sqrt(band.Size.Z / math.max(length, 0.1)), 0.5, 1.15)
		band.Part.Size = Vector3.new(band.Size.X * thin, band.Size.Y * thin, length)
		move(band.Part, CFrame.lookAt((from + to) / 2, to))
	end
end

local function idle(rig: Rig, lane: Lane, time: number)
	local lean = rig.Base * CFrame.new(HINGE) * CFrame.Angles(0, 0, lane.Lean) * CFrame.new(-HINGE)
	for _, item in rig.Floats do
		local turn = item.Pivot + Vector3.new(0, math.sin(time * 2.1 + item.Seed) * item.Bob, 0)
		if item.Rate > 0 then
			turn *= CFrame.fromAxisAngle(item.Axis, time * item.Rate)
		end
		move(item.Part, lean * turn * item.Rest)
	end
end

-- How far back a held egg sits in this lane's sling, or nil once it is elsewhere.
local function eggPull(lane: number): number?
	local egg = lanes[lane].Egg
	if not egg or not egg.Parent then
		return nil
	end
	local offset = egg.Position - Launch.LoadedAt - Vector3.new(0, 0, GameConfig.getLaneZ(lane))
	local pull = offset:Dot(PULL) / (FULL * FULL)
	if pull < 0 or pull > 1.1 or (offset - PULL * pull).Magnitude > 1 then
		return nil
	end
	return math.min(pull, 1)
end

-- STRETCH AND LAUNCH -----------------------------------------------------------
local stretchLane, stretch = 1, 0 -- our own player's pull

-- Holds the bands stretched behind the egg. Call every frame; 0 lets go.
function SlingshotView.stretch(z: number, amount: number)
	stretchLane, stretch = laneAt(z), math.clamp(amount, 0, 1)
end

-- Launch sounds: { seconds after release, Audio name, pitch, volume }. The bands
-- are held for ReleaseHold (0.09 s) and slap home by about 0.2 s.
local SOUNDS: { [string]: { { any } } } = {
	-- A creak of wood, then a dull thunk.
	Wooden = { { 0, "Tick", 0.35, 0.9 }, { 0.06, "Tick", 0.45, 0.7 }, { 0.1, "Whoosh", 0.95, 0.6 }, { 0.2, "Land", 0.75, 0.8 } },
	-- The same, tighter, with a rattle of straps.
	Reinforced = { { 0, "Tick", 0.5, 0.9 }, { 0.09, "Whoosh", 0.85, 0.7 }, { 0.19, "Land", 0.6, 0.9 }, { 0.22, "Tick", 1.7, 0.6 }, { 0.28, "Tick", 1.4, 0.4 } },
	-- A hammer on an anvil.
	Iron = { { 0, "Tick", 0.3, 0.8 }, { 0.09, "Whoosh", 0.7, 0.8 }, { 0.18, "Boom", 2.3, 0.45 }, { 0.18, "Tick", 2.4, 1 }, { 0.26, "Tick", 2.2, 0.6 }, { 0.36, "Tick", 2.1, 0.3 } },
	-- A thump under a run of coins.
	Gold = { { 0.09, "Whoosh", 1.05, 0.8 }, { 0.17, "Boom", 1.7, 0.45 }, { 0.17, "Tick", 1.8, 0.9 }, { 0.23, "Tick", 2.25, 0.9 }, { 0.29, "Tick", 2.7, 0.9 }, { 0.37, "Tick", 3.6, 0.7 } },
	-- Glass: high, quick and ringing.
	Crystal = { { 0, "Tick", 2.2, 0.5 }, { 0.09, "Whoosh", 1.5, 0.8 }, { 0.16, "Boom", 2.6, 0.5 }, { 0.16, "Tick", 3.2, 1 }, { 0.2, "Tick", 4, 0.8 }, { 0.27, "Tick", 3.6, 0.6 }, { 0.36, "Tick", 4.4, 0.4 } },
	-- A roar and a hiss.
	Inferno = { { 0, "Splat", 0.45, 0.6 }, { 0.08, "Whoosh", 0.5, 1 }, { 0.15, "Boom", 1.5, 0.5 }, { 0.24, "Splat", 1.9, 0.5 } },
	-- A sharp snap and one soft thump. The dice come right after it.
	Storm = { { 0, "Tick", 5, 0.5 }, { 0.05, "Tick", 6, 0.5 }, { 0.1, "Boom", 2.6, 0.5 }, { 0.13, "Whoosh", 1.7, 0.8 } },
	-- Space holds its breath, then a soft thump and falling stars.
	Cosmic = { { 0, "Whoosh", 0.35, 0.8 }, { 0.14, "Boom", 1.6, 0.5 }, { 0.16, "Whoosh", 1.2, 0.8 }, { 0.32, "Tick", 4.5, 0.7 }, { 0.4, "Tick", 3.8, 0.6 }, { 0.48, "Tick", 3.2, 0.5 }, { 0.58, "Tick", 2.6, 0.4 } },
	-- Stone grinds, the mountain gives one deep thump, and rubble patters down.
	Magma = { { 0, "Splat", 0.35, 0.7 }, { 0.04, "Tick", 0.3, 0.8 }, { 0.09, "Whoosh", 0.45, 1 }, { 0.15, "Boom", 1.2, 0.55 }, { 0.3, "Land", 0.6, 0.6 }, { 0.42, "Tick", 0.7, 0.5 }, { 0.52, "Tick", 0.55, 0.4 } },
}

-- A launch leaves this lane. Snaps the bands and plays the slingshot's sound.
function SlingshotView.launch(z: number, id: string, power: number, mine: boolean, charge: number)
	local index = laneAt(z)
	local lane = lanes[index]
	charge = math.clamp(charge, 0, 1)
	-- power arrives halved for other players; their snap should look like ours.
	local force = math.clamp(if mine then power else power * 2, 0.6, 1.55)
	lane.Age, lane.Settle = 0, nil
	lane.Charge, lane.Pull = charge, charge
	-- Even a tap of the button gives a small twang.
	lane.Strength = (0.3 + 0.7 * charge) * force * (if VFX.calm() then 0.25 else 1)

	local volume = 0.65 + 0.35 * charge
	if not mine then
		local distance = (camera() - Vector3.new(0, 5, GameConfig.getLaneZ(index))).Magnitude
		volume *= 0.35 * math.clamp(1 - distance / HEAR_RANGE, 0, 1)
	end
	if volume < 0.03 then
		return
	end
	local pitch = 1.08 - 0.08 * force -- stronger throws sound a touch deeper
	for _, note in SOUNDS[id] or SOUNDS.Wooden do
		task.delay(note[1], Audio.play, note[2], note[3] * pitch, note[4] * volume)
	end
end

-- TRAILS -----------------------------------------------------------------------
local rgb = Color3.fromRGB
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SQUARE = "rbxasset://textures/particles/SquareParticle.png"

-- Emit: what falls off the egg. Rates of one slingshot add up to 60 at most.
--   Pull is gravity, Long stretches a particle along its path, Glow is LightEmission.
-- Ribbon: thin streamers on both sides of the egg, clear of the bought trail,
--   which runs through its middle.
type Emit = { Texture: string, Colors: { Color3 }, Rate: number, Size: number, Life: number, Speed: number, Pull: number, Glow: number, Long: number?, Grow: boolean? }
type Look = { Emit: { Emit }, Ribbon: { Colors: { Color3 }, Width: number, Life: number }?, Arcs: Color3? }
local LOOKS: { [string]: Look } = {
	Wooden = { -- a few splinters
		Emit = {
			{ Texture = SQUARE, Colors = { rgb(226, 166, 100), rgb(150, 94, 52) }, Rate = 14, Size = 0.4, Life = 0.7, Speed = 9, Pull = -26, Glow = 0, Long = 1.6 },
		},
	},
	Reinforced = { -- splinters and the odd spark off the straps
		Emit = {
			{ Texture = SQUARE, Colors = { rgb(214, 124, 66), rgb(122, 62, 38) }, Rate = 14, Size = 0.45, Life = 0.7, Speed = 10, Pull = -26, Glow = 0, Long = 1.6 },
			{ Texture = SPARK, Colors = { rgb(255, 226, 140), rgb(255, 146, 44) }, Rate = 12, Size = 0.9, Life = 0.45, Speed = 16, Pull = -30, Glow = 0.9 },
		},
	},
	Iron = { -- grinder sparks
		Emit = {
			{ Texture = SPARK, Colors = { rgb(255, 250, 220), rgb(255, 150, 50) }, Rate = 32, Size = 1.1, Life = 0.5, Speed = 26, Pull = -44, Glow = 1, Long = 1.8 },
		},
		Ribbon = { Colors = { rgb(214, 226, 246), rgb(120, 136, 172) }, Width = 0.3, Life = 0.2 },
	},
	Gold = { -- glitter that hangs in the air
		Emit = {
			{ Texture = SPARK, Colors = { rgb(255, 246, 180), rgb(255, 196, 36) }, Rate = 34, Size = 1.3, Life = 0.9, Speed = 7, Pull = -5, Glow = 1 },
			{ Texture = SQUARE, Colors = { rgb(255, 222, 92), rgb(222, 146, 24) }, Rate = 10, Size = 0.45, Life = 0.8, Speed = 11, Pull = -22, Glow = 0.4 },
		},
		Ribbon = { Colors = { rgb(255, 232, 120), rgb(255, 184, 28) }, Width = 0.4, Life = 0.28 },
	},
	Crystal = { -- shards and cold light
		Emit = {
			{ Texture = SQUARE, Colors = { rgb(226, 252, 255), rgb(48, 186, 244) }, Rate = 24, Size = 0.75, Life = 0.8, Speed = 14, Pull = -18, Glow = 0.6, Long = 1.2 },
			{ Texture = SPARK, Colors = { rgb(255, 190, 240), rgb(140, 242, 255) }, Rate = 24, Size = 1.4, Life = 0.7, Speed = 8, Pull = 0, Glow = 1 },
		},
		Ribbon = { Colors = { rgb(150, 244, 255), rgb(255, 150, 232) }, Width = 0.5, Life = 0.32 },
	},
	Inferno = { -- a comet: fire, embers and soot
		Emit = {
			{ Texture = FIRE, Colors = { rgb(255, 206, 70), rgb(226, 40, 18) }, Rate = 34, Size = 2.8, Life = 0.55, Speed = 6, Pull = 10, Glow = 0.8 },
			{ Texture = SPARK, Colors = { rgb(255, 226, 90), rgb(255, 90, 20) }, Rate = 16, Size = 0.9, Life = 0.9, Speed = 16, Pull = 12, Glow = 1 },
			{ Texture = SMOKE, Colors = { rgb(92, 66, 66), rgb(40, 32, 38) }, Rate = 8, Size = 2, Life = 0.9, Speed = 4, Pull = 6, Glow = 0, Grow = true },
		},
		Ribbon = { Colors = { rgb(255, 190, 50), rgb(230, 40, 20) }, Width = 0.7, Life = 0.36 },
	},
	Storm = { -- arcs jumping around the egg, sparks and torn cloud
		Emit = {
			{ Texture = SPARK, Colors = { rgb(235, 246, 255), rgb(96, 130, 255) }, Rate = 30, Size = 1.3, Life = 0.4, Speed = 30, Pull = 0, Glow = 1, Long = 2 },
			{ Texture = SMOKE, Colors = { rgb(140, 150, 206), rgb(62, 66, 120) }, Rate = 12, Size = 1.9, Life = 0.8, Speed = 4, Pull = 0, Glow = 0.1, Grow = true },
		},
		Ribbon = { Colors = { rgb(255, 240, 130), rgb(74, 108, 255) }, Width = 0.6, Life = 0.36 },
		Arcs = rgb(170, 214, 255),
	},
	Cosmic = { -- a nebula full of stars
		Emit = {
			{ Texture = SPARK, Colors = { rgb(255, 250, 214), rgb(255, 214, 72) }, Rate = 20, Size = 2, Life = 1.1, Speed = 6, Pull = 0, Glow = 1 },
			{ Texture = SPARK, Colors = { rgb(255, 130, 226), rgb(92, 240, 255) }, Rate = 24, Size = 1.2, Life = 0.9, Speed = 14, Pull = 0, Glow = 1 },
			{ Texture = SMOKE, Colors = { rgb(196, 70, 255), rgb(60, 26, 130) }, Rate = 16, Size = 2.4, Life = 0.9, Speed = 3, Pull = 0, Glow = 0.5, Grow = true },
		},
		Ribbon = { Colors = { rgb(255, 92, 214), rgb(92, 240, 255) }, Width = 0.9, Life = 0.45 },
	},
	Magma = { -- a volcanic bomb: chunks of rock, spatter falling away from them, thick ash
		Emit = {
			{ Texture = SQUARE, Colors = { rgb(255, 122, 24), rgb(44, 34, 46) }, Rate = 18, Size = 1.1, Life = 1, Speed = 15, Pull = -32, Glow = 0.2 },
			{ Texture = SPARK, Colors = { rgb(255, 232, 120), rgb(255, 70, 40) }, Rate = 28, Size = 1.7, Life = 0.8, Speed = 20, Pull = -24, Glow = 1, Long = 1.6 },
			{ Texture = SMOKE, Colors = { rgb(255, 96, 40), rgb(50, 40, 52) }, Rate = 14, Size = 2.6, Life = 1, Speed = 4, Pull = 5, Glow = 0.25, Grow = true },
		},
		Ribbon = { Colors = { rgb(255, 222, 84), rgb(255, 70, 40) }, Width = 1, Life = 0.48 },
	},
}

local function emitter(style: Emit, quality: number, parent: Instance): ParticleEmitter
	local item = Instance.new("ParticleEmitter")
	item.Texture = style.Texture
	item.Color = ColorSequence.new(style.Colors[1], style.Colors[2])
	item.LightEmission = style.Glow
	item.Size = if style.Grow then NumberSequence.new(style.Size, style.Size * 2) else NumberSequence.new(style.Size, 0)
	item.Transparency = if style.Grow then NumberSequence.new(0.55, 1) else NumberSequence.new(0, 0.15)
	item.Lifetime = NumberRange.new(style.Life * 0.6, style.Life)
	item.Speed = NumberRange.new(style.Speed * 0.3, style.Speed)
	item.SpreadAngle = Vector2.new(180, 180)
	item.Acceleration = Vector3.new(0, style.Pull, 0)
	if style.Long then
		item.Orientation = Enum.ParticleOrientation.VelocityParallel
		item.Squash = NumberSequence.new(style.Long)
	else
		item.Rotation = NumberRange.new(0, 360)
		item.RotSpeed = NumberRange.new(-200, 200)
	end
	item.Rate = style.Rate * quality
	item.Parent = parent
	return item
end

local function point(parent: Instance, position: Vector3): Attachment
	local item = Instance.new("Attachment")
	item.Position = position
	item.Parent = parent
	return item
end

-- LIGHTNING ARCS: two bent lines around the egg that jump to a new shape many
-- times a second. The same few beams are reused, so an arc costs no new parts.
local ARCS, ARC_JOINTS = 2, 4
local ARC_STEP = 0.05
type Storm = { Egg: BasePart, Points: { Attachment }, Next: number }
local storms: { Storm } = {}

local function jump(storm: Storm)
	for arc = 0, ARCS - 1 do
		local angle = math.random() * math.pi * 2
		for joint = 1, ARC_JOINTS do
			angle += 0.5 + math.random() * 0.6
			local out = 2.4 + math.random() * 1.6
			-- In world space: the arcs trail behind although the egg itself spins.
			local spot = Vector3.new(1.5 - joint * (1.4 + math.random()), math.cos(angle) * out, math.sin(angle) * out)
			storm.Points[arc * ARC_JOINTS + joint].Position = storm.Egg.CFrame:VectorToObjectSpace(spot)
		end
	end
end

-- Dresses a flying egg in the slingshot's own trail. Call stop() at the landing.
function SlingshotView.decorate(egg: BasePart, id: string): { stop: () -> () }
	local index = laneAt(egg.Position.Z)
	lanes[index].Egg = egg
	local quality = if Players.LocalPlayer:GetAttribute("Pen") == index then 1 else OTHERS
	local look = LOOKS[id] or LOOKS.Wooden
	local fading: { any } = {} -- switched off at the landing, then removed
	local extra: { Instance } = {} -- just removed
	local storm: Storm? = nil

	for _, style in look.Emit do
		table.insert(fading, emitter(style, quality, egg))
	end
	local ribbon = look.Ribbon
	if ribbon then
		for side = -1, 1, 2 do
			-- On the axis the egg spins around, so the streamers run straight.
			local z = side * (1.8 + ribbon.Width / 2)
			local top, bottom = point(egg, Vector3.new(0, ribbon.Width / 2, z)), point(egg, Vector3.new(0, -ribbon.Width / 2, z))
			local streamer = Instance.new("Trail")
			streamer.Attachment0, streamer.Attachment1 = top, bottom
			streamer.Color = ColorSequence.new(ribbon.Colors[1], ribbon.Colors[2])
			streamer.LightEmission = 0.6
			streamer.FaceCamera = true
			streamer.Transparency = NumberSequence.new(0.1, 1)
			streamer.WidthScale = NumberSequence.new(1, 0)
			streamer.Lifetime = ribbon.Life
			streamer.Parent = egg
			table.insert(fading, streamer)
			table.insert(extra, top)
			table.insert(extra, bottom)
		end
	end
	if look.Arcs and quality == 1 then
		local new: Storm = { Egg = egg, Points = {}, Next = 0 }
		for _ = 1, ARCS * ARC_JOINTS do
			local spot = point(egg, Vector3.zero)
			table.insert(new.Points, spot)
			table.insert(extra, spot)
		end
		for arc = 0, ARCS - 1 do
			for joint = 1, ARC_JOINTS - 1 do
				local beam = Instance.new("Beam")
				local first = arc * ARC_JOINTS + joint
				beam.Attachment0, beam.Attachment1 = new.Points[first], new.Points[first + 1]
				beam.Color = ColorSequence.new(look.Arcs)
				beam.LightEmission, beam.LightInfluence, beam.Brightness = 1, 0, 3
				beam.FaceCamera = true
				beam.Segments = 1
				-- Thick at the egg, thin at the tail.
				beam.Width0, beam.Width1 = 0.5 - joint * 0.1, 0.4 - joint * 0.1
				beam.Parent = egg
				table.insert(fading, beam)
			end
		end
		jump(new)
		table.insert(storms, new)
		storm = new
	end

	local stopped = false
	local function stop()
		if stopped then
			return
		end
		stopped = true
		if lanes[index].Egg == egg then
			lanes[index].Egg = nil
		end
		local at = if storm then table.find(storms, storm) else nil
		if at then
			table.remove(storms, at)
		end
		for _, item in fading do
			item.Enabled = false
			Debris:AddItem(item, FADE_TIME)
		end
		for _, item in extra do
			Debris:AddItem(item, FADE_TIME)
		end
	end
	-- Everything hangs on the egg, so it goes when the egg does.
	egg.Destroying:Once(stop)
	return { stop = stop }
end

-- EVERY FRAME ------------------------------------------------------------------
local function stepLane(index: number, lane: Lane, dt: number)
	local before = lane.Age
	if not before then
		-- Our own pull, or an egg somebody is still holding back for the show.
		local target = if index == stretchLane then stretch else 0
		target = math.max(target, eggPull(index) or 0)
		if target >= lane.Pull then
			lane.Pull = target -- glued to the egg
		else
			lane.Pull += (target - lane.Pull) * (1 - math.exp(-dt * EASE_BACK))
			if lane.Pull - target < 0.002 then
				lane.Pull = target
			end
		end
		lane.Lean = LEAN * lane.Pull
		return
	end

	local age = before + dt
	lane.Age = age
	if not lane.Settle then
		local s = math.clamp((age - Launch.ReleaseHold) / Launch.ReleaseTime, 0, 1)
		local pull = lane.Charge * (1 - s * s)
		if s > 0 and lane.Egg then
			-- Strong throws leave sooner than that: never lag behind the egg.
			pull = math.min(pull, eggPull(index) or 0)
		end
		lane.Pull = pull
		lane.Lean = LEAN * pull
		if s >= 1 or (s > 0 and pull <= 0) then
			lane.Settle = 0
		end
		return
	end
	local settle = (lane.Settle :: number) + dt
	lane.Settle = settle
	-- Past rest, back, and out: both start at 0 so nothing jumps.
	lane.Pull = -OVERSHOOT * lane.Strength * math.sin(settle * SNAP_RATE) * math.exp(-settle * SNAP_FADE)
	lane.Lean = -KICK * lane.Strength * math.sin(settle * KICK_RATE) * math.exp(-settle * KICK_FADE)
	if settle >= SETTLE_TIME then
		lane.Age, lane.Settle = nil, nil
		lane.Pull, lane.Lean = 0, 0
	end
end

function SlingshotView.step(dt: number)
	for index, lane in lanes do
		stepLane(index, lane, dt)
	end

	local now, eye = os.clock(), camera()
	moved = 0
	for _, rig in rigs do
		local lane = lanes[rig.Lane]
		local moving = lane.Age ~= nil or lane.Pull ~= 0
		if moving or rig.Moved then
			pose(rig, lane) -- once more after it stops, to end exactly at rest
		end
		if #rig.Floats > 0 and (moving or rig.Moved or (rig.Base.Position - eye).Magnitude < IDLE_RANGE) then
			idle(rig, lane, now)
		end
		rig.Moved = moving
	end
	if moved > 0 then
		for index = #movedParts, moved + 1, -1 do
			movedParts[index], movedTo[index] = nil, nil
		end
		workspace:BulkMoveTo(movedParts, movedTo, Enum.BulkMoveMode.FireCFrameChanged)
	end

	for _, storm in storms do
		if now >= storm.Next then
			storm.Next = now + ARC_STEP
			jump(storm)
		end
	end
end

return SlingshotView
