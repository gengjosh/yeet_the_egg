--!strict
-- Animator: brings pets and the map to life on each client.
-- Pets are welded models (see PetFactory). This swings each part around its
-- "Pivot" attribute (in the space of the part it is welded to), so part-built
-- and Blender-built pets animate the same way. Pivots are in natural studs and
-- the model has been scaled since, so they are multiplied by "Scale" here.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local VFX = require(script.Parent:WaitForChild("VFX"))

local Animator = {}

-- Called when a new giant slams down: where its feet are, and how tall it is.
Animator.onGiantLanded = nil :: ((position: Vector3, height: number) -> ())?

local PET_RANGE = 170
local NEAR_RANGE = 70 -- pets past this update every other frame
local GIANT_RANGE = 900
local MAP_RANGE = 700
local POP_TIME = 0.7
local POP_STEP = 1 / 30 -- rescaling a whole model is too costly for every frame
local POP_FRESH = 8 -- seconds after the server placed it that a giant still pops

type Joint = { Weld: Weld, Base: CFrame, Pivot: Vector3, Name: string }
-- A giant growing to full size. Home is where the server put its root.
type Pop = { Start: number, Next: number, Home: CFrame, Set: CFrame, FullScale: number }
type Pet = {
	Root: BasePart, Joints: { Joint }, Scale: number, Height: number, Feet: number, Rank: number, Seed: number, Born: number,
	NextTrick: number, TrickAt: number, Glitchy: boolean, Giant: boolean, Pop: Pop?, BodyBase: CFrame,
}

local pets: { [Model]: Pet | false } = {}
local startedAt = os.clock()
local calm = false -- refreshed while running; see VFX.calm

-- Only these parts move by themselves; the rest ride along with their parent.
local MOVING = { Body = true, Head = true, EarL = true, EarR = true, WingL = true, WingR = true, FootL = true, FootR = true, Tail = true, Halo = true }

-- Rest poses, remembered so re-tagged pets and map pieces never start from a
-- half-animated position.
local restPose: { [Instance]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local function getRest(item: Instance, current: CFrame): CFrame
	local rest = restPose[item] or current
	restPose[item] = rest
	return rest
end

-- Returns nil until every part of the model has replicated.
local function bind(model: Model): Pet?
	local root = model.PrimaryPart
	local total = model:GetAttribute("Joints")
	if not root or not total then
		return nil
	end
	local scale: number = model:GetAttribute("Scale") or 1
	local height: number = model:GetAttribute("Height") or 4
	local giant = model:GetAttribute("Giant") == true
	local joints: { Joint } = {}
	local found, bodyBase = 0, CFrame.identity
	for _, item in model:GetDescendants() do
		if item:IsA("Weld") and item.Name == "Joint" and item.Part1 then
			found += 1
			-- A wing made of several meshes: every piece swings like the main one.
			local name = item.Part1:GetAttribute("Joint") or item.Part1.Name
			-- Legs held by the root stay put on a giant. On a small pet they
			-- have to hop and flip along with the body.
			if item.Part0 == root and name ~= "Body" then
				if not giant then
					table.insert(joints, { Weld = item, Base = getRest(item, item.C0), Pivot = Vector3.zero, Name = "Rooted" })
				end
			elseif MOVING[name] then
				if name == "Body" then
					bodyBase = getRest(item, item.C0)
				end
				local pivot: Vector3 = item:GetAttribute("Pivot") or Vector3.zero
				table.insert(joints, { Weld = item, Base = getRest(item, item.C0), Pivot = pivot * scale, Name = name })
			end
		end
	end
	if found < total then
		return nil
	end
	local now = os.clock()
	return {
		-- Scale sizes the hops here. Custom looks are drawn larger, so go by height.
		Root = root, Joints = joints, Scale = math.max(scale, height / 6), Height = height, Feet = model:GetAttribute("Feet") or 0, Rank = model:GetAttribute("Rank") or 1,
		Seed = math.random() * 10, Born = now, NextTrick = now + 2 + math.random() * 5, TrickAt = -10,
		Glitchy = model:GetAttribute("Mutation") == "Glitch", Giant = giant, Pop = nil, BodyBase = bodyBase,
	}
end

local function swing(joint: Joint, rotation: CFrame)
	joint.Weld.C0 = CFrame.new(joint.Pivot) * rotation * CFrame.new(-joint.Pivot) * joint.Base
end

local function animatePet(pet: Pet, now: number)
	local t = now + pet.Seed
	local s = pet.Scale
	local hop = math.abs(math.sin(t * 3.4))
	local lift, spin, tilt = hop * 0.55 * s, 0, math.sin(t * 3.4) * 0.09

	-- Drops in with a twirl when it first appears.
	local age = now - pet.Born
	if age < 0.6 then
		local left = 1 - age / 0.6
		lift += left * left * 7 * s
		spin += left * left * math.pi * 2
	end
	-- Every few seconds: a backflip, bigger for rarer pets.
	if now >= pet.NextTrick then
		pet.TrickAt = now
		pet.NextTrick = now + 4 + math.random() * 5
		if pet.Rank >= 4 then
			local color = GameConfig.Tiers[GameConfig.TierOrder[pet.Rank]].Color
			VFX.streaks(pet.Root.Position, color, 6 + pet.Rank * 2, 26 * s, 1.2 * s)
		end
	end
	local flip = 0
	local trick = (now - pet.TrickAt) / 0.75
	if trick < 1 then
		lift += math.sin(trick * math.pi) * (2.4 + pet.Rank * 0.35) * s
		flip = -(trick * trick * (3 - 2 * trick)) * math.pi * 2
	end
	local jerk = Vector3.zero
	if pet.Glitchy and math.noise(t * 7, 3) > 0.32 then
		jerk = Vector3.new(math.noise(t * 40, 1), math.noise(t * 40, 2), math.noise(t * 40, 3)) * 1.6 * s
	end

	local body = CFrame.new(jerk + Vector3.new(0, lift, 0)) * CFrame.Angles(flip, spin, tilt)
	for _, joint in pet.Joints do
		local name = joint.Name
		if name == "Body" then
			joint.Weld.C0 = joint.Base * body
		elseif name == "Rooted" then
			joint.Weld.C0 = pet.BodyBase * body * pet.BodyBase:Inverse() * joint.Base
		elseif name == "Head" then
			swing(joint, CFrame.Angles(math.sin(t * 3.4 + 0.8) * 0.12, math.sin(t * 0.9) * 0.35, 0))
		elseif name == "EarL" or name == "EarR" then
			local side = if name == "EarL" then -1 else 1
			swing(joint, CFrame.Angles(math.sin(t * 6.8 - 0.9) * 0.22, 0, side * hop * -0.25))
		elseif name == "WingL" or name == "WingR" then
			local side = if name == "WingL" then -1 else 1
			local flap = math.sin(t * (if trick < 1 then 24 else 9)) * 0.6
			swing(joint, CFrame.Angles(0, 0, side * flap))
		elseif name == "FootL" or name == "FootR" then
			local side = if name == "FootL" then -1 else 1
			swing(joint, CFrame.Angles(side * math.sin(t * 6.8) * 0.4, 0, 0))
		elseif name == "Tail" then
			swing(joint, CFrame.Angles(0, math.sin(t * 8) * 0.5, 0))
		elseif name == "Halo" then
			swing(joint, CFrame.Angles(0, t * 1.8, 0))
		end
	end
end

-- GIANTS: slow and heavy. No hops, no flips, feet planted.
local function animateGiant(pet: Pet, now: number)
	local t = now + pet.Seed
	local amount = if calm then 0.35 else 1
	local breath = math.sin(t * 1.57) -- 0.25 Hz
	local body = CFrame.new(0, breath * pet.Height * 0.006 * amount, 0) * CFrame.Angles(math.sin(t * 1.57 - 0.7) * 0.012 * amount, 0, 0)
	local planted = body:Inverse()
	local head = CFrame.Angles(math.sin(t * 1.57 - 1.1) * 0.04 * amount, math.sin(t * 0.5) * 0.16 * amount, math.sin(t * 0.37) * 0.03 * amount)
	local ear = math.sin(t * 1.9) * 0.07 * amount
	local flap = math.sin(t * 2.2) * 0.35 * amount -- 20 degrees at 0.35 Hz
	local tail = CFrame.Angles(math.sin(t * 0.8) * 0.04 * amount, math.sin(t * 1.1) * 0.16 * amount, 0)
	local orbit = CFrame.Angles(0, t * 0.3 * amount, 0)

	for _, joint in pet.Joints do
		local name = joint.Name
		if name == "Body" then
			joint.Weld.C0 = joint.Base * body
		elseif name == "Head" then
			swing(joint, head)
		elseif name == "EarL" or name == "EarR" then
			swing(joint, CFrame.Angles(ear, 0, 0))
		elseif name == "WingL" then
			swing(joint, CFrame.Angles(0, 0, -flap))
		elseif name == "WingR" then
			swing(joint, CFrame.Angles(0, 0, flap))
		elseif name == "FootL" or name == "FootR" then
			joint.Weld.C0 = planted * joint.Base -- cancels the breathing
		elseif name == "Tail" then
			swing(joint, tail)
		elseif name == "Halo" then
			swing(joint, orbit)
		end
	end
end

-- Grows a giant out of the ground. The last step restores exactly what the
-- server sent.
local function updatePop(model: Model, pet: Pet, pop: Pop, now: number)
	local age = (now - pop.Start) / POP_TIME
	if age < 1 and now < pop.Next then
		return
	end
	pop.Next = now + POP_STEP
	-- The server may move it to a new place in the row meanwhile.
	if (pet.Root.Position - pop.Set.Position).Magnitude > 0.05 then
		pop.Home = pet.Root.CFrame
	end
	if age >= 1 then
		pet.Pop = nil
		model:ScaleTo(pop.FullScale)
		model:PivotTo(pop.Home)
		local feet = pop.Home.Position - Vector3.new(0, pet.Feet, 0)
		local color = GameConfig.Tiers[GameConfig.TierOrder[pet.Rank]].Color
		VFX.shock(CFrame.new(feet + Vector3.new(0, 0.4, 0)), color, math.clamp(pet.Height * 0.9, 20, 70), 0.9, math.clamp(pet.Height * 0.05, 1, 4))
		if Animator.onGiantLanded then
			Animator.onGiantLanded(feet, pet.Height)
		end
		return
	end
	local over = if calm then 0 else 1.7
	local left = age - 1
	local size = 0.05 + 0.95 * (1 + (over + 1) * left ^ 3 + over * left ^ 2)
	model:ScaleTo(pop.FullScale * size)
	model:PivotTo(pop.Home - Vector3.new(0, pet.Feet * (1 - size), 0))
	pop.Set = pet.Root.CFrame
end

local function isFresh(model: Model): boolean
	local placedAt = model:GetAttribute("PlacedAt")
	return placedAt ~= nil and workspace:GetServerTimeNow() - placedAt < POP_FRESH and not model:GetAttribute("NoPop")
end

local function updateGiant(model: Model, pet: Pet, now: number, view: CFrame, frame: number)
	if pet.Pop then
		updatePop(model, pet, pet.Pop, now)
		return
	end
	local offset = pet.Root.Position - view.Position
	local distance = offset.Magnitude
	if distance > GIANT_RANGE then
		return
	end
	-- Skip it only when all of it is off screen (2.2 is wider than any view).
	local ahead = offset:Dot(view.LookVector)
	local aside = math.sqrt(math.max(distance * distance - ahead * ahead, 0))
	if ahead < -pet.Height or aside > pet.Height * 1.5 + math.max(ahead, 0) * 2.2 then
		return
	end
	local every = if distance > 500 then 4 elseif distance > 250 then 2 else 1
	if (frame + math.floor(pet.Seed)) % every == 0 then
		animateGiant(pet, now)
	end
end

local function track(model: Instance)
	if model:IsA("Model") then
		pets[model] = false -- bound on the next frame it is complete
	end
end
CollectionService:GetInstanceAddedSignal("Pet"):Connect(track)
CollectionService:GetInstanceRemovedSignal("Pet"):Connect(function(model)
	pets[model :: Model] = nil
end)
for _, model in CollectionService:GetTagged("Pet") do
	track(model)
end

-- MAP: spinning glitch cubes, bobbing eggs, breathing gates -------------------
type Mover = { Base: CFrame, Kind: string, Seed: number, Hinge: Vector3?, Spin: Vector3? }
local movers: { [BasePart]: Mover } = {}
local function addMover(item: Instance)
	if item:IsA("BasePart") then
		movers[item] = {
			Base = getRest(item, item.CFrame),
			Kind = item:GetAttribute("Motion") or item.Name,
			Seed = item:GetAttribute("Seed") or math.random() * 6,
			Hinge = item:GetAttribute("Hinge"),
			Spin = item:GetAttribute("Spin"), -- axis times radians a second
		}
	end
end
CollectionService:GetInstanceRemovedSignal("Mover"):Connect(function(item)
	movers[item :: BasePart] = nil
end)
CollectionService:GetInstanceAddedSignal("Mover"):Connect(addMover)
for _, item in CollectionService:GetTagged("Mover") do
	addMover(item)
end

local function updatePet(model: Model, state: Pet | false, now: number, view: CFrame, frame: number)
	if state == false then
		local bound = bind(model)
		if bound then
			pets[model] = bound
			local joined = now - startedAt > 4
			if bound.Giant then
				if joined and isFresh(model) and (bound.Root.Position - view.Position).Magnitude < GIANT_RANGE then
					local home = bound.Root.CFrame
					local pop: Pop = { Start = now, Next = 0, Home = home, Set = home, FullScale = model:GetScale() }
					bound.Pop = pop
					updatePop(model, bound, pop, now) -- never show a frame at full size
				end
				return
			end
			-- Skip the fanfare for pets that were already here when we joined.
			if joined and (bound.Root.Position - view.Position).Magnitude < PET_RANGE then
				local color = GameConfig.Tiers[GameConfig.TierOrder[bound.Rank]].Color
				VFX.shock(CFrame.new(bound.Root.Position - Vector3.new(0, bound.Feet - 0.2, 0)), color, 7 * bound.Scale, 0.45, 0.9)
				VFX.streaks(bound.Root.Position, color, 10, 30, 1.4)
			end
		end
		return
	end
	if state.Giant then
		updateGiant(model, state, now, view, frame)
		return
	end
	local offset = state.Root.Position - view.Position
	local distance = offset.Magnitude
	if distance > PET_RANGE or (distance > 25 and offset.Unit:Dot(view.LookVector) < 0.1) then
		return -- too far away, or behind the camera
	end
	if distance < NEAR_RANGE or (frame + math.floor(state.Seed)) % 2 == 0 then
		animatePet(state, now)
	end
end

function Animator.start()
	local frame = 0
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local view = (workspace.CurrentCamera :: Camera).CFrame
		frame += 1
		if frame % 60 == 1 then
			calm = VFX.calm()
		end
		for model, state in pets do
			local ok, problem = pcall(updatePet, model, state, now, view, frame)
			if not ok then
				pets[model] = nil -- leave a broken pet standing still
				warn("[Animator] " .. tostring(problem))
			end
		end

		-- The map moves at half rate; nobody can tell at this speed.
		if frame % 2 == 0 then
			local parts: { BasePart }, goals: { CFrame } = {}, {}
			for part, mover in movers do
				if math.abs(mover.Base.X - view.X) < MAP_RANGE then
					local t = now + mover.Seed
					local goal: CFrame? = nil
					if mover.Kind == "GlitchCube" then
						local skip = if math.noise(t * 2, mover.Seed) > 0.4 then Vector3.new(math.noise(t * 25, 1), math.noise(t * 25, 2), 0) * 8 else Vector3.zero
						goal = (mover.Base + skip + Vector3.new(0, math.sin(t) * 5, 0)) * CFrame.Angles(t * 0.5, t * 0.7, 0)
					elseif mover.Kind == "GiantEgg" then
						goal = (mover.Base + Vector3.new(0, 1.4 + math.sin(t * 1.6) * 1.2, 0)) * CFrame.Angles(math.sin(t * 1.1) * 0.1, t * 0.6, math.sin(t * 1.6) * 0.12)
					elseif mover.Kind == "Spin" and mover.Hinge and mover.Spin then
						local turn = mover.Spin.Magnitude * now % (math.pi * 2)
						goal = CFrame.new(mover.Hinge) * CFrame.fromAxisAngle(mover.Spin.Unit, turn) * CFrame.new(-mover.Hinge) * mover.Base
					elseif mover.Kind == "Bob" and part:IsDescendantOf(workspace) then
						goal = mover.Base + Vector3.new(0, math.sin(t * 0.9) * 1.4, 0)
					end
					if goal then
						table.insert(parts, part)
						table.insert(goals, goal)
					end
				end
			end
			if #parts > 0 then
				workspace:BulkMoveTo(parts, goals, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end
	end)
end

return Animator
