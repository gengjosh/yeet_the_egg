--!strict
-- ForestLife: everything that moves in the Forest, on this client only.
-- ForestBuilder tags the parts "ForestMover"; their attributes say how they
-- move. See docs/AGENTS.md and LifeKit.
local LifeKit = require(script.Parent:WaitForChild("LifeKit"))

local ForestLife = {}

local MIN_X, MAX_X = -150, 900 -- nothing moves while the camera is past these
local REACH = 135

local TAU = math.pi * 2
local FALL_SPEED = 26 -- studs a second down a weir

-- One loose flock, circling over the lane.
local function getBird(mover: LifeKit.Mover, now: number): CFrame
	local data = mover.Data
	local index: number, wide: number, deep: number = data.Index, data.Wide, data.Deep
	local angle = now * 0.15 + mover.Seed - index * 0.09
	local across, along = math.sin(angle), math.cos(angle)
	local beat = now * 0.7 + index * 1.7
	local position = mover.Base.Position + Vector3.new(along * (wide + index % 3 * 8), math.sin(beat) * 3 + index % 2 * 4, across * (deep + index % 2 * 12))
	return CFrame.lookAlong(position, Vector3.new(-across * wide, math.cos(beat) * 8, along * deep)) * CFrame.Angles(0, 0, 0.22)
end

local function pose(mover: LifeKit.Mover, now: number, calm: number): CFrame
	local motion, base, data, seed = mover.Motion, mover.Base, mover.Data, mover.Seed
	if motion == "Flow" then
		-- Down one stretch of river, then over its weir. It starts and ends
		-- under the churning foam, so nobody sees it jump back.
		local run: number, drop: number, speed: number = data.Run, data.Drop, data.Speed
		local runTime, dropTime = run / speed, drop / FALL_SPEED
		local t = (now + seed * (runTime + dropTime)) % (runTime + dropTime)
		if t < runTime then
			local along = t * speed
			local bob = math.sin(now * 2 + seed * 40) * 0.12
			-- Long things come up from below and dive before the end
			local sink: number = data.Sink
			local under = math.max(1 - along / 14, (along - run) / 14 + 1, 0) * sink
			return base * CFrame.new(-along, bob - under, 0) * CFrame.Angles(0, math.sin(now * 0.5 + seed * 20) * 0.12, 0)
		end
		return base * CFrame.new(-run - 0.7, (runTime - t) * FALL_SPEED, 0)
	elseif motion == "Fall" then
		local rate: number, drop: number = data.Rate, data.Drop
		local fallen = (now * rate + seed) % 1
		return base - Vector3.new(0, fallen * drop, 0)
	elseif motion == "Churn" then
		return base * CFrame.new(0, math.sin(now * 4 + seed) * 0.5, 0) * CFrame.Angles(0, math.sin(now * 1.3 + seed) * 0.4, 0)
	elseif motion == "Spin" then
		local speed: number = data.Speed
		return base * CFrame.Angles(0, 0, now * speed % TAU)
	elseif motion == "Leaf" then
		-- Out of a crown, to and fro, and into the ground
		local rate: number, drop: number, toward: number = data.Rate, data.Drop, data.Toward
		local fallen = (now * rate + seed) % 1
		local swing = fallen * 22 + seed * 9
		return CFrame.new(base.X + math.sin(swing) * 3.5, base.Y - fallen * drop + math.cos(swing * 2) * 0.8, base.Z + toward * fallen)
			* CFrame.Angles(math.sin(swing) * 0.7, seed * 7 + fallen * 5, math.cos(swing) * 0.8)
	elseif motion == "Sway" then
		return base * CFrame.Angles(math.sin(now * 0.9 + seed) * 0.03 * calm, 0, math.sin(now * 0.7 + seed * 2) * 0.045 * calm)
	elseif motion == "Swing" then
		return base * CFrame.Angles(math.sin(now * 1.3 + seed) * 0.1 * calm, 0, math.sin(now * 1.7 + seed * 2) * 0.17 * calm)
	elseif motion == "Firefly" then
		return base * CFrame.new(math.sin(now * 0.6 + seed) * 4, math.sin(now * 0.9 + seed * 3) * 2.5, math.cos(now * 0.45 + seed * 2) * 2)
	elseif motion == "Hop" then
		-- There and back, turning round at both ends
		local run: number, hops: number, height: number, period: number = data.Run, data.Hops, data.Height, data.Period
		local t = (now / period + seed) % 1 * 2
		local way = t % 1
		local gone = math.min(way / 0.8, 1)
		local yaw = math.clamp((way - 0.86) / 0.14, 0, 1) * math.pi
		local up = math.abs(math.sin(gone * hops * math.pi))
		local pitch = math.cos(gone * hops * math.pi * 2) * (if gone < 1 then 0.16 else 0)
		if t < 1 then
			return base * CFrame.new(0, up * height, -gone * run) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
		end
		return base * CFrame.new(0, up * height, (gone - 1) * run) * CFrame.Angles(0, math.pi + yaw, 0) * CFrame.Angles(pitch, 0, 0)
	elseif motion == "Bird" then
		return getBird(mover, now)
	elseif motion == "Wing" then
		local side: number, index: number = data.Side, data.Index
		-- Flaps for a while, then glides
		local flap = math.sin(now * 8 + index) * 0.55 * math.clamp(math.sin(now * 0.6 + index) * 2 + 1, 0.12, 1)
		return getBird(mover, now) * CFrame.new(side * 0.8, 0.4, 0) * CFrame.Angles(0, 0, side * (flap + 0.1)) * CFrame.new(side * 2.9, 0, 0)
	end
	return base
end

function ForestLife.start()
	LifeKit.run("ForestMover", MIN_X, MAX_X, REACH, pose)
end

return ForestLife
