--!strict
-- SavannaLife: everything that moves in the Savanna, on this client only.
-- See docs/AGENTS.md. SavannaBuilder tags the parts "SavannaMover" and says how
-- each one moves in its attributes. Every pose follows from the clock alone.
local LifeKit = require(script.Parent:WaitForChild("LifeKit"))

type Mover = LifeKit.Mover

local SavannaLife = {}

local MIN_X, MAX_X = 100, 1650 -- no movement while the camera is past these
local REACH = 130 -- small things farther than this rest; balloons never do
local TURN = math.pi * 2

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- How far up the balloon of the landing field is: 0 on the ground, 1 at the top.
local function getLift(turn: number): number
	if turn < 0.14 then
		return 0
	elseif turn < 0.46 then
		return smooth((turn - 0.14) / 0.32)
	elseif turn < 0.62 then
		return 1
	elseif turn < 0.94 then
		return 1 - smooth((turn - 0.62) / 0.32)
	end
	return 0
end

local function getBalloon(data: { [string]: any }, now: number, calm: number): CFrame
	local seed = data.Seed
	local turn = (now / data.Period + seed) % 1
	local angle, phase = turn * TURN, seed * 20
	local centre: Vector3 = data.Centre
	local lift = data.Lift
	if lift > 0 then
		-- Up and down over its landing circle, and still while it stands there
		local up = getLift(turn)
		return CFrame.new(
			centre.X + math.sin(angle) * data.Rx * up,
			centre.Y + (lift + math.sin(now * 0.7) * 1.5) * up,
			centre.Z + math.sin(angle * 2) * data.Rz * up
		) * CFrame.Angles(math.sin(now * 0.5) * 0.03 * up * calm, up * 2.4, math.sin(now * 0.4) * 0.03 * up * calm)
	end
	return CFrame.new(
		centre.X + math.cos(angle) * data.Rx,
		centre.Y + math.sin(now * 0.6 + phase) * 2.4,
		centre.Z + math.sin(angle) * data.Rz
	) * CFrame.Angles(math.sin(now * 0.45 + phase) * 0.03 * calm, (now * 0.09 + phase) % TURN, math.sin(now * 0.37 + phase) * 0.03 * calm)
end

-- Elephants plod round an oval, looking where they go.
local function getWalk(data: { [string]: any }, now: number): CFrame
	local angle = (now / data.Period + data.Seed) % 1 * TURN
	local centre: Vector3 = data.Centre
	local across, along = math.sin(angle), math.cos(angle)
	return CFrame.lookAlong(
		Vector3.new(centre.X + along * data.Rx, centre.Y + math.abs(math.sin(now * 2.2)) * 0.25 * data.Scale, centre.Z + across * data.Rz),
		Vector3.new(-across * data.Rx, 0, along * data.Rz)
	) * CFrame.Angles(0, 0, math.sin(now * 2.2) * data.Waddle)
end

local function getBird(data: { [string]: any }, now: number): CFrame
	local index: number = data.Index
	local angle = now * 0.2 + data.Seed - index * 0.16
	local across, along = math.sin(angle), math.cos(angle)
	local centre: Vector3 = data.Centre
	local wave = now * 0.7 + index * 1.7
	return CFrame.lookAlong(
		Vector3.new(centre.X + along * (62 + index * 5), centre.Y + index * 3 + math.sin(wave) * 3, centre.Z + across * (48 + index * 4)),
		Vector3.new(-across * 62, math.cos(wave) * 6, along * 48)
	) * CFrame.Angles(0, 0, 0.22)
end

local function pose(mover: Mover, now: number, calm: number): CFrame
	local motion, base, data = mover.Motion, mover.Base, mover.Data
	local t = now + mover.Seed
	if motion == "Balloon" then
		return getBalloon(data, now, calm)
	elseif motion == "Flame" then
		-- The pilot pulls for a while, then lets go: the flame sinks into the burner.
		local pull = math.clamp(math.sin(now * 0.9 + mover.Seed * 20) * 3 + 1.4, -0.6, 1)
		local leap = pull * 1.6 + math.sin(now * 23 + mover.Seed * 9) * 0.35 * calm
		return getBalloon(data, now, calm) * CFrame.new(data.Offset + Vector3.new(0, leap * data.Scale, 0)) * CFrame.Angles(0, now * 5 % TURN, 0)
	elseif motion == "Sway" then
		return base * CFrame.Angles(math.sin(t * 1.3) * 0.08 * calm, 0, math.sin(t * 1.7 + 1) * 0.13 * calm)
	elseif motion == "Walk" then
		return getWalk(data, now)
	elseif motion == "Leg" then
		return getWalk(data, now) * CFrame.new(data.Offset) * CFrame.Angles(math.sin(now * 2.2 + data.Beat) * 0.38, 0, 0)
	elseif motion == "Trunk" then
		return getWalk(data, now) * CFrame.new(data.Offset) * CFrame.Angles(0.12 + math.sin(t * 0.9) * 0.26, 0, math.sin(t * 1.4) * 0.3)
	elseif motion == "Nod" then
		-- Mostly up and looking around, now and then down for a bite
		local dip = math.max(math.sin(t * 0.42), 0) ^ 2
		return base * CFrame.Angles(-0.16 - dip * 1.15, math.sin(t * 0.6) * 0.3 * (1 - dip), 0)
	elseif motion == "Tumble" then
		local along = (math.sin(t * 0.33) + math.sin(t * 0.79 + 1) * 0.3) / 1.3 * data.Reach
		local radius = data.Radius
		return (base + Vector3.new(along, math.abs(math.sin(t * 2.1)) * 1.6 * calm, 0)) * CFrame.Angles(0, 0, -along / radius)
	elseif motion == "Bird" then
		return getBird(data, now)
	elseif motion == "Wing" then
		local side, index = data.Side, data.Index
		-- Flaps for a while, then glides
		local flap = math.sin(now * 8 + index) * 0.55 * math.clamp(math.sin(now * 0.6 + index) * 2 + 1, 0.12, 1)
		return getBird(data, now) * CFrame.new(side * 0.8, 0.5, 0) * CFrame.Angles(0, 0, side * (flap + 0.1)) * CFrame.new(side * 3.6, 0, 0)
	elseif motion == "Wave" then
		local reach = data.Index
		return base * CFrame.new(0, 0, math.sin(now * 5 - reach * 0.9) * reach * 0.3 * calm) * CFrame.Angles(0, math.cos(now * 5 - reach * 0.9) * -0.4 * calm, 0)
	elseif motion == "Fall" then
		return base - Vector3.new(0, (now * 0.6 + mover.Seed) % 1 * data.Drop, 0)
	elseif motion == "Bob" then
		return base + Vector3.new(0, math.sin(t * 1.6) * 0.4, 0)
	elseif motion == "Flicker" then
		return base * CFrame.new(0, math.sin(t * 11) * 0.4 * calm, 0) * CFrame.Angles(0, t * 2 % TURN, 0)
	elseif motion == "Pop" then
		-- Down in the hole for a moment, then up again
		local up = math.clamp(math.sin(t * 0.7) * 4 + 2.6, 0, 1)
		return base * CFrame.new(0, (up - 1) * 6.2, 0) * CFrame.Angles(0, math.sin(t * 1.1) * 0.8, 0)
	end
	return base
end

function SavannaLife.start()
	LifeKit.run("SavannaMover", MIN_X, MAX_X, REACH, pose)
end

return SavannaLife
