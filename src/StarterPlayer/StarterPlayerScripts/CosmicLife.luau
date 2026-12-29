--!strict
-- CosmicLife: everything that moves in the Cosmic biome, on this client only.
-- CosmicBuilder tags the parts "CosmicMover" and says how each one moves in its
-- attributes; LifeKit calls getPose for the ones near the camera.
-- Beacons tagged "CosmicBlink" only change colour, three times a second.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local LifeKit = require(script.Parent:WaitForChild("LifeKit"))

local CosmicLife = {}

local BIOME = GameConfig.Biomes[6]
local X0, X1 = BIOME.Start / GameConfig.MetersPerStud, BIOME.End / GameConfig.MetersPerStud
local TAU = math.pi * 2

-- The spaceship's route, from the start of the biome. Both ends lie behind and
-- below the ridges, so nobody sees it jump back to the beginning. It stays
-- above y 130 over the lane.
local ROUTE = {
	Vector3.new(60, 0, -480), Vector3.new(150, 185, -405), Vector3.new(285, 245, -300),
	Vector3.new(460, 195, -170), Vector3.new(680, 152, -50), Vector3.new(910, 150, 85),
	Vector3.new(1120, 180, 175), Vector3.new(1290, 245, 300), Vector3.new(1395, 185, 405),
	Vector3.new(1490, 0, 480),
}
local FLIGHT, PERIOD = 23, 26 -- seconds on the way, and from one pass to the next

local function getRoute(part: number): Vector3
	local count = #ROUTE
	local at = math.clamp(part, 0, 1) * (count - 1)
	local index = math.min(math.floor(at) + 1, count - 1)
	local t = at - (index - 1)
	local a, b, c, d = ROUTE[math.max(index - 1, 1)], ROUTE[index], ROUTE[index + 1], ROUTE[math.min(index + 2, count)]
	return (b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * (t * t) + (b * 3 - a - c * 3 + d) * (t * t * t)) * 0.5
end

-- Where a craft is that flies `lag` seconds behind the ship.
local function getFlight(now: number, lag: number, calm: number): CFrame
	-- Never quite the end, so there is always a way ahead to look along
	local part = math.clamp((now % PERIOD - lag) / FLIGHT, 0, 0.97)
	local at, ahead = getRoute(part), getRoute(part + 0.012)
	local way, later = (ahead - at).Unit, (getRoute(part + 0.03) - ahead).Unit
	-- Leans into its turns
	local bank = math.clamp((way.X * later.Z - way.Z * later.X) * -4, -0.42, 0.42)
	return CFrame.lookAlong(Vector3.new(X0 + at.X, at.Y + math.sin(now * 0.9 + lag) * 2 * calm, at.Z), way) * CFrame.Angles(0, 0, bank)
end

local function getPose(mover: LifeKit.Mover, now: number, calm: number): CFrame
	local motion, base, data = mover.Motion, mover.Base, mover.Data
	local t = now + mover.Seed
	if motion == "Turn" then
		return base * CFrame.Angles(0, (now * data.Speed + mover.Seed) % TAU, 0)
	elseif motion == "Bob" then
		return (base + Vector3.new(0, math.sin(t * data.Speed) * data.Reach, 0)) * CFrame.Angles(0, math.sin(t * 0.23) * 0.5 * calm, math.sin(t * 0.6) * 0.06 * calm)
	elseif motion == "Look" then
		return base * CFrame.Angles(0, math.sin(t * data.Speed) * data.Reach, 0)
	elseif motion == "Sway" then
		return base * CFrame.Angles(math.sin(t * 1.1) * 0.05 * calm, 0, math.sin(t * 0.8 + 1) * 0.06 * calm)
	elseif motion == "Fall" then
		return base - Vector3.new(0, (now * data.Speed + mover.Seed) % 1 * data.Reach, 0)
	elseif motion == "Ship" then
		return getFlight(now, data.Lag, calm) * CFrame.new(data.Offset)
	elseif motion == "Flame" then
		-- Slides in and out of its nozzle
		local push = (math.sin(now * 13 + mover.Seed) * 0.5 + 0.5) * data.Reach * calm
		return getFlight(now, data.Lag, calm) * CFrame.new(data.Offset) * CFrame.new(0, 0, push)
	elseif motion == "Meteor" then
		-- A short streak now and then; it waits deep below the map
		local age = (now / data.Period + mover.Seed) % 1 * data.Period / 1.3
		if age >= 1 then
			return base - Vector3.new(0, 900, 0)
		end
		return base * CFrame.new(0, 0, -age * data.Reach)
	end
	return base
end

local function startBeacons()
	local colors: { [BasePart]: Color3 } = {}
	local function add(item: Instance)
		if item:IsA("BasePart") and not colors[item] then
			colors[item] = item.Color
		end
	end
	CollectionService:GetInstanceAddedSignal("CosmicBlink"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("CosmicBlink"):Connect(function(item)
		local color = colors[item :: BasePart]
		if color then
			(item :: BasePart).Color = color -- it may come back
			colors[item :: BasePart] = nil
		end
	end)
	for _, item in CollectionService:GetTagged("CosmicBlink") do
		add(item)
	end
	local since = 0
	RunService.RenderStepped:Connect(function(dt)
		since += dt
		local camera = workspace.CurrentCamera
		if since < 0.33 or not camera or camera.CFrame.X < X0 - 700 then
			return
		end
		since = 0
		local beat = math.floor(workspace:GetServerTimeNow() * 1.5)
		for lamp, color in colors do
			local on = (beat + math.floor(lamp.CFrame.X / 25)) % 2 == 0
			lamp.Color = if on then color else color:Lerp(Color3.new(0.2, 0.12, 0.4), 0.75)
		end
	end)
end

function CosmicLife.start()
	LifeKit.run("CosmicMover", X0 - 900, X1 + 100, 330, getPose)
	startBeacons()
end

return CosmicLife
