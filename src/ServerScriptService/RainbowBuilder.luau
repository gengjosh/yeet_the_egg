--!strict
-- RainbowBuilder: biome 5, x 2250 to 3500. Map folder: YeetMap.Biome5_Rainbow.
-- See docs/AGENTS.md. A theme park in the clouds with two different sides:
--   left   the fairground: hills in rainbow steps, carousel, big wheel, swing
--          ride, slide and tent
--   right  the cloud kingdom: white terraces, sweets as big as houses, a castle
-- A roller coaster runs round both and crosses the lane twice. Its track is
-- worked out here once and written on one part; RainbowLife drives on that.
-- Colours always come in the order of BANDS. Moving parts are tagged
-- "RainbowMover"; a thing of several parts is welded to one anchored root.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BiomeBuilder = require(script.Parent.BiomeBuilder)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)

local RainbowBuilder = {}

local brick, box, solid, persistent = BiomeBuilder.brick, BiomeBuilder.box, BiomeBuilder.solid, BiomeBuilder.persistent
local zRange, gridCells, terraceY = BiomeBuilder.zRange, BiomeBuilder.gridCells, BiomeBuilder.terraceY

local INDEX = 5
local style = Config.getStyle(INDEX)
local rgb = Color3.fromRGB
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon

type Tone = { Light: Color3, Low: Color3 }
local ROSE: Tone = { Light = rgb(255, 128, 158), Low = rgb(230, 88, 130) }
local PEACH: Tone = { Light = rgb(255, 176, 112), Low = rgb(248, 152, 96) }
local LEMON: Tone = { Light = rgb(255, 226, 112), Low = rgb(246, 194, 72) }
local MINT: Tone = { Light = rgb(154, 238, 170), Low = rgb(108, 212, 146) }
local SKY: Tone = { Light = rgb(134, 214, 255), Low = rgb(94, 180, 242) }
local IRIS: Tone = { Light = rgb(164, 170, 255), Low = rgb(130, 132, 236) }
local LILAC: Tone = { Light = rgb(212, 152, 250), Low = rgb(176, 112, 228) }
local BANDS = { ROSE, PEACH, LEMON, MINT, SKY, IRIS, LILAC }

local WHITE, CLOUD, CLOUD_LOW = rgb(255, 253, 255), rgb(244, 242, 255), rgb(216, 216, 246)
local WAFER, WAFER_LOW = rgb(240, 190, 122), rgb(214, 148, 86)
local CREAM = rgb(255, 242, 214)
local CHERRY = rgb(240, 62, 92)
local GLOW = rgb(255, 232, 130)
local DARK = rgb(92, 66, 150)
local HAZE = rgb(244, 224, 250)
local SKINS = { rgb(255, 214, 170), rgb(222, 162, 116), rgb(158, 106, 80) }

-- LAYOUT (studs)
local X0 = GameConfig.Biomes[INDEX].Start / GameConfig.MetersPerStud
local X1 = GameConfig.Biomes[INDEX].End / GameConfig.MetersPerStud
local LANE_Y = GameConfig.getGroundY(X0 + 1)
local WALL_Z, OUTER_Z = Config.LaneHalfWidth, Config.HillOuterZ
local LEVELS = Config.TerraceSteps + 1 -- terrace tops at 29, 39, 49, 59 and 69
local LEFT, RIGHT = -1, 1

-- How far from the middle of the lane each level begins, from an X on. Levels
-- close together make a cliff in stripes with a wide flat place before it.
type Section = { X: number, Near: { number } }
local STEPS = { 75, 89, 103, 117, 131 } -- the shape that all biomes join with
local PARK = { 75, 89, 127, 129.5, 132 }
local LAWN = { 75, 127, 129.5, 132, 134.5 }
local CASTLE = { 75, 95, 98, 139, 142 }
local SECTIONS: { [number]: { Section } } = {
	[LEFT] = {
		{ X = 0, Near = STEPS }, { X = 50, Near = LAWN }, { X = 175, Near = STEPS }, { X = 250, Near = PARK },
		{ X = 475, Near = STEPS }, { X = 525, Near = PARK }, { X = 700, Near = LAWN }, { X = 800, Near = PARK },
		{ X = 950, Near = STEPS }, { X = 1050, Near = LAWN }, { X = 1225, Near = STEPS },
	},
	[RIGHT] = {
		{ X = 0, Near = STEPS }, { X = 50, Near = { 75, 93, 109, 126, 142 } }, { X = 125, Near = LAWN }, { X = 225, Near = STEPS },
		{ X = 375, Near = CASTLE }, { X = 550, Near = PARK }, { X = 700, Near = STEPS }, { X = 750, Near = PARK },
		{ X = 975, Near = STEPS }, { X = 1075, Near = LAWN }, { X = 1200, Near = STEPS },
	},
}

-- A place to build in. Its front looks along -Z, y = 0 is the ground.
-- Scale makes blocks bigger, and their distance from the middle.
type Site = { Parent: Instance, At: CFrame, Scale: number? }
type Chunks = (x: number) -> Instance

local function band(index: number): Tone
	return BANDS[(index - 1) % #BANDS + 1]
end

-- PARTS -----------------------------------------------------------------------
-- x and z are the middle of the block, y is its foot.
local function block(site: Site, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, turn: CFrame?, material: Enum.Material?): Part
	local s = site.Scale or 1
	local at = site.At * CFrame.new(x * s, (y + h / 2) * s, z * s)
	return brick(site.Parent, "Block", Vector3.new(w, h, d) * s, if turn then at * turn else at, color, material)
end

-- The same, with a shadow: for big shapes only.
local function big(site: Site, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, turn: CFrame?): Part
	local p = block(site, w, h, d, x, y, z, color, turn)
	p.CastShadow = true
	return p
end

-- Round the toy-brick way: two crossed blocks. Their tops differ a little, or
-- they would flicker.
local function puck(site: Site, w: number, h: number, x: number, y: number, z: number, color: Color3): { BasePart }
	return { big(site, w, h, w * 0.68, x, y, z, color), block(site, w * 0.68, h - 0.15, w, x, y, z, color) }
end

-- Rounder: eight sides out of four blocks.
local function drum(site: Site, w: number, h: number, x: number, y: number, z: number, color: Color3): { BasePart }
	local parts: { BasePart } = {}
	for index = 0, 3 do
		local p = block(site, w, h - index * 0.12, w * 0.414, x, y, z, color, CFrame.Angles(0, index * math.pi / 4, 0))
		p.CastShadow = index == 0
		table.insert(parts, p)
	end
	return parts
end

local function beam(site: Site, from: Vector3, to: Vector3, width: number, color: Color3): Part
	return brick(site.Parent, "Beam", Vector3.new(width, width, (to - from).Magnitude), site.At * CFrame.lookAt((from + to) / 2, to), color)
end

-- One band of an arch or a wheel: blocks around `center`, in its X-Y plane,
-- from one angle to another. `inner` is the distance to the inside.
local function arc(parent: Instance, center: CFrame, inner: number, thick: number, depth: number, from: number, to: number, count: number, color: (index: number) -> Color3): { BasePart }
	local parts: { BasePart } = {}
	local step = (to - from) / count
	local length = 2 * (inner + thick) * math.tan(step / 2)
	for index = 1, count do
		local at = center * CFrame.Angles(0, 0, from + (index - 0.5) * step) * CFrame.new(inner + thick / 2, 0, 0)
		-- Every other one a little thinner, or the overlaps would flicker
		local p = brick(parent, "Arc", Vector3.new(thick, length, depth - index % 2 * 0.3), at, color(index))
		table.insert(parts, p)
	end
	return parts
end

-- Rainbow arch in the X-Y plane of `center`. The outside is the first band.
local function rainbow(parent: Instance, center: CFrame, inner: number, thick: number, depth: number, bands: number, count: number, haze: number)
	for index = 1, bands do
		local tone = band(index)
		local color = tone.Light:Lerp(HAZE, haze)
		for _, p in arc(parent, center, inner + (bands - index) * thick, thick, depth + index % 2 * 1.6, 0, math.pi, count, function()
			return color
		end) do
			p.CastShadow = index == 1 and haze == 0
		end
	end
end

local function cloud(site: Site, s: number, x: number, y: number, z: number): { BasePart }
	return {
		block(site, 20 * s, 5 * s, 11 * s, x, y, z, CLOUD_LOW),
		block(site, 16 * s, 6.6 * s, 12.4 * s, x + 1 * s, y + 1.4 * s, z, CLOUD),
		block(site, 9 * s, 6.6 * s, 9 * s, x - 1.5 * s, y + 4.6 * s, z + 0.6 * s, WHITE),
	}
end

-- MOVING THINGS ---------------------------------------------------------------
local function move(p: BasePart, motion: string, attributes: { [string]: any }?)
	p:SetAttribute("Motion", motion)
	for key, value in attributes or {} do
		p:SetAttribute(key, value)
	end
	CollectionService:AddTag(p, "RainbowMover")
end

-- Welds parts to one invisible anchored root, so moving the root moves them all.
local function group(parent: Instance, at: CFrame, parts: { BasePart }, motion: string, attributes: { [string]: any }?)
	local root = brick(parent, "Root", Vector3.one, at, WHITE, SMOOTH)
	root.Transparency = 1
	for _, p in parts do
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = root, p
		weld.C0 = at:ToObjectSpace(p.CFrame)
		weld.Parent = p
		p.Massless = true
		p.Anchored = false
	end
	move(root, motion, attributes)
end

local function join(lists: { { BasePart } }): { BasePart }
	local all: { BasePart } = {}
	for _, list in lists do
		for _, p in list do
			table.insert(all, p)
		end
	end
	return all
end

-- A flag on a pole that stands at x, y, z.
local function flag(site: Site, h: number, s: number, x: number, y: number, z: number, tone: Tone, seed: number)
	block(site, 0.9 * s, h, 0.9 * s, x, y, z, WHITE)
	local p = block(site, 6 * s, 3.4 * s, 0.6 * s, x + 3.4 * s, y + h - 3.8 * s, z, tone.Light)
	move(p, "Flag", { Seed = seed, Reach = 3.2 * s })
end

-- TERRAIN ---------------------------------------------------------------------
local function getSection(side: number, x: number): Section
	local found = SECTIONS[side][1]
	for _, section in SECTIONS[side] do
		if x >= X0 + section.X then
			found = section
		end
	end
	return found
end

-- Height of the ground. z may be on either side.
local function groundY(x: number, z: number): number
	local near = getSection(math.sign(z), x).Near
	local y = LANE_Y
	for level = 1, LEVELS do
		if math.abs(z) >= near[level] then
			y = terraceY(level - 1)
		end
	end
	return y
end

local function buildTerrain(zone: Instance, chunkAt: Chunks, side: number, rng: Random)
	local walls, terraces = persistent(zone, "Walls"), persistent(zone, "Terraces")
	local left = side == LEFT
	-- The wall: lilac on the left, sky blue on the right, darker below
	local high, low = rgb(216, 184, 255), rgb(188, 154, 246)
	if not left then
		high, low = rgb(176, 216, 255), rgb(142, 192, 252)
	end
	local middle = LANE_Y + Config.WallHeight * 0.45
	local wall0, wall1 = zRange(side, WALL_Z, WALL_Z + 1)
	for _, cell in gridCells(X0, X1, 50) do
		local shade = cell.Index % 2 * 0.3
		box(walls, "Wall", Vector3.new(cell.Low, LANE_Y, wall0), Vector3.new(cell.High, middle, wall1), low:Lerp(high, shade))
		box(walls, "Wall", Vector3.new(cell.Low, middle, wall0), Vector3.new(cell.High, terraceY(0) - 1, wall1), high:Lerp(low, shade))
	end

	local sections = SECTIONS[side]
	for index, section in sections do
		local x0 = X0 + section.X
		local x1 = if index < #sections then X0 + sections[index + 1].X else X1
		for level = 1, LEVELS do
			local top, near = terraceY(level - 1), section.Near[level]
			local tone = band(level)
			-- Fairground: one colour a level, in order. Kingdom: white on pale lilac.
			local light, low = tone.Light, tone.Low
			if not left then
				light = if level % 2 == 0 then CLOUD else WHITE
				low = CLOUD_LOW:Lerp(band(level + 3).Light, 0.35)
			end
			local z0, z1 = zRange(side, near + 0.5, OUTER_Z)
			-- Each level a hair shorter, so the ends of the hills do not flicker
			solid(terraces, "Hill", Vector3.new(x0 + level * 0.04, LANE_Y - 1, z0), Vector3.new(x1 - level * 0.04, top - 0.5, z1), if level == LEVELS and left then SKY.Light else low).CastShadow = true
			local far = if level < LEVELS then section.Near[level + 1] + 0.4 else near + 14
			z0, z1 = zRange(side, near - 0.7, far)
			-- The thin stripes of a cliff need no squares
			for _, cell in gridCells(x0, x1, if far - near < 5 then 125 else 50) do
				local color = if cell.Index % 2 == 0 then light else light:Lerp(low, 0.22)
				box(terraces, "Terrace", Vector3.new(cell.Low, top - 3.4, z0), Vector3.new(cell.High, top, z1), color)
			end
		end
	end

	-- Icing over the edge of the wall: long and short in turn
	local count = math.floor((X1 - X0) / 15.6 + 0.5)
	for index = 1, count do
		local x = X0 + (index - 0.5) * (X1 - X0) / count
		local long = index % 2 == 0
		local h = if long then rng:NextNumber(7, 11) else rng:NextNumber(4, 5.5)
		local thick = if long then 1.8 else 2.6
		local site: Site = { Parent = chunkAt(x), At = CFrame.lookAlong(Vector3.new(x, terraceY(0) + 0.15, side * (WALL_Z - 0.5)), Vector3.new(0, 0, -side)) }
		block(site, if long then 13 else 16.2, h, thick, 0, -h - (if long then 0.2 else 0), -thick / 2, if long then CLOUD else WHITE)
	end
end

-- THE COASTER -------------------------------------------------------------------
type Knot = { P: Vector3, Up: Vector3 }
type Track = {
	Count: number, Length: number, Lap: number,
	At: { CFrame }, -- on top of the rails, evenly spaced, nose forward
	Clock: { number }, -- how far a train is, at evenly spaced times
}
local TICKS = 200
local TRAINS, CARS, CAR_GAP = 3, 5, 16

-- A vertical loop that faces the lane. It leaves nearer the lane than it came.
local function addLoop(knots: { Knot }, x: number, y: number, r: number, zIn: number, zOut: number, way: number)
	for index = 0, 12 do
		local angle = index * math.pi / 6
		local across, up = math.sin(angle) * way, math.cos(angle)
		table.insert(knots, { P = Vector3.new(x + across * r, y + r - up * r, zIn + (zOut - zIn) * index / 12), Up = Vector3.new(-across, up, 0) })
	end
end

-- The points the track goes through, X counted from the start of the biome.
local function getKnots(): { Knot }
	local knots: { Knot } = {}
	local function through(points: { Vector3 })
		for _, p in points do
			table.insert(knots, { P = Vector3.new(X0 + p.X, p.Y, p.Z), Up = Vector3.yAxis })
		end
	end
	-- Left side, down the lane: a long drop, a loop, over the hill behind the wheel
	through({
		Vector3.new(220, 109, 66), Vector3.new(220, 109, 0), Vector3.new(220, 109, -66), Vector3.new(230, 107, -102), Vector3.new(256, 102, -126),
		Vector3.new(292, 84, -128), Vector3.new(328, 57, -118), Vector3.new(364, 47, -111),
	})
	addLoop(knots, X0 + 400, 46.5, 28, -110, -97, 1)
	through({
		Vector3.new(438, 48, -97), Vector3.new(480, 62, -99), Vector3.new(520, 82, -116), Vector3.new(560, 94, -146), Vector3.new(610, 98, -156), Vector3.new(660, 89, -153),
		Vector3.new(705, 80, -148), Vector3.new(750, 92, -146), Vector3.new(790, 84, -134), Vector3.new(828, 60, -114), Vector3.new(864, 47, -104), Vector3.new(902, 54, -106),
		Vector3.new(945, 80, -120), Vector3.new(985, 102, -128), Vector3.new(1018, 110, -110), Vector3.new(1034, 110, -66), Vector3.new(1034, 110, 0), Vector3.new(1034, 110, 66),
	})
	-- Right side, back again: another loop, then hops past the castle gate
	through({ Vector3.new(1020, 109, 104), Vector3.new(990, 100, 124), Vector3.new(952, 76, 122), Vector3.new(916, 53, 117), Vector3.new(890, 46.5, 116) })
	addLoop(knots, X0 + 845, 46, 28, 116, 103, -1)
	through({
		Vector3.new(806, 47, 103), Vector3.new(765, 58, 104), Vector3.new(722, 74, 116), Vector3.new(680, 86, 140), Vector3.new(635, 94, 154), Vector3.new(595, 82, 146), Vector3.new(560, 58, 112), Vector3.new(528, 45, 90),
		Vector3.new(496, 52, 86), Vector3.new(464, 44, 85), Vector3.new(432, 52, 86), Vector3.new(400, 44, 88), Vector3.new(364, 58, 98), Vector3.new(322, 84, 120), Vector3.new(284, 102, 130), Vector3.new(244, 109, 114),
	})
	return knots
end

local function computeTrack(): Track
	-- A smooth closed curve through the points, in small steps
	local knots = getKnots()
	local many = #knots
	local fine: { Knot } = {}
	for index = 1, many do
		local a, b, c, d = knots[(index - 2) % many + 1], knots[index], knots[index % many + 1], knots[(index + 1) % many + 1]
		local before, own, after = (b.P - a.P).Magnitude, (c.P - b.P).Magnitude, (d.P - c.P).Magnitude
		local from = ((b.P - a.P) * (own / before) + (c.P - b.P) * (before / own)) * (own / (before + own))
		local to = ((c.P - b.P) * (after / own) + (d.P - c.P) * (own / after)) * (own / (own + after))
		for step = 0, 15 do
			local t = step / 16
			local t2, t3 = t * t, t * t * t
			table.insert(fine, {
				P = b.P * (2 * t3 - 3 * t2 + 1) + from * (t3 - 2 * t2 + t) + c.P * (3 * t2 - 2 * t3) + to * (t3 - t2),
				Up = b.Up:Lerp(c.Up, t),
			})
		end
	end

	-- The same curve in equal steps of about 8 studs
	local length = 0
	for index, knot in fine do
		length += (fine[index % #fine + 1].P - knot.P).Magnitude
	end
	local count = math.floor(length / 8 + 0.5)
	local step = length / count
	local even: { Knot } = {}
	local done = 0
	for index, knot in fine do
		local following = fine[index % #fine + 1]
		local size = (following.P - knot.P).Magnitude
		while #even < count and #even * step <= done + size do
			local t = (#even * step - done) / size
			table.insert(even, { P = knot.P:Lerp(following.P, t), Up = knot.Up:Lerp(following.Up, t) })
		end
		done += size
	end

	-- Low is fast, high is slow
	local speeds: { number } = {}
	for index, knot in even do
		speeds[index] = math.sqrt(94 * (123 - knot.P.Y))
	end
	-- Lean into the bends, more when fast. Smoothed, so a car rolls gently.
	local looks: { Vector3 }, leans: { number } = {}, {}
	for index = 1, count do
		looks[index] = (even[index % count + 1].P - even[(index - 2) % count + 1].P).Unit
	end
	for index = 1, count do
		local look, level = looks[index], Vector3.new(looks[index].X, 0, looks[index].Z)
		leans[index] = 0
		if even[index].Up.Y > 0.95 and level.Magnitude > 0.5 then
			local bend = (looks[index % count + 1] - looks[(index - 2) % count + 1]) / (2 * step)
			leans[index] = math.clamp(bend:Dot(look:Cross(Vector3.yAxis).Unit) * speeds[index] ^ 2 / 70, -0.8, 0.8)
		end
	end
	for _ = 1, 4 do
		local old = table.clone(leans)
		for index = 1, count do
			leans[index] = (old[(index - 2) % count + 1] + old[index] * 2 + old[index % count + 1]) / 4
		end
	end
	local at: { CFrame } = {}
	for index, knot in even do
		local look = looks[index]
		local side = look:Cross(knot.Up).Unit
		at[index] = CFrame.lookAlong(knot.P, look, knot.Up + side * leans[index])
	end

	-- How far a train is at each moment
	local times: { number } = { 0 }
	for index = 1, count do
		times[index + 1] = times[index] + step * 2 / (speeds[index] + speeds[index % count + 1])
	end
	local lap = times[count + 1]
	local clock: { number } = {}
	local passed = 1
	for tick = 0, TICKS - 1 do
		local now = tick / TICKS * lap
		while times[passed + 1] <= now do
			passed += 1
		end
		clock[tick + 1] = (passed - 1 + (now - times[passed]) / (times[passed + 1] - times[passed])) * step
	end
	return { Count = count, Length = length, Lap = lap, At = at, Clock = clock }
end

-- Is there room for something w wide and up to `top` high beside the track?
local function isClear(track: Track, x: number, z: number, w: number, top: number): boolean
	for _, at in track.At do
		if at.Y - 4 < top and math.abs(at.X - x) < w / 2 + 9 and math.abs(at.Z - z) < w / 2 + 7 then
			return false
		end
	end
	return true
end

local function buildTrack(zone: Instance, chunkAt: Chunks, track: Track)
	local model = persistent(zone, "Coaster")
	local sheet = brick(model, "Track", Vector3.one, CFrame.new(X0 + 400, 40, -140), WHITE, SMOOTH)
	sheet.Transparency = 1
	for index, at in track.At do
		sheet:SetAttribute(`P{index - 1}`, at)
	end
	for index, distance in track.Clock do
		sheet:SetAttribute(`S{index - 1}`, distance)
	end
	sheet:SetAttribute("Count", track.Count)
	sheet:SetAttribute("Length", track.Length)
	sheet:SetAttribute("Lap", track.Lap)
	sheet:SetAttribute("Ticks", TICKS)
	CollectionService:AddTag(sheet, "RainbowTrack")

	-- The bed: the colours in order, four steps each. Straight steps share a part.
	local at = track.At
	local index, made = 1, 0
	while index <= track.Count do
		local tone = band((index - 1) // 4 + 1)
		local last = index + 1
		while (last - 1) % 4 ~= 0 and last <= track.Count do
			local a, b = at[index], at[last]
			if a.LookVector:Dot(b.LookVector) < 0.997 or a.UpVector:Dot(b.UpVector) < 0.997 then
				break
			end
			last += 1
		end
		made += 1
		local a, b = at[index], at[(last - 1) % track.Count + 1]
		local middle, look = a.Position:Lerp(b.Position, 0.5), b.Position - a.Position
		local frame = CFrame.lookAlong(middle, look, a.UpVector + b.UpVector)
		local long, slim = look.Magnitude, made % 2 * 0.24
		local bed = brick(model, "Bed", Vector3.new(8 - slim, 1.9 - slim, long + 0.7), frame * CFrame.new(0, -1.9, 0), tone.Light)
		bed.CastShadow = true
		local parent = chunkAt(middle.X)
		-- The loops have so many short rails that they do not fit in their chunk
		local holder = if a.UpVector.Y < 0.35 then model else parent
		for _, way in { -1, 1 } do
			brick(holder, "Rail", Vector3.new(1.1 - slim, 1.2 - slim, long + 0.4), frame * CFrame.new(way * 2.9, -0.6, 0), WHITE)
		end
		index = last
	end
	for sleeper = 1, track.Count, 4 do
		local frame = at[sleeper]
		brick(chunkAt(frame.X), "Sleeper", Vector3.new(10.4, 1.2, 1.9), frame * CFrame.new(0, -2.1, 0), band((sleeper - 1) // 4 + 1).Low)
	end

	-- Where it crosses the lane: a white girder on two striped towers
	for _, x in { X0 + 220, X0 + 1034 } do
		box(model, "Girder", Vector3.new(x - 2.6, 99.5, -66), Vector3.new(x + 2.6, 103.4, 66), WHITE).CastShadow = true
		for step = -5, 5 do
			box(model, "Truss", Vector3.new(x - 3.4, 98.6, step * 11.5 - 2), Vector3.new(x + 3.4, 107, step * 11.5 + 2), band(step + 6).Light)
		end
		for _, side in { LEFT, RIGHT } do
			local site: Site = { Parent = model, At = CFrame.new(x, LANE_Y, side * 69.2) }
			big(site, 7.6, 111, 7.6, 0, 0, 0, WHITE)
			for stripe = 0, 6 do
				block(site, 9, 7, 9, 0, 4 + stripe * 14.6, 0, band(7 - stripe).Light)
			end
			block(site, 11, 3, 11.4, 0, 0, 0, CLOUD_LOW)
			block(site, 11, 3, 11, 0, 103, 0, WHITE)
		end
	end

	-- Posts under the rest, and tall masts beside the loops
	local since = 0
	for _, frame in at do
		since += 1
		local p = frame.Position
		local ground = groundY(p.X, p.Z)
		if since >= 7 and math.abs(p.Z) > 80 and frame.UpVector.Y > 0.7 and frame.LookVector.Y < 0.75 and p.Y - ground > 7 then
			-- Not through the track where it passes under itself
			local free = true
			for _, other in at do
				local q = other.Position
				if q.Y < p.Y - 8 and math.abs(q.X - p.X) < 7 and math.abs(q.Z - p.Z) < 7 then
					free = false
				end
			end
			if free then
				since = 0
				local h = p.Y - 2.6 - ground
				local site: Site = { Parent = model, At = CFrame.new(p.X, ground, p.Z) }
				big(site, 2.8, h + 0.5, 2.8, 0, -0.5, 0, WHITE)
				block(site, 5, 2, 5, 0, -0.4, 0, IRIS.Light)
				if h > 24 then
					block(site, 3.8, 2.4, 3.8, 0, h * 0.6, 0, ROSE.Light)
				end
			end
		end
	end
	for _, loop in { { 400, 28, -118, 46.5 }, { 845, 28, 125, 46 } } do
		local x, r, z, y = X0 + loop[1], loop[2], loop[3], loop[4]
		local ground = groundY(x, z)
		local site: Site = { Parent = model, At = CFrame.new(x, ground, z) }
		for _, way in { -1, 1 } do
			local mast = y + r * 2 - ground + 3
			big(site, 3.4, mast, 3.4, way * (r + 7), -0.5, 0, WHITE)
			block(site, 5, 3, 5, way * (r + 7), mast - 0.6, 0, LEMON.Light)
			block(site, 4.6, 3, 4.6, way * (r + 7), mast * 0.45, 0, ROSE.Light)
			block(site, 6, 2.4, 6, way * (r + 7), -0.4, 0, IRIS.Light)
		end
		block(site, r * 2 + 14, 2.6, 2.6, 0, y + r * 2 - ground - 1, 0.2, WHITE)
	end
end

-- Chunky cars, nose toward -Z, standing on the rails. Every train has its own
-- colour, so it stands out from the track.
local function buildTrains(zone: Instance, track: Track)
	local model = persistent(zone, "Trains")
	for train, tone in { ROSE, SKY, LEMON } do
		for car = 0, CARS - 1 do
			local front = car == 0
			local at = track.At[(train - 1) * (track.Count // TRAINS) + 60 - car * 2]
			local site: Site = { Parent = model, At = at, Scale = 1.2 }
			local parts: { BasePart } = {
				block(site, 7, 1.4, 10.4, 0, 0.15, 0, DARK),
				big(site, 8.6, 3.2, 11.4, 0, 1.3, 0, tone.Low),
				block(site, 9.2, 1.2, 11.8, 0, 3.7, 0, WHITE),
				block(site, 8, 3, 3.4, 0, 4.4, -3.8, tone.Light),
				block(site, 8, 6, 1.8, 0, 4.4, 4.6, tone.Light),
			}
			if front then
				table.insert(parts, block(site, 6.6, 3.4, 3, 0, 1, -6.8, tone.Light))
				table.insert(parts, block(site, 4.4, 2, 2, 0, 1.6, -8.6, WHITE))
				table.insert(parts, block(site, 5, 1.2, 0.8, 0, 5.4, -5.4, GLOW, nil, NEON))
			end
			for _, way in { -1, 1 } do
				local who = train * 3 + car * 2 + way
				table.insert(parts, block(site, 2.8, 3.6, 2.4, way * 2, 4.2, 1.6, band(who + 1).Light))
				table.insert(parts, block(site, 2.5, 2.4, 2.4, way * 2, 7.8, 1.5, SKINS[who % 3 + 1]))
				-- Arms up!
				table.insert(parts, block(site, 0.9, 4.6, 1, way * 3.7, 6.4, 1.1, SKINS[who % 3 + 1], CFrame.Angles(-0.25, 0, -way * 0.18)))
			end
			group(model, at, parts, "Car", { Always = true, Phase = (train - 1) / TRAINS, Behind = car * CAR_GAP })
		end
	end
end

-- FAIRGROUND ------------------------------------------------------------------
local function carousel(site: Site)
	for step = 0, 1 do
		drum(site, 40 - step * 4, 1.8, 0, step * 1.6 - 0.3, 0, if step == 0 then ROSE.Low else WHITE)
	end
	local turning = join({ puck(site, 9, 17, 0, 3, 0, LEMON.Light) })
	-- A roof of eight slabs in the order of the rainbow, with a white crown
	for index = 1, 8 do
		local at = site.At * CFrame.Angles(0, index * math.pi / 4, 0)
		local tone = if index == 8 then { Light = WHITE, Low = CLOUD_LOW } else band(index)
		local slab = brick(site.Parent, "Roof", Vector3.new(15.4, 1.8, 19 - index % 2 * 0.3), at * CFrame.new(0, 24, -10) * CFrame.Angles(-0.4, 0, 0), tone.Light)
		slab.CastShadow = true
		table.insert(turning, slab)
		table.insert(turning, brick(site.Parent, "Valance", Vector3.new(15.8 - index % 2 * 0.3, 4, 1.4), at * CFrame.new(0, 19, -18.8), tone.Low))
	end
	turning = join({ turning, puck(site, 8, 3, 0, 27, 0, WHITE), puck(site, 5, 3, 0, 30, 0, LEMON.Light), { block(site, 2.4, 2.4, 2.4, 0, 33, 0, GLOW, CFrame.Angles(0, 0.8, 0), NEON) } })
	group(site.Parent, site.At, turning, "Turn", { Speed = 0.42 })
	for index = 1, 7 do
		local spot: Site = { Parent = site.Parent, At = site.At * CFrame.Angles(0, index / 7 * math.pi * 2, 0) * CFrame.new(-13, 3, 0) }
		local tone = band(index)
		group(site.Parent, site.At, {
			block(spot, 0.8, 16, 0.8, 0, 0.5, 0, LEMON.Low),
			block(spot, 2.8, 3, 6.4, 0, 4.4, 0, WHITE), block(spot, 2, 4.6, 2.2, 0, 6, -3.2, WHITE, CFrame.Angles(0.3, 0, 0)),
			block(spot, 2.1, 1.8, 3.4, 0, 9.4, -4.4, CLOUD),
			block(spot, 3.3, 1.4, 2.6, 0, 6.8, 0.6, tone.Light),
		}, "Horse", { Speed = 0.42, Seed = index * 1.8 })
	end
end

local WHEEL_SPEED = 0.16
local function bigWheel(site: Site)
	local r, y = 40, 52
	-- Platform and legs
	big(site, 58, 3, 26, 0, -0.5, 0, WHITE)
	block(site, 50, 1.6, 22, 0, 2.4, -1, ROSE.Light)
	for _, z in { -8, 8 } do
		for _, way in { -1, 1 } do
			beam(site, Vector3.new(way * 21, 0, z), Vector3.new(way * 1.5, y + 1, z), 3.6, WHITE).CastShadow = true
		end
		block(site, 26, 2.6, 2.6, 0, y * 0.42, z, LILAC.Light)
	end
	local hub = site.At * CFrame.new(0, y, 0)
	local turning = arc(site.Parent, hub, r - 2.6, 5, 5, 0, math.pi * 2, 21, function(index)
		return band((index - 1) // 3 + 1).Light
	end)
	for spoke = 0, 3 do
		local p = brick(site.Parent, "Spoke", Vector3.new(r * 2 - 2, 2.2, 2.4 + spoke * 0.3), hub * CFrame.Angles(0, 0, spoke * math.pi / 4), WHITE)
		table.insert(turning, p)
	end
	table.insert(turning, brick(site.Parent, "Hub", Vector3.new(11, 11, 19), hub, ROSE.Light))
	table.insert(turning, brick(site.Parent, "Hub", Vector3.new(11, 11, 18.6), hub * CFrame.Angles(0, 0, math.pi / 4), ROSE.Low))
	table.insert(turning, brick(site.Parent, "Star", Vector3.new(5, 5, 20), hub * CFrame.Angles(0, 0, 0.4), GLOW, NEON))
	for _, p in turning do
		p.CastShadow = true
	end
	group(site.Parent, hub, turning, "Spin", { Speed = WHEEL_SPEED, Always = true })
	for index = 1, 12 do
		local angle = index / 12 * math.pi * 2
		local at = hub * CFrame.new(math.cos(angle) * r, math.sin(angle) * r, 0)
		local cabin: Site = { Parent = site.Parent, At = at }
		local tone = band(index)
		group(site.Parent, at, {
			block(cabin, 1.4, 2, 7.6, 0, -1, 0, WHITE), block(cabin, 8.6, 1.6, 8.6, 0, -3, 0, tone.Low), block(cabin, 6.4, 3.6, 6.4, 0, -6.4, 0, CREAM), block(cabin, 8, 3.4, 8, 0, -9.6, 0, tone.Light),
		}, "Cabin", { Angle = angle, Radius = r, Speed = WHEEL_SPEED, Seed = index * 2.1, Always = true })
	end
end

local function swingRide(site: Site)
	puck(site, 32, 2.4, 0, -0.3, 0, IRIS.Light)
	block(site, 12, 5, 12, 0, 1.8, 0, WHITE)
	for step = 0, 2 do
		puck(site, 9 - step, 11.6, 0, 6.6 + step * 11.4, 0, if step % 2 == 0 then MINT.Light else WHITE)
	end
	local turning = join({ drum(site, 32, 3, 0, 40, 0, WHITE), puck(site, 26, 3.4, 0, 42.8, 0, ROSE.Light), { block(site, 14, 4, 14, 0, 46, 0, LEMON.Light), block(site, 5, 5, 5, 0, 49.8, 0, WHITE) } })
	for index = 1, 8 do
		-- Chairs fly outward on their ropes
		local at = site.At * CFrame.Angles(0, index / 8 * math.pi * 2, 0) * CFrame.new(0, 40, -14.5) * CFrame.Angles(0.62, 0, 0)
		local seat: Site = { Parent = site.Parent, At = at * CFrame.Angles(0, math.pi / 2, 0) }
		local tone = band(index)
		for _, p in {
			block(seat, 0.6, 14, 0.6, 0, -14, 0, WHITE), block(seat, 4, 1.2, 4, 0, -15.6, 0, tone.Low), block(seat, 2.4, 3.4, 2.4, 0, -14.4, 0, tone.Light), block(seat, 2.2, 2.1, 2.2, 0, -11, 0, SKINS[index % 3 + 1]),
		} do
			table.insert(turning, p)
		end
	end
	group(site.Parent, site.At, turning, "Turn", { Speed = 0.7 })
end

-- A striped tower with a slide around it.
local function slideTower(site: Site)
	for step = 0, 4 do
		puck(site, 23 - step * 2.4, 12.8, 0, step * 12.6 - 0.3, 0, if step % 2 == 0 then ROSE.Light else WHITE)
	end
	puck(site, 19, 2, 0, 62.6, 0, LEMON.Light)
	block(site, 9, 6, 9, 0, 64, 0, GLOW, nil, NEON)
	for _, way in { -1, 1 } do
		block(site, 2, 6, 11, way * 5, 64, 0, WHITE)
	end
	for step, w in { 18, 11, 5 } do
		big(site, w, 3.8, w, 0, 68 + step * 3.6, 0, if step % 2 == 1 then SKY.Light else SKY.Low)
	end
	flag(site, 12, 1.4, 0, 82, 0, ROSE, 1)
	local count = 20
	for index = 0, count - 1 do
		local down = index / count
		local r = 11 + down * 7
		-- As steep as the next piece needs
		local tilt = math.atan2(60 / count, r * math.pi / 5)
		local frame = site.At * CFrame.Angles(0, index * math.pi / 5 - 0.2, 0) * CFrame.new(0, 60 - down * 60, -r - 1.4) * CFrame.Angles(0, 0, tilt)
		brick(site.Parent, "Slide", Vector3.new(r * 0.8 + 2, 2.8 - index % 2 * 0.3, 7), frame, band(index // 3 + 1).Light).CastShadow = true
	end
end

local function circusTent(site: Site)
	for index = 0, 11 do
		local at = site.At * CFrame.Angles(0, index * math.pi / 6, 0)
		local light = index % 2 == 0
		local tone = if light then WHITE else ROSE.Light
		brick(site.Parent, "Wall", Vector3.new(12.6, 17, 2 - index % 2 * 0.3), at * CFrame.new(0, 8, -22), tone).CastShadow = true
		brick(site.Parent, "Roof", Vector3.new(13.6, 1.8, 19), at * CFrame.new(0, 22, -16.4) * CFrame.Angles(-0.52, 0, 0) * CFrame.new(0, index % 2 * 0.2, 0), tone).CastShadow = true
		brick(site.Parent, "Peak", Vector3.new(6.2, 1.8, 18), at * CFrame.new(0, 34, -5) * CFrame.Angles(-1.05, 0, 0) * CFrame.new(0, index % 2 * 0.2, 0), tone)
	end
	-- The way in
	block(site, 13, 14, 1.4, 0, 0, -23.4, DARK)
	for _, way in { -1, 1 } do
		block(site, 4.4, 15, 1.6, way * 7, 0, -24.4, LEMON.Light, CFrame.Angles(0, 0, way * 0.12))
	end
	flag(site, 12, 1.5, 0, 40, 0, IRIS, 2)
end

-- CLOUD KINGDOM ---------------------------------------------------------------
-- A disc on a stick, face to the lane, with a white pinwheel that turns.
local function lollipop(site: Site, s: number, tone: Tone, seed: number)
	block(site, 2.6 * s, 26 * s, 2.6 * s, 0, -0.5, 0, WHITE)
	for ring = 0, 1 do
		block(site, 3.3 * s, 3 * s, 3.3 * s, 0, (5 + ring * 7) * s, 0, tone.Light)
	end
	local hub = site.At * CFrame.new(0, 31 * s, 0)
	local parts: { BasePart } = {}
	for index = 0, 3 do
		local p = brick(site.Parent, "Candy", Vector3.new(22, 9.1, 4 - index * 0.1) * s, hub * CFrame.Angles(0, 0, index * math.pi / 4), tone.Light)
		p.CastShadow = index == 0
		table.insert(parts, p)
	end
	for index = 0, 2 do
		table.insert(parts, brick(site.Parent, "Swirl", Vector3.new(17.6, 2.8, 4.9 - index * 0.2) * s, hub * CFrame.Angles(0, 0, index * math.pi / 3), WHITE))
	end
	table.insert(parts, brick(site.Parent, "Heart", Vector3.new(6.4, 6.4, 5.6) * s, hub * CFrame.Angles(0, 0, 0.5), tone.Low))
	group(site.Parent, hub, parts, "Spin", { Speed = if seed % 2 < 1 then 0.8 else -0.6, Seed = seed })
end

local function iceCream(site: Site, s: number, first: number)
	cloud(site, 1.5 * s, 0, -1, -1 * s)
	for step = 0, 4 do
		puck(site, (9 + step * 4.4) * s, 7 * s, 0, (4 + step * 6.6) * s, 0, if step % 2 == 0 then WAFER_LOW else WAFER)
	end
	puck(site, 31 * s, 3 * s, 0, 37 * s, 0, WAFER)
	for scoop = 0, 2 do
		local tone, y, w = band(first + scoop), (39.5 + scoop * 13) * s, (28 - scoop * 5) * s
		block(site, w * 0.92, 4.4 * s, w * 0.92, 0, y, 0, tone.Low)
		puck(site, w, 7 * s, 0, y + 3.6 * s, 0, tone.Light)
		block(site, w * 0.62, 4 * s, w * 0.62, 0, y + 10 * s, 0, tone.Light)
		block(site, 4 * s, 4 * s, 3 * s, (scoop * 5 - 6) * s, y - 2.6 * s, -(w * 0.5 - 0.4 * s), tone.Low)
	end
	block(site, 6.4 * s, 6 * s, 6.4 * s, 0, 78.6 * s, 0, CHERRY, CFrame.Angles(0, 0.4, 0))
	block(site, 1.2 * s, 6 * s, 1.2 * s, 1 * s, 84 * s, 0, MINT.Low, CFrame.Angles(0, 0, -0.3))
	-- A wafer roll stuck in at the back
	block(site, 5 * s, 30 * s, 5 * s, 12 * s, 48 * s, 3 * s, WAFER, CFrame.Angles(0, 0, -0.32)).CastShadow = true
end

-- Round biscuits with cream between them, in the order of the rainbow.
local function macarons(site: Site, count: number, w: number, first: number)
	for index = 0, count - 1 do
		local tone, y = band(first + index), index * 11
		local x, z = math.sin(index * 1.9) * 1.6, math.cos(index * 2.3) * 1.2
		puck(site, w, 4.4, x, y - 0.3, z, tone.Low)
		block(site, w * 0.8, 3, w * 0.8, x, y + 3.8, z, WHITE)
		puck(site, w, 4.6, x, y + 6.4, z, tone.Light)
	end
end

local function cake(site: Site)
	drum(site, 58, 2.4, 0, -0.3, 0, WHITE)
	for tier, data in { { 50, 17, ROSE }, { 36, 15, LEMON }, { 22, 13, SKY } } :: { { any } } do
		local w: number, h: number, tone: Tone = data[1], data[2], data[3]
		local y = if tier == 1 then 2 elseif tier == 2 then 19 else 34
		drum(site, w, h, 0, y, 0, tone.Light)
		drum(site, w + 1.8, 3.4, 0, y + h - 2.6, 0, WHITE)
		-- Icing that runs down the sides you can see
		for index = 0, 4 do
			local at = site.At * CFrame.Angles(0, (index - 2) * math.pi / 4, 0)
			local long = 3 + index * 5 % 4 * 1.5
			brick(site.Parent, "Icing", Vector3.new(w * 0.2, long, 1.4), at * CFrame.new(w * 0.07, y + h - 2.4 - long / 2, -w / 2 - 0.4), WHITE)
		end
	end
	for index = 0, 4 do
		local x, z = (index - 2) * 4, if index % 2 == 0 then -3 else 3
		block(site, 1.9, 9, 1.9, x, 47.4, z, band(index * 2 + 1).Light)
		block(site, 1.5, 2.6, 1.5, x, 56.6, z, GLOW, CFrame.Angles(0, 0.7, 0), NEON)
	end
end

local function castle(site: Site)
	local function tower(x: number, z: number, w: number, h: number, tone: Tone, seed: number)
		big(site, w, h, w, x, -0.5, z, CLOUD)
		block(site, w + 1.6, 3, w + 1.6, x, h * 0.5, z, tone.Light)
		block(site, w + 3, 4, w + 3, x, h - 1, z, WHITE)
		for step = 0, 2 do
			big(site, (w + 1) * (1 - step * 0.32), 7, (w + 1) * (1 - step * 0.32), x, h + 2.8 + step * 6.8, z, if step % 2 == 0 then tone.Light else tone.Low)
		end
		block(site, w * 0.32, 6, 0.8, x, h * 0.74, z - w / 2 - 0.2, GLOW, nil, NEON)
		flag(site, 11, 1.1, x, h + 22, z, tone, seed)
	end
	-- Walls between the towers, with teeth, and a rainbow gate
	big(site, 74, 24, 12, 0, -0.5, 2, WHITE)
	for index = -3, 3 do
		block(site, 5, 4, 13, index * 9, 23, 2, if index % 2 == 0 then CLOUD else CLOUD_LOW)
	end
	block(site, 13, 14, 1, 0, 0, -4.4, DARK)
	local gate = site.At * CFrame.new(0, 9, -5)
	for ring, tone in { SKY, LEMON, ROSE } do
		arc(site.Parent, gate, 4.4 + ring * 2.2, 2.2, 3 + ring % 2, 0, math.pi, 6, function()
			return tone.Light
		end)
		for _, way in { -1, 1 } do
			block(site, 2.2, 9, 3 + ring % 2, way * (5.5 + ring * 2.2), 0, -5, tone.Light)
		end
	end
	-- The keep behind
	big(site, 36, 44, 20, 0, 0, 20, CLOUD)
	block(site, 39, 4, 23, 0, 43, 20, WHITE)
	for _, x in { -10, 0, 10 } do
		block(site, 4, 8, 0.8, x, 31, 9.6, GLOW, nil, NEON)
	end
	tower(-38, 0, 15, 40, ROSE, 1)
	tower(38, 0, 15, 40, ROSE, 2)
	tower(-20, 22, 13, 58, LILAC, 3)
	tower(20, 22, 13, 58, LILAC, 4)
	tower(0, 24, 18, 72, SKY, 5)
	for index, x in { -54, -30, 28, 52 } do
		cloud(site, 1 + index % 2 * 0.25, x, -1, -9)
	end
end

-- NEAR THE LANE ---------------------------------------------------------------
-- These stand at the foot of the wall and look at the lane. Nothing may come
-- closer to it than z = -12.5.
local function candyCane(site: Site, s: number, x: number, y: number, z: number, tone: Tone, way: number)
	for index = 0, 4 do
		block(site, (2.6 - index % 2 * 0.2) * s, 3.2 * s, (2.6 - index % 2 * 0.2) * s, x, y + index * 3.1 * s, z, if index % 2 == 0 then tone.Light else WHITE)
	end
	local center = site.At * CFrame.new(x + way * 3.4 * s, y + 15.4 * s, z)
	arc(site.Parent, center, 2.1 * s, 2.6 * s, 2.6 * s, 0, math.pi, 4, function(index)
		return if index % 2 == 0 then tone.Light else WHITE
	end)
end

local function gumdrop(site: Site, s: number, x: number, z: number, tone: Tone)
	puck(site, 8 * s, 3 * s, x, -0.2, z, tone.Low)
	puck(site, 7 * s, 3 * s, x, 2.7 * s, z, tone.Light)
	block(site, 4.6 * s, 1.8 * s, 4.6 * s, x, 5.6 * s, z, tone.Light)
end

local function booth(site: Site, first: number)
	big(site, 17, 7, 8, 0, 0, -5, WHITE)
	block(site, 12, 4.4, 0.8, 0, 1.2, -9.2, band(first).Light)
	block(site, 18.4, 1.4, 9.6, 0, 6.8, -5.2, LEMON.Light)
	block(site, 15, 8, 1, 0, 8, -1.8, DARK)
	for _, way in { -1, 1 } do
		block(site, 1.6, 9, 1.6, way * 7.8, 8, -8, WHITE)
	end
	for index = -2, 2 do
		block(site, 4, 1.4, 11.4, index * 4, 17.2, -6, if index % 2 == 0 then band(first).Light else WHITE, CFrame.Angles(-0.28, 0, 0))
	end
	-- The seller
	block(site, 3, 4, 2.4, -2.6, 8, -4.4, band(first + 3).Light)
	block(site, 2.7, 2.6, 2.6, -2.6, 12, -4.4, SKINS[first % 3 + 1])
end

local function flowerBed(site: Site, rng: Random)
	block(site, 20, 2.4, 7, 0, 0, -6, WHITE)
	block(site, 18, 1.4, 5.6, 0, 1.6, -6, MINT.Low)
	for index = 0, 3 do
		local x, h, z = -7.2 + index * 4.8, rng:NextNumber(4.4, 7.4), -6 + (index % 2 * 2 - 1) * 1.4
		block(site, 1.1, h, 1.1, x, 2.6, z, MINT.Low)
		block(site, 4.6, 4.6, 1.4, x, 2 + h, z - 0.4, band(index + 1).Light, CFrame.Angles(0, 0, 0.5))
		block(site, 1.6, 1.6, 0.8, x, 3 + h, z - 1.1, WHITE)
	end
end

local function balloons(site: Site, x: number, y: number, z: number, s: number, first: number)
	local foot: Site = { Parent = site.Parent, At = site.At * CFrame.new(x, y, z) }
	block(foot, 3 * s, 2 * s, 3 * s, 0, 0, 0, band(first + 4).Low)
	local parts: { BasePart } = {}
	for index, spot in { { -2.8, 12, 0 }, { 2.9, 13.6, 0.6 }, { 0, 17.4, -0.4 } } do
		local tone = band(first + index - 1)
		local at = Vector3.new(spot[1], spot[2], spot[3]) * s
		table.insert(parts, beam(foot, Vector3.new(0, 1.6 * s, 0), at, 0.5 * s, WHITE))
		table.insert(parts, block(foot, 4.6 * s, 6 * s, 4.6 * s, at.X, at.Y, at.Z, tone.Light))
		table.insert(parts, block(foot, 5.6 * s, 3.8 * s, 3.6 * s, at.X, at.Y + 1.3 * s, at.Z, tone.Light))
	end
	group(site.Parent, foot.At, parts, "Balloon", { Seed = first * 1.7 })
end

-- A round door in the wall under a coloured arch.
local function door(site: Site, first: number)
	local s = 1.45
	site.Scale = s
	block(site, 12, 16.9, 0.6, 0, 0, -1.6, DARK, nil, SMOOTH)
	local tone = band(first)
	arc(site.Parent, site.At * CFrame.new(0, 11 * s, -2.6 * s), 5.6 * s, 3.4 * s, 4 * s, 0, math.pi, 5, function()
		return tone.Light
	end)
	for _, way in { -1, 1 } do
		block(site, 3.4, 11.4, 4, way * 7.3, 0, -2.6, tone.Light)
	end
	block(site, 15, 1, 6, 0, 0, -4.6, CLOUD_LOW)
	block(site, 1.6, 2, 1.6, 0, 11, -3, GLOW, nil, NEON)
end

-- Ice lollies leaning on the wall.
local function iceLollies(site: Site, first: number)
	site.Scale = 1.5
	for index = -1, 1 do
		local tone = band(first + index + 1)
		local lean = CFrame.Angles(0.06, 0, -index * 0.16)
		local x = index * 7.4
		block(site, 1.6, 5, 1.2, x, -0.3, -5, WAFER, lean)
		block(site, 5.8, 8, 3.4, x + index * 0.8, 4, -4.8, tone.Low, lean)
		block(site, 5.8, 6, 3.6, x + index * 1.9, 11, -4.4, tone.Light, lean)
		block(site, 4.2, 1.6, 3.4, x + index * 2.5, 16.6, -4.2, tone.Light, lean)
	end
end

-- PLANTS AND EDGES ------------------------------------------------------------
local function cottonTree(site: Site, s: number, tone: Tone)
	block(site, 2.4 * s, 9 * s, 2.4 * s, 0, -0.5, 0, WHITE)
	big(site, 12 * s, 5.4 * s, 11 * s, 0, 7 * s, 0, tone.Low)
	block(site, 10 * s, 5.6 * s, 10.4 * s, -1.2 * s, 10.6 * s, -0.6 * s, tone.Light, CFrame.Angles(0, 0.3, 0))
	block(site, 6.4 * s, 4.4 * s, 6 * s, 1 * s, 15.4 * s, 0, tone.Light:Lerp(WHITE, 0.4), CFrame.Angles(0, 0.2, 0))
end

-- Stepped green cones with a ball on top, for the fairground.
local function topiary(site: Site, s: number, seed: number)
	for step, w in { 10, 7.6, 5 } do
		local p = block(site, w * s, 5 * s, w * s, 0, (-0.4 + (step - 1) * 4.7) * s, 0, if step == 1 then MINT.Low else MINT.Light, CFrame.Angles(0, step * 0.25, 0))
		p.CastShadow = step == 1
	end
	block(site, 3.6 * s, 3.6 * s, 3.6 * s, 0, 13.4 * s, 0, band(seed).Light, CFrame.Angles(0, 0.7, 0))
end

local function fence(site: Site, first: number)
	for index = 0, 3 do
		block(site, 3, if index % 2 == 0 then 6.4 else 5.2, 1.3, index * 5.6 - 8.4, -0.3, 0, if index % 2 == 0 then WHITE else band(first).Light)
	end
	block(site, 24, 1.2, 0.8, 0, 2.6, 0.5, WHITE)
end

local function facing(parent: Instance, x: number, y: number, z: number): Site
	return { Parent = parent, At = CFrame.lookAlong(Vector3.new(x, y, z), Vector3.new(0, 0, -math.sign(z))) }
end

local function buildNear(chunkAt: Chunks, side: number, rng: Random)
	-- At the foot of the wall, something every 53 studs. The gateway and
	-- the towers of the crossings need their own room.
	local taken = { 28, 220, 1034 }
	local number = 0
	for x = X0 + 58, X1 - 20, 53 do
		number += 1
		local free = true
		for _, spot in taken do
			if math.abs(x - X0 - spot) < 15 then
				free = false
			end
		end
		if not free then
			continue
		end
		local site = facing(chunkAt(x), x, LANE_Y, side * WALL_Z)
		local kind = number % 6
		if side == LEFT then
			if kind == 1 or kind == 4 then
				booth(site, number)
			elseif kind == 2 then
				flowerBed(site, rng)
			elseif kind == 3 then
				door(site, number)
			elseif kind == 5 then
				balloons(site, -5, 0, -5.6, 1.3, number)
				gumdrop(site, 0.8, 6, -6, band(number + 2))
			else
				candyCane(site, 1.5, -10, 0, -5, ROSE, 1)
				candyCane(site, 1.5, 10, 0, -5, ROSE, -1)
			end
		else
			if kind == 1 then
				gumdrop(site, 1.35, -8, -6, band(number))
				gumdrop(site, 0.8, 1.6, -7.4, band(number + 1))
				gumdrop(site, 1.2, 9.4, -6, band(number + 2))
			elseif kind == 2 then
				door(site, number)
			elseif kind == 3 then
				iceLollies(site, number)
			elseif kind == 4 then
				cloud(site, 0.95, 0, -0.3, -6.4)
				candyCane(site, 1.5, -12, 0, -6, band(number), 1)
			elseif kind == 5 then
				lollipop(facing(site.Parent, x, LANE_Y, side * (WALL_Z - 5)), 0.78, band(number), number)
				gumdrop(site, 0.8, 8, -6.4, band(number + 3))
			else
				balloons(site, 5, 0, -5.6, 1.3, number)
				cloud(site, 0.6, -6, -0.3, -7)
			end
		end
	end
end

-- Along the top of the wall and up the terraces.
local function buildTops(chunkAt: Chunks, track: Track, side: number, keep: { Vector3 }, rng: Random)
	local function free(x: number, z: number, w: number, top: number): boolean
		for _, spot in keep do -- Y holds how much room it needs
			if math.sqrt((x - spot.X) ^ 2 + (math.abs(z) - spot.Z) ^ 2) < spot.Y + w / 2 then
				return false
			end
		end
		return isClear(track, x, z, w, top)
	end
	local shelf = terraceY(0)
	local number = 0
	for x = X0 + 18, X1 - 14, 25 do
		number += 1
		local z = side * 78
		if not free(x, z, 6, shelf + 8) then
			continue
		end
		if side == LEFT then
			if number % 3 ~= 0 then
				fence(facing(chunkAt(x), x, shelf, side * 76.4), number // 2 + 1)
			else
				flag(facing(chunkAt(x), x, shelf, z), 17, 1.2, 0, -0.5, 0, band(number // 3), number)
			end
		else
			if number % 3 == 0 then
				gumdrop(facing(chunkAt(x), x, shelf, z), 0.9, 0, 0, band(number // 3))
			else
				cloud(facing(chunkAt(x), x, shelf, z + side), 0.75 + number % 3 * 0.12, 0, -1.5, 0)
			end
		end
	end
	-- Plants on every level, one colour for a stretch of 100 studs
	for row = 1, 4 do
		for x = X0 + 14 + row * 9, X1 - 10, 60 do
			local at = x + rng:NextNumber(-5, 5)
			local z = side * ((if row == 1 then 83 elseif row == 2 then 98 elseif row == 3 then 112 else 140) + rng:NextNumber(-1.5, 1.5))
			local s = if row == 4 then rng:NextNumber(1.5, 1.9) else rng:NextNumber(0.75, 1)
			local y = groundY(at, z)
			-- Not half in a cliff
			if groundY(at, z + side * 5.5) == y and free(at, z, 9 * s, y + 18 * s) then
				local site = facing(chunkAt(at), at, y, z)
				local stretch = (at - X0) // 100 + 1
				if side == LEFT then
					topiary(site, s, stretch)
				else
					cottonTree(site, s, band(stretch))
				end
			end
		end
	end
end

-- FAR AWAY --------------------------------------------------------------------
local function buildSkyline(zone: Instance, side: number, rng: Random)
	local model = persistent(zone, "Skyline")
	local foot = terraceY(LEVELS - 1) - 1
	for index = 0, 13 do
		local far = index % 2 == 1
		local w, d = rng:NextNumber(92, 118), if far then 60 else 48
		local x = math.clamp(X0 + 45 + index * 89, X0 + w / 2 + 2, X1 - w / 2 - 2)
		local z, h = side * (if far then 300 else 212), rng:NextNumber(34, 52) + (if far then 46 else 0)
		-- Round hills, each in one pale colour, or banks of cloud
		local haze = if far then 0.62 else 0.4
		local tone = band(index // 2 + (if far then 4 else 1))
		for step = 0, 2 do
			local size = 1 - step * 0.26
			local color = if side == LEFT then (if step == 0 then tone.Low else tone.Light):Lerp(HAZE, haze) else (if step == 0 then CLOUD_LOW elseif step == 1 then CLOUD else WHITE):Lerp(HAZE, if far then 0.4 else 0)
			box(model, "Far", Vector3.new(x + step * 5 - w * size / 2, foot + (if step == 0 then 0 else step * h * 0.36 - 2), z - d * size / 2), Vector3.new(x + step * 5 + w * size / 2, foot + (step + 1) * h * 0.36, z + d * size / 2), color)
		end
	end
	for _, x in if side == LEFT then { 300, 930 } else { 170, 800 } do
		rainbow(model, CFrame.new(X0 + x, foot - 4, side * 254), 62, 7, 6, 4, 6, 0.45)
	end
end

local function buildSky(chunkAt: Chunks)
	for index = 0, 13 do
		local side = if index % 2 == 0 then LEFT else RIGHT
		local x = X0 + 70 + index * 86
		local site: Site = { Parent = chunkAt(x), At = CFrame.new(x, 142 + index * 7 % 5 * 7, side * (28 + index * 5 % 4 * 26)) * CFrame.Angles(0, math.pi / 2, 0) }
		group(site.Parent, site.At, cloud(site, 1.9 + index % 3 * 0.3, 0, 0, 0), "Drift", { Seed = index * 2.3 })
	end
	-- Hot air balloons
	for index, spot in { { 100, 134, -150 }, { 930, 142, 172 }, { 1130, 134, -168 }, { 1180, 140, 160 } } do
		local site: Site = { Parent = chunkAt(X0 + spot[1]), At = CFrame.new(X0 + spot[1], spot[2], spot[3]) }
		local tone, other = band(index), band(index + 1)
		local parts = join({
			puck(site, 14, 5, 0, 0, 0, tone.Low), puck(site, 23, 6, 0, 4.8, 0, tone.Light), puck(site, 27, 6, 0, 10.6, 0, WHITE), puck(site, 25, 6, 0, 16.4, 0, other.Light),
			{ block(site, 13, 4, 13, 0, 22.2, 0, other.Light), block(site, 7, 5, 7, 0, -13, 0, WAFER), block(site, 8, 1.4, 8, 0, -8.6, 0, WAFER_LOW) },
		})
		for _, way in { -1, 1 } do
			table.insert(parts, block(site, 0.8, 9, 5, way * 3, -8, 0, WHITE))
		end
		group(site.Parent, site.At, parts, "Float", { Seed = index * 9 })
	end
end

-- LANDMARKS -------------------------------------------------------------------
-- The way in: a rainbow over the lane between clouds, on striped posts.
local function buildGateway(zone: Instance)
	local model = persistent(zone, "Gateway")
	local x = X0 + 28
	rainbow(model, CFrame.lookAlong(Vector3.new(x, 37, 0), Vector3.xAxis), 101, 4.2, 9, 7, 12, 0)
	for _, side in { LEFT, RIGHT } do
		local wall = facing(model, x, LANE_Y, side * WALL_Z)
		for _, way in { -1, 1 } do
			candyCane(wall, 1.75, way * 10, 0, -6.2, if side == LEFT then ROSE else SKY, -way)
		end
		cloud(wall, 0.7, 0, -0.4, -6.6)
		local top = facing(model, x, terraceY(1), side * 100)
		cloud(top, 1.7, 0, -2, 0)
		cloud(top, 1.3, -16, -2, 3)
		cloud(top, 1.2, 15, -2, 1)
	end
end

local function buildLandmarks(zone: Instance, chunkAt: Chunks)
	local function at(x: number, z: number, own: string?): Site
		local wx = X0 + x
		return facing(if own then persistent(zone, own) else chunkAt(wx), wx, groundY(wx, z), z)
	end
	-- Fairground
	carousel(at(112, -102))
	bigWheel(at(608, -110, "BigWheel"))
	swingRide(at(735, -104))
	slideTower(at(1082, -104))
	circusTent(at(1162, -102))

	-- Cloud kingdom
	for index, spot in { { 66, 101, 1.25 }, { 92, 84, 0.8 }, { 112, 118, 1.5 }, { 270, 82, 0.8 }, { 300, 96, 1 }, { 988, 84, 1.1 } } do
		lollipop(at(spot[1], spot[2]), spot[3], band(index), index)
	end
	iceCream(at(158, 104), 0.9, 1)
	iceCream(at(204, 100), 0.6, 4)
	castle(at(462, 112, "Castle"))
	rainbow(persistent(zone, "CastleRainbow"), CFrame.new(X0 + 462, 60, 166), 66, 5.4, 6, 6, 8, 0.12)
	macarons(at(590, 108), 5, 24, 1)
	macarons(at(622, 104), 3, 20, 4)
	macarons(at(650, 110, "Macarons"), 6, 22, 2)
	cake(at(1128, 101))

	-- Halfway: a second rainbow over the lane
	rainbow(persistent(zone, "MiddleRainbow"), CFrame.lookAlong(Vector3.new(X0 + 684, 37, 0), Vector3.xAxis), 101, 5.4, 8, 4, 12, 0.1)
end

-- parent is YeetMap; scenery holds the chunks BiomeView shows near the camera.
-- Returns the folder it built.
function RainbowBuilder.build(parent: Instance, scenery: Instance): Folder
	local rng = Random.new(Config.Seed + INDEX)
	local zone = Instance.new("Folder")
	zone.Name = `Biome{INDEX}_{GameConfig.Biomes[INDEX].Name}`
	local chunkAt: Chunks = BiomeBuilder.chunkMaker(scenery, INDEX, X0, X1)

	local ground = persistent(zone, "Ground")
	BiomeBuilder.checkerboard(ground, X0, X1, WALL_Z, LANE_Y, style, style.Tile)
	solid(ground, "Floor", Vector3.new(X0, LANE_Y - 4, -WALL_Z - 1), Vector3.new(X1, LANE_Y, WALL_Z + 1))
	BiomeBuilder.buildSeam(ground, Config.getStyle(INDEX - 1), style, X0)

	local track = computeTrack()
	-- Room for the landmarks: X, how much, distance from the middle of the lane
	local keep: { [number]: { Vector3 } } = {
		[LEFT] = { Vector3.new(28, 30, 100), Vector3.new(112, 25, 102), Vector3.new(590, 26, 110), Vector3.new(626, 26, 110), Vector3.new(684, 13, 108), Vector3.new(735, 28, 104), Vector3.new(1082, 24, 104), Vector3.new(1162, 30, 102) },
		[RIGHT] = {
			Vector3.new(28, 30, 100), Vector3.new(66, 9, 101), Vector3.new(92, 7, 84), Vector3.new(112, 10, 118), Vector3.new(158, 22, 104), Vector3.new(204, 14, 100), Vector3.new(270, 6, 82), Vector3.new(300, 8, 96),
			Vector3.new(425, 36, 122), Vector3.new(462, 40, 126), Vector3.new(500, 36, 122), Vector3.new(590, 16, 108), Vector3.new(622, 14, 104), Vector3.new(650, 15, 110), Vector3.new(684, 13, 108),
			Vector3.new(988, 9, 84), Vector3.new(1128, 33, 101),
		},
	}
	for _, side in { LEFT, RIGHT } do
		local spots: { Vector3 } = {}
		for _, spot in keep[side] do
			table.insert(spots, spot + Vector3.new(X0, 0, 0))
		end
		buildTerrain(zone, chunkAt, side, rng)
		buildSkyline(zone, side, rng)
		buildNear(chunkAt, side, rng)
		buildTops(chunkAt, track, side, spots, rng)
	end
	buildGateway(zone)
	buildLandmarks(zone, chunkAt)
	buildTrack(zone, chunkAt, track)
	buildTrains(zone, track)
	buildSky(chunkAt)
	zone.Parent = parent
	return zone
end

return RainbowBuilder
