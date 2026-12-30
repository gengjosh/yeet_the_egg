--!strict
-- Animator: brings pets and the map to life on each client. It is the only file
-- that moves a creature's joints; PenLife decides where the ones in a pen walk.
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
-- PenLife's step. Runs first in every frame, so bodies and legs always agree.
Animator.before = nil :: ((now: number, view: CFrame, frame: number, calm: boolean) -> ())?

local PET_RANGE = 170
local NEAR_RANGE = 70 -- pets past this update every other frame
local GIANT_RANGE = 900
local MAP_RANGE = 700
local POP_TIME = 0.7
local POP_STEP = 1 / 30 -- rescaling a whole model is too costly for every frame
local POP_FRESH = 8 -- seconds after the server placed it that a giant still pops
local TAU = math.pi * 2
-- Degrees past which parts of these models would cut into each other.
local MAX_WING: { [string]: number } = {
	["Magma Dragon"] = 25, ["Omega Yolk Dragon"] = 25, ["Hellwing Dragon"] = 25,
	["Eggsistential Dread"] = 15, ["The Zeroth Hatchling"] = 15,
	["Prism Peacock"] = 6, ["Tempest Serpent"] = 10, ["Reefmane Sea Dragon"] = 12, ["Starveil Jellyfish"] = 12,
	["Elderleaf Beetle"] = 20, ["Stainglass Swan"] = 20,
}
local MAX_HEAD: { [string]: number } = { ["Neon Panda"] = 15, ["Hologram Hydra"] = 15, ["The Zeroth Hatchling"] = 15, ["Sunblade Lion"] = 12 }
local MAX_LEG: { [string]: number } = { ["Tidecrown Kraken"] = 5, ["Caldera Colossus"] = 8, ["Golden Gryphon"] = 12, ["Magma Dragon"] = 13, ["Laser Lynx"] = 13, ["Cinderplate Scorpion"] = 7, ["Sunblade Lion"] = 10 } -- long arms and feet would dig in
local HOVER_HIGHER: { [string]: number } = { ["Abyss Shark"] = 0.15, ["Ash Vulture"] = 0.06, ["Reefmane Sea Dragon"] = 0.05 } -- in heights: their wings hang below them
local HOP_GROUND = 0.4 -- share of each hop spent on the ground

-- Kind is what the part is: Body, Head, Ear, Wing, Foot, Leg, Tail, Halo, or
-- Rooted (held by the root, so it has to be told to ride along with the body).
-- C0 is always To * turn * From. Side is -1 left, 1 right. The rest is for legs:
-- Beat, when in the step it lands (0 or 0.5); Length, from hip to ground.
type Joint = { Weld: Weld, Base: CFrame, To: CFrame, From: CFrame, Kind: string, Side: number, Beat: number, Length: number, Front: boolean, OnRoot: boolean }
-- A giant growing to full size. Home is where the server put its root.
type Pop = { Start: number, Next: number, Home: CFrame, Set: CFrame, FullScale: number }
-- How a creature in a pen moves right now. PenLife writes it, animateWalk reads it.
export type Walk = {
	Gait: string, -- "Hop", "Waddle", "Walk" or "Hover"
	Frame: number, -- the frame it was last updated in: only then are the joints moved
	Phase: number, -- 0 to 1 through one full step, tied to the distance moved
	Go: number, -- 0 standing, 1 walking
	Step: number, -- 0 to 1, how high the feet lift: also when only turning
	Stride: number, -- studs per full step
	Stance: number, -- share of the step a foot stays on the ground
	Turn: number, -- -1 to 1, how hard it is turning
	Still: boolean, -- the legs are already at rest, so leave them alone
}
export type Pet = {
	Root: BasePart, Joints: { Joint }, Scale: number, Height: number, Feet: number, Rank: number, Seed: number, Born: number,
	NextTrick: number, TrickAt: number, Glitchy: boolean, Giant: boolean, Pop: Pop?, BodyBase: CFrame, BodyBack: CFrame,
	Legs: number, Length: number, Walk: Walk?, MaxWing: number, MaxHead: number, MaxLeg: number, Higher: number,
}

local pets: { [Model]: Pet | false } = {}
local startedAt = os.clock()
local calm = false -- refreshed while running; see VFX.calm

-- Only these parts move by themselves; the rest ride along with their parent.
local MOVING: { [string]: { any } } = {
	Body = { "Body", 0 }, Head = { "Head", 0 }, Tail = { "Tail", 0 }, Halo = { "Halo", 0 },
	EarL = { "Ear", -1 }, EarR = { "Ear", 1 }, WingL = { "Wing", -1 }, WingR = { "Wing", 1 },
	-- Two legs take turns; four move in diagonal pairs.
	FootL = { "Foot", -1, 0 }, FootR = { "Foot", 1, 0.5 },
	LegFL = { "Leg", -1, 0, true }, LegBR = { "Leg", 1, 0 }, LegFR = { "Leg", 1, 0.5, true }, LegBL = { "Leg", -1, 0.5 },
}

-- Rest poses, remembered so re-tagged pets and map pieces never start from a
-- half-animated position.
local restPose: { [Instance]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local function getRest(item: Instance, current: CFrame): CFrame
	local rest = restPose[item] or current
	restPose[item] = rest
	return rest
end

local function newJoint(weld: Weld, pivot: Vector3, kind: string, side: number): Joint
	local base = getRest(weld, weld.C0)
	return {
		Weld = weld, Base = base, To = CFrame.new(pivot), From = CFrame.new(-pivot) * base, Kind = kind, Side = side,
		Beat = 0, Length = 0, Front = false, OnRoot = false,
	}
end

-- The part-built mythics have legs made of several loose parts called "Leg",
-- held by the root. Sorts them into two or four legs, each with a hip.
local function sortLegs(welds: { Weld }, height: number, feet: number): { Joint }
	local joints: { Joint } = {}
	for _, side in { -1, 1 } do
		local mine: { Weld } = {}
		local top = -math.huge
		for _, weld in welds do
			local at = getRest(weld, weld.C0).Position
			if at.X * side > 0 then
				table.insert(mine, weld)
				top = math.max(top, at.Y)
			end
		end
		-- The highest parts are the thighs: one on each side, or a front and a back one.
		local front, back = math.huge, -math.huge
		for _, weld in mine do
			local at = getRest(weld, weld.C0).Position
			if at.Y > top - height * 0.08 then
				front, back = math.min(front, at.Z), math.max(back, at.Z)
			end
		end
		local four = back - front > height * 0.12
		for _, isFront in if four then { true, false } else { true } do
			local hip: Vector3? = nil
			local group: { Weld } = {}
			for _, weld in mine do
				local at = getRest(weld, weld.C0).Position
				if not four or (math.abs(at.Z - front) < math.abs(at.Z - back)) == isFront then
					table.insert(group, weld)
					local size = (weld.Part1 :: BasePart).Size
					local tip = Vector3.new(at.X, at.Y + math.max(size.X, size.Y, size.Z) * 0.4, at.Z)
					if not hip or tip.Y > hip.Y then
						hip = tip
					end
				end
			end
			for _, weld in group do
				local joint = newJoint(weld, hip :: Vector3, "Leg", side)
				joint.Beat = if (side < 0) == isFront then 0 else 0.5
				joint.Length = (hip :: Vector3).Y + feet
				joint.Front, joint.OnRoot = four and isFront, true
				table.insert(joints, joint)
			end
		end
	end
	return joints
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
	local feet: number = model:GetAttribute("Feet") or 0
	local giant = model:GetAttribute("Giant") == true
	local joints: { Joint } = {}
	local loose: { Weld } = {}
	local found, bodyBase = 0, CFrame.identity
	for _, item in model:GetDescendants() do
		if item:IsA("Weld") and item.Name == "Joint" and item.Part1 then
			found += 1
			-- A wing made of several meshes: every piece swings like the main one.
			local name = item.Part1:GetAttribute("Joint") or item.Part1.Name
			local moves = MOVING[name]
			if item.Part0 == root and name ~= "Body" then
				if not giant then
					-- On a small pet these have to hop and flip along with the body.
					table.insert(joints, newJoint(item, Vector3.zero, "Rooted", 0))
				elseif name == "Leg" then
					table.insert(loose, item)
				end
			elseif moves then
				local pivot: Vector3 = item:GetAttribute("Pivot") or Vector3.zero
				local joint = newJoint(item, pivot * scale, moves[1], moves[2])
				joint.Beat, joint.Front = moves[3] or 0, moves[4] == true
				if name == "Body" then
					bodyBase = joint.Base
				end
				table.insert(joints, joint)
			end
		end
	end
	if found < total then
		return nil
	end
	for _, joint in sortLegs(loose, height, feet) do
		table.insert(joints, joint)
	end
	local legs, length = 0, 0
	for _, joint in joints do
		if joint.Kind == "Leg" or joint.Kind == "Foot" then
			if not joint.OnRoot then
				joint.Length = (bodyBase * joint.To.Position).Y + feet
			end
			-- Never next to nothing: the angle of a step is divided by it.
			joint.Length = math.max(joint.Length, height * 0.08)
			legs += 1
			length = math.max(length, joint.Length)
		end
	end
	local now = os.clock()
	return {
		-- Scale sizes the hops here. Custom looks are drawn larger, so go by height.
		Root = root, Joints = joints, Scale = math.max(scale, height / 6), Height = height, Feet = feet, Rank = model:GetAttribute("Rank") or 1,
		Seed = math.random() * 10, Born = now, NextTrick = now + 2 + math.random() * 5, TrickAt = -10,
		Glitchy = model:GetAttribute("Mutation") == "Glitch", Giant = giant, Pop = nil, BodyBase = bodyBase, BodyBack = bodyBase:Inverse(),
		Legs = legs, Length = length, Walk = nil,
		MaxWing = math.rad(MAX_WING[model.Name] or 360), MaxHead = math.rad(MAX_HEAD[model.Name] or 360),
		MaxLeg = math.rad(MAX_LEG[model.Name] or 360), Higher = HOVER_HIGHER[model.Name] or 0,
	}
end

local function swing(joint: Joint, rotation: CFrame)
	joint.Weld.C0 = joint.To * rotation * joint.From
end

local function headTurn(pet: Pet, up: number, turn: number, tilt: number): CFrame
	local most = pet.MaxHead
	return CFrame.Angles(math.clamp(up, -most, most), math.clamp(turn, -most, most), tilt)
end

local function wingTurn(pet: Pet, side: number, angle: number): CFrame
	return CFrame.Angles(0, 0, side * math.clamp(angle, -pet.MaxWing, pet.MaxWing))
end

-- POSES: one-offs on top of whatever the creature is doing. ----------------------
type Pose = { Kind: string, Start: number, Seconds: number }
local poses: { [Model]: Pose } = setmetatable({}, { __mode = "k" }) :: any
local KINDS = { Land = true, Signature = true, Look = true, Nibble = true, Joy = true, Shake = true }

-- What the pose adds in this frame; all 0 without one. Lift is in studs, the
-- rest in radians. Rear tips a giant up on its hind legs, Open spreads wings
-- and ears. Kept in locals, so no frame makes a table.
local pLift, pSpin, pPitch, pRoll, pHeadUp, pHeadTurn, pOpen, pRear = 0, 0, 0, 0, 0, 0, 0, 0
local posing = false

local function smooth(s: number): number
	s = math.clamp(s, 0, 1)
	return s * s * (3 - 2 * s)
end

local function readPose(model: Model, pet: Pet, now: number)
	pLift, pSpin, pPitch, pRoll, pHeadUp, pHeadTurn, pOpen, pRear = 0, 0, 0, 0, 0, 0, 0, 0
	local pose = poses[model]
	posing = pose ~= nil
	if not pose then
		return
	end
	local age = now - pose.Start
	local s = age / pose.Seconds
	if s >= 1 then
		poses[model] = nil
		posing = false
		return
	end
	local kind, height = pose.Kind, pet.Height
	local ends = smooth(s * 6) * smooth((1 - s) * 5) -- eases in and out
	local amount = if calm then 0.4 else 1
	if kind == "Land" then
		-- Down hard, a bounce up, then still.
		local left = math.exp(-5 * s) * (1 - s)
		pLift = -height * 0.15 * left * math.cos(s * 13)
		pHeadUp = -0.5 * left * math.cos(s * 13 - 0.6)
		pOpen = 0.9 * left
	elseif kind == "Signature" and pet.Giant then
		pRear = 0.34 * ends * (if calm then 0.6 else 1)
		pHeadUp = ends * 0.45 + math.sin(age * 26) * 0.025 * ends * amount
		pHeadTurn = math.sin(age * 2.4) * 0.18 * ends
		pOpen = ends * (0.85 + math.sin(age * 9) * 0.15 * amount)
	elseif kind == "Signature" then
		local air = math.clamp((s - 0.16) / 0.42, 0, 1)
		local crouch = math.sin(math.clamp(s / 0.16, 0, 1) * math.pi) + math.sin(math.clamp((s - 0.58) / 0.14, 0, 1) * math.pi)
		pLift = (4 * air * (1 - air) * 0.55 * amount - 0.12 * crouch) * height
		pSpin = if calm then 0 else smooth(air) * TAU
		pOpen = smooth(s * 5) * smooth((1 - s) * 5)
		local shout = smooth((s - 0.6) * 9) * smooth((1 - s) * 7)
		pHeadUp = 0.6 * shout + math.sin(age * 34) * 0.05 * shout * amount
		pPitch = 0.14 * shout
	elseif kind == "Look" then
		pHeadTurn = math.sin(s * TAU) * 0.75 * ends
		pHeadUp = 0.12 * ends
	elseif kind == "Nibble" then
		pHeadUp = (-0.6 + math.max(math.sin(age * 11), 0) * 0.22) * ends
		pPitch = -0.12 * ends
	elseif kind == "Joy" then
		pLift = math.abs(math.sin(s * TAU)) * height * 0.22 * amount
		pOpen = math.abs(math.sin(age * 12)) * 0.7 * ends
		pHeadUp = 0.2 * ends
	elseif kind == "Shake" then
		pRoll = math.sin(age * 32) * 0.09 * ends * amount
		pHeadTurn = math.sin(age * 32 - 0.8) * 0.22 * ends * amount
		pOpen = 0.35 * ends
	end
end

-- A one-off on top of the idle or the walk: "Land", "Signature" or "Look", and
-- for creatures in a pen also "Nibble", "Joy" and "Shake".
function Animator.pose(model: any, kind: string, seconds: number?)
	if typeof(model) ~= "Instance" or not model:IsA("Model") or not model:HasTag("Pet") or not KINDS[kind] then
		return
	end
	local length = if type(seconds) == "number" and seconds > 0 then seconds else 1
	poses[model] = { Kind = kind, Start = os.clock(), Seconds = length }
end

-- The creature's record once it is complete and not busy growing, or nil. PenLife
-- calls this to take it over: from then on only its Walk moves it.
function Animator.get(model: Model): Pet?
	local pet = pets[model]
	return if pet and not pet.Pop then pet else nil
end

-- IDLE: small ones that are not in a pen, such as one that just hatched. -----------
local function animatePet(pet: Pet, now: number)
	local t = now + pet.Seed
	local s = pet.Scale
	local hop = math.abs(math.sin(t * 3.4))
	local lift, spin, tilt = hop * 0.55 * s, 0, math.sin(t * 3.4) * 0.09
	if posing then
		lift, tilt, hop = 0, 0, 0 -- the pose does the jumping
	end

	-- Drops in with a twirl when it first appears.
	local age = now - pet.Born
	if age < 0.6 then
		local left = 1 - age / 0.6
		lift += left * left * 7 * s
		spin += left * left * math.pi * 2
	end
	-- Every few seconds: a backflip, bigger for rarer pets.
	if posing then
		pet.NextTrick = math.max(pet.NextTrick, now + 1.5)
		pet.TrickAt = -10
	elseif now >= pet.NextTrick then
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
	if pet.Glitchy and math.noise(t * 7, 3) > 0.32 and not calm then
		jerk = Vector3.new(math.noise(t * 40, 1), math.noise(t * 40, 2), math.noise(t * 40, 3)) * 1.6 * s
	end

	local body = CFrame.new(jerk + Vector3.new(0, lift + pLift, 0)) * CFrame.Angles(flip + pPitch, spin + pSpin, tilt + pRoll)
	for _, joint in pet.Joints do
		local kind, side = joint.Kind, joint.Side
		if kind == "Body" then
			joint.Weld.C0 = joint.Base * body
		elseif kind == "Rooted" then
			joint.Weld.C0 = pet.BodyBase * body * pet.BodyBack * joint.Base
		elseif kind == "Head" then
			swing(joint, headTurn(pet, math.sin(t * 3.4 + 0.8) * 0.12 + pHeadUp, math.sin(t * 0.9) * 0.35 + pHeadTurn, 0))
		elseif kind == "Ear" then
			swing(joint, CFrame.Angles(math.sin(t * 6.8 - 0.9) * 0.22, 0, side * (hop * -0.25 - pOpen * 0.5)))
		elseif kind == "Wing" then
			local flap = math.sin(t * (if trick < 1 then 24 else 9)) * 0.6 * (1 - pOpen * 0.7)
			swing(joint, wingTurn(pet, side, flap + pOpen))
		elseif kind == "Foot" or kind == "Leg" then
			swing(joint, CFrame.Angles((if joint.Beat == 0 then -1 else 1) * math.sin(t * 6.8) * math.min(if posing then 0.1 else 0.4, pet.MaxLeg), 0, 0))
		elseif kind == "Tail" then
			swing(joint, CFrame.Angles(0, math.sin(t * 8) * 0.5, 0))
		elseif kind == "Halo" then
			swing(joint, CFrame.Angles(0, t * 1.8, 0))
		end
	end
end

-- Tips a body of this height back over its hind feet, nose up.
local function rearUp(pet: Pet): CFrame
	local hind = Vector3.new(0, -pet.Height * 0.3, pet.Height * 0.16)
	return CFrame.new(hind) * CFrame.Angles(pRear, 0, 0) * CFrame.new(-hind)
end

-- GIANTS standing still: slow and heavy. No hops, no flips, feet planted.
local function animateGiant(pet: Pet, now: number)
	local t = now + pet.Seed
	local amount = if calm then 0.35 else 1
	local breath = math.sin(t * 1.57) -- 0.25 Hz
	local body = CFrame.new(0, breath * pet.Height * 0.006 * amount + pLift, 0) * CFrame.Angles(math.sin(t * 1.57 - 0.7) * 0.012 * amount + pPitch, pSpin, pRoll)
	if pRear > 0 then
		body = rearUp(pet) * body
	end
	local planted = body:Inverse()
	local head = headTurn(pet, math.sin(t * 1.57 - 1.1) * 0.04 * amount + pHeadUp, math.sin(t * 0.5) * 0.16 * amount + pHeadTurn, math.sin(t * 0.37) * 0.03 * amount)
	local ear = math.sin(t * 1.9) * 0.07 * amount
	local flap = math.sin(t * 2.2) * 0.35 * amount * (1 - pOpen * 0.7) -- 20 degrees at 0.35 Hz
	local tail = CFrame.Angles(math.sin(t * 0.8) * 0.04 * amount, math.sin(t * 1.1) * 0.16 * amount, 0)
	local orbit = CFrame.Angles(0, t * 0.3 * amount, 0)

	for _, joint in pet.Joints do
		local kind = joint.Kind
		if kind == "Body" then
			joint.Weld.C0 = joint.Base * body
		elseif kind == "Head" then
			swing(joint, head)
		elseif kind == "Ear" then
			swing(joint, CFrame.Angles(ear, 0, joint.Side * pOpen * -0.4))
		elseif kind == "Wing" then
			swing(joint, wingTurn(pet, joint.Side, flap + pOpen * 0.75))
		elseif kind == "Foot" or kind == "Leg" then
			if joint.Front and pRear > 0 then
				-- The front legs come up with the chest, tucked in a little.
				local lifted = joint.To * CFrame.Angles(pRear * 1.6, 0, 0) * joint.From
				joint.Weld.C0 = if joint.OnRoot then pet.BodyBase * body * pet.BodyBack * lifted else lifted
			else
				joint.Weld.C0 = if joint.OnRoot then joint.Base else planted * joint.Base -- cancels the breathing
			end
		elseif kind == "Tail" then
			swing(joint, tail)
		elseif kind == "Halo" then
			swing(joint, orbit)
		end
	end
end

-- IN A PEN: standing, walking, hopping or hovering, as PenLife says. ---------------
local function animateWalk(pet: Pet, walk: Walk, now: number)
	local t = now + pet.Seed
	local height, giant, gait = pet.Height, pet.Giant, walk.Gait
	local amount = if calm then 0.35 else 1
	local go, phase = walk.Go, walk.Phase
	local slow = if giant then 1 else 2.2 -- small ones breathe and look round faster
	local hops, hovers = gait == "Hop", gait == "Hover"

	local lift = math.sin(t * 1.57 * slow) * height * 0.007 * amount + pLift
	local side, pitch, roll = 0, pPitch, pRoll
	local nod, flap = 0, math.sin(t * 2.2 * slow) * 0.2 * amount
	local airborne = false
	local kick = 0 -- how far the legs swing in the air
	if hops then
		if go > 0 and phase >= HOP_GROUND then
			local a = (phase - HOP_GROUND) / (1 - HOP_GROUND)
			airborne = true
			lift += 4 * a * (1 - a) * walk.Stride * 0.42 * go
			pitch += 0.32 * math.cos(a * math.pi) * go
			kick = -1.1 * math.cos(a * math.pi) * math.sin(a * math.pi) * go -- back, then ahead to land
			nod = -0.2 * math.cos(a * math.pi) * go
			flap = math.sin(now * 26) * 0.5 * go
		elseif go > 0 then
			local g = phase / HOP_GROUND
			lift -= math.sin(g * math.pi) * height * 0.07 * go -- soaks up the landing
			pitch -= 0.32 * math.cos(g * math.pi) * go
			nod = 0.2 * math.cos(g * math.pi) * go
		end
	elseif hovers then
		lift += height * ((if giant then 0.07 else 0.13) + pet.Higher) + math.sin(t * 1.9 * (if giant then 0.6 else 1)) * height * 0.025 * amount
		pitch -= 0.16 * go
		roll += walk.Turn * 0.14
		flap = math.sin(t * (if giant then 3.4 else 11) * (1 + go * 0.25)) * 0.55 * (if calm then 0.6 else 1)
		airborne = true
		kick = -0.3 - go * 0.2
	elseif walk.Step > 0 then
		-- The weight goes over the foot that stands, and drops as each one lands.
		local over = math.cos((phase - walk.Stance / 2) * TAU) * walk.Step
		local sway = if gait == "Waddle" then 1 else 0.4
		roll += over * (if giant then 0.045 else 0.12) * sway
		side = -over * height * (if giant then 0.016 else 0.022) * sway
		lift += (math.cos(phase * TAU * 2 - 1.9) - 1) * height * (if giant then 0.009 else 0.014) * walk.Step
		nod = math.sin(phase * TAU * 2) * 0.05 * walk.Step
	end
	-- Drops in with a twirl when it is put down.
	local spin, age = pSpin, now - pet.Born
	if age < 0.6 and not giant then
		local left = 1 - age / 0.6
		lift += left * left * 7 * pet.Scale
		spin += left * left * TAU
		airborne = true
	end
	if posing and pLift > height * 0.02 then
		airborne = true
	end

	local body = CFrame.new(side, lift, 0) * CFrame.Angles(pitch, spin, roll)
	if pRear > 0 then
		body = rearUp(pet) * body
	end
	if pet.Glitchy and math.noise(t * 7, 3) > 0.36 and not calm then
		body += Vector3.new(math.noise(t * 40, 1), math.noise(t * 40, 2), math.noise(t * 40, 3)) * height * 0.12
	end
	local planted = body:Inverse()
	local head = headTurn(pet, math.sin(t * 1.57 * slow - 1.1) * 0.04 * amount + nod + pHeadUp, math.sin(t * 0.5 * slow) * 0.2 * (1 - go * 0.6) + walk.Turn * 0.3 + pHeadTurn, -roll * 0.6)
	local earSwing = math.sin(t * 1.9 * slow) * 0.07 * amount + (if hops and airborne then kick * 0.5 else nod)
	local wing = flap * (1 - pOpen * 0.7) + pOpen * 0.75
	local tail = CFrame.Angles(math.sin(t * 0.8 * slow) * 0.05 * amount, math.sin(t * 1.3 * slow) * 0.2 * amount * (1 + go * 0.5) - walk.Turn * 0.25, 0)
	local reach = walk.Stride * walk.Stance / 2 * go -- how far a foot gets in front of its hip

	for _, joint in pet.Joints do
		local kind = joint.Kind
		if kind == "Body" then
			joint.Weld.C0 = joint.Base * body
		elseif kind == "Foot" or kind == "Leg" then
			local set: CFrame
			local free = airborne
			if joint.Front and pRear > 0 then
				free = true
				set = joint.To * CFrame.Angles(pRear * 1.6, 0, 0) * joint.From
			elseif airborne then
				set = joint.To * CFrame.Angles(kick, 0, 0) * joint.From
			elseif walk.Step > 0 and not hops then
				-- On the ground the foot goes back exactly as fast as the body goes
				-- forward, so it stays where it is. Then it lifts and swings ahead.
				local p = (phase - joint.Beat) % 1
				local ahead, up = 0, 0
				if p < walk.Stance then
					ahead = reach * (1 - 2 * p / walk.Stance)
				else
					local q = (p - walk.Stance) / (1 - walk.Stance)
					ahead = -reach * math.cos(q * math.pi)
					up = math.sin(q * math.pi) * joint.Length * (if giant then 0.22 else 0.3) * walk.Step
				end
				-- Long legs swing from the hip. Stubby feet mostly slide forward, or
				-- their toes would dig in. What the turn leaves over is moved.
				local length = joint.Length
				local angle = math.clamp(math.asin(math.clamp(ahead / length, -0.8, 0.8)) * (if kind == "Leg" then 0.9 else 0.45), -pet.MaxLeg, pet.MaxLeg)
				set = CFrame.new(0, up - length * (1 - math.cos(angle)), length * math.sin(angle) - ahead) * joint.To * CFrame.Angles(angle, 0, 0) * joint.From
			else
				set = joint.Base
			end
			if joint.OnRoot then
				if free then
					joint.Weld.C0 = pet.BodyBase * body * pet.BodyBack * set
				elseif walk.Step > 0 or not walk.Still or posing then
					joint.Weld.C0 = set
				end
			else
				joint.Weld.C0 = if free then set else planted * set
			end
		elseif kind == "Head" then
			swing(joint, head)
		elseif kind == "Wing" then
			swing(joint, wingTurn(pet, joint.Side, wing))
		elseif kind == "Tail" then
			swing(joint, tail)
		elseif kind == "Ear" then
			swing(joint, CFrame.Angles(earSwing, 0, joint.Side * pOpen * -0.45))
		elseif kind == "Rooted" then
			joint.Weld.C0 = pet.BodyBase * body * pet.BodyBack * joint.Base
		elseif kind == "Halo" then
			swing(joint, CFrame.Angles(0, t * (if giant then 0.3 else 1.2) * amount, 0))
		end
	end
	walk.Still = walk.Step <= 0 and not posing and not airborne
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
	if pet.Walk then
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
		readPose(model, pet, now)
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
	poses[model :: Model] = nil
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
			-- Skip the fanfare for pets that were already here when we joined, and for
			-- those in a pen that only streamed in now.
			local penned = model:GetAttribute("Pen") ~= nil or model:GetAttribute("NoPop") == true
			if penned and not (joined and isFresh(model)) then
				bound.Born = -10
			elseif joined and (bound.Root.Position - view.Position).Magnitude < PET_RANGE then
				local color = GameConfig.Tiers[GameConfig.TierOrder[bound.Rank]].Color
				VFX.shock(CFrame.new(bound.Root.Position - Vector3.new(0, bound.Feet - 0.2, 0)), color, 7 * bound.Scale, 0.45, 0.9)
				VFX.streaks(bound.Root.Position, color, 10, 30, 1.4)
			end
		end
		return
	end
	if state.Giant then
		updateGiant(model, state, now, view, frame)
	end
	local walk = state.Walk
	if walk then
		-- PenLife has already left out what is too far away or off screen.
		if walk.Frame == frame and not state.Pop then
			readPose(model, state, now)
			animateWalk(state, walk, now)
		end
		return
	elseif state.Giant then
		return
	end
	local offset = state.Root.Position - view.Position
	local distance = offset.Magnitude
	if distance > PET_RANGE or (distance > 25 and offset.Unit:Dot(view.LookVector) < 0.1) then
		return -- too far away, or behind the camera
	end
	if distance < NEAR_RANGE or (frame + math.floor(state.Seed)) % 2 == 0 then
		readPose(model, state, now)
		animatePet(state, now)
	end
end

function Animator.start()
	local frame = 0
	local parts: { BasePart }, goals: { CFrame } = {}, {} -- reused every frame
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local view = (workspace.CurrentCamera :: Camera).CFrame
		frame += 1
		if frame % 60 == 1 then
			calm = VFX.calm()
		end
		local before = Animator.before
		if before then
			local ok, problem = pcall(before, now, view, frame, calm)
			if not ok then
				Animator.before = nil -- the creatures stand still; everything else goes on
				warn("[PenLife] " .. tostring(problem))
			end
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
			table.clear(parts)
			table.clear(goals)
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
