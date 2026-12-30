--!strict
-- VolcanoLife: everything that moves in biome 7, on this client only.
-- VolcanoBuilder tags the parts "VolcanoMover" and says how each one moves in its
-- attributes; LifeKit calls getPose for the ones near the camera.
-- The volcano erupts by the server's clock, so all players see the same eruption.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local LifeClock = require(script.Parent:WaitForChild("LifeClock"))
local LifeKit = require(script.Parent:WaitForChild("LifeKit"))
local Flight = require(script.Parent:WaitForChild("Flight"))
local Audio: any = require(script.Parent:WaitForChild("Audio"))

local VolcanoLife = {}

local BIOME = GameConfig.Biomes[7]
local X0, X1 = BIOME.Start / GameConfig.MetersPerStud, BIOME.End / GameConfig.MetersPerStud
local VOLCANO_X = X0 + 1000
local TAU = math.pi * 2

local PERIOD = 36 -- seconds from one eruption to the next
local ERUPTION = 13 -- how long it lasts
local GRAVITY = 55
local BOMB_LIFE, BOMB_GAP = 5, 6.2 -- seconds a rock flies, and until it is thrown once more
local PUFF_LIFE, PUFF_RISE = 11, 330

-- 0 to 1: how far a puff of smoke is on its way up. Below 0 it is still inside.
-- Delay is -1 for the ones that always rise.
local function getPuff(now: number, seed: number, delay: number): number
	if delay < 0 then
		return (now / PUFF_LIFE + seed) % 1
	end
	local age = (now % PERIOD - delay) / PUFF_LIFE
	return if age < 1 then age else -1
end

local function getPose(mover: LifeKit.Mover, now: number, calm: number): CFrame
	local motion, base, data = mover.Motion, mover.Base, mover.Data
	local t = now + mover.Seed
	if motion == "Flow" then
		return base * CFrame.new(data.Way * ((now * data.Speed + mover.Seed * data.Gap) % data.Gap))
	elseif motion == "Bob" then
		return (base + Vector3.new(0, math.sin(t * data.Speed) * data.Reach, 0)) * CFrame.Angles(0, math.sin(t * 0.23) * 0.5 * calm, math.sin(t * 0.6) * 0.06 * calm)
	elseif motion == "Turn" then
		return (base + Vector3.new(0, math.sin(now * 0.8) * 3, 0)) * CFrame.Angles(0, (now * data.Speed + mover.Seed) % TAU, 0)
	elseif motion == "Flame" then
		return base * CFrame.new(0, math.sin(t * 5) * 0.8 * calm, 0) * CFrame.Angles(math.sin(t * 3.1) * 0.08 * calm, t % TAU, math.sin(t * 4.3) * 0.08 * calm)
	elseif motion == "Fall" then
		-- An ember sinks in wide swings
		local part = (now * data.Speed + mover.Seed) % 1
		return (base + Vector3.new(math.sin(part * 14) * 5, -part * data.Reach, math.sin(part * 9) * 4)) * CFrame.Angles(part * 9, part * 7, 0)
	elseif motion == "Bubble" then
		-- Swells slowly, then sinks at once: it popped
		local part = (now / data.Period + mover.Seed) % 1
		local up = if part < 0.55 then math.sin(part / 0.55 * math.pi / 2) elseif part < 0.62 then 1 - (part - 0.55) / 0.07 else 0
		return base + Vector3.new(0, up * data.Reach, 0)
	elseif motion == "Spurt" then
		-- A drop jumps out and falls back in
		local part = math.min((now / data.Period + mover.Seed) % 1 * data.Period / 1.7, 1)
		return (base + Vector3.new(0, 4 * part * (1 - part) * data.Reach, 0)) * CFrame.Angles(part * 6, part * 4, 0)
	elseif motion == "Hammer" then
		-- Up slowly, a rest, down hard, a small bounce
		local at = now % 6
		local up = if at < 3.4 then math.sin(at / 3.4 * math.pi / 2) elseif at < 4 then 1 elseif at < 4.25 then 1 - ((at - 4) / 0.25) ^ 2 elseif at < 4.6 then math.sin((at - 4.25) / 0.35 * math.pi) * 0.07 else 0
		return base + Vector3.new(0, up * data.Reach, 0)
	elseif motion == "Bomb" then
		local age = now % PERIOD - data.Delay
		if age < 0 or age > ERUPTION then
			return base
		end
		age %= BOMB_GAP
		if age > BOMB_LIFE then
			return base
		end
		local v: Vector3 = data.Velocity
		return (base + Vector3.new(v.X * age, v.Y * age - GRAVITY / 2 * age * age, v.Z * age)) * CFrame.Angles(age * 2.2, age * 1.7 + mover.Seed, 0)
	elseif motion == "Jet" then
		local age = now % PERIOD
		local up = math.clamp(age / 0.6, 0, 1) * math.clamp((ERUPTION - age) / 3, 0, 1)
		return (base + Vector3.new(0, up * (data.Reach + math.sin(now * 7) * 5 * calm), 0)) * CFrame.Angles(0, now * 0.9 % TAU, 0)
	elseif motion == "Puff" then
		local part = getPuff(now, mover.Seed, data.Delay)
		if part < 0 then
			return base
		end
		-- Fast out of the crater, then slower and off with the wind
		local rise = 1 - (1 - part) ^ 1.6
		return (base + Vector3.new((part * 0.4 + part * part) * 90 + math.sin(mover.Seed * 40) * 16 * part, rise * PUFF_RISE, (part * 0.5 + part * part) * 60)) * CFrame.Angles(part * 0.7, part * 2 + mover.Seed * 9, part * 0.5)
	end
	return base
end

-- Keeps the colours or shades of what is tagged, and puts them back when it leaves.
local function collect(tag: string): { [BasePart]: Color3 }
	local parts: { [BasePart]: Color3 } = {}
	local function add(item: Instance)
		if item:IsA("BasePart") and not parts[item] then
			parts[item] = item.Color
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(item)
		local color = parts[item :: BasePart]
		if color then
			(item :: BasePart).Color = color
			parts[item :: BasePart] = nil
		end
	end)
	for _, item in CollectionService:GetTagged(tag) do
		add(item)
	end
	return parts
end

function VolcanoLife.start()
	LifeKit.run("VolcanoMover", X0 - 900, X1 + 500, 230, getPose)

	local smoke, crater = collect("VolcanoSmoke"), collect("VolcanoGlow")
	local seeds: { [BasePart]: Vector3 } = {} -- X = Seed, Y = Delay
	local since, heard = 0, -1
	RunService.RenderStepped:Connect(function(dt: number)
		since += dt
		local camera = workspace.CurrentCamera
		if since < 0.12 or not camera then
			return
		end
		since = 0
		local x = camera.CFrame.X
		if x < X0 - 900 or x > X1 + 500 then
			return
		end
		local now = LifeClock.now("VolcanoMover")
		-- Smoke fades at the top of its way
		for p in smoke do
			local own = seeds[p]
			if not own then
				own = Vector3.new(p:GetAttribute("Seed") :: number, p:GetAttribute("Delay") :: number, 0)
				seeds[p] = own
			end
			local shade = math.clamp((getPuff(now, own.X, own.Y) - 0.7) / 0.28, 0, 1)
			if math.abs(p.Transparency - shade) > 0.04 or (shade == 0 and p.Transparency ~= 0) then
				p.Transparency = shade
			end
		end
		-- The crater slowly brightens before an eruption and cools after it
		local age = now % PERIOD
		local heat = if age < ERUPTION then 1 - age / ERUPTION else math.clamp((age - PERIOD + 5) / 5, 0, 1)
		for p, color in crater do
			p.Color = color:Lerp(Color3.new(1, 0.95, 0.6), heat * 0.8)
		end
		-- Once per eruption, only while we are here and not in our own show
		local count = math.floor(now / PERIOD)
		if age < 1 and count ~= heard and x > X0 and x < X1 and not Flight.active then
			heard = count
			local far = math.abs(x - VOLCANO_X)
			Audio.cue("Eruption", if far < 250 then 3 elseif far < 550 then 2 else 1)
		end
	end)
end

return VolcanoLife
