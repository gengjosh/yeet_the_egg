--!strict
-- RainbowLife: everything that moves in the Rainbow, on this client only.
-- RainbowBuilder tags the parts "RainbowMover" and says in attributes how each
-- one moves. The coaster's track is a table that the builder worked out once and
-- wrote on the part tagged "RainbowTrack":
--   Length, Count     studs round the circuit, and how many points
--   P0, P1 ...        CFrames on top of the rails, evenly spaced, nose forward
--   Lap, Ticks        seconds for one lap, and how many clock points
--   S0, S1 ...        how far a train has come at each clock point
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local LifeKit = require(script.Parent:WaitForChild("LifeKit"))

local RainbowLife = {}

local TURN = math.pi * 2
local SIGHT = 700 -- how far outside the biome the camera still sees it
local REACH = 330 -- small things further away than this rest

-- THE TRACK -------------------------------------------------------------------
local length, count, lap, ticks = 0, 0, 0, 0
local places: { Vector3 } = {}
local looks: { Vector3 } = {}
local ups: { Vector3 } = {}
local clock: { number } = {}

local function readTrack(item: Instance)
	local data: { [string]: any } = item:GetAttributes()
	for index = 0, data.Count - 1 do
		local at: CFrame = data[`P{index}`]
		places[index + 1], looks[index + 1], ups[index + 1] = at.Position, at.LookVector, at.UpVector
	end
	for index = 0, data.Ticks - 1 do
		clock[index + 1] = data[`S{index}`]
	end
	length, count, lap, ticks = data.Length, data.Count, data.Lap, data.Ticks
end

-- A clock point, also before the first and after the last one.
local function getTick(index: number): number
	return clock[index % ticks + 1] + index // ticks * length
end

-- How far a train has come. A smooth curve through the clock points, so the
-- speed never jumps.
local function getDistance(now: number, phase: number): number
	local at = (now / lap + phase) % 1 * ticks
	local index = math.floor(at)
	local t = at - index
	local a, b, c, d = getTick(index - 1), getTick(index), getTick(index + 1), getTick(index + 2)
	return b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)))
end

local function getPlace(distance: number): CFrame
	local at = distance % length / length * count
	local index = math.floor(at)
	local t = at - index
	local from, to = index % count + 1, (index + 1) % count + 1
	return CFrame.lookAlong(places[from]:Lerp(places[to], t), looks[from]:Lerp(looks[to], t), ups[from]:Lerp(ups[to], t))
end

-- POSES -----------------------------------------------------------------------
local function pose(mover: LifeKit.Mover, now: number, calm: number): CFrame
	local motion, base, data, t = mover.Motion, mover.Base, mover.Data, now + mover.Seed
	if motion == "Car" then
		if count == 0 then
			return base -- the track has not arrived yet
		end
		return getPlace(getDistance(now, data.Phase) - data.Behind)
	elseif motion == "Turn" then -- like a carousel
		return base * CFrame.Angles(0, now * data.Speed % TURN, 0)
	elseif motion == "Spin" then -- like a wheel
		return base * CFrame.Angles(0, 0, t * data.Speed % TURN)
	elseif motion == "Horse" then
		return base * CFrame.Angles(0, now * data.Speed % TURN, 0) * CFrame.new(0, math.sin(now * 2.2 + mover.Seed) * 1.5, 0)
	elseif motion == "Cabin" then -- round with the wheel, but always upright
		local angle, radius = data.Angle, data.Radius
		local turned = angle + now * data.Speed % TURN
		return base
			* CFrame.new((math.cos(turned) - math.cos(angle)) * radius, (math.sin(turned) - math.sin(angle)) * radius, 0)
			* CFrame.Angles(0, 0, math.sin(t * 1.3) * 0.08 * calm)
	elseif motion == "Flag" then
		local reach = data.Reach
		return base * CFrame.new(-reach, 0, 0) * CFrame.Angles(0, math.sin(t * 3.4) * 0.4 * calm, math.sin(t * 2.3) * 0.06 * calm) * CFrame.new(reach, 0, 0)
	elseif motion == "Balloon" then -- sways around the foot of its strings
		return base * CFrame.Angles(math.sin(t * 0.9) * 0.05 * calm, 0, math.sin(t * 1.2 + 1) * 0.09 * calm) * CFrame.new(0, math.sin(t * 1.6) * 0.4 * calm, 0)
	elseif motion == "Float" then
		return base * CFrame.new(math.sin(t * 0.11) * 16, math.sin(t * 0.5) * 3, 0) * CFrame.Angles(0, t * 0.12 % TURN, 0)
	elseif motion == "Drift" then
		return base + Vector3.new(math.sin(t * 0.07) * 24, math.sin(t * 0.4) * 1.5, 0)
	end
	return base
end

function RainbowLife.start()
	CollectionService:GetInstanceAddedSignal("RainbowTrack"):Connect(readTrack)
	for _, item in CollectionService:GetTagged("RainbowTrack") do
		readTrack(item)
	end
	local biome, scale = GameConfig.Biomes[5], GameConfig.MetersPerStud
	LifeKit.run("RainbowMover", biome.Start / scale - SIGHT, biome.End / scale + SIGHT, REACH, pose)
end

return RainbowLife
