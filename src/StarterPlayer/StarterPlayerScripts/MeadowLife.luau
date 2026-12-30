--!strict
-- MeadowLife: everything that moves in the Meadow, on this client only.
-- See docs/AGENTS.md. MeadowBuilder tags the parts "MeadowMover" and says how
-- each one moves in its "Motion" attribute. They may arrive late or leave.
-- Every pose follows from the clock alone, so nothing drifts and all players
-- see the train at the same moment.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local LifeClock = require(script.Parent:WaitForChild("LifeClock"))
local VFX = require(script.Parent:WaitForChild("VFX"))

local MeadowLife = {}

local MAX_X, MIN_X = 500, -520 -- no movement while the camera is past these

-- The train: out of the left tunnel, over the bridge, into the right one.
local SPEED = 42
local LENGTH = 90 -- from the engine to the last wagon, a little over
local PAUSE = 7
local TUNNEL = 20 -- from where the train waits to the tunnel's mouth
local PUFF_LIFE = 3.2 -- seconds a puff of smoke lasts

local GREEN, RED = Color3.fromRGB(80, 255, 120), Color3.fromRGB(255, 70, 60)

type Mover = {
	Part: BasePart, Base: CFrame, Motion: string,
	Seed: number, Index: number, Side: number, Speed: number, Drop: number, Behind: number,
	Track: Vector3, Stack: Vector3,
}

local movers: { Mover } = {}
-- The same order as movers. Reused every frame.
local parts: { BasePart } = {}
local goals: { CFrame } = {}
-- Signals only change colour, so they are kept apart.
local signals: { BasePart } = {}
local signalGreen: boolean? = nil

-- Where a car is along the bridge at a time: waiting at one end, running, or
-- waiting at the other.
local function getTrainZ(now: number, track: Vector3, behind: number): number
	local cycle = (track.Z * 2 + LENGTH) / SPEED + PAUSE
	return math.clamp(now % cycle * SPEED - track.Z - behind, -track.Z, track.Z)
end

-- One loose flock, circling over the lane and both farms.
local function getBird(now: number, index: number): CFrame
	local angle = now * 0.17 - index * 0.055
	local across, along = math.sin(angle), math.cos(angle)
	local position = Vector3.new(
		48 + along * (74 + index % 3 * 9),
		139 + index % 4 * 3 + math.sin(now * 0.7 + index * 1.7) * 3,
		across * (112 + index % 2 * 14)
	)
	return CFrame.lookAlong(position, Vector3.new(-across * 74, math.cos(now * 0.7 + index * 1.7) * 8, along * 112)) * CFrame.Angles(0, 0, 0.22)
end

local function getGoal(mover: Mover, now: number, calm: number): CFrame
	local motion, base = mover.Motion, mover.Base
	local t = now + mover.Seed
	if motion == "Train" then
		local track = mover.Track
		local z = getTrainZ(now, track, mover.Behind)
		-- A light rattle from the rails
		local rattle = math.sin(z * 0.75 + mover.Behind) * calm
		return CFrame.new(track.X, track.Y + math.abs(rattle) * 0.25, z) * CFrame.Angles(0, math.pi, rattle * 0.014)
	elseif motion == "Puff" then
		local age = (now / PUFF_LIFE + mover.Seed) % 1
		local track, stack = mover.Track, mover.Stack
		local z = getTrainZ(now - age * PUFF_LIFE, track, 0) + stack.Z
		if math.abs(z) >= track.Z - TUNNEL then
			return CFrame.new(track.X, track.Y + 6, -track.Z) -- born in the tunnel: out of sight
		end
		return CFrame.new(track.X + math.sin(mover.Seed * 40) * 2 * age, track.Y + stack.Y + age * 21, z - age * 5)
			* CFrame.Angles(age * 1.5, mover.Seed * 9 + age * 2, 0)
	elseif motion == "Spin" then
		return base * CFrame.Angles(0, 0, now * mover.Speed % (math.pi * 2))
	elseif motion == "Sway" then
		return base * CFrame.Angles(math.sin(t * 1.1) * 0.035 * calm, 0, math.sin(t * 0.8 + 1) * 0.045 * calm)
	elseif motion == "Wave" then
		local reach = mover.Index
		return base * CFrame.new(0, 0, math.sin(now * 5 - reach * 0.9) * reach * 0.3 * calm) * CFrame.Angles(0, math.cos(now * 5 - reach * 0.9) * -0.4 * calm, 0)
	elseif motion == "Fall" then
		return base - Vector3.new(0, (now * 0.55 + mover.Seed) % 1 * mover.Drop, 0)
	elseif motion == "Bob" then
		return base + Vector3.new(0, math.sin(t * 3) * 0.4, 0)
	elseif motion == "Drift" then
		return base + Vector3.new(math.sin(now * 0.05 + mover.Seed) * 26, 0, 0)
	elseif motion == "Bird" then
		return getBird(now, mover.Index)
	elseif motion == "Wing" then
		local side = mover.Side
		-- Flaps for a while, then glides
		local flap = math.sin(now * 8 + mover.Index) * 0.55 * math.clamp(math.sin(now * 0.6 + mover.Index) * 2 + 1, 0.12, 1)
		return getBird(now, mover.Index) * CFrame.new(side * 0.8, 0.4, 0) * CFrame.Angles(0, 0, side * (flap + 0.1)) * CFrame.new(side * 2.9, 0, 0)
	end
	return base
end

-- Puffs grow, then shrink away. The other parts keep their size.
local function sizePuff(mover: Mover, now: number)
	local age = (now / PUFF_LIFE + mover.Seed) % 1
	mover.Part.Size = Vector3.one * (if age < 0.35 then 3 + age * 11 else 6.85 * math.max((1 - age) / 0.65, 0.05))
end

-- Rest poses, so a part that leaves and comes back does not start mid-swing.
local rest: { [Instance]: CFrame } = setmetatable({}, { __mode = "k" }) :: any

local function add(item: Instance)
	if not item:IsA("BasePart") then
		return
	end
	local motion = item:GetAttribute("Motion")
	if motion == "Signal" then
		table.insert(signals, item)
		signalGreen = nil
		return
	end
	local base = rest[item] or item.CFrame
	rest[item] = base
	table.insert(movers, {
		Part = item, Base = base, Motion = motion or "",
		Seed = item:GetAttribute("Seed") or 0, Index = item:GetAttribute("Index") or 0, Side = item:GetAttribute("Side") or 1,
		Speed = item:GetAttribute("Speed") or 0, Drop = item:GetAttribute("Drop") or 0, Behind = item:GetAttribute("Behind") or 0,
		Track = item:GetAttribute("Track") or Vector3.zero, Stack = item:GetAttribute("Stack") or Vector3.zero,
	})
	table.insert(parts, item)
	table.insert(goals, base)
end

local function remove(item: Instance)
	for index, mover in movers do
		if mover.Part == item then
			table.remove(movers, index)
			table.remove(parts, index)
			table.remove(goals, index)
			return
		end
	end
	local index = table.find(signals, item :: BasePart)
	if index then
		table.remove(signals, index)
	end
end

function MeadowLife.start()
	CollectionService:GetInstanceAddedSignal("MeadowMover"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("MeadowMover"):Connect(remove)
	for _, item in CollectionService:GetTagged("MeadowMover") do
		add(item)
	end

	local frame = 0
	local calm = 1
	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera or #movers == 0 then
			return
		end
		local x = camera.CFrame.X
		if x > MAX_X or x < MIN_X then
			return
		end
		frame += 1
		if frame % 60 == 1 then
			calm = if VFX.calm() then 0.3 else 1
		end
		local now = LifeClock.now("MeadowMover")
		for index, mover in movers do
			goals[index] = getGoal(mover, now, calm)
			if mover.Motion == "Puff" and frame % 2 == 0 then
				sizePuff(mover, now)
			end
		end
		workspace:BulkMoveTo(parts, goals, Enum.BulkMoveMode.FireCFrameChanged)

		-- Green from the moment the engine leaves until the last wagon is in
		local running = false
		for _, mover in movers do
			if mover.Motion == "Train" and math.abs(getTrainZ(now, mover.Track, mover.Behind)) < mover.Track.Z then
				running = true
				break
			end
		end
		if running ~= signalGreen then
			signalGreen = running
			for _, lamp in signals do
				lamp.Color = if running then GREEN else RED
			end
		end
	end)
end

return MeadowLife
