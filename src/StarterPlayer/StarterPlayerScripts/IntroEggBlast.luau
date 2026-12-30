--!strict
-- IntroEggBlast: the explosion of light at the end of the flight. It starts in the egg and runs
-- outward. By Config.Creatures[1].Rise nothing of it is left, so the first creature is clear.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("IntroConfig"))
local Kit = require(script.Parent:WaitForChild("IntroEggKit"))

local IntroEggBlast = {}

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local LAST = 1 -- seconds until the last of it is gone
-- Balls of light, from the inside out: their size in studs, when they start and how long they last.
local SHELLS = {
	{ Size = 120, Start = 0, Time = 0.65, Color = rgb(255, 250, 225), Clear = 0.05 },
	{ Size = 200, Start = 0.05, Time = 0.8, Color = rgb(255, 206, 70), Clear = 0.45 },
	{ Size = 290, Start = 0.12, Time = 0.86, Color = rgb(255, 90, 210), Clear = 0.62 },
}
local RAYS = { Count = 16, Long = 220, Width = 42 }
local RAINBOW = { rgb(255, 80, 130), rgb(255, 170, 40), rgb(255, 226, 70), rgb(80, 236, 150), rgb(80, 190, 255), rgb(190, 100, 255) }

local center = Vector3.zero
local shells: { any } = {}
local rays: { any } = {}
local shown = false

function IntroEggBlast.build()
	shown = false
	-- Where the egg stops: its last point before the freeze.
	local last = -1
	for _, point in Config.Egg.Between do
		if point.At <= Config.Events.Freeze and point.At > last then
			last, center = point.At, Vector3.new(point.X, point.Y, point.Z)
		end
	end
	for _, look in SHELLS do
		local ball = Kit.part(Vector3.one, look.Color, Enum.Material.Neon, "Ball")
		table.insert(shells, { Part = ball, Look = look })
	end
	local middle = Kit.point()
	middle.Position = center
	for index = 1, math.max(math.ceil(RAYS.Count * Kit.quality), 8) do
		-- Spread over a whole ball.
		local count = math.max(math.ceil(RAYS.Count * Kit.quality), 8)
		local y = 1 - 2 * (index - 0.5) / count
		local around, r = index * 2.399, math.sqrt(1 - y * y)
		local tip = Kit.point()
		table.insert(rays, { Tip = tip, Way = Vector3.new(math.cos(around) * r, y, math.sin(around) * r), Long = if index % 2 == 0 then 1 else 0.7,
			Beam = Kit.beam(middle, tip, { Segments = 1, Color = ColorSequence.new(WHITE, RAINBOW[index % #RAINBOW + 1]), LightEmission = 0.6, Width0 = 0 }) })
	end
	local At = Config.Events.Explode
	for wave = 1, (if Kit.calm then 1 else 4) do
		local tilt = CFrame.Angles(0, 0, math.rad(({ 0, 78, -40, 25 })[wave])) * CFrame.Angles(math.rad(wave * 14), 0, 0)
		Kit.wave({ At = At + (wave - 1) * 0.06, Place = CFrame.new(center) * tilt, Radius = 84 + wave * 12, Time = 0.7, Width = 11, Color = if wave == 1 then WHITE else RAINBOW[wave] })
	end
	Kit.spray({ At = At, From = center, Count = 70, Colors = RAINBOW, Size = 7, Speed = 210, Life = LAST, Gravity = 60, Spread = Vector3.one * 12 })
end

function IntroEggBlast.burst()
	Kit.puff("Spark", center, RAINBOW[3], 130, 260, 9, 0.9)
end

function IntroEggBlast.step(clock: number)
	local age = clock - Config.Events.Explode
	if age < 0 or age > LAST then
		if shown then
			shown = false
			for _, shell in shells do
				Kit.hide(shell.Part)
			end
			for _, ray in rays do
				ray.Beam.Enabled = false
			end
		end
		return
	end
	shown = true
	for _, shell in shells do
		local look = shell.Look
		local s = (age - look.Start) / look.Time
		if s <= 0 or s >= 1 then
			Kit.hide(shell.Part)
		else
			-- Calm: a soft glow that never fills the view.
			local clear = if Kit.calm then math.max(look.Clear, 0.7) else look.Clear
			shell.Part.Size = Vector3.one * math.max(look.Size * (if Kit.calm then 0.5 else 1) * Kit.out(s), 1)
			shell.Part.Transparency = clear + (1 - clear) * s * s
			Kit.move(shell.Part, CFrame.new(center))
		end
	end
	local s = age / LAST
	local fade = NumberSequence.new(math.clamp(0.1 + s * 0.9, 0, 1), 1)
	for _, ray in rays do
		ray.Tip.Position = center + ray.Way * ray.Long * RAYS.Long * math.max(Kit.out(s * 1.4), 0.01)
		ray.Beam.Width1 = RAYS.Width * (1 - s)
		ray.Beam.Transparency = fade
		ray.Beam.Enabled = true
	end
end

function IntroEggBlast.stop()
	shown = false
	table.clear(shells)
	table.clear(rays)
end

return IntroEggBlast
