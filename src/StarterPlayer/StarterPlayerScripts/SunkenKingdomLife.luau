--!strict
-- SunkenKingdomLife: everything that moves in biome 8, on this client only.
-- SunkenKingdomBuilder tags the parts "SunkenKingdomMover" and says how each one
-- moves in its attributes; LifeKit calls getPose for the ones near the camera.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Audio: any = require(script.Parent:WaitForChild("Audio"))
local Flight: any = require(script.Parent:WaitForChild("Flight"))
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local LifeKit = require(script.Parent:WaitForChild("LifeKit"))

local SunkenKingdomLife = {}

local BIOME = GameConfig.Biomes[8]
local X0, X1 = BIOME.Start / GameConfig.MetersPerStud, BIOME.End / GameConfig.MetersPerStud
local TAU = math.pi * 2

-- THE WHALE -------------------------------------------------------------------
-- Her route, from the start of the biome. Both ends lie behind and below the
-- outer reef, so nobody sees her go back to the beginning. Over the lane she
-- stays high enough for her flippers and fluke to keep above y 95.
local ROUTE = {
	Vector3.new(40, 0, -480), Vector3.new(110, 175, -410), Vector3.new(235, 222, -300),
	Vector3.new(410, 200, -150), Vector3.new(610, 178, -20), Vector3.new(810, 152, 34),
	Vector3.new(1010, 156, 10), Vector3.new(1180, 190, 110), Vector3.new(1310, 226, 280),
	Vector3.new(1395, 175, 410), Vector3.new(1470, 0, 480),
}
local SWIM, PERIOD = 62, 66 -- seconds on the way, and from one pass to the next
local STROKE = TAU / 6.5 -- how fast her tail beats
-- Where tail and fluke join what is in front of them (see buildWhale)
local TAIL, FLUKE = CFrame.new(0, 2, 22), CFrame.new(0, 1, 32)
local FLIPPER = { [-1] = CFrame.new(-18, -10, -18), [1] = CFrame.new(18, -10, -18) }

local function getRoute(part: number): Vector3
	local count = #ROUTE
	local at = math.clamp(part, 0, 1) * (count - 1)
	local index = math.min(math.floor(at) + 1, count - 1)
	local t = at - (index - 1)
	local a, b, c, d = ROUTE[math.max(index - 1, 1)], ROUTE[index], ROUTE[index + 1], ROUTE[math.min(index + 2, count)]
	return (b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * (t * t) + (b * 3 - a - c * 3 + d) * (t * t * t)) * 0.5
end

local function scaled(at: CFrame, k: number): CFrame
	return at.Rotation + at.Position * k
end

local function getWhale(data: { [string]: any }, now: number): CFrame
	-- Never quite the end, so there is always a way ahead to look along
	local part = math.clamp((now % PERIOD - data.Lag) / SWIM, 0, 0.97)
	local at, ahead = getRoute(part), getRoute(part + 0.014)
	local way, later = (ahead - at).Unit, (getRoute(part + 0.04) - ahead).Unit
	local bank = math.clamp((way.X * later.Z - way.Z * later.X) * -2.4, -0.3, 0.3)
	-- A calf beats its tail faster than its mother
	local k: number = data.Scale
	local beat = now * STROKE / math.sqrt(k)
	local body = CFrame.lookAlong(Vector3.new(X0 + at.X, at.Y + math.sin(beat) * 2.4 * k, at.Z), way)
		* CFrame.new(data.Offset)
		* CFrame.Angles(math.sin(beat + 0.9) * 0.035, 0, bank)
	local limb = data.Part
	if limb == 0 then
		return body
	elseif limb >= 3 then
		local side = if limb == 3 then -1 else 1
		-- Long slow strokes, sweeping back a little on the way down
		return body * scaled(FLIPPER[side], k) * CFrame.Angles(0, side * math.sin(beat * 0.5 + 0.6) * -0.12, side * (0.06 + math.sin(beat * 0.5) * 0.3))
	end
	local tail = body * scaled(TAIL, k) * CFrame.Angles(math.sin(beat - 0.7) * 0.15, 0, 0)
	if limb == 1 then
		return tail
	end
	return tail * scaled(FLUKE, k) * CFrame.Angles(math.sin(beat - 1.6) * 0.32, 0, 0)
end

-- THE REST ----------------------------------------------------------------------
local function getKelp(data: { [string]: any }, now: number, calm: number): CFrame
	-- Each joint bends on top of the one below it, a moment later
	local at: CFrame = data.Foot
	local t = now * 0.75 + data.Seed * 1.7
	for level = 0, data.Level do
		if level > 0 then
			at *= CFrame.new(0, data.Long, 0)
		end
		at *= CFrame.Angles(math.sin(t - level * 0.8) * 0.075 * calm, 0, math.sin(t * 0.7 - level * 0.7 + 1) * 0.1 * calm)
	end
	return at
end

local function getPose(mover: LifeKit.Mover, now: number, calm: number): CFrame
	local motion, base, data = mover.Motion, mover.Base, mover.Data
	local t = now + mover.Seed
	if motion == "Swim" then
		-- Laps of an ellipse, nose first, leaning in, with a wriggle
		local angle = (now * data.Speed + mover.Seed) % TAU
		local c, s = math.cos(angle), math.sin(angle)
		local way = if data.Speed > 0 then 1 else -1
		local at = CFrame.lookAlong(base.Position + Vector3.new(c * data.Wide, math.sin(t * 0.8) * 1.5, s * data.Deep), Vector3.new(-s * data.Wide * way, 0, c * data.Deep * way))
		if data.Way then -- a turtle's flipper
			return at * CFrame.new(data.Offset) * CFrame.Angles(0, 0, data.Way * math.sin(now * 2.2) * 0.42)
		end
		return at * CFrame.Angles(0, math.sin(t * 5) * 0.09 * calm, 0)
	elseif motion == "Rise" then
		-- One gap up, then again: the next bubble is then exactly where this one was
		local share = (now * data.Speed + mover.Seed) % 1
		return (base + Vector3.new(0, share * data.Gap, 0)) * CFrame.Angles(0, share * data.Wind, 0)
	elseif motion == "Kelp" then
		return getKelp(data, now, calm)
	elseif motion == "Whale" then
		return getWhale(data, now)
	elseif motion == "Jelly" then
		-- Pushes up quickly, sinks slowly
		local beat = t * data.Speed
		return (base + Vector3.new(math.sin(t * 0.21) * 6, (math.sin(beat) + math.sin(beat * 2) * 0.3) * data.Reach, 0)) * CFrame.Angles(math.sin(t * 0.5) * 0.1 * calm, t * 0.15 % TAU, math.sin(t * 0.37) * 0.1 * calm)
	elseif motion == "Clam" then
		-- Rests open, and every 9 seconds closes for a moment
		local beat = (t / 9) % 1
		local shut = if beat < 0.2 then math.sin(beat / 0.2 * math.pi) ^ 2 else 0
		return base * CFrame.Angles(data.Rest + data.Reach * (1 - shut) + math.sin(t * 0.9) * 0.03, 0, 0)
	elseif motion == "Sway" then
		return base * CFrame.Angles(math.sin(t * 1.1) * data.Reach * calm, 0, math.sin(t * 0.8 + 1) * data.Reach * calm)
	elseif motion == "Bob" then
		return (base + Vector3.new(0, math.sin(t * data.Speed) * data.Reach, 0)) * CFrame.Angles(0, t * 0.3 % TAU, 0)
	elseif motion == "Crab" then
		-- Runs sideways, stops, runs back
		local along = math.clamp(math.sin(t * 0.55) * 1.8, -1, 1)
		local running = if math.abs(along) < 1 then 1 else 0
		return base * CFrame.new(along * data.Reach, math.abs(math.sin(t * 9)) * 0.5 * running, 0) * CFrame.Angles(0, 0, math.sin(t * 9) * 0.06 * running * calm)
	elseif motion == "Drift" then
		return (base + Vector3.new(math.sin(t * 0.16) * 14, math.sin(t * 0.7) * 2, math.cos(t * 0.13) * 10)) * CFrame.Angles(0, math.sin(t * 0.2) * 0.3, 0)
	elseif motion == "Boat" then
		return (base + Vector3.new(0, math.sin(t * 0.8) * 2, 0)) * CFrame.Angles(math.sin(t * 0.6) * 0.05 * calm, 0, math.sin(t * 0.8 + 1) * 0.08 * calm)
	end
	return base
end

-- HER SONG ----------------------------------------------------------------------
-- When she is close to the camera she calls, at most every 22 seconds and never
-- while our own launch is on screen. Louder when closer.
local SONG_GAP, HEARD = 22, 480
local function startSong()
	local nextCall, since = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since < 1 then
			return
		end
		since = 0
		local camera = workspace.CurrentCamera
		if not camera or Flight.active or os.clock() < nextCall then
			return
		end
		local eye = camera.CFrame.Position
		if eye.X < X0 or eye.X > X1 then
			return
		end
		local at = getRoute(math.clamp((workspace:GetServerTimeNow() % PERIOD) / SWIM, 0, 1))
		local away = (Vector3.new(X0 + at.X, at.Y, at.Z) - eye).Magnitude
		if away < HEARD then
			nextCall = os.clock() + SONG_GAP
			Audio.cue("WhaleSong", 1 - away / HEARD)
		end
	end)
end

function SunkenKingdomLife.start()
	LifeKit.run("SunkenKingdomMover", X0 - 900, X1 + 100, 230, getPose)
	startSong()
end

return SunkenKingdomLife
