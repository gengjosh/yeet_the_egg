--!strict
-- IntroFinaleAura: what belongs to one creature of the intro's finale: chunks of ground that slide
-- off it, sparkles, its light on the ground around it, and the glow behind it. Sizes are shares of
-- its height. Its ribbon and the things in orbit come from CreatureEffects.
local Kit = require(script.Parent:WaitForChild("IntroFinaleKit"))

local Aura = {}

local rgb, v = Color3.fromRGB, Vector3.new
local WHITE = Color3.new(1, 1, 1)
local BEHIND = 0.85 -- how far behind the creature its light is
local GRAVITY = 1.9 -- heights a second, twice
local GROUND = { rgb(238, 226, 214), rgb(74, 56, 72), rgb(206, 194, 212), rgb(96, 74, 88), rgb(255, 184, 40) }

-- Load: where the ground lies on it: how low, how high, how far out at the bottom and at the top.
type Theme = { Glow: Color3, Light: Color3, Load: { number }, Motes: { Texture: string, Colors: { Color3 }, Size: number, Up: number, Fall: number } }
local THEMES: { [string]: Theme } = {
	["Cinderplate Scorpion"] = { Glow = rgb(255, 176, 70), Light = rgb(255, 84, 30), Load = { 0.24, 0.5, 0.42, 0.3 },
		Motes = { Texture = "Fire", Colors = { rgb(255, 210, 90), rgb(255, 90, 20) }, Size = 0.07, Up = 0.85, Fall = -0.1 } },
	["Reefmane Sea Dragon"] = { Glow = rgb(150, 255, 226), Light = rgb(40, 226, 200), Load = { 0.14, 0.46, 0.34, 0.14 },
		Motes = { Texture = "Spark", Colors = { WHITE, rgb(100, 246, 220) }, Size = 0.06, Up = 1.15, Fall = 1.7 } },
	["Tempest Serpent"] = { Glow = rgb(255, 226, 130), Light = rgb(255, 206, 50), Load = { 0.08, 0.5, 0.42, 0.16 },
		Motes = { Texture = "Spark", Colors = { rgb(255, 240, 170), rgb(196, 84, 255) }, Size = 0.055, Up = 0.95, Fall = 0.5 } },
	["Starveil Jellyfish"] = { Glow = rgb(222, 160, 255), Light = rgb(140, 84, 255), Load = { 0.6, 0.92, 0.34, 0.2 },
		Motes = { Texture = "Spark", Colors = { WHITE, rgb(255, 222, 110) }, Size = 0.045, Up = 0.6, Fall = 0.05 } },
}
function Aura.color(name: string): Color3
	return (THEMES[name] or THEMES["Starveil Jellyfish"]).Light
end

type Chunk = { Part: BasePart, At: Vector3, Way: Vector3, Release: number, Spin: number }
export type Aura = {
	Height: number, Order: number, Chunks: { Chunk }, ChunksGone: boolean, Fan: Kit.Fan, Hook: BasePart, Ring: Kit.Ring,
	Light: PointLight, Back: BasePart, Motes: ParticleEmitter, Detail: number,
}

-- 0 is in front of the creature, half a turn is behind it.
local function around(angle: number, reach: number, high: number): Vector3
	return v(math.sin(angle) * reach, high, -math.cos(angle) * reach)
end

-- free: seconds after it rises that it breaks free of the ground.
function Aura.new(parent: Instance, name: string, height: number, free: number, order: number, detail: number): Aura
	local theme = THEMES[name] or THEMES["Starveil Jellyfish"]
	local few = detail < 0.7
	local rng = Random.new(order * 31)
	local h, load = height, theme.Load
	local chunks: { Chunk } = {}
	for index = 1, if few then 6 else 11 do
		-- On its shoulders and back, never before its face.
		local angle = math.rad(rng:NextNumber(68, 292))
		local size, up = rng:NextNumber(0.07, 0.14) * h, rng:NextNumber(0, 1)
		table.insert(chunks, {
			Part = Kit.block(parent, v(size, size * 0.45, size * rng:NextNumber(0.7, 1.1)), GROUND[index % #GROUND + 1], false, if index % 4 == 0 then "Wedge" else nil, "Stud4"),
			At = around(angle, load[3] + (load[4] - load[3]) * up, load[1] + (load[2] - load[1]) * up) * h, Way = around(angle, rng:NextNumber(0.22, 0.6), rng:NextNumber(0, 0.35)) * h,
			Release = free + rng:NextNumber(-0.05, 0.4), Spin = rng:NextNumber(-5, 5),
		})
	end

	local hook = Kit.hook(parent, "Aura")
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows, light.Enabled = theme.Light, 60, 2.6, false, false
	light.Parent = hook
	local motes = Instance.new("ParticleEmitter")
	local size = theme.Motes.Size * h
	motes.Texture, motes.LightInfluence, motes.LightEmission = (Kit.TEXTURES :: any)[theme.Motes.Texture], 0, 0.5
	motes.Color = ColorSequence.new(theme.Motes.Colors[1], theme.Motes.Colors[2])
	motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, 0) })
	motes.Lifetime = NumberRange.new(0.9, 1.5)
	motes.Speed = NumberRange.new(theme.Motes.Up * h * 0.5, theme.Motes.Up * h)
	motes.Acceleration = v(0, -theme.Motes.Fall * h, 0)
	motes.Rotation, motes.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-120, 120)
	motes.SpreadAngle, motes.EmissionDirection = Vector2.new(20, 20), Enum.NormalId.Top
	motes.Rate, motes.Enabled = 9 * detail, false
	-- Behind the creature, so that none is ever between the camera and its face.
	local back = Kit.hook(parent, "Motes")
	back.Size = v(1.1, 0.02, 0.12) * h
	motes.Parent = back
	return {
		Height = h, Order = order, Chunks = chunks, ChunksGone = true,
		Fan = Kit.newFan(parent, theme.Glow, if few then 7 else 10, 0.3 * h, 1.2 * h, 0.32 * h, 1.7 * h, 0.55),
		Hook = hook, Ring = Kit.newRing(hook, theme.Light), Light = light, Back = back, Motes = motes, Detail = detail,
	}
end

function Aura.burst(aura: Aura, share: number)
	aura.Motes:Emit(math.floor(26 * aura.Detail * share))
end

-- feet: where the creature is now; at(age) where it is at any other moment of its rise.
-- alone: it is still in its own shot. lit: 0 to 1, how much its aura burns. roar: seconds since
-- its last roar began.
function Aura.step(aura: Aura, feet: CFrame, at: (age: number) -> CFrame, age: number, alone: boolean, lit: number, roar: number, time: number, calm: boolean, move: Kit.Move)
	local h = aura.Height

	-- The ground that lay on it rides along and then slides off.
	if alone and age >= 0 and age < 2 then
		aura.ChunksGone = false
		for _, chunk in aura.Chunks do
			local a = age - chunk.Release
			if a <= 0 then
				move(chunk.Part, feet * CFrame.new(chunk.At))
			else
				local fall = chunk.Way * a - v(0, GRAVITY / 2 * a * a * h, 0)
				move(chunk.Part, at(chunk.Release) * CFrame.new(chunk.At + fall) * CFrame.Angles(chunk.Spin * a, 0, chunk.Spin * 0.6 * a))
			end
		end
	elseif not aura.ChunksGone then
		aura.ChunksGone = true
		for _, chunk in aura.Chunks do
			move(chunk.Part, Kit.AWAY)
		end
	end

	Kit.drawFan(aura.Fan, feet * CFrame.new(0, 0.55 * h, BEHIND * h), time * (if calm then 0.05 else 0.16) * (if aura.Order % 2 == 0 then -1 else 1), lit * (if alone then 1 else 0.75), move)
	local s = math.clamp(roar / 0.75, 0, 1)
	local ringed = lit > 0 and s > 0 and s < 1
	local shines = age >= 0
	if shines or aura.Light.Enabled then
		aura.Light.Enabled = shines
		-- In front of it and low: on the stones and the smoke, not in its eyes.
		move(aura.Hook, if shines then feet * CFrame.new(0, 0.06 * h, -0.3 * h) else Kit.AWAY)
	end
	Kit.drawRing(aura.Ring, (0.4 + 0.6 * Kit.out(s, 1)) * h, 0.06 * h * (1 - s) + 0.2, if ringed then 1 - s else 0)
	local on = lit > 0
	if on then
		move(aura.Back, feet * CFrame.new(0, 0.02 * h, 0.5 * h))
	end
	if aura.Motes.Enabled ~= on then
		aura.Motes.Enabled = on
		if not on then
			aura.Motes:Clear()
		end
	end
end

return Aura
