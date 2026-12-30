--!strict
-- IntroFinale: the egg hits the ground at the end of the last biome, the ground swells and bursts,
-- and four creatures break out of it one after another. Local and cosmetic: these creatures belong
-- to nobody. The land, crater and smoke are in IntroFinaleGround, how the creatures move is in
-- IntroFinalePose, their light in IntroFinaleAura. The ribbon, the things in orbit and the ring on
-- the ground are their real ones, from CreatureEffects. Everything follows the time it is given.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("IntroConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))
local Animator = require(script.Parent:WaitForChild("Animator"))
local CreatureEffects = require(script.Parent:WaitForChild("CreatureEffects"))
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local Aura = require(script.Parent:WaitForChild("IntroFinaleAura"))
local Ground = require(script.Parent:WaitForChild("IntroFinaleGround"))
local Pose = require(script.Parent:WaitForChild("IntroFinalePose"))

local IntroFinale = {}

local HIDDEN = CFrame.new(9880, -450, 0) -- where the creatures wait
local SOLO_ROAR_TIME, ROAR_TIME = 0.75, 1.25 -- seconds of a roar alone, and of the ones together
-- Where the face is while it poses, in heights above where it is when it stands still.
local FACE_RAISED: { [string]: number } = { ["Cinderplate Scorpion"] = 0.09, ["Starveil Jellyfish"] = 0.09, ["Reefmane Sea Dragon"] = 0.03 }

type Star = {
	Model: Model, Root: BasePart, Rig: Pose.Rig, Aura: Aura.Aura, Spot: any, At: (age: number) -> CFrame, Waits: CFrame, Home: CFrame,
	Height: number, Feet: number, Face: Vector3, Free: number, Roar: number, Till: number, -- alone until Till
	Lit: boolean, Now: CFrame,
}
local stars: { Star } = {}
local land: Ground.Land? = nil
local folder: Folder? = nil
local home: Instance? = nil
local few, calm = false, false
local frame = 0

-- Everything that moves in this frame.
local parts: { BasePart }, goals: { CFrame } = {}, {}
local count = 0
local function move(part: BasePart, place: CFrame)
	count += 1
	parts[count], goals[count] = part, place
end

-- A walk that is never this frame's: Animator leaves a creature with one to whoever gave it.
local OURS: Animator.Walk = { Gait = "Hover", Frame = -1, Phase = 0, Go = 0, Step = 0, Stride = 1, Stance = 0.5, Turn = 0, Still = true }

local function newStar(parent: Instance, index: number, spot: any, detail: number): Star
	local pet = { Name = spot.Name, Tier = spot.Tier, Size = "Normal", Mutation = "Normal", OneIn = 1, Uid = "Intro" .. index }
	local model = PetFactory.createPet(pet)
	local root = model.PrimaryPart :: BasePart
	local bigger: number = spot.Scale or 1
	local width, depth, _, front = PetFactory.getFootprint(pet)
	if bigger ~= 1 then
		model:ScaleTo(model:GetScale() * bigger)
		for _, name in { "Scale", "Height", "Feet" } do
			model:SetAttribute(name, model:GetAttribute(name) * bigger)
		end
	end
	local height: number, feet: number = model:GetAttribute("Height"), model:GetAttribute("Feet")
	local rig = Pose.new(model, index * 1.7)
	-- CreatureEffects reads these. Rank 0: no effect yet.
	model:SetAttribute("Width", width * bigger)
	model:SetAttribute("Depth", depth * bigger)
	model:SetAttribute("Front", front * bigger)
	local eyes = model:FindFirstChild("Eyes")
	local face = Vector3.new(0, height * 0.1, -height * 0.2)
	if eyes and eyes:IsA("BasePart") then
		face = root.CFrame:PointToObjectSpace(eyes.Position) + Vector3.new(0, (FACE_RAISED[spot.Name] or 0) * height, 0)
	end
	model:SetAttribute("Guard", face)
	model:SetAttribute("Rank", 0)
	model:SetAttribute("NoPop", true)
	model:PivotTo(HIDDEN) -- all parts: the welds only work in the world
	model.Parent = parent
	local center = CFrame.new(Config.Crater.At)
	local following = Config.Creatures[index + 1]
	local free = Pose.Free[spot.Name] or 0.4
	return {
		Model = model, Root = root, Rig = rig, Aura = Aura.new(parent, spot.Name, height, free, index, detail), Spot = spot,
		At = function(age: number): CFrame
			return center * Pose.place(spot, Config.Crater.At, height, age, calm)
		end,
		Waits = CFrame.new(spot.SoloAt or spot.At) * CFrame.Angles(0, math.rad(90 + spot.Turn), 0),
		Home = CFrame.new(spot.At) * CFrame.Angles(0, math.rad(90 + spot.Turn), 0),
		Height = height, Feet = feet, Face = face, Free = free, Roar = Pose.Roar[spot.Name] or 0.5,
		Till = if following then following.Rise else Config.Events.Wide, Lit = false, Now = HIDDEN,
	}
end

function IntroFinale.build(stage: Instance)
	IntroFinale.stop()
	local mine = Instance.new("Folder")
	mine.Name = "Finale"
	mine.Parent = stage
	folder, home = mine, stage
	local detail = HatchCamera.detail()
	few, calm = detail < 0.7, HatchCamera.isCalm()
	local colors = {}
	for index, spot in Config.Creatures do
		colors[index] = Aura.color(spot.Name)
	end
	-- Not in the world before the end of the map is out of the way.
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	land = Ground.new(ground, detail, colors)
	for index, spot in Config.Creatures do
		task.wait()
		if folder ~= mine then
			return -- stopped meanwhile
		end
		table.insert(stars, newStar(mine, index, spot, detail))
	end
end

function IntroFinale.event(name: string, _index: number, late: boolean)
	if late then
		return
	elseif land and (name == "Impact" or name == "Erupt") then
		Ground.burst(land, name)
	elseif name == "Wide" or name == "Logo" then
		for _, star in stars do
			Aura.burst(star.Aura, 0.5)
		end
	end
end

-- 0 to 1 and back: how much a roar is felt this many seconds after it began.
local function roaring(age: number, long: number): number
	if age <= 0 or age >= long then
		return 0
	end
	return math.min(age / 0.13, 1) * math.clamp((long - age) / (long * 0.45), 0, 1)
end

local function stepStar(star: Star, time: number, order: number)
	local Events = Config.Events
	local age = time - star.Spot.Rise
	local wide = time >= Events.Wide
	local alone = age >= 0 and time < star.Till

	-- Its real effect starts as it breaks free. CreatureEffects takes every tagged creature with a
	-- rank; one that was just revealed counts as the nearest, so these always get all of it.
	local lit = age >= star.Free - 0.1
	if lit ~= star.Lit then
		star.Lit = lit
		star.Model:SetAttribute("Rank", if lit then 6 else 0)
		if lit then
			CreatureEffects.burst(star.Model, true)
			if age < star.Free + 0.3 then
				Aura.burst(star.Aura, 1)
			end
		end
	end
	local pet = Animator.get(star.Model)
	if pet and pet.Walk ~= OURS then
		pet.Walk = OURS
	end

	-- After its own shot it stands at its place around the crater.
	local now = if age < 0 then HIDDEN elseif alone then star.At(age) elseif wide then star.Home else star.Waits
	if now ~= star.Now then
		star.Now = now
		star.Root.CFrame = now * CFrame.new(0, star.Feet, 0)
	end
	local solo = age - star.Roar
	local all = time - (if time >= Events.Logo then Events.Logo else Events.Wide)
	if age >= 0 and not (few and not alone and (frame + order) % 2 == 0) then
		local roar = if wide then roaring(all, ROAR_TIME) elseif alone then roaring(solo, SOLO_ROAR_TIME) else 0
		Pose.apply(star.Rig, time, age, roar, calm)
	end
	local burning = math.clamp((age - star.Free) / 0.35, 0, 1)
	Aura.step(star.Aura, now, star.At, age, alone, burning, if wide then all elseif alone then solo else -1, time, calm, move)
end

function IntroFinale.step(_dt: number, time: number)
	local mine, ground = folder, land
	if not mine or not ground then
		return
	end
	local over = time >= Config.Events.Home
	local parent = if over then nil else home
	if mine.Parent ~= parent then
		mine.Parent = parent -- from Home on nothing is left there; the effects go with it
	end
	local there = if time >= Config.Events.Clear then mine else nil
	if ground.Folder.Parent ~= there then
		ground.Folder.Parent = there
	end
	if over or not there then
		return
	end
	frame += 1
	count = 0
	calm = HatchCamera.isCalm()
	local face: Vector3? = nil
	local riding: number? = nil
	for index, star in stars do
		stepStar(star, time, index)
		if time >= star.Spot.Rise then
			face = star.Now * (star.Face + Vector3.new(0, star.Feet, 0))
			local feet = star.Now.Position.Y - Config.Crater.At.Y
			riding = if index == 2 and time < star.Till and feet > 0 then feet else nil
		end
	end
	local camera = workspace.CurrentCamera
	Ground.step(ground, time, calm, if camera then camera.CFrame.Position else Config.Stage, face, riding, move)
	for index = #parts, count + 1, -1 do
		parts[index], goals[index] = nil, nil
	end
	if count > 0 then
		workspace:BulkMoveTo(parts, goals, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function IntroFinale.stop()
	local mine, ground = folder, land
	folder, home, land = nil, nil, nil
	table.clear(stars)
	table.clear(parts)
	table.clear(goals)
	count = 0
	if ground then
		ground.Folder:Destroy() -- it is not in the other one before Clear
	end
	if mine then
		mine:Destroy()
	end
end

return IntroFinale
