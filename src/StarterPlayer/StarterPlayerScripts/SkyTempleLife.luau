--!strict
-- SkyTempleLife: everything that moves in the Sky Temple, on this client only.
-- SkyTempleBuilder tags the parts "SkyTempleMover" and says how each one moves in
-- its attributes; LifeKit calls getPose for the ones near the camera.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Audio = require(script.Parent:WaitForChild("Audio"))
local Flight = require(script.Parent:WaitForChild("Flight"))
local LifeKit = require(script.Parent:WaitForChild("LifeKit"))

local SkyTempleLife = {}

local LANE_END = 9750 -- where the map ends; the metres of the last biome go further
local X0, X1 = GameConfig.Biomes[9].Start / GameConfig.MetersPerStud, LANE_END
local TAU = math.pi * 2

-- THE PROCESSION goes round a long loop over the lane, shaped like a running track:
-- two straights and two half circles. A loop has no end, so nothing ever jumps.
-- Barges and dragon go opposite ways, the dragon below the barges. Neither may
-- come lower than y 96 over the lane; the golden bridge and gateway stay under y 122.
local FROM_X, TO_X, RADIUS = X0 + 190, X1 - 110, 56
local STRAIGHT = TO_X - FROM_X
local BEND = math.pi * RADIUS
local LOOP = (STRAIGHT + BEND) * 2
local BARGE_SPEED, DRAGON_SPEED = 15, 46 -- studs a second
local DRAGON_WAVES, DRAGON_ROLLS = 9, 14 -- whole numbers, so the loop closes

-- A point of the track, `wide` studs outside its middle line
local function getTrack(at: number, y: number, wide: number): Vector3
	local s, r = at % LOOP, RADIUS + wide
	if s < STRAIGHT then
		return Vector3.new(FROM_X + s, y, -r)
	elseif s < STRAIGHT + BEND then
		local angle = (s - STRAIGHT) / RADIUS
		return Vector3.new(TO_X + math.sin(angle) * r, y, -math.cos(angle) * r)
	elseif s < STRAIGHT * 2 + BEND then
		return Vector3.new(TO_X - (s - STRAIGHT - BEND), y, r)
	end
	local angle = (s - STRAIGHT * 2 - BEND) / RADIUS
	return Vector3.new(FROM_X - math.sin(angle) * r, y, math.cos(angle) * r)
end

local function getDragon(at: number): Vector3
	local turn = at / LOOP * TAU
	return getTrack(at, 136 + math.sin(turn * DRAGON_ROLLS) * 8, math.sin(turn * DRAGON_WAVES) * 26 - 22)
end

local function getPose(mover: LifeKit.Mover, now: number, calm: number): CFrame
	local motion, base, data = mover.Motion, mover.Base, mover.Data
	local t = now + mover.Seed
	if motion == "Turn" then
		return base * CFrame.Angles(0, (now * data.Speed + mover.Seed) % TAU, 0)
	elseif motion == "Fall" then
		return base - Vector3.new(0, (now * data.Speed + mover.Seed) % 1 * data.Reach, 0)
	elseif motion == "Dragon" then
		local at = now * DRAGON_SPEED % LOOP - data.Lag
		return CFrame.lookAt(getDragon(at), getDragon(at + 12)) * CFrame.Angles(0, 0, math.sin(now * 0.9 - data.Lag * 0.02) * 0.12 * calm)
	elseif motion == "Barge" then
		local at = mover.Seed * LOOP - now * BARGE_SPEED % LOOP
		local y = 173 + math.sin(now * 0.5 + mover.Seed * 9) * 2.5 * calm
		return CFrame.lookAt(getTrack(at, y, 0), getTrack(at - 14, y, 0)) * CFrame.Angles(math.sin(now * 0.6 + mover.Seed * 7) * 0.03 * calm, 0, math.sin(now * 0.45 + mover.Seed * 5) * 0.05 * calm)
	elseif motion == "Bob" then
		return base + Vector3.new(0, math.sin(t * data.Speed) * data.Reach, 0)
	elseif motion == "Swing" then
		return base * CFrame.Angles(0, 0, math.sin(t * data.Speed) * data.Reach * calm)
	elseif motion == "Sway" then
		return base * CFrame.Angles((math.sin(t * 1.3) * 0.07 + 0.06) * calm, math.sin(t * 0.7) * 0.16 * calm, 0)
	elseif motion == "Drift" then
		return base + Vector3.new(math.sin(t * data.Speed) * data.Reach, 0, 0)
	elseif motion == "Petal" then
		-- Starts inside the crown and ends inside the clouds at its foot
		local fallen = (now * data.Speed + mover.Seed) % 1
		return (base + Vector3.new(math.sin(t * 1.1 + mover.Seed * 20) * 4, -fallen * data.Reach, math.cos(t * 0.8) * 2)) * CFrame.Angles(math.sin(t * 1.7) * 0.7, t % TAU, 0)
	elseif motion == "Bird" or motion == "Wing" then
		local angle = (now * data.Speed + mover.Seed) % TAU
		local across, along = math.sin(angle), math.cos(angle)
		local at = base.Position + Vector3.new(across * data.Across, math.sin(now * 0.8 + mover.Seed) * 3, along * data.Across * 0.6)
		local pose = CFrame.lookAlong(at, Vector3.new(along, 0, -across * 0.6)) * CFrame.Angles(0, 0, -0.2)
		if motion == "Wing" then
			pose *= CFrame.Angles(0, 0, data.Way * (math.sin(now * 5 + mover.Seed * 3) * 0.45 + 0.12))
		end
		return pose
	end
	return base
end

-- A temple gong when the dragon passes over the camera, at most every 24 seconds.
-- Silent while our own egg is on its way: that show has its own sounds.
local GONG_EVERY, GONG_NEAR = 24, 60
local function startGong()
	local last = -GONG_EVERY
	while true do
		task.wait(0.5)
		local camera = workspace.CurrentCamera
		local x = if camera then camera.CFrame.X else 0
		if x > X0 and x < X1 and not Flight.active and os.clock() - last > GONG_EVERY then
			if math.abs(getDragon(workspace:GetServerTimeNow() * DRAGON_SPEED % LOOP).X - x) < GONG_NEAR then
				last = os.clock()
				Audio.cue("SkyGong")
			end
		end
	end
end

function SkyTempleLife.start()
	LifeKit.run("SkyTempleMover", X0 - 900, X1 + 200, 330, getPose)
	task.spawn(startGong)
end

return SkyTempleLife
