--!strict
-- IntroFinale: the explosion at the end of the lane and the four creatures that rise from it.
-- Local and cosmetic: these creatures belong to nobody. How they move is in IntroFinalePose, what
-- is around them in IntroFinaleSet. The ribbon, the things in orbit and the ring on the ground
-- are their real ones, from CreatureEffects. Everything follows the time it is given.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("IntroConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))
local Animator = require(script.Parent:WaitForChild("Animator"))
local CreatureEffects = require(script.Parent:WaitForChild("CreatureEffects"))
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local Pose = require(script.Parent:WaitForChild("IntroFinalePose"))
local Set = require(script.Parent:WaitForChild("IntroFinaleSet"))

local IntroFinale = {}

local HIDDEN = -450 -- how high the creatures wait
local EFFECT_LEAD = 0.15 -- their effect starts this long before they rise, so it is out in time
local SOLO_ROAR, SOLO_ROAR_TIME = 0.48, 0.75 -- seconds after it rises, and how long
local ROAR_TIME = 1.25 -- the roars together
-- Where the face is while it poses, in heights above where it is when it stands still.
local FACE_RAISED: { [string]: number } = { ["Cinderplate Scorpion"] = 0.09, ["Starveil Jellyfish"] = 0.06, ["Reefmane Sea Dragon"] = 0.03 }

type Star = {
	Model: Model, Root: BasePart, Rig: Pose.Rig, Place: Set.Place, Base: CFrame,
	Name: string, Height: number, Feet: number, Rise: number, Till: number, -- alone until Till
	Lit: boolean, RootAt: number,
}
local stars: { Star } = {}
local blast: Set.Blast? = nil
local folder: Folder? = nil
local home: Instance? = nil
local few = false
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

function IntroFinale.build(stage: Instance)
	IntroFinale.stop()
	local mine = Instance.new("Folder")
	mine.Name = "Finale"
	mine.Parent = stage
	folder, home = mine, stage
	local detail = HatchCamera.detail()
	few = detail < 0.7
	blast = Set.newBlast(mine, detail)
	for index, spot in Config.Creatures do
		local pet = { Name = spot.Name, Tier = spot.Tier, Size = "Normal", Mutation = "Normal", OneIn = 1, Uid = "Intro" .. index }
		local model = PetFactory.createPet(pet)
		local root = model.PrimaryPart :: BasePart
		local height: number, feet: number = model:GetAttribute("Height"), model:GetAttribute("Feet")
		local rig = Pose.new(model, index * 1.7)
		-- CreatureEffects reads these. Rank 0: no effect yet.
		local width, depth, _, front = PetFactory.getFootprint(pet)
		model:SetAttribute("Width", width)
		model:SetAttribute("Depth", depth)
		model:SetAttribute("Front", front)
		local eyes = model:FindFirstChild("Eyes")
		if eyes and eyes:IsA("BasePart") then
			model:SetAttribute("Guard", root.CFrame:PointToObjectSpace(eyes.Position) + Vector3.new(0, (FACE_RAISED[spot.Name] or 0) * height, 0))
		end
		model:SetAttribute("Rank", 0)
		model:SetAttribute("NoPop", true)
		model:PivotTo(CFrame.new(spot.At.X, HIDDEN, spot.At.Z)) -- all parts: the welds only work in the world
		model.Parent = mine
		local base = CFrame.new(spot.At) * CFrame.Angles(0, math.rad(90 + spot.Turn), 0)
		local following = Config.Creatures[index + 1]
		table.insert(stars, {
			Model = model, Root = root, Rig = rig, Place = Set.newPlace(mine, spot.Name, base, height, index, detail), Base = base,
			Name = spot.Name, Height = height, Feet = feet, Rise = spot.Rise, Till = if following then following.Rise else Config.Events.Wide,
			Lit = false, RootAt = HIDDEN,
		})
		task.wait()
		if folder ~= mine then
			return -- stopped meanwhile
		end
	end
end

-- For the camera: how tall creature `index` is, in studs.
function IntroFinale.height(index: number): number
	return if stars[index] then stars[index].Height else 92
end

function IntroFinale.event(name: string, index: number, late: boolean)
	if late then
		return
	elseif name == "Explode" and blast then
		Set.burstBlast(blast)
	elseif name == "Rise" and stars[index] then
		Set.burst(stars[index].Place, 1)
	elseif name == "Wide" or name == "Logo" then
		for _, star in stars do
			Set.burst(star.Place, 0.5)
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

local function stepStar(star: Star, time: number, calm: boolean, order: number)
	local Events = Config.Events
	local age = time - star.Rise
	local wide = time >= Events.Wide and time < Events.Home
	-- Alone in its own shot; the others would stand at the edge of the picture.
	local shown = wide or (age >= 0 and time < star.Till)

	-- Its real effect. CreatureEffects takes every tagged creature with a rank; one that was
	-- just revealed counts as the nearest, so these always get all of it.
	local lit = wide or (age >= -EFFECT_LEAD and time < star.Till)
	if lit ~= star.Lit then
		star.Lit = lit
		star.Model:SetAttribute("Rank", if lit then 6 else 0)
		if lit then
			CreatureEffects.burst(star.Model, true)
		end
	end
	local pet = Animator.get(star.Model)
	if pet and pet.Walk ~= OURS then
		pet.Walk = OURS
	end

	local high = if lit then Pose.rise(star.Name, math.max(age, 0), calm) * star.Height else HIDDEN
	if high ~= star.RootAt then
		star.RootAt = high
		star.Root.CFrame = star.Base * CFrame.new(0, high + star.Feet, 0)
	end
	local solo, all = age - SOLO_ROAR, time - Events.Wide
	if time >= Events.Logo then
		all = time - Events.Logo
	end
	if shown and not (few and wide and (frame + order) % 2 == 0) then
		local roar = if wide then roaring(all, ROAR_TIME) else roaring(solo, SOLO_ROAR_TIME)
		Pose.apply(star.Rig, time, age, roar, calm)
	end
	Set.stepPlace(star.Place, time - Events.Explode, age, shown, if wide then all else solo, time, calm, move)
end

function IntroFinale.step(_dt: number, time: number)
	local mine = folder
	if not mine or not blast then
		return
	end
	local over = time >= Config.Events.Home
	local parent = if over then nil else home
	if mine.Parent ~= parent then
		mine.Parent = parent -- from Home on nothing is left there; the effects go with it
	end
	if over then
		return
	end
	frame += 1
	count = 0
	local calm = HatchCamera.isCalm()
	Set.stepBlast(blast, time - Config.Events.Explode, calm, move)
	for index, star in stars do
		stepStar(star, time, calm, index)
	end
	for index = #parts, count + 1, -1 do
		parts[index], goals[index] = nil, nil
	end
	if count > 0 then
		workspace:BulkMoveTo(parts, goals, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function IntroFinale.stop()
	local mine = folder
	folder, home, blast = nil, nil, nil
	table.clear(stars)
	table.clear(parts)
	table.clear(goals)
	count = 0
	if mine then
		mine:Destroy()
	end
end

return IntroFinale
