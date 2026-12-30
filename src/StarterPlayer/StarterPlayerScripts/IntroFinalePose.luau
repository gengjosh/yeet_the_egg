--!strict
-- IntroFinalePose: how the four creatures of the intro's finale move. Every pose follows from
-- the time alone, so the intro can start anywhere or stand still. IntroFinale keeps Animator
-- away from these four; everywhere else Animator is the only file that moves joints.
local IntroFinalePose = {}

local TAU = math.pi * 2
local CALM = 0.45 -- how much of a roar is left with "Reduce shake and flashes"

-- Base: where the part rests. To * turn * From swings it around its pivot, like in Animator.
type Joint = { Weld: Weld, Base: CFrame, To: CFrame, From: CFrame, Kind: string }
export type Rig = { Joints: { Joint }, Name: string, Height: number, Scale: number, Seed: number }

local LIMBS = { Head = true, Tail = true, EarL = true, EarR = true, WingL = true, WingR = true, Jaws = true }
local LEGS: { [string]: string } = { LegFL = "Front", LegFR = "Front", LegBL = "Back", LegBR = "Back", FootL = "Back", FootR = "Back" }

-- Right after createPet, before anything has moved.
function IntroFinalePose.new(model: Model, seed: number): Rig
	local scale: number = model:GetAttribute("Scale") or 1
	local joints: { Joint } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("Weld") and item.Name == "Joint" and item.Part1 then
			local name: string = item.Part1:GetAttribute("Joint") or item.Part1.Name
			local kind = if name == "Body" then "Body" elseif LIMBS[name] then name else LEGS[name]
			if kind then
				local pivot = ((item:GetAttribute("Pivot") or Vector3.zero) :: Vector3) * scale
				table.insert(joints, { Weld = item, Base = item.C0, To = CFrame.new(pivot), From = CFrame.new(-pivot) * item.C0, Kind = kind })
			end
		end
	end
	return { Joints = joints, Name = model.Name, Height = model:GetAttribute("Height") or 90, Scale = scale, Seed = seed }
end

-- CURVES ---------------------------------------------------------------------------
local function ramp(value: number, from: number, to: number): number
	local s = math.clamp((value - from) / (to - from), 0, 1)
	return s * s * (3 - 2 * s)
end
local function out(value: number, seconds: number): number
	return 1 - (1 - math.clamp(value / seconds, 0, 1)) ^ 3
end
-- Up and down again once between two times.
local function arc(value: number, from: number, to: number): number
	local s = math.clamp((value - from) / (to - from), 0, 1)
	return 4 * s * (1 - s)
end

-- How far the creature is above (below 0: under) its place, in heights. age: seconds since Rise.
local DEEP = 1.3
IntroFinalePose.Deep = DEEP
function IntroFinalePose.rise(name: string, age: number, calm: boolean): number
	local hop = if calm then 0.4 else 1
	if name == "Cinderplate Scorpion" then
		return -DEEP * (1 - out(age, 0.38)) + 0.12 * hop * arc(age, 0.18, 0.5) -- jumps out and slams down
	elseif name == "Starveil Jellyfish" then
		return -DEEP * (1 - out(age, 0.58)) -- floats up
	elseif name == "Reefmane Sea Dragon" then
		return -DEEP * (1 - out(age, 0.36)) + 0.1 * hop * arc(age, 0.16, 0.62) -- leaps like out of a wave
	end
	return -DEEP * (1 - out(age, 0.46))
end

-- THE POSE. All numbers are radians, except Lift (heights) and Jaw (0 to 1). -----------------
local Lift, Spin, Pitch, Roll, Rear, HeadUp, HeadTurn, HeadTilt, Jaw = 0, 0, 0, 0, 0, 0, 0, 0, 0
-- X swings a limb forward and back, Y sweeps it back, Z lifts it (up is more on both sides).
local EarX, EarY, EarZ, WingX, WingY, WingZ, TailX, TailY, TailZ = 0, 0, 0, 0, 0, 0, 0, 0, 0
local uneven = 0 -- the left limbs are this much behind the right ones

-- t: seconds, never standing; age: since it rose; r: how much it roars; q: trembling, about -1..1
local POSES: { [string]: (t: number, age: number, r: number, q: number, calm: boolean) -> () } = {}

-- Rears up, throws its claws wide and stabs over its head with the tail.
POSES["Cinderplate Scorpion"] = function(t: number, age: number, r: number, q: number, _calm: boolean)
	local open = ramp(age, 0.42, 0.62)
	local slam = math.exp(-math.max(age - 0.5, 0) * 7) * ramp(age, 0.46, 0.5)
	Lift = 0.006 * math.sin(t * 1.9) - 0.035 * slam
	Rear = 0.1 * open + 0.12 * r + 0.008 * math.sin(t * 1.9) + 0.01 * q * r
	HeadUp = 0.12 * r + 0.03 * math.sin(t * 1.9 - 0.8)
	HeadTurn = 0.08 * math.sin(t * 0.9) * (1 - r)
	EarZ = 0.24 - 0.34 * open - 0.2 * r + 0.05 * math.sin(t * 2.3) + 0.02 * q * r
	EarX = 0.06 + 0.12 * r + 0.05 * math.sin(t * 1.7 + 1)
	TailX = 0.14 * (1 - r) * open - 0.3 * r + 0.05 * math.sin(t * 1.5)
	TailY = 0.12 * math.sin(t * 1.1) * (1 - r)
	Jaw = r * (0.85 + 0.15 * q)
	uneven = 0.5
end

-- Twirls up like a closed umbrella, then all its arms fly open. Drifts and pulses.
POSES["Starveil Jellyfish"] = function(t: number, age: number, r: number, q: number, calm: boolean)
	local open = ramp(age, 0.36, 0.62)
	local pulse = math.sin(t * 2.6)
	Lift = 0.05 + 0.018 * math.sin(t * 2.6 - 0.9) + 0.04 * r
	Spin = if calm then 0 else (1 - out(age, 0.8)) * -TAU
	Pitch = 0.05 * math.sin(t * 1.3) + 0.07 * r
	Roll = 0.04 * math.sin(t * 1.05)
	HeadUp = 0.06 * r
	HeadTurn = 0.12 * math.sin(t * 0.8) * (1 - r)
	WingZ = -0.2 + 0.2 * open + 0.07 * pulse * (1 - r) + 0.2 * r + 0.015 * q * r
	WingX = 0.1 * math.sin(t * 2.6 - 1.2)
	EarX = 0.1 * open + 0.08 * math.sin(t * 2.6 - 1.8) + 0.06 * r
	EarZ = -0.05 + 0.05 * open + 0.05 * math.sin(t * 2.6 - 0.7) + 0.1 * r
	TailX = -0.1 * open + 0.09 * math.sin(t * 2.6 - 2.4) - 0.14 * r
	TailY = 0.12 * math.sin(t * 1.2)
	uneven = 0.35
end

-- Breaks the surface leaning back, spreads its fins and roars forward.
POSES["Reefmane Sea Dragon"] = function(t: number, age: number, r: number, q: number, _calm: boolean)
	local open = ramp(age, 0.24, 0.5)
	local breach = 1 - ramp(age, 0.3, 0.7)
	Lift = 0.035 + 0.016 * math.sin(t * 1.8)
	Pitch = 0.2 * breach + 0.03 * math.sin(t * 1.4) - 0.13 * r
	Roll = 0.045 * math.sin(t * 1.1) * (1 - r)
	HeadUp = 0.1 * breach + 0.24 * r + 0.03 * math.sin(t * 1.4 - 0.9) + 0.02 * q * r
	HeadTurn = 0.16 * math.sin(t * 0.95) * (1 - r)
	HeadTilt = 0.05 * math.sin(t * 1.1 - 1)
	WingY = 0.4 * (1 - open)
	WingZ = -0.16 * (1 - open) + 0.11 * math.sin(t * 2.4) * (1 - r) + 0.21 * r + 0.015 * q * r
	WingX = 0.08 * math.sin(t * 2.4 - 1.3)
	EarZ = 0.12 * math.sin(t * 2.4 - 1.1) + 0.12 * r
	TailY = 0.24 * math.sin(t * 1.9)
	TailX = 0.06 * math.sin(t * 1.5) + 0.12 * r
	uneven = 0.3
end

-- Uncoils with folded wings, snaps all six open and strikes. Its tail rattles.
POSES["Tempest Serpent"] = function(t: number, age: number, r: number, q: number, calm: boolean)
	local open = ramp(age, 0.36, 0.5)
	local snap = math.exp(-math.max(age - 0.5, 0) * 6) * open -- a little too far, then back
	Lift = 0.006 * math.sin(t * 1.6)
	Spin = if calm then 0 else (1 - out(age, 0.6)) * -TAU * 0.6
	Pitch = 0.07 * (1 - r) + 0.03 * math.sin(t * 1.3) - 0.13 * r
	Roll = 0.05 * math.sin(t * 0.95) * (1 - r)
	HeadUp = -Pitch * 0.6 + 0.2 * r + 0.02 * q * r
	HeadTurn = 0.18 * math.sin(t * 0.95 - 0.6) * (1 - r)
	WingY = 0.65 * (1 - open) - 0.06 * snap
	WingZ = 0.12 * math.sin(t * 3) * open * (1 - r) + 0.17 * r + 0.08 * snap + 0.02 * q * r
	EarY = 0.5 * (1 - open)
	EarZ = 0.12 * math.sin(t * 3 - 1) * open * (1 - r) + 0.08 * r
	TailZ = math.sin(t * (if calm then 5 else 27)) * (0.03 + 0.05 * r)
	TailX = 0.06 * math.sin(t * 1.4)
	uneven = 0
end

-- time: of the intro; age: seconds since it rose; r: 0 to 1, how much it roars.
function IntroFinalePose.apply(rig: Rig, time: number, age: number, r: number, calm: boolean)
	Lift, Spin, Pitch, Roll, Rear, HeadUp, HeadTurn, HeadTilt, Jaw = 0, 0, 0, 0, 0, 0, 0, 0, 0
	EarX, EarY, EarZ, WingX, WingY, WingZ, TailX, TailY, TailZ, uneven = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
	local t = time * (if calm then 0.6 else 1) + rig.Seed
	local pose = POSES[rig.Name] or POSES["Tempest Serpent"]
	pose(t, age, if calm then r * CALM else r, if calm then 0 else math.sin(time * 34), calm)

	local height = rig.Height
	-- It leans over the middle of its feet, and rears up over its hind legs.
	local floor = Vector3.new(0, -height * 0.45, 0)
	local body = CFrame.new(0, Lift * height, 0) * CFrame.new(floor) * CFrame.Angles(Pitch, Spin, Roll) * CFrame.new(-floor)
	if Rear ~= 0 then
		local hind = Vector3.new(0, -height * 0.3, height * 0.16)
		body *= CFrame.new(hind) * CFrame.Angles(Rear, 0, 0) * CFrame.new(-hind)
	end
	local planted = body:Inverse()
	local front = planted:Lerp(CFrame.identity, math.clamp(Rear * 5, 0, 1)) -- its front legs come along
	local head = CFrame.Angles(HeadUp, HeadTurn, HeadTilt)
	local late = 1 - uneven * 0.25 * (1 + math.sin(t * 1.3)) -- so left and right are never the same
	local wingL, wingR = CFrame.Angles(WingX, WingY, -WingZ * late), CFrame.Angles(WingX, -WingY, WingZ)
	local earL, earR = CFrame.Angles(EarX * late, EarY, -EarZ), CFrame.Angles(EarX, -EarY, EarZ)
	local tail = CFrame.Angles(TailX, TailY, TailZ)
	local jaw = CFrame.new(0, -0.13 * rig.Scale * Jaw, 0) * CFrame.Angles(-0.05 * Jaw, 0, 0)

	for _, joint in rig.Joints do
		local kind = joint.Kind
		if kind == "Body" then
			joint.Weld.C0 = joint.Base * body
		elseif kind == "Front" then
			joint.Weld.C0 = front * joint.Base
		elseif kind == "Back" then
			joint.Weld.C0 = planted * joint.Base
		else
			local turn = if kind == "Head" then head
				elseif kind == "WingL" then wingL
				elseif kind == "WingR" then wingR
				elseif kind == "EarL" then earL
				elseif kind == "EarR" then earR
				elseif kind == "Tail" then tail
				else jaw
			joint.Weld.C0 = joint.To * turn * joint.From
		end
	end
end

return IntroFinalePose
