--!strict
-- IntroEgg: the comet, the charge, the flying egg on its tour: 0 to
-- 21.3 seconds of the intro. Intro.luau says where the egg is and when things happen.
--   IntroEggKit      parts, shock rings, loose pieces and particles
--   IntroEggStart    comet, slam, charge and launch
--   IntroEggLook     the egg, what it wears and its trail
-- Every look follows from the clock; events only throw out particles. Local and cosmetic.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("IntroConfig"))
local Kit = require(script.Parent:WaitForChild("IntroEggKit"))
local Look = require(script.Parent:WaitForChild("IntroEggLook"))
local Start = require(script.Parent:WaitForChild("IntroEggStart"))

local IntroEgg = {}

local BOOM = { Every = 0.28, From = 380, Radius = 1.7 } -- sonic rings: seconds apart, from this speed, in egg sizes
local Events = Config.Events

local built = false
local lastTime: number? = nil
local lastAt = Vector3.zero
local way = Vector3.xAxis
local rate = 0 -- studs a second, smoothed
local boom = 0

-- Builds everything during the loading screen.
function IntroEgg.build(stage: Instance)
	IntroEgg.stop()
	Kit.build(stage)
	Start.build()
	Look.build()
	built = true
end

-- late: it happened before the moment the intro jumped to. Nothing to do then: step() shows
-- what is left over.
function IntroEgg.event(name: string, _index: number, late: boolean)
	if late or not built then
		return
	end
	if name == "Slam" then
		Start.slam()
	elseif name == "Release" then
		Start.release(lastAt)
	elseif name == "Snap" then
		Kit.puff("Spark", lastAt, Color3.fromRGB(255, 226, 120), 50, 60, 1.6, 0.6)
		for ring = 0, (if Kit.calm then 0 else 2) do
			Kit.wave({ At = Events.Snap + ring * 0.06, Place = Kit.facing(lastAt + way * ring * 9, way), Radius = 9 + ring * 5, Time = 0.5, Width = 1.6, Color = if ring == 1 then Color3.new(1, 1, 1) else Color3.fromRGB(255, 214, 90) }, true)
		end
	end
end

-- at: the middle of the egg, or nil while there is none. size: its height in studs.
function IntroEgg.step(dt: number, time: number, at: Vector3?, size: number, speed: number, comet: Vector3?)
	if not built then
		return
	end
	local moving = time ~= lastTime and time < Events.Impact
	if at then
		if lastTime == nil then
			rate = if time > Events.Snap then 900 else 0
		elseif moving then
			rate += (math.min(speed, 1500) - rate) * math.min(dt * 12, 1)
			local moved = at - lastAt
			if time > Events.Release and moved.Magnitude > 0.05 and moved.X > 0 then
				way = way:Lerp(moved.Unit, math.min(dt * 14, 1)).Unit
			end
		end
		lastAt = at
	end
	lastTime = time

	-- In the silence before the shot the particles stand still.
	local clock = time
	Kit.still(time >= Events.Silence and time < Events.Release)

	Start.step(clock, if at and time < Events.Release then at else nil, size, comet)
	Look.step(dt, clock, at, size, way, rate, moving)

	-- Sonic rings stay behind in the air while it is fast.
	local beat = math.floor(time / BOOM.Every)
	if beat ~= boom then
		boom = beat
		if at and moving and rate > BOOM.From and not Kit.calm then
			Kit.wave({ At = time, Place = Kit.facing(at, way), Radius = size * BOOM.Radius, Time = 0.5, Width = size * 0.12, Color = Color3.fromRGB(235, 250, 255) }, true)
		end
	end
	Kit.step(clock)
end

function IntroEgg.stop()
	built = false
	lastTime, lastAt, way, rate, boom = nil, Vector3.zero, Vector3.xAxis, 0, 0
	Start.stop()
	Look.stop()
	Kit.stop()
end

return IntroEgg
