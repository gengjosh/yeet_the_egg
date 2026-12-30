--!strict
-- IntroFinaleKit: small building blocks of the intro's finale: parts, rings, fans of light.
local prop = require(script.Parent:WaitForChild("HatchProp"))

local Kit = {}

local v = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local CIRCLE = 4 / 3 * math.tan(math.pi / 8) -- makes four beams a circle, in radii

Kit.AWAY = CFrame.new(9880, -450, 0) -- where parts wait
Kit.UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- lays a cylinder flat
Kit.TEXTURES = {
	Spark = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
}

export type Move = (part: BasePart, place: CFrame) -> ()

function Kit.block(parent: Instance, size: Vector3, color: Color3, neon: boolean?, shape: string?, studs: string?): BasePart
	local part = prop(size, color, if neon then NEON else PLASTIC, shape == "Wedge")
	if shape == "Ball" then
		(part :: Part).Shape = Enum.PartType.Ball
	elseif shape == "Disc" then
		(part :: Part).Shape = Enum.PartType.Cylinder
	end
	part.MaterialVariant = if neon then "" else studs or "Stud8"
	part.CFrame = Kit.AWAY
	part.Parent = parent
	return part
end

function Kit.hook(parent: Instance, name: string): BasePart
	local part = Kit.block(parent, Vector3.one, WHITE)
	part.Name, part.Transparency = name, 1
	return part
end

-- CURVES ---------------------------------------------------------------------------
function Kit.ramp(value: number, from: number, to: number): number
	local s = math.clamp((value - from) / (to - from), 0, 1)
	return s * s * (3 - 2 * s)
end
function Kit.out(value: number, seconds: number): number
	return 1 - (1 - math.clamp(value / seconds, 0, 1)) ^ 3
end
function Kit.backOut(s: number): number
	s = math.clamp(s, 0, 1) - 1
	return 1 + 2.4 * s ^ 3 + 1.4 * s ^ 2
end
-- Up and down again once between two times.
function Kit.arc(value: number, from: number, to: number): number
	local s = math.clamp((value - from) / (to - from), 0, 1)
	return 4 * s * (1 - s)
end

-- LIGHT ----------------------------------------------------------------------------
-- Beams that are seen or not. Sequences are only made when it changes enough to notice.
type Light = { Beam: Beam, Clear: number, Drawn: number, Fades: boolean }
local function beamOf(parent: BasePart, a: Attachment, b: Attachment, color: Color3, clear: number, fades: boolean): Light
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Color = ColorSequence.new(color)
	beam.LightInfluence, beam.LightEmission = 0, 0.3
	beam.FaceCamera, beam.Segments, beam.Enabled = true, 1, false
	beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Enum.TextureMode.Stretch, 1, 0
	beam.Parent = parent
	return { Beam = beam, Clear = clear, Drawn = 0, Fades = fades }
end
local function shine(light: Light, amount: number)
	amount = math.clamp(amount, 0, 1)
	if amount == light.Drawn or (math.abs(amount - light.Drawn) < 0.04 and amount > 0 and amount < 1) then
		return
	end
	light.Drawn = amount
	light.Beam.Enabled = amount > 0
	local clear = 1 - (1 - light.Clear) * amount
	light.Beam.Transparency = if light.Fades then NumberSequence.new(clear, 1) else NumberSequence.new(clear)
end
local function point(parent: BasePart, at: Vector3): Attachment
	local spot = Instance.new("Attachment")
	spot.Position = at
	spot.Parent = parent
	return spot
end

-- A circle of light that lies flat around its hook.
export type Ring = { Points: { Attachment }, Lights: { Light } }
function Kit.newRing(parent: BasePart, color: Color3): Ring
	local points, lights = {}, {}
	for index = 1, 4 do
		points[index] = point(parent, Vector3.zero)
	end
	for index = 1, 4 do
		local light = beamOf(parent, points[index], points[index % 4 + 1], color, 0.1, false)
		light.Beam.Segments = 12
		lights[index] = light
	end
	return { Points = points, Lights = lights }
end
function Kit.drawRing(ring: Ring, radius: number, wide: number, amount: number)
	for index, light in ring.Lights do
		if amount > 0 then
			local angle = (index - 1) * math.pi / 2
			ring.Points[index].CFrame = CFrame.fromMatrix(v(math.cos(angle), 0, math.sin(angle)) * radius, v(-math.sin(angle), 0, math.cos(angle)), Vector3.yAxis)
			light.Beam.CurveSize0, light.Beam.CurveSize1 = radius * CIRCLE, radius * CIRCLE
			light.Beam.Width0, light.Beam.Width1 = wide, wide
		end
		shine(light, amount)
	end
end

-- A fan of light rays around a hook, and a soft cloud of light in the middle.
export type Fan = { Hook: BasePart, Rays: { Light }, Cloud: Light, Drawn: number }
function Kit.newFan(parent: Instance, color: Color3, count: number, from: number, reach: number, wide: number, size: number, clear: number): Fan
	local hub = Kit.hook(parent, "Light")
	local rays = {}
	for index = 1, count do
		local angle = index / count * math.pi * 2
		local way = v(math.sin(angle), math.cos(angle), 0)
		local long = if index % 2 == 0 then 1 else 0.72
		local ray = beamOf(hub, point(hub, way * from), point(hub, way * reach * long), color:Lerp(WHITE, if index % 2 == 0 then 0.55 else 0.2), clear, true)
		ray.Beam.Width0, ray.Beam.Width1 = wide * 0.25, wide
		rays[index] = ray
	end
	local cloud = beamOf(hub, point(hub, v(0, -size / 2, 0)), point(hub, v(0, size / 2, 0)), color, 0.35, false)
	cloud.Beam.Texture = Kit.TEXTURES.Smoke
	cloud.Beam.Width0, cloud.Beam.Width1 = size, size
	return { Hook = hub, Rays = rays, Cloud = cloud, Drawn = 0 }
end
-- Shows it at `place` (its Z axis is the way it is seen), turned by `turn`. amount 0 hides it.
function Kit.drawFan(fan: Fan, place: CFrame, turn: number, amount: number, move: Move)
	if amount <= 0 and fan.Drawn <= 0 then
		return
	end
	fan.Drawn = amount
	move(fan.Hook, if amount > 0 then place * CFrame.Angles(0, 0, turn) else Kit.AWAY)
	for _, ray in fan.Rays do
		shine(ray, amount)
	end
	shine(fan.Cloud, amount)
end

return Kit
