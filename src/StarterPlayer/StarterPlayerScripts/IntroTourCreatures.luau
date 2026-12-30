--!strict
-- IntroTourCreatures: the real creatures of each biome beside the egg's way in the intro. Some
-- turn after it, some run from it, and in the Savanna they race it. Local: they belong to nobody.
-- Every model is made once while loading and used by all biomes it lives in; only those of the
-- biome that is on are in the world.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local BiomeConfig = require(Modules:WaitForChild("BiomeConfig"))
local Config = require(Modules:WaitForChild("IntroConfig"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))
local Animator = require(script.Parent:WaitForChild("Animator"))
local Kit = require(script.Parent:WaitForChild("IntroEggKit"))
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local getPath = require(script.Parent:WaitForChild("IntroTourPath"))

local IntroTourCreatures = {}

local v = Vector3.new
local AWAY = CFrame.new(0, -400, 0)
local CLEAR = 13 -- studs that always stay free around the egg and between it and the camera
local EARLY = 0.35 -- seconds before a biome that its creatures are there
local RUN = { Speed = 34, Fly = 60, Beat = 3.4, Early = 0.7 } -- studs a second; steps a second; seconds before the egg
local HERD = 0.55 -- the herd's share of the egg's speed
local CLOUDS, CLOUD_WIDE, CLOUD, CLOUD_SIDE = 4, 11, Color3.fromRGB(255, 246, 252), Color3.fromRGB(255, 214, 236)
local BUILD_MS = 6 -- milliseconds of building in one frame

-- Rarity and height in studs. Bigger than in a pen, so they show at this speed.
local WHO: { [string]: { Tier: string, High: number, Big: boolean? } } = {
	["Yolk Chick"] = { Tier = "Common", High = 7 }, ["Egg Bunny"] = { Tier = "Common", High = 8 }, ["Puddle Pup"] = { Tier = "Common", High = 8 },
	["Scramble Cat"] = { Tier = "Uncommon", High = 9 }, ["Clover Fox"] = { Tier = "Uncommon", High = 9 }, ["Moss Frog"] = { Tier = "Uncommon", High = 8 },
	["Neon Panda"] = { Tier = "Rare", High = 13 }, ["Circuit Owl"] = { Tier = "Rare", High = 11 }, ["Turbo Turtle"] = { Tier = "Rare", High = 10 },
	["Laser Lynx"] = { Tier = "Epic", High = 16 }, ["Sunblade Lion"] = { Tier = "Legendary", High = 24, Big = true }, ["Inferno Ram"] = { Tier = "Legendary", High = 24, Big = true },
	["Prism Peacock"] = { Tier = "Legendary", High = 24, Big = true }, ["Magma Dragon"] = { Tier = "Legendary", High = 34, Big = true },
	["Ember Gecko"] = { Tier = "Rare", High = 9 }, ["Basalt Crab"] = { Tier = "Rare", High = 9 }, ["Ash Vulture"] = { Tier = "Epic", High = 20 },
	["Coral Seahorse"] = { Tier = "Rare", High = 11 }, ["Bubble Puffer"] = { Tier = "Rare", High = 10 }, ["Lantern Angler"] = { Tier = "Epic", High = 18 },
	["Reef Manta"] = { Tier = "Epic", High = 14 }, ["Abyss Shark"] = { Tier = "Legendary", High = 26, Big = true },
	["Cloud Lamb"] = { Tier = "Rare", High = 11 }, ["Breeze Finch"] = { Tier = "Rare", High = 9 }, ["Gale Pegasus"] = { Tier = "Epic", High = 20 }, ["Solar Roc"] = { Tier = "Legendary", High = 34, Big = true },
}
-- Who is where. At: the second whose place on the egg's way Off is counted from. Without Air they
-- stand on the ground there. Does: Watch, Run, Herd (races the egg) or Thrown (up and down again).
type Spot = { Name: string, At: number, Off: Vector3, Does: string, Air: boolean?, Cloud: boolean? }
local function ground(name: string, at: number, x: number, z: number, does: string): Spot
	return { Name = name, At = at, Off = v(x, 0, z), Does = does }
end
local function air(name: string, at: number, x: number, y: number, z: number, does: string): Spot
	return { Name = name, At = at, Off = v(x, y, z), Does = does, Air = true }
end
-- In the air, on a little cloud of its own.
local function onCloud(name: string, at: number, x: number, y: number, z: number, does: string): Spot
	local spot = air(name, at, x, y, z, does)
	spot.Cloud = true
	return spot
end
local SPOTS: { { Spot } } = {
	{ -- Meadow: ahead of it on the grass
		ground("Egg Bunny", 10.1, 26, -22, "Run"), ground("Yolk Chick", 10.1, 14, 20, "Watch"), ground("Scramble Cat", 10.1, 34, 27, "Run"), ground("Neon Panda", 10.1, 46, -32, "Watch"),
	},
	{ -- Forest: on the lane below, then on the river's far bank
		ground("Puddle Pup", 11.2, 60, -28, "Run"), ground("Clover Fox", 11.2, 82, -50, "Run"), ground("Moss Frog", 11.2, 100, -16, "Watch"), ground("Circuit Owl", 11.85, -4, -27, "Watch"), ground("Inferno Ram", 11.85, 40, -44, "Watch"),
	},
	{ -- Savanna: the herd, on the terrace beside it
		ground("Egg Bunny", 13.3, 20, 28, "Herd"), ground("Puddle Pup", 13.3, 4, 32, "Herd"), ground("Scramble Cat", 13.3, -14, 27, "Herd"), ground("Turbo Turtle", 13.3, -30, 31, "Herd"), ground("Laser Lynx", 13.3, 38, 36, "Herd"), ground("Sunblade Lion", 13.3, -10, 52, "Herd"),
	},
	{ -- Snow: on both sides of the snowbank
		ground("Egg Bunny", 14.55, -12, 27, "Run"), ground("Clover Fox", 14.55, -34, -30, "Watch"), ground("Neon Panda", 14.55, -46, 32, "Watch"), ground("Inferno Ram", 14.55, -84, -42, "Watch"),
	},
	{ -- Rainbow: on clouds along the roller coaster, which is high above the park
		onCloud("Yolk Chick", 15.6, 34, -14, -36, "Run"), onCloud("Moss Frog", 15.6, 58, -20, 34, "Watch"), onCloud("Turbo Turtle", 15.8, 30, -22, 36, "Watch"), onCloud("Prism Peacock", 15.8, 64, -24, -44, "Watch"),
	},
	{ -- Cosmic: afloat in front of the planet
		air("Circuit Owl", 17.1, 14, 10, -30, "Watch"), air("Scramble Cat", 17.1, 34, -8, -30, "Watch"), air("Turbo Turtle", 17.1, -20, -10, -36, "Watch"), air("Magma Dragon", 17.1, 70, 8, -80, "Run"),
	},
	{ -- Volcano: around the fire, and two that it threw into the air
		air("Ash Vulture", 18.3, 58, 4, 36, "Run"), air("Ember Gecko", 18.3, 58, -4, -30, "Thrown"), air("Basalt Crab", 18.3, 44, -12, 24, "Thrown"),
	},
	{ -- Sunken Kingdom: seen from below
		air("Coral Seahorse", 19.5, 18, 6, 26, "Watch"), air("Bubble Puffer", 19.5, 38, -8, 20, "Run"), air("Lantern Angler", 19.5, 52, 22, 46, "Watch"), air("Reef Manta", 19.5, 60, 30, 8, "Run"), air("Abyss Shark", 19.5, 104, 2, 40, "Run"),
	},
	{ -- Sky Temple: flying beside it, and up at the sun
		onCloud("Cloud Lamb", 20.5, 110, 0, 28, "Watch"), air("Solar Roc", 20.95, 74, 6, -58, "Watch"), air("Breeze Finch", 20.95, 24, 14, -20, "Run"), air("Gale Pegasus", 20.95, 40, -4, 34, "Run"),
	},
}
-- Where the hills begin, if nothing solid is found there.
local WALL, LEDGE = BiomeConfig.LaneHalfWidth, BiomeConfig.WallHeight

type Actor = { Model: Model, Root: BasePart, Feet: number, High: number, Rest: { [Weld]: CFrame } }
local actors: { [string]: Actor } = {}
local folder: Folder? = nil
local on = 0 -- the biome whose creatures are in the world
local cast: { any } = {}
local clouds: { BasePart } = {} -- for those that stand on one
local calm = false
local OURS: Animator.Walk = { Gait = "Hover", Frame = -1, Phase = 0, Go = 0, Step = 0, Stride = 1, Stance = 0.5, Turn = 0, Still = true }

function IntroTourCreatures.build(stage: Instance)
	IntroTourCreatures.stop()
	calm = VFX.calm()
	local mine = Instance.new("Folder")
	mine.Name = "IntroTour"
	mine.Parent = stage
	folder = mine
	for index = 1, CLOUDS do
		local cloud = Kit.group()
		for puff = -1, 1 do
			Kit.add(cloud, v(if puff == 0 then 0.9 else 0.6, if puff == 0 then 0.4 else 0.3, 0.8) * CLOUD_WIDE, if puff == 0 then CLOUD else CLOUD_SIDE, CFrame.new(puff * CLOUD_WIDE * 0.42, puff * 0.4, index % 2 * puff) * CFrame.Angles(0, puff * 0.4, 0))
		end
		clouds[index] = cloud.Root
	end
	local weak = HatchCamera.detail() < 0.7
	local names = {}
	for name, who in WHO do
		if not (weak and who.Big) then
			table.insert(names, name)
		end
	end
	local models = {}
	local since = os.clock()
	for _, name in names do
		local who = WHO[name]
		local model = PetFactory.createPet({ Name = name, Tier = who.Tier, Size = "Normal", Mutation = "Normal", OneIn = 1, Uid = "Tour" .. name })
		local scale = who.High / (model:GetAttribute("Height") :: number)
		model:ScaleTo(model:GetScale() * scale)
		model:SetAttribute("Scale", (model:GetAttribute("Scale") :: number) * scale)
		model:SetAttribute("Feet", (model:GetAttribute("Feet") :: number) * scale)
		model:SetAttribute("Height", who.High)
		model:SetAttribute("Rank", 0) -- no ribbons around these
		model:SetAttribute("NoPop", true)
		model.ModelStreamingMode = Enum.ModelStreamingMode.Default
		local rest: { [Weld]: CFrame } = {}
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") then
				item.CastShadow = false
			elseif item:IsA("ParticleEmitter") or item:IsA("Light") then
				item:Destroy()
			elseif item:IsA("Weld") then
				rest[item] = item.C0
			end
		end
		model:PivotTo(AWAY)
		actors[name] = { Model = model, Root = model.PrimaryPart :: BasePart, Feet = model:GetAttribute("Feet"), High = who.High, Rest = rest }
		table.insert(models, model)
		if (os.clock() - since) * 1000 > BUILD_MS then
			task.wait()
			since = os.clock()
			if folder ~= mine then
				return -- stopped meanwhile
			end
		end
	end
	-- Their textures can still come in while the player looks at the logo.
	task.spawn(pcall, ContentProvider.PreloadAsync, ContentProvider, models)
end

-- How high the ground is there.
local function getFloor(at: Vector3): number
	local floor = GameConfig.getGroundY(at.X)
	if math.abs(at.Z) < WALL then
		return floor
	end
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local hit = workspace:Raycast(v(at.X, 90, at.Z), v(0, -110, 0), params)
	return if hit then hit.Position.Y else floor + LEDGE
end

local function leave()
	for _, member in cast do
		member.Actor.Model.Parent = nil
		-- Animator takes the pose it finds next time for the resting one.
		for weld, at in member.Actor.Rest do
			weld.C0 = at
		end
	end
	table.clear(cast)
	for _, cloud in clouds do
		Kit.hide(cloud)
	end
end
local function enter(index: number)
	leave()
	for _, spot in SPOTS[index] or {} do
		local actor = actors[spot.Name]
		if actor then
			local way = getPath(spot.At)
			local home = way + spot.Off
			if not spot.Air then
				home = v(home.X, getFloor(home) + actor.Feet, home.Z)
			end
			actor.Model.Parent = folder
			table.insert(cast, {
				Actor = actor, Spot = spot, Home = home, From = way.X, Seed = #cast * 1.7,
				-- Those that run go on ahead and to their own side.
				Way = if spot.Does == "Herd" then Vector3.xAxis else v(1, if spot.Air then 0.15 else 0, math.sign(spot.Off.Z) * 0.45).Unit,
			})
		end
	end
end

-- Swings legs, wings and tail. The whole creature is moved by its root, so the body stays.
local function pose(actor: Actor, step: number, go: number, flies: boolean)
	local pet = Animator.get(actor.Model)
	if not pet then
		return
	end
	if pet.Walk ~= OURS then
		pet.Walk = OURS -- from now on Animator leaves it to us
		for _, joint in pet.Joints do
			joint.Weld.C0 = joint.Base
		end
	end
	local amount = go * (if calm then 0.5 else 1)
	for _, joint in pet.Joints do
		local kind = joint.Kind
		local turn: CFrame? = nil
		if kind == "Leg" or kind == "Foot" then
			local swing = math.sin((step + joint.Beat * 0.4 + (if joint.Front then 0.5 else 0)) * math.pi * 2) * 0.75
			swing = if flies then -0.4 + swing * 0.15 else swing
			turn = CFrame.Angles(math.clamp(swing, -pet.MaxLeg, pet.MaxLeg) * amount, 0, 0)
		elseif kind == "Wing" then
			local lift = math.sin(step * math.pi * 2) * (if flies then 0.6 else 0.3)
			turn = CFrame.Angles(0, 0, joint.Side * math.clamp(lift, -pet.MaxWing, pet.MaxWing) * amount)
		elseif kind == "Tail" then
			turn = CFrame.Angles(0, math.sin(step * math.pi * 2) * 0.25 * amount, 0)
		elseif kind == "Ear" then
			turn = CFrame.Angles(math.sin(step * math.pi * 2 - 1) * 0.3 * amount, 0, 0)
		end
		if turn and not joint.OnRoot then
			joint.Weld.C0 = joint.To * turn * joint.From
		end
	end
end

-- Keeps the egg, and the view from the camera to it, free.
local function dodge(place: Vector3, wide: number, egg: Vector3): Vector3
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else egg
	local line = egg - eye
	local s = if line.Magnitude > 0.1 and line.Magnitude < 150 then math.clamp((place - eye):Dot(line) / line:Dot(line), 0, 1) else 1
	local off = place - (eye + line * s)
	-- Beside the view a little room is enough; around the egg it is all of it.
	local need = wide + CLEAR * (0.6 + 0.4 * s)
	local far = off.Magnitude
	if far >= need then
		return place
	end
	local aside = if far > 0.1 then off / far else Vector3.zAxis
	-- Sideways, never into the ground.
	aside = v(aside.X, math.max(aside.Y, 0), aside.Z)
	aside = if aside.Magnitude > 0.1 then aside.Unit else Vector3.zAxis
	return place + aside * (need - far)
end

function IntroTourCreatures.step(time: number, egg: Vector3?)
	local now = 0
	if egg and time < Config.Events.Impact then
		for index, stop in Config.Tour do
			if time >= stop.Enter - (if index == 1 then 0.6 else EARLY) then
				now = index
			end
		end
		-- The last ones stay until the egg has left their biome for good.
		if now > 1 and time < Config.Tour[now].Enter and time < Config.Tour[now - 1].Best + 0.35 then
			now -= 1
		end
	end
	if now ~= on then
		on = now
		if now == 0 then
			leave()
		else
			enter(now)
		end
	end
	if not egg then
		return
	end
	local used = 0
	for _, member in cast do
		local actor: Actor, spot: Spot = member.Actor, member.Spot
		local place: Vector3, does = member.Home, spot.Does
		local step = time * RUN.Beat * (if calm then 0.6 else 1) + member.Seed
		local turn: CFrame
		if does == "Watch" then
			local bob = if spot.Air then math.sin(time * 2.2 + member.Seed) * 0.8 else 0
			place = dodge(place + v(0, bob, 0), actor.High * 0.5, egg)
			local look = egg - place
			look = v(look.X, if spot.Air then look.Y * 0.6 else 0, look.Z)
			turn = CFrame.lookAlong(place, if look.Magnitude > 0.1 then look else -Vector3.xAxis)
		elseif does == "Thrown" then
			local age = time - spot.At
			place = dodge(place + v(age * 14, 16 - 50 * age * age, 0), actor.High * 0.5, egg)
			turn = CFrame.new(place) * CFrame.Angles(age * 5, member.Seed + age * 3, 0)
		else
			local gone = if does == "Herd" then (egg.X - member.From) * HERD else math.max(time - spot.At + RUN.Early, 0) * (if spot.Air then RUN.Fly else RUN.Speed)
			local hop = if spot.Air then math.sin(step * math.pi) * 0.08 else math.abs(math.sin(step * math.pi)) * 0.3
			place = dodge(place + member.Way * gone, actor.High * 0.5, egg) + v(0, hop * actor.High * (if calm then 0.5 else 1), 0)
			turn = CFrame.lookAlong(place, member.Way) * CFrame.Angles(math.cos(step * math.pi * 2) * (if spot.Air then 0.05 else 0.16), 0, 0)
			pose(actor, step, 1, spot.Air == true)
		end
		actor.Root.CFrame = turn
		if spot.Cloud and clouds[used + 1] then
			used += 1
			Kit.move(clouds[used], CFrame.new(place - v(0, actor.Feet + CLOUD_WIDE * 0.2, 0)))
		end
	end
end

function IntroTourCreatures.stop()
	leave()
	for _, actor in actors do
		actor.Model:Destroy()
	end
	table.clear(actors)
	table.clear(clouds)
	if folder then
		folder:Destroy()
	end
	folder, on = nil, 0
end

return IntroTourCreatures
