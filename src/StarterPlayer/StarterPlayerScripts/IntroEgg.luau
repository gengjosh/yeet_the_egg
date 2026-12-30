--!strict
-- IntroEgg: the flying egg of the intro, its portals and what each one does to it.
-- Intro.luau says where the egg is and when things happen. Local and cosmetic.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("IntroConfig"))

local IntroEgg = {}

local COLORS = { Color3.fromRGB(130, 255, 120), Color3.fromRGB(150, 230, 255), Color3.fromRGB(255, 205, 50), Color3.fromRGB(255, 100, 30), Color3.fromRGB(255, 90, 230) }
local egg: Part? = nil
local rings: { { Part: Part, Turn: number, Portal: any, Index: number } } = {}

local function plain(parent: Instance, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material, part.Size, part.Color = Enum.Material.Neon, size, color
	part.Parent = parent
	return part
end

-- Builds everything during the loading screen. It may yield.
function IntroEgg.build(stage: Instance)
	rings = {}
	for index, portal in Config.Portals do
		for step = 1, 16 do
			local wide = portal.Radius * 2 * math.tan(math.pi / 16) * 1.08
			table.insert(rings, { Part = plain(stage, Vector3.new(4, wide, 4), COLORS[index]), Turn = step / 16 * math.pi * 2, Portal = portal, Index = index })
		end
	end
	local body = plain(stage, Vector3.new(1, 1, 1), Color3.fromRGB(255, 250, 235))
	body.Material, body.Shape = Enum.Material.SmoothPlastic, Enum.PartType.Ball
	egg = body
end

-- late: it happened before the moment the intro jumped to.
function IntroEgg.event(name: string, index: number, _late: boolean)
	if name == "PortalIn" and egg then
		egg.Color = COLORS[index]
	end
end

-- at: the middle of the egg, or nil while there is none. size: its height in studs.
function IntroEgg.step(_dt: number, time: number, at: Vector3?, size: number, _speed: number, _comet: Vector3?)
	if egg then
		egg.Size = Vector3.one * size
		egg.CFrame = if at then CFrame.new(at) else CFrame.new(0, -400, 0)
	end
	for _, ring in rings do
		local portal = ring.Portal
		ring.Part.CFrame = CFrame.new(portal.X, portal.Y, portal.Z) * CFrame.Angles(ring.Turn + time * 0.6, 0, 0) * CFrame.new(0, 0, portal.Radius)
	end
end

function IntroEgg.stop()
	egg = nil
	table.clear(rings)
end

return IntroEgg
