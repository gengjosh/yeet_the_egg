--!strict
-- SnowLife: everything that moves in the Snow, on this client only.
-- See docs/AGENTS.md. SnowBuilder tags the parts "SnowMover" and describes them
-- in attributes; every pose follows from the clock alone.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local LifeKit = require(script.Parent:WaitForChild("LifeKit"))

local SnowLife = {}

local MIN_X, MAX_X = 500, 3000 -- the lines are in sight from the neighbours
local REACH = 230
local PUFF_LIFE = 4.5 -- seconds a puff of smoke lasts
local TURN = math.pi * 2

type Mover = LifeKit.Mover

-- CABLE CARS --------------------------------------------------------------------
-- A line is a loop: out along one cable, half a turn round the wheel inside the
-- station, back along the other cable, and half a turn inside the first one.
type Track = {
	X: { number }, Y: { number }, Z: { number }, -- corners of the cable
	At: { number }, -- how far along each corner is
	Count: number, Length: number, Gap: number,
	Dir: Vector3, Side: Vector3, First: Vector3, Last: Vector3,
}
local tracks: { [string]: Track } = {}

-- Must bend the cable exactly as buildLine in SnowBuilder does.
local function readTrack(data: { [string]: any }): Track
	local first: Vector3, last: Vector3 = data.P1, data[`P{data.Points}`]
	local dir = (Vector3.new(last.X, 0, last.Z) - Vector3.new(first.X, 0, first.Z)).Unit
	local track: Track = {
		X = { first.X }, Y = { first.Y }, Z = { first.Z }, At = { 0 },
		Count = 1, Length = 0, Gap = data.Gap,
		Dir = dir, Side = Vector3.new(-dir.Z, 0, dir.X), First = first, Last = last,
	}
	local before = first
	for span = 1, data.Points - 1 do
		local from: Vector3, to: Vector3 = data[`P{span}`], data[`P{span + 1}`]
		for step = 1, data.Bends do
			local t = step / data.Bends
			local corner = from:Lerp(to, t) - Vector3.new(0, 4 * data.Sag * t * (1 - t), 0)
			track.Length += (corner - before).Magnitude
			track.Count += 1
			track.X[track.Count], track.Y[track.Count], track.Z[track.Count] = corner.X, corner.Y, corner.Z
			track.At[track.Count] = track.Length
			before = corner
		end
	end
	return track
end

local function getCable(track: Track, distance: number): Vector3
	local low, high = 1, track.Count
	while high - low > 1 do
		local middle = (low + high) // 2
		if track.At[middle] <= distance then
			low = middle
		else
			high = middle
		end
	end
	local t = (distance - track.At[low]) / (track.At[high] - track.At[low])
	return Vector3.new(
		track.X[low] + (track.X[high] - track.X[low]) * t,
		track.Y[low] + (track.Y[high] - track.Y[low]) * t,
		track.Z[low] + (track.Z[high] - track.Z[low]) * t
	)
end

local function poseCabin(mover: Mover, now: number, calm: number): CFrame
	local data = mover.Data
	local track = tracks[data.Line]
	if not track then
		track = readTrack(data)
		tracks[data.Line] = track
	end
	local length, gap, dir, side = track.Length, track.Gap, track.Dir, track.Side
	local half = length + math.pi * gap
	local s = (now * data.Speed + mover.Seed * half * 2) % (half * 2)
	local position: Vector3, heading: Vector3
	if s < length then
		position, heading = getCable(track, s) + side * gap, dir
	elseif s < half then
		local angle = (s - length) / gap
		position = track.Last + side * (gap * math.cos(angle)) + dir * (gap * math.sin(angle))
		heading = dir * math.cos(angle) - side * math.sin(angle)
	elseif s < half + length then
		position, heading = getCable(track, length - (s - half)) - side * gap, -dir
	else
		local angle = (s - half - length) / gap
		position = track.First - side * (gap * math.cos(angle)) - dir * (gap * math.sin(angle))
		heading = side * math.sin(angle) - dir * math.cos(angle)
	end
	-- Hangs upright from the cable and swings a little about it
	local t = now + mover.Seed * 60
	return CFrame.lookAlong(position, heading) * CFrame.Angles(math.sin(t * 1.1) * 0.03 * calm, 0, math.sin(t * 0.8) * 0.035 * calm)
end

-- SKIERS --------------------------------------------------------------------------
-- Down the piste in wide turns, from inside the hut on top into the one below.
local function getSkier(data: { [string]: any }, distance: number, seed: number): Vector3
	local top: Vector3, bottom: Vector3 = data.Top, data.Bottom
	local flat: number = data.Flat -- level run at both ends
	local slope = (bottom - top).Magnitude
	local s = math.clamp(distance, 0, slope + flat * 2)
	local out = math.sign(bottom.Z - top.Z)
	if s < flat then
		return top - Vector3.new(0, 0, out * (flat - s))
	elseif s > flat + slope then
		return bottom + Vector3.new(0, 0, out * (s - flat - slope))
	end
	local t = (s - flat) / slope
	return top:Lerp(bottom, t) + Vector3.new(math.sin(t * TURN * 1.5 + seed * 2) * data.Width * math.sin(t * math.pi), 0, 0)
end

local function poseSkier(mover: Mover, now: number): CFrame
	local data = mover.Data
	local s = (now / data.Time + mover.Seed) % 1 * data.Reach
	local here, ahead = getSkier(data, s, mover.Seed), getSkier(data, s + 1.5, mover.Seed)
	if (ahead - here).Magnitude < 0.1 then
		return CFrame.new(here) -- waiting inside the lower hut
	end
	return CFrame.lookAt(here, ahead)
end

-- Down the ramp, through the air, down the landing hill and into the snow tunnel.
local function getJumper(data: { [string]: any }, t: number): Vector3
	if t < 0.36 then
		local s = (t / 0.36) ^ 1.5 * 3 -- gathers speed
		if s < 1 then
			return data.R1:Lerp(data.R2, s)
		elseif s < 2 then
			return data.R2:Lerp(data.R3, s - 1)
		end
		return data.R3:Lerp(data.R4, math.min(s - 2, 1))
	elseif t < 0.58 then
		local s = (t - 0.36) / 0.22
		return data.R4:Lerp(data.Land, s) + Vector3.new(0, s * (1 - s) * 34, 0)
	elseif t < 0.76 then
		return data.Land:Lerp(data.Run, (t - 0.58) / 0.18)
	end
	return data.Run:Lerp(data.Out, math.min((t - 0.76) / 0.08, 1))
end

local function poseJumper(mover: Mover, now: number): CFrame
	local t = (now / mover.Data.Time + mover.Seed) % 1
	local here, ahead = getJumper(mover.Data, t), getJumper(mover.Data, t + 0.01)
	if (ahead - here).Magnitude < 0.05 then
		return CFrame.new(here)
	end
	return CFrame.lookAt(here, ahead)
end

-- BIRDS -----------------------------------------------------------------------------
local function getBird(mover: Mover, now: number): CFrame
	local data = mover.Data
	local center: Vector3, index: number = data.Center, data.Index
	local angle = now * 0.16 - index * 0.11
	local bob = now * 0.7 + index * 1.7
	local position = center + Vector3.new(math.cos(angle) * (70 + index % 3 * 9), index % 4 * 3 + math.sin(bob) * 3, math.sin(angle) * (105 + index % 2 * 14))
	return CFrame.lookAlong(position, Vector3.new(-math.sin(angle) * 70, math.cos(bob) * 8, math.cos(angle) * 105)) * CFrame.Angles(0, 0, 0.22)
end

-- ALL MOTIONS -------------------------------------------------------------------------
local function pose(mover: Mover, now: number, calm: number): CFrame
	local motion, base, data = mover.Motion, mover.Base, mover.Data
	local t = now + mover.Seed
	if motion == "Cabin" then
		return poseCabin(mover, now, calm)
	elseif motion == "Turn" then
		return base * CFrame.Angles(0, now * data.Speed % TURN, 0)
	elseif motion == "Skier" then
		return poseSkier(mover, now)
	elseif motion == "Jumper" then
		return poseJumper(mover, now)
	elseif motion == "Ride" then
		-- One way along the wall, from tunnel to tunnel
		local x = (now * data.Speed / data.Length + mover.Seed) % 1 * data.Length
		local bump = math.sin(x * 0.5) * calm
		return base * CFrame.new(0, math.abs(bump) * data.Hop, -x) * CFrame.Angles(bump * 0.03, 0, math.sin(x * 0.31) * 0.03 * calm)
	elseif motion == "Puff" then
		local age = (now / PUFF_LIFE + mover.Seed) % 1
		return base * CFrame.new(age * age * 9, age * 20, math.sin(mover.Seed * 40) * 2 * age) * CFrame.Angles(age * 1.5, mover.Seed * 9 + age * 2, 0)
	elseif motion == "Wave" then
		return base * CFrame.Angles(0, math.sin(t * 2.6) * 0.3 * calm, math.sin(t * 3.7) * 0.05 * calm)
	elseif motion == "Arm" then
		-- Waves for a while, then rests with the arm up
		return base * CFrame.Angles(0, 0, math.sin(now * 4) * 0.3 * math.clamp(math.sin(now * 0.7) * 3 + 1, 0, 1) * calm)
	elseif motion == "Waddle" then
		-- To and fro along the wall, turning at both ends
		local swing = t * 0.45
		local way = math.clamp(math.cos(swing) * 6, -1, 1)
		return base * CFrame.new(math.sin(swing) * data.Range, 0, 0) * CFrame.Angles(0, -way * math.pi / 2, math.sin(t * 9) * 0.12 * calm)
	elseif motion == "Float" then
		return base * CFrame.new(0, math.sin(t * 0.9) * 2, 0) * CFrame.Angles(0, t * 0.5 % TURN, 0)
	elseif motion == "Bird" then
		return getBird(mover, now)
	elseif motion == "Wing" then
		local side: number, index: number = data.Side, data.Index
		local flap = math.sin(now * 8 + index) * 0.55 * math.clamp(math.sin(now * 0.6 + index) * 2 + 1, 0.12, 1)
		return getBird(mover, now) * CFrame.new(side * 0.8, 0.4, 0) * CFrame.Angles(0, 0, side * (flap + 0.1)) * CFrame.new(side * 2.9, 0, 0)
	end
	return base
end

-- Puffs grow, then shrink away before they start again in the chimney.
local function runPuffs()
	local puffs: { [BasePart]: number } = {}
	local function add(item: Instance)
		if item:IsA("BasePart") then
			puffs[item] = item:GetAttribute("Seed") or 0
		end
	end
	CollectionService:GetInstanceAddedSignal("SnowPuff"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("SnowPuff"):Connect(function(item)
		puffs[item :: BasePart] = nil
	end)
	for _, item in CollectionService:GetTagged("SnowPuff") do
		add(item)
	end
	local wait = 0
	RunService.Heartbeat:Connect(function(dt)
		wait += dt
		local camera = workspace.CurrentCamera
		if wait < 0.1 or not camera then
			return
		end
		wait = 0
		local x, now = camera.CFrame.X, workspace:GetServerTimeNow()
		if x < MIN_X or x > MAX_X then
			return
		end
		for puff, seed in puffs do
			if math.abs(puff.Position.X - x) < REACH then
				local age = (now / PUFF_LIFE + seed) % 1
				puff.Size = Vector3.one * (if age < 0.4 then 2 + age * 9 else 5.6 * math.max((1 - age) / 0.6, 0.05))
			end
		end
	end)
end

function SnowLife.start()
	LifeKit.run("SnowMover", MIN_X, MAX_X, REACH, pose)
	runPuffs()
end

return SnowLife
