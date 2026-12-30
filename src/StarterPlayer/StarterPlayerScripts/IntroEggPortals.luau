--!strict
-- IntroEggPortals: the five portals of the intro, each a ring in the style of its biome and each
-- bigger than the last. A portal is a few layers that turn on their own; every layer is one group,
-- so only a handful of parts move. IntroConfig says where they stand and how wide they are.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("IntroConfig"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Kit = require(script.Parent:WaitForChild("IntroEggKit"))

local IntroEggPortals = {}

local rgb, v = Color3.fromRGB, Vector3.new
local WHITE = Color3.new(1, 1, 1)
local NEON = Enum.Material.Neon
local AWAKE = 2.2 -- seconds before and after the egg in which a portal moves
local KICK = 1.4 -- radians the layers are thrown around by the egg
local PART = 5 -- studs the layers drift apart afterwards

type Layer = { Group: Kit.Group, Spin: number, Sway: number, Shift: number }
type Portal = { Place: CFrame, At: number, Index: number, Layers: { Layer }, Skin: BasePart, State: string }
local portals: { Portal } = {}
local swirl: ParticleEmitter? = nil
local swirlPart: BasePart? = nil
local swirlOf = 0

-- What flies around when the egg smashes through.
local SPLASH = {
	{ Glow = rgb(90, 240, 140), Colors = { rgb(70, 226, 110), rgb(196, 255, 190), WHITE }, Count = 26, Size = 2.2, Speed = 40 },
	{ Glow = rgb(110, 205, 255), Colors = { rgb(90, 190, 255), rgb(190, 238, 255), WHITE }, Count = 34, Size = 2.8, Speed = 48 },
	{ Glow = rgb(255, 200, 40), Colors = { rgb(255, 196, 30), rgb(255, 236, 140), rgb(226, 140, 20) }, Count = 40, Size = 3.2, Speed = 58 },
	{ Glow = rgb(255, 104, 24), Colors = { rgb(255, 96, 20), rgb(255, 190, 40), rgb(70, 44, 66) }, Count = 40, Size = 4, Speed = 66 },
	{ Glow = rgb(255, 110, 230), Colors = { rgb(255, 80, 130), rgb(255, 214, 60), rgb(80, 236, 150), rgb(80, 180, 255), rgb(190, 100, 255) }, Count = 60, Size = 4.6, Speed = 80 },
}

-- A place on the ring: Y points outward, X along the flight.
local function slot(degrees: number, radius: number, x: number?): CFrame
	return CFrame.Angles(math.rad(degrees), 0, 0) * CFrame.new(x or 0, radius, 0)
end
-- A ring of blocks. radius: of its opening. fill: how much of the circle they cover.
local function ring(group: Kit.Group, count: number, radius: number, high: number, deep: number, colors: { Color3 }, x: number?, fill: number?, material: Enum.Material?)
	local wide = 2 * (radius + high) * math.tan(math.pi / count) * (fill or 1)
	for index = 1, count do
		Kit.add(group, v(deep, high, wide), colors[(index - 1) % #colors + 1], slot(index / count * 360, radius + high / 2, x), material)
	end
end

local BUILD: { (number, (spin: number, sway: number?, shift: number?) -> Kit.Group, Vector3) -> () } = {
	-- SPEED: a turbine of leaves between two loose rings of wind.
	function(r, layer)
		local main = layer(1.5)
		ring(main, 12, r, 3, 4, { rgb(246, 255, 246), rgb(60, 206, 100) })
		ring(main, 6, r - 0.5, 1, 4.8, { rgb(120, 255, 90) }, 0, 0.35, NEON)
		for index = 1, 12 do
			Kit.triangle(main, slot(index * 30, r + 2) * CFrame.Angles(math.rad(52), 0, 0), 9, 5, 1.6, if index % 2 == 0 then rgb(34, 170, 92) else rgb(130, 236, 90))
		end
		ring(layer(-2.6, 0, -1), 9, r + 1.5, 1.4, 1.4, { rgb(196, 255, 240), WHITE }, -6, 0.6)
		ring(layer(3.4, 0, 1), 9, r + 4, 1.2, 1.2, { rgb(150, 246, 226), WHITE }, 6, 0.55)
	end,
	-- FROST: a snowflake of ice around a ring with snow on it. The arms only sway: the camera flies
	-- past between two of them.
	function(r, layer)
		local main = layer(0, 5)
		ring(main, 12, r, 4, 5, { rgb(120, 206, 255), rgb(60, 150, 240) })
		ring(main, 12, r + 3.6, 1.2, 6, { WHITE, rgb(224, 244, 255) }, 0, 0.8)
		for index = 1, 6 do
			local degrees = index * 60
			Kit.add(main, v(3.4, 13, 3.4), rgb(150, 222, 255), slot(degrees, r + 10.5))
			Kit.triangle(main, slot(degrees, r + 16.5), 7, 5, 3.4, rgb(226, 248, 255))
			for side = -1, 1, 2 do
				Kit.triangle(main, slot(degrees, r + 9) * CFrame.Angles(math.rad(side * 52), 0, 0), 9, 3.6, 2.6, rgb(86, 178, 250))
			end
			Kit.add(main, v(4.4, 2.6, 2.6), rgb(120, 236, 255), slot(degrees, r + 9) * CFrame.Angles(math.rad(45), 0, 0), NEON)
		end
		local splinters = layer(0.8, 0, -1)
		for index = 1, 8 do
			Kit.triangle(splinters, slot(index * 45, r + 1.5, -5), if index % 2 == 0 then 6.5 else 4.5, 4, 2.2, rgb(196, 240, 255))
		end
	end,
	-- GOLDEN: a heavy golden ring with stars, inside the tilted ring of a planet.
	function(r, layer)
		local main = layer(0.35)
		ring(main, 16, r, 5, 6, { rgb(255, 194, 30), rgb(236, 154, 20) })
		ring(main, 16, r - 0.4, 1.3, 7.4, { rgb(255, 244, 190) }, 0, 0.7)
		ring(main, 8, r + 5, 2.4, 4.4, { rgb(255, 222, 90) }, 0, 0.35)
		local stars = layer(-0.8, 0, -1)
		for index = 1, 6 do
			Kit.star(stars, slot(index * 60, r + 10.5, -3), 5, 1.8, rgb(255, 214, 50), rgb(255, 248, 200))
		end
		local planet = layer(0, 4, 1)
		for index = 1, 20 do
			local at = CFrame.Angles(0, math.rad(20), 0) * slot(index * 18, r + 18)
			Kit.add(planet, v(4.5, 1.6, 2 * (r + 19) * math.tan(math.pi / 20) * 0.72), if index % 2 == 0 then rgb(150, 90, 240) else rgb(80, 214, 236), at)
		end
		local crown = layer(0, 3)
		Kit.star(crown, slot(0, r + 9, 1), 9.5, 3, rgb(255, 200, 30), WHITE)
	end,
	-- INFERNO: broken basalt around a glowing throat, with two crowns of fire that turn against
	-- each other, so the flames seem to lick.
	function(r, layer)
		local rock = layer(0, 2)
		for index = 1, 16 do
			local high = if index % 2 == 0 then 6 else 9
			Kit.add(rock, v(if index % 3 == 0 then 11 else 8, high, 2 * (r + high) * math.tan(math.pi / 16) * 0.96), if index % 2 == 0 then rgb(58, 38, 66) else rgb(84, 50, 74),
				slot(index * 22.5, r + 1.4 + high / 2) * CFrame.Angles(0, 0, math.rad(if index % 3 == 0 then 7 else -4)))
		end
		ring(rock, 16, r, 1.6, 6, { rgb(255, 84, 14) }, 0, 1, NEON)
		for index = 0, 3 do
			Kit.triangle(rock, slot(45 + index * 90, r + 7), 19, 11, 6, rgb(66, 40, 66))
			Kit.add(rock, v(6.8, 4, 4), rgb(255, 150, 20), slot(45 + index * 90, r + 11) * CFrame.Angles(math.rad(45), 0, 0), NEON)
		end
		local outer, inner = layer(0.9, 0, -1), layer(-1.3, 0, 1)
		for index = 1, 14 do
			Kit.triangle(outer, slot(index / 14 * 360, r + 6, -3) * CFrame.Angles(math.rad(-18), 0, 0), if index % 2 == 0 then 15 else 10, 9, 2.4, rgb(244, 70, 20))
			Kit.triangle(inner, slot(index / 14 * 360, r + 7, 3) * CFrame.Angles(math.rad(18), 0, 0), if index % 2 == 0 then 9 else 13, 7, 2.4, rgb(255, 178, 30))
		end
	end,
	-- MYTHICAL: a gate of white stone and gold. A rainbow turns in it, wings spread over it, and
	-- gems in the colors of all five powers circle it.
	function(r, layer, at)
		local gate = layer(0)
		local white, shade, gold = rgb(246, 240, 255), rgb(206, 192, 250), rgb(255, 200, 40)
		ring(gate, 20, r + 2.6, 6, 10, { white, shade })
		ring(gate, 20, r + 8, 2, 7, { gold, rgb(236, 160, 24) })
		local floor = GameConfig.getGroundY(at.X) - at.Y
		for side = -1, 1, 2 do
			local z = side * (r + 17)
			Kit.add(gate, v(20, 7, 16), shade, CFrame.new(0, floor + 3.5, z))
			Kit.add(gate, v(15, 5, 12), gold, CFrame.new(0, floor + 9.5, z))
			Kit.add(gate, v(11, 52, 9), white, CFrame.new(0, floor + 38, z))
			Kit.add(gate, v(12, 3, 10), rgb(150, 110, 250), CFrame.new(0, floor + 38, z))
			Kit.add(gate, v(15, 5, 13), gold, CFrame.new(0, floor + 66, z))
			Kit.triangle(gate, CFrame.new(0, floor + 68.5, z), 15, 10, 8, rgb(110, 214, 255))
			for feather = 0, 4 do
				local long = 28 - feather * 3
				local place = slot(side * (22 + feather * 12), r + 9 + long / 2, -3 - feather * 0.6)
				Kit.add(gate, v(2.6, long, 7), if feather % 2 == 0 then white else rgb(255, 224, 250), place)
				Kit.triangle(gate, place * CFrame.new(0, long / 2, 0), 6, 7, 2.6, gold)
			end
		end
		Kit.star(gate, slot(0, r + 16, 2), 14, 5, gold, WHITE)
		local rainbow = {}
		for index = 0, 6 do
			rainbow[index + 1] = Color3.fromHSV(index / 7, 0.72, 1)
		end
		ring(layer(1.1, 0, 1), 21, r, 2.8, 12, rainbow)
		local gems = layer(-0.7, 0, -1)
		for index, splash in SPLASH do
			local place = slot(index * 72, r + 13, -13)
			Kit.triangle(gems, place, 8, 8, 4, splash.Glow)
			Kit.triangle(gems, place * CFrame.Angles(math.pi, 0, 0), 8, 8, 4, splash.Glow:Lerp(WHITE, 0.3))
			Kit.add(gems, v(5, 3, 3), WHITE, place * CFrame.Angles(math.rad(45), 0, 0), NEON)
		end
	end,
}

-- The rings, pieces and fountains of every portal, planned ahead.
local function plan(index: number, portal: any, place: CFrame)
	local splash = SPLASH[index]
	local across = place * CFrame.Angles(0, 0, math.pi / 2)
	local after = Config.Slow.After
	for wave = 1, (if Kit.calm then 1 else math.min(index, 3) + 1) do
		Kit.wave({ At = portal.At + (wave - 1) * 0.08, Place = across, Radius = portal.Radius * (1 + wave * 0.45), Time = 0.55, Width = 1.4 + index * 0.5, Color = if wave % 2 == 0 then splash.Glow:Lerp(WHITE, 0.5) else splash.Glow })
	end
	-- The burst out of the other side.
	for wave = 0, (if Kit.calm then 0 else 2) do
		Kit.wave({ At = portal.At + after + wave * 0.05, Place = across + v(Config.Slow.Out + wave * 16, 0, 0), Radius = portal.Radius * (0.55 + wave * 0.2), Time = 0.4, Width = 1.2 + index * 0.35, Color = if wave == 1 then splash.Glow:Lerp(WHITE, 0.5) else splash.Glow })
	end
	Kit.spray({ At = portal.At, From = place.Position, Count = splash.Count, Colors = splash.Colors, Size = splash.Size, Speed = splash.Speed, Life = 1,
		Drift = v(120, 6, 0), Spread = v(3, portal.Radius * 1.6, portal.Radius * 1.6), Hole = portal.Radius * 0.55, Flat = true })
	if portal.Name == "INFERNO" then
		-- Lava leaps up on both sides of the way.
		local floor = GameConfig.getGroundY(portal.X)
		for side = -1, 1, 2 do
			local spot = v(portal.X + 16, floor, portal.Z + side * (portal.Radius + 3))
			Kit.spray({ At = portal.At - 0.12, From = spot, Count = 22, Colors = { rgb(255, 90, 16), rgb(255, 176, 30), rgb(226, 44, 14) }, Size = 4, Speed = 78, Life = 1.3, Gravity = 90, Drift = v(60, 0, 0), Spread = v(16, 2, 8), Up = true })
			Kit.wave({ At = portal.At - 0.12, Place = CFrame.new(spot + v(0, 0.6, 0)), Radius = 26, Time = 0.6, Width = 4, Color = splash.Glow })
		end
	end
end

function IntroEggPortals.build()
	table.clear(portals)
	swirlOf = 0
	for index, portal in Config.Portals do
		local make = BUILD[index]
		if make then
			local at = v(portal.X, portal.Y, portal.Z)
			local layers: { Layer } = {}
			make(portal.Radius, function(spin: number, sway: number?, shift: number?): Kit.Group
				local group = Kit.group()
				table.insert(layers, { Group = group, Spin = spin, Sway = sway or 0, Shift = shift or 0 })
				return group
			end, at)
			-- A thin skin of light in the opening, which breaks.
			local wide = portal.Radius * 2 + 1
			local skin = Kit.part(v(0.5, wide, wide), SPLASH[index].Glow, nil, "Cylinder")
			skin.MaterialVariant = ""
			skin.Transparency = 0.72
			table.insert(portals, { Place = CFrame.new(at), At = portal.At, Index = index, Layers = layers, Skin = skin, State = "" })
			plan(index, portal, CFrame.new(at))
		end
	end
	local disc = Kit.part(Vector3.one, WHITE)
	disc.Transparency = 1
	swirlPart = disc
	swirl = Kit.emitter(disc, "Spark", {
		Shape = Enum.ParticleEmitterShape.Disc, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, ShapePartial = 0.85, EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(40, 40), Rate = 60 * Kit.quality, Lifetime = NumberRange.new(0.5, 1), LightEmission = 0.4,
	})
end

function IntroEggPortals.step(clock: number)
	local there = clock >= Config.Events.Release and clock < Config.Events.Explode
	for _, portal in portals do
		local away = clock - portal.At
		local state = if not there or away > AWAKE then "Gone" elseif away < -AWAKE then "Waits" else "Moves"
		if state == "Moves" or state ~= portal.State then
			local pace = if Kit.calm then 0.4 else 1
			local run = math.max(away, -AWAKE)
			local kick = Kit.out(away / 0.7) -- the egg throws them around
			for _, layer in portal.Layers do
				if state == "Gone" then
					Kit.hide(layer.Group.Root)
				else
					local turn = layer.Spin * run * pace + math.sign(layer.Spin) * kick * KICK * pace + math.rad(layer.Sway) * math.sin(run * 1.6)
					Kit.move(layer.Group.Root, portal.Place * CFrame.new(layer.Shift * kick * PART, 0, 0) * CFrame.Angles(turn, 0, 0))
				end
			end
			if state ~= "Gone" and away < 0 then
				Kit.move(portal.Skin, portal.Place)
			else
				Kit.hide(portal.Skin)
			end
		end
		portal.State = state
		-- Sparks around the one the egg flies to.
		local disc, sparks = swirlPart, swirl
		if disc and sparks then
			if there and away > -1.5 and away < 0.4 then
				if swirlOf ~= portal.Index then
					swirlOf = portal.Index
					local radius = Config.Portals[portal.Index].Radius
					disc.Size = v(radius * 2.5, 1, radius * 2.5)
					disc.CFrame = portal.Place * CFrame.Angles(0, 0, -math.pi / 2)
					sparks.Size, sparks.Speed = Kit.fade(radius * 0.08), NumberRange.new(8, radius)
					sparks.Color = ColorSequence.new(SPLASH[portal.Index].Colors[1], SPLASH[portal.Index].Colors[2])
				end
				sparks.Enabled = true
			elseif swirlOf == portal.Index then
				swirlOf = 0
				sparks.Enabled = false
			end
		end
	end
end

-- The particles of a splash. The rest is planned.
function IntroEggPortals.smash(index: number, out: boolean, at: Vector3)
	local splash, portal = SPLASH[index], Config.Portals[index]
	if not splash or not portal then
		return
	end
	if out then
		Kit.puff("Spark", at, splash.Glow, 20 + index * 8, 60 + index * 12, 1.6 + index * 0.4, 0.6)
		return
	end
	Kit.puff("Spark", v(portal.X + 6, portal.Y, portal.Z), splash.Colors[1], 40 + index * 14, 50 + index * 14, 1.8 + index * 0.5, 0.9)
	if portal.Name == "INFERNO" then
		Kit.puff("Fire", v(portal.X + 8, portal.Y - portal.Radius, portal.Z), splash.Glow, 40, 60, 8, 0.8)
	elseif portal.Name == "FROST" then
		Kit.puff("Smoke", v(portal.X + 4, portal.Y - portal.Radius * 0.7, portal.Z), rgb(226, 244, 255), 16, 30, 5, 0.9)
	end
end

function IntroEggPortals.stop()
	table.clear(portals)
	swirl, swirlPart, swirlOf = nil, nil, 0
end

return IntroEggPortals
