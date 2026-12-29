--!strict
-- SlingshotModels: builds each slingshot. Used on the launch pad, in the shop
-- stall and in the shop's preview. See docs/AGENTS.md.
--
-- Everything is built around the model's origin, facing +X, from blocks and
-- wedges. Parts that move carry attributes for SlingshotView, all in the
-- model's own space, so they stay true wherever the model is placed:
--   Role   "Fork" leans, "Cup" follows the egg, "Band" joins the two, "Float" idles
--   Pivot  what it moves around (a band: where it is tied to the fork)
--   Rest   its CFrame at rest
--   End    band only: where it is tied to the cup at rest
--   Spin   float only: axis times radians a second.   Bob: studs up and down
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BiomeConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("BiomeConfig"))

local SlingshotModels = {}

local rgb = Color3.fromRGB
local v3 = Vector3.new
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local BLOCK, WEDGE = Enum.PartType.Block, Enum.PartType.Wedge
local QUARTER = math.pi / 4

SlingshotModels.Egg = v3(-0.6, 4.4, 0) -- the egg's centre at rest
SlingshotModels.Hinge = v3(0.9, 1.5, 0) -- the forks lean around this
local FORK_X = SlingshotModels.Hinge.X

-- PEN: draws parts into a model. While `twin` is on, everything is drawn a
-- second time on the other side of the lane's middle.
type Pen = {
	Model: Model, Role: string?, Twin: boolean,
	Pivot: Vector3, Spin: Vector3, Bob: number, -- for "Float" parts
}

-- Reflects a CFrame in the plane z = 0. Blocks and wedges are the same on both
-- sides of their own X axis, so turning that axis around keeps it a rotation.
local function mirror(cframe: CFrame): CFrame
	local x, y, z, p = cframe.XVector, cframe.YVector, cframe.ZVector, cframe.Position
	return CFrame.fromMatrix(v3(p.X, p.Y, -p.Z), v3(-x.X, -x.Y, x.Z), v3(y.X, y.Y, -y.Z), v3(z.X, z.Y, -z.Z))
end

local function place(pen: Pen, shape: Enum.PartType, size: Vector3, cframe: CFrame, color: Color3, neon: boolean?, side: number): Part
	local part = Instance.new("Part")
	part.Name = pen.Role or "Frame"
	part.Shape = shape
	part.Size, part.CFrame, part.Color = size, cframe, color
	part.Material = if neon then NEON else PLASTIC
	if not neon then
		part.MaterialVariant = BiomeConfig.StudVariant
	end
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = not neon and size.X * size.Y * size.Z > 2.5
	if pen.Role then
		local pivot = SlingshotModels.Hinge
		if pen.Role == "Cup" then
			pivot = SlingshotModels.Egg
		elseif pen.Role == "Float" then
			pivot = pen.Pivot * v3(1, 1, side)
			part:SetAttribute("Spin", pen.Spin * v3(side, side, 1))
			part:SetAttribute("Bob", pen.Bob)
		end
		part:SetAttribute("Role", pen.Role)
		part:SetAttribute("Pivot", pivot)
		part:SetAttribute("Rest", cframe)
	end
	part.Parent = pen.Model
	return part
end

local function put(pen: Pen, shape: Enum.PartType, size: Vector3, cframe: CFrame, color: Color3, neon: boolean?)
	place(pen, shape, size, cframe, color, neon, 1)
	if pen.Twin then
		place(pen, shape, size, mirror(cframe), color, neon, -1)
	end
end

-- Y runs from one point to the other, X stays as close to the lane as it can.
local function along(from: Vector3, to: Vector3, roll: number?): CFrame
	local up = (to - from).Unit
	local side = if math.abs(up.X) > 0.9 then Vector3.yAxis else Vector3.xAxis
	local right = (side - up * side:Dot(up)).Unit
	return CFrame.fromMatrix((from + to) / 2, right, up, right:Cross(up)) * CFrame.Angles(0, roll or 0, 0)
end

local function box(pen: Pen, size: Vector3, at: Vector3, color: Color3, turn: Vector3?, neon: boolean?)
	local t = turn or Vector3.zero
	put(pen, BLOCK, size, CFrame.new(at) * CFrame.Angles(math.rad(t.X), math.rad(t.Y), math.rad(t.Z)), color, neon)
end

-- A straight beam. depth is along the lane, width across it.
local function post(pen: Pen, from: Vector3, to: Vector3, depth: number, width: number, color: Color3, roll: number?, neon: boolean?)
	put(pen, BLOCK, v3(depth, (to - from).Magnitude, width), along(from, to, roll), color, neon)
end

-- Tapers to an edge at `tip`: two wedges back to back.
local function blade(pen: Pen, base: Vector3, tip: Vector3, depth: number, width: number, color: Color3, roll: number?, neon: boolean?)
	local cframe, size = along(base, tip, roll), v3(depth, (tip - base).Magnitude, width / 2)
	put(pen, WEDGE, size, cframe * CFrame.new(0, 0, -width / 4), color, neon)
	put(pen, WEDGE, size, cframe * CFrame.new(0, 0, width / 4) * CFrame.Angles(0, math.pi, 0), color, neon)
end

-- An eight-ridged log: two beams an eighth of a turn apart. `inner` shows at the
-- ends, because that beam is a little longer.
local function log(pen: Pen, from: Vector3, to: Vector3, width: number, color: Color3, inner: Color3)
	local extra = (to - from).Unit * 0.12
	post(pen, from, to, width, width, color)
	post(pen, from - extra, to + extra, width * 0.94, width * 0.94, inner, QUARTER)
end

-- A crystal: a dark blade with a smaller light one growing through it.
local function shard(pen: Pen, base: Vector3, tip: Vector3, width: number, dark: Color3, light: Color3)
	local neck = base:Lerp(tip, 0.6)
	post(pen, base, neck, width * 0.85, width, dark)
	blade(pen, neck, tip, width * 0.85, width, dark)
	local innerTip = base:Lerp(tip, 0.9)
	post(pen, base, neck, width * 0.8, width * 0.8, light, QUARTER)
	blade(pen, neck, innerTip, width * 0.8, width * 0.8, light, QUARTER)
end

-- A diamond: a cube standing on its corner, or stretched into a slim gem.
local function gem(pen: Pen, at: Vector3, width: number, height: number, color: Color3, neon: boolean?)
	blade(pen, at, at + v3(0, height / 2, 0), width, width, color, nil, neon)
	blade(pen, at, at - v3(0, height / 2, 0), width, width, color, nil, neon)
end

-- A star facing down the lane.
local function star(pen: Pen, at: Vector3, radius: number, color: Color3, core: Color3)
	for point = 0, 4 do
		local angle = math.pi / 2 + point * math.pi * 2 / 5
		blade(pen, at, at + v3(0, math.sin(angle), math.cos(angle)) * radius, 0.5, radius * 0.75, color)
	end
	box(pen, v3(0.62, radius * 0.5, radius * 0.5), at, core, v3(45, 0, 0), true)
end

-- An eight-sided ring around `cframe`'s Y axis, in two alternating colours.
local function ring(pen: Pen, cframe: CFrame, radius: number, thick: number, color: Color3, other: Color3, neon: boolean?)
	local length = 2 * radius * math.tan(math.pi / 8) + thick * 0.35
	for index = 0, 7 do
		local spot = cframe * CFrame.Angles(0, index * QUARTER, 0) * CFrame.new(radius, 0, 0)
		put(pen, BLOCK, v3(thick, thick * 0.8, length), spot, if index % 2 == 0 then color else other, neon and index % 2 == 0)
	end
end

local function float(pen: Pen, pivot: Vector3, spin: Vector3, bob: number)
	pen.Role, pen.Pivot, pen.Spin, pen.Bob = "Float", pivot, spin, bob
end

-- The pouch behind the egg and the bands that hold it. `tie` is where the +Z
-- bands are tied to the fork. Leaves the pen on the cup, for trimmings.
local function sling(pen: Pen, tie: Vector3, thick: number, band: Color3, bandDark: Color3, leather: Color3, leatherDark: Color3)
	pen.Role, pen.Twin = "Cup", false
	box(pen, v3(0.5, 1.8, 2), v3(-2.55, 4.15, 0), leather)
	post(pen, v3(-2.62, 3.6, 0), v3(-1.6, 2.2, 0), 0.36, 1.5, leatherDark)
	pen.Twin = true
	post(pen, v3(-2.6, 4.15, 0.85), v3(-1.15, 4.15, 2.15), 0.45, 1.5, leatherDark)
	box(pen, v3(0.6, 1.7, 0.55), v3(-1.2, 4.2, 2.15), leather) -- the loop the bands go through
	for side = 1, -1, -2 do
		-- One strand behind the other at rest, one above the other when pulled.
		local from, to = tie + v3(side * -0.28, side * 0.3, 0), v3(-1.2 - side * 0.2, 4.2 + side * 0.42, 2.2)
		local size = v3(thick * 0.7, thick, (to - from).Magnitude)
		for z = 1, -1, -2 do
			local a, b = from * v3(1, 1, z), to * v3(1, 1, z)
			pen.Role = "Band"
			local part = place(pen, BLOCK, size, CFrame.lookAt((a + b) / 2, b), if side == 1 then band else bandDark, nil, z)
			part:SetAttribute("Pivot", a)
			part:SetAttribute("End", b)
			part:SetAttribute("Size", size)
		end
	end
	pen.Role = "Cup"
end

-- THE EIGHT -------------------------------------------------------------------
-- Each leaves room for the egg: 1.7 wide each way and 2.2 tall around (-0.6, 4.4),
-- and nothing above 1.1 where it is pulled back.
local BUILD: { [string]: (Pen) -> () } = {}

function BUILD.Wooden(pen)
	local bark, wood, dark = rgb(172, 106, 56), rgb(222, 160, 94), rgb(124, 74, 42)
	local rope, ropeDark = rgb(240, 214, 150), rgb(204, 166, 104)
	-- Two sleepers, a cross log and a stump.
	pen.Twin = true
	log(pen, v3(-4.6, 0.64, 2.5), v3(2.6, 0.64, 1.9), 0.95, dark, wood)
	pen.Twin = false
	log(pen, v3(FORK_X, 0.75, -3.6), v3(FORK_X, 0.75, 3.6), 1, bark, wood)
	log(pen, v3(FORK_X, 0.2, 0), v3(FORK_X, 1.85, 0), 1.7, dark, bark)
	pen.Role, pen.Twin = "Fork", true
	log(pen, v3(FORK_X, 1.5, 0.3), v3(0.9, 3.2, 3), 1.35, bark, dark)
	log(pen, v3(0.9, 2.7, 2.8), v3(0.5, 8.5, 3.8), 1.2, bark, wood)
	-- Rope at the elbows and the tips.
	for index = 0, 2 do
		local tone = if index == 1 then ropeDark else rope
		local wide = if index == 1 then 1.75 else 1.6
		box(pen, v3(wide, 0.36, wide), v3(0.56, 7.1 + index * 0.36, 3.58 + index * 0.06), tone, v3(10, 0, 4))
		box(pen, v3(wide + 0.1, 0.36, wide + 0.1), v3(0.86, 3 + index * 0.36, 2.86 + index * 0.06), tone, v3(10, 0, 4))
	end
	-- One rough side: a sawn-off branch with its last leaf.
	pen.Twin = false
	log(pen, v3(0.7, 5.2, 3.3), v3(0.9, 6.1, 4.6), 0.62, dark, wood)
	blade(pen, v3(0.9, 6.1, 4.5), v3(1, 7.5, 4.9), 0.3, 0.9, rgb(104, 206, 74))
	blade(pen, v3(0.8, 5.1, -3.5), v3(0.9, 4.4, -4.6), 0.8, 0.7, dark)
	sling(pen, v3(0.3, 7.5, 3.5), 0.55, rope, ropeDark, rgb(190, 112, 66), rgb(142, 80, 48))
end

function BUILD.Reinforced(pen)
	local wood, woodDark, woodLight = rgb(168, 88, 48), rgb(112, 56, 36), rgb(206, 122, 66)
	local strap, strapDark, bolt = rgb(255, 156, 52), rgb(206, 104, 34), rgb(255, 224, 140)
	pen.Twin = true
	-- Runners with turned-up, plated noses.
	post(pen, v3(-4.8, 0.55, 2.5), v3(1.8, 0.55, 2.5), 1.1, 1.3, woodDark)
	post(pen, v3(1.6, 0.6, 2.5), v3(2.7, 1.3, 2.5), 1.1, 1.45, strapDark)
	box(pen, v3(0.8, 1.2, 1.5), v3(-4.2, 0.6, 2.5), strap)
	box(pen, v3(0.35, 0.25, 0.35), v3(-4.2, 1.25, 2.5), bolt)
	pen.Twin = false
	box(pen, v3(2.2, 1.3, 6.6), v3(FORK_X, 0.75, 0), wood)
	box(pen, v3(2.5, 1.1, 1), v3(FORK_X, 0.95, 0), strapDark)
	box(pen, v3(1.2, 0.8, 5.4), v3(-3, 0.4, 0), woodDark)
	pen.Role, pen.Twin = "Fork", true
	-- Squared arms in three steps, each a little slimmer.
	post(pen, v3(FORK_X, 1.3, 0.2), v3(0.9, 2.9, 3.1), 1.8, 1.6, woodDark)
	post(pen, v3(0.9, 2.1, 3.2), v3(0.8, 5.6, 3.7), 1.6, 1.7, wood)
	post(pen, v3(0.8, 5.4, 3.7), v3(0.6, 8.6, 3.7), 1.4, 1.4, woodLight)
	-- Struts back to the runners.
	post(pen, v3(-2.6, 0.9, 2.9), v3(0.5, 4.6, 3.6), 0.8, 0.7, woodDark)
	-- Straps with a bolt on both faces, and capped tips.
	for _, item in { { 3.1, 3.35, 1.9 }, { 5.5, 3.7, 1.85 } } do
		local y, z, wide = item[1], item[2], item[3]
		box(pen, v3(wide, 0.7, wide + 0.05), v3(0.8, y, z), strap)
		box(pen, v3(wide + 0.3, 0.4, 0.4), v3(0.8, y, z), bolt, v3(45, 0, 0))
		box(pen, v3(0.4, 0.4, wide + 0.35), v3(0.8, y, z), bolt, v3(0, 0, 45))
	end
	box(pen, v3(1.75, 0.9, 1.75), v3(0.6, 8.5, 3.7), strapDark)
	box(pen, v3(1.3, 0.45, 1.3), v3(0.6, 9.05, 3.7), strap)
	box(pen, v3(1.7, 0.3, 1.7), v3(0.66, 7.1, 3.7), strap)
	sling(pen, v3(0.3, 7.6, 3.4), 0.66, rgb(232, 74, 58), rgb(172, 44, 44), wood, woodDark)
	box(pen, v3(0.35, 0.4, 0.4), v3(-2.75, 4.65, 0.6), bolt)
end

function BUILD.Iron(pen)
	local steel, mid, dark = rgb(198, 212, 236), rgb(138, 154, 186), rgb(82, 92, 122)
	local rivet, heat = rgb(232, 240, 255), rgb(255, 138, 48)
	-- An anvil: wide foot, narrow waist, wide face.
	box(pen, v3(6, 0.6, 6.4), v3(-0.6, 0.3, 0), dark)
	pen.Twin = true
	blade(pen, v3(-3.4, 0.4, 2.1), v3(-5.6, 0.35, 2.1), 0.7, 1.8, dark)
	pen.Twin = false
	box(pen, v3(3, 0.6, 4.6), v3(0.7, 0.85, 0), mid)
	box(pen, v3(2.1, 0.9, 2.4), v3(FORK_X, 1.4, 0), dark)
	pen.Role, pen.Twin = "Fork", true
	-- Heavy plates, bent rather than curved, with a lit edge toward the player.
	post(pen, v3(FORK_X, 1.2, 0.3), v3(0.9, 2.8, 3.3), 1.9, 1.7, dark)
	post(pen, v3(0.9, 2, 3.4), v3(0.9, 5, 4.2), 1.8, 1.9, mid)
	post(pen, v3(0.9, 4.7, 4.2), v3(0.6, 7.8, 3.7), 1.6, 1.6, steel)
	-- Hammer heads.
	box(pen, v3(2.3, 1.5, 1.9), v3(0.55, 8.2, 3.65), mid)
	box(pen, v3(2.7, 0.8, 1.5), v3(0.55, 8.2, 3.65), steel)
	box(pen, v3(1.5, 0.4, 1.4), v3(0.55, 9.05, 3.65), dark)
	-- Shoulder spikes.
	blade(pen, v3(0.9, 4.2, 4.3), v3(0.9, 6.1, 5.45), 1.3, 1.3, dark)
	-- Rivets down the arm and a slot still glowing from the forge.
	for index = 0, 2 do
		box(pen, v3(2.1, 0.42, 0.42), v3(0.9, 2.7 + index * 0.95, 3.6 + index * 0.25), rivet, v3(60, 0, 0))
	end
	box(pen, v3(1.75, 1.5, 0.35), v3(0.74, 6.3, 3.95), heat, v3(-9, 0, 5), true)
	sling(pen, v3(-0.1, 7.7, 3.4), 0.72, rgb(66, 74, 100), rgb(42, 46, 68), steel, mid)
	box(pen, v3(0.7, 0.4, 2.2), v3(-2.55, 5.05, 0), dark)
end

function BUILD.Gold(pen)
	local gold, light, dark = rgb(255, 200, 36), rgb(255, 238, 128), rgb(214, 134, 20)
	local ivory, velvet, velvetDark, ruby = rgb(255, 246, 224), rgb(214, 36, 84), rgb(146, 18, 62), rgb(255, 64, 110)
	-- A stepped, eight-sided ivory pedestal.
	for index, item in { { 5, 0.5, 0.25, dark }, { 4.3, 0.5, 0.65, ivory }, { 3, 0.5, 1.05, gold } } :: { { any } } do
		local wide, tall, y, tone = item[1], item[2], item[3], item[4]
		box(pen, v3(wide, tall, wide), v3(-0.9 + index * 0.28, y, 0), tone)
		box(pen, v3(wide, tall - 0.04, wide), v3(-0.9 + index * 0.28, y, 0), tone, v3(0, 45, 0))
	end
	-- Lion-paw feet.
	pen.Twin = true
	box(pen, v3(1.5, 0.8, 1.2), v3(-2.7, 0.4, 2.9), gold, v3(0, 40, 0))
	pen.Twin = false
	gem(pen, v3(2.15, 1.5, 0), 0.9, 1.3, ruby, true)
	pen.Role, pen.Twin = "Fork", true
	-- A lyre: out, in, then flaring out again.
	post(pen, v3(FORK_X, 1.2, 0.3), v3(0.9, 2.5, 3), 1.6, 1.4, dark)
	post(pen, v3(0.9, 2.1, 2.9), v3(0.9, 4.4, 4.5), 1.5, 1.4, gold)
	post(pen, v3(0.9, 4, 4.5), v3(0.8, 6.3, 3.6), 1.35, 1.3, gold)
	post(pen, v3(0.8, 6, 3.5), v3(0.7, 7.5, 3.9), 1.2, 1.1, light)
	-- Curls on the outside, ivory in the bend.
	blade(pen, v3(0.9, 2.6, 3.2), v3(0.9, 3.1, 5.4), 0.9, 1, light)
	blade(pen, v3(0.9, 5.2, 4.3), v3(0.9, 6.6, 5.4), 0.8, 0.9, dark)
	box(pen, v3(1.8, 1, 1), v3(0.9, 4.25, 4.4), ivory, v3(45, 0, 0))
	box(pen, v3(2, 0.55, 0.55), v3(0.9, 4.25, 4.4), ruby, v3(45, 0, 0), true)
	-- Crowns.
	box(pen, v3(1.8, 0.5, 1.8), v3(0.7, 7.55, 3.9), dark)
	box(pen, v3(2, 0.55, 2), v3(0.7, 8.02, 3.9), gold)
	for _, offset in { v3(0.7, 0, 0.7), v3(0.7, 0, -0.7), v3(-0.7, 0, 0.7), v3(-0.7, 0, -0.7) } do
		local foot = v3(0.7, 8.2, 3.9) + offset
		blade(pen, foot, foot + offset * 0.35 + v3(0, 1, 0), 0.55, 0.6, light)
	end
	blade(pen, v3(0.7, 8.1, 3.9), v3(0.7, 9.6, 3.9), 0.8, 0.9, gold, QUARTER)
	sling(pen, v3(0.1, 7.1, 3.4), 0.72, velvet, velvetDark, velvet, velvetDark)
	box(pen, v3(0.7, 0.35, 0.65), v3(-1.2, 5.1, 2.15), gold)
	pen.Twin = false
	box(pen, v3(0.62, 0.4, 2.2), v3(-2.55, 5.1, 0), gold)
	box(pen, v3(0.75, 0.75, 0.75), v3(-2.55, 4.15, 0), light, v3(45, 0, 0))
end

function BUILD.Crystal(pen)
	local deep, mid, light, pale = rgb(24, 108, 206), rgb(48, 186, 244), rgb(140, 242, 255), rgb(226, 252, 255)
	local pink, pinkDark = rgb(255, 150, 232), rgb(196, 84, 220)
	-- A geode: rock outside, crystals bursting through.
	local rock, rockDark = rgb(92, 84, 140), rgb(62, 54, 104)
	box(pen, v3(4.5, 0.9, 4.5), v3(-0.25, 0.45, 0), rockDark, v3(0, 45, 0))
	box(pen, v3(4.6, 1, 4.4), v3(0.25, 0.55, 0), rock, v3(0, 12, 0))
	box(pen, v3(2.2, 0.9, 2.2), v3(FORK_X, 1.35, 0), deep, v3(0, 45, 0))
	pen.Twin = true
	shard(pen, v3(-1.6, 0.75, 2.1), v3(-4.3, 1.4, 3.8), 1, deep, mid)
	shard(pen, v3(1.5, 0.8, 1.9), v3(2.6, 2.7, 3.3), 0.9, pinkDark, pink)
	pen.Role = "Fork"
	-- Each arm is one huge shard with others growing off it.
	post(pen, v3(FORK_X, 1.2, 0.2), v3(0.9, 2.6, 2.9), 1.5, 1.6, deep)
	shard(pen, v3(0.9, 1.9, 2.5), v3(0.6, 9.4, 4), 1.75, mid, light)
	shard(pen, v3(1, 2.2, 3), v3(1.6, 6.9, 5.2), 1.15, deep, mid)
	shard(pen, v3(1.3, 3, 2.9), v3(2.4, 6.2, 3.1), 0.95, pinkDark, pink)
	blade(pen, v3(0.35, 4.4, 3.3), v3(0.05, 7.1, 3.8), 0.5, 0.6, pale, nil, true)
	box(pen, v3(1.95, 0.55, 1.95), v3(0.72, 6.9, 3.5), pinkDark, v3(11, 0, 2))
	-- Loose shards hover around the tips.
	float(pen, v3(0.6, 8.6, 5), v3(0, 1.4, 0), 0.22)
	gem(pen, v3(0.6, 8.6, 5), 0.7, 1.5, light)
	float(pen, v3(1.9, 7.6, 3.9), v3(0, -1.8, 0), 0.16)
	gem(pen, v3(1.9, 7.6, 3.9), 0.55, 1.1, pink)
	sling(pen, v3(0.1, 6.9, 3.2), 0.7, light, mid, rgb(96, 82, 190), rgb(66, 54, 146))
	shard(pen, v3(-2.6, 4.6, 0.6), v3(-3.2, 5.9, 1.1), 0.6, mid, light)
end

function BUILD.Inferno(pen)
	local char, ash, soot = rgb(90, 66, 72), rgb(136, 102, 100), rgb(56, 42, 50)
	local red, orange, yellow = rgb(232, 42, 22), rgb(255, 112, 22), rgb(255, 214, 60)
	-- Cracked slabs lying on a lava pool.
	box(pen, v3(5.2, 0.35, 5.2), v3(-0.75, 0.35, 0), orange, v3(0, 45, 0), true)
	box(pen, v3(3, 1, 3.6), v3(FORK_X, 0.6, 0), char, v3(0, 8, 0))
	box(pen, v3(2.3, 1, 2.3), v3(FORK_X, 1.4, 0), soot, v3(0, 38, 0))
	pen.Twin = true
	box(pen, v3(2.8, 0.9, 1.9), v3(-2.3, 0.45, 2), char, v3(0, 25, 4))
	box(pen, v3(2.3, 1.1, 1.7), v3(0.6, 0.5, 3), soot, v3(0, -14, 0))
	blade(pen, v3(-3, 0.7, 2.6), v3(-4.9, 1.5, 3.7), 1, 1, soot)
	blade(pen, v3(1.6, 0.8, 2.2), v3(2.6, 2.5, 3.1), 0.9, 1, char)
	pen.Role = "Fork"
	-- Claws of boulders curling inward, lava showing in every joint.
	post(pen, v3(FORK_X, 1.1, 0.2), v3(0.9, 2.7, 3.2), 1.7, 1.7, soot)
	post(pen, v3(0.9, 1.7, 2.6), v3(0.7, 7.6, 4), 0.9, 0.85, orange, nil, true)
	box(pen, v3(2.1, 1.5, 2.1), v3(0.9, 2.9, 3.4), char, v3(16, 20, 6))
	box(pen, v3(1.9, 1.4, 1.9), v3(0.95, 4.55, 4.15), ash, v3(-8, -14, -5))
	box(pen, v3(1.7, 1.3, 1.7), v3(0.75, 6.1, 4.15), char, v3(-14, 24, 4))
	box(pen, v3(1.6, 0.9, 1.6), v3(0.65, 7.35, 3.85), soot, v3(-10, 8, 0))
	blade(pen, v3(1, 4.1, 4.6), v3(1.1, 5.9, 5.45), 1.1, 1.1, soot)
	blade(pen, v3(1, 2.4, 4), v3(1.1, 3.9, 5.3), 1.2, 1.1, char)
	-- Thin glowing cracks on the faces toward the player and the lane.
	box(pen, v3(2.25, 1, 0.24), v3(0.9, 2.95, 3.3), orange, v3(40, 20, 6), true)
	box(pen, v3(2.02, 0.9, 0.22), v3(0.95, 4.55, 4.1), yellow, v3(-38, -14, -5), true)
	-- Flames: broad red, orange, then a yellow heart, each bobbing out of step.
	float(pen, v3(0.6, 7.7, 3.8), Vector3.zero, 0.1)
	blade(pen, v3(0.6, 7.4, 3.8), v3(0.3, 9.4, 3.5), 1.3, 1.6, red)
	blade(pen, v3(0.6, 7.4, 4.2), v3(0.4, 8.8, 5), 1, 1, red)
	float(pen, v3(0.5, 7.8, 3.4), Vector3.zero, 0.16)
	blade(pen, v3(0.6, 7.4, 3.4), v3(0.4, 8.7, 2.9), 1.42, 1, orange)
	blade(pen, v3(0.6, 7.4, 4), v3(0.4, 8.9, 4.1), 1.46, 0.9, orange)
	float(pen, v3(0.4, 7.7, 3.7), Vector3.zero, 0.22)
	blade(pen, v3(0.6, 7.4, 3.75), v3(0.45, 8.6, 3.65), 1.6, 0.75, yellow, nil, true)
	sling(pen, v3(0, 6.9, 3.5), 0.72, orange, red, char, soot)
	pen.Twin = false
	box(pen, v3(0.62, 1.3, 0.26), v3(-2.55, 4.15, 0.1), orange, v3(28, 0, 0), true)
end

function BUILD.Storm(pen)
	local cloud, cloudDark, cloudLight = rgb(94, 102, 158), rgb(58, 62, 112), rgb(150, 160, 214)
	local blue, blueDark, yellow, spark = rgb(74, 108, 255), rgb(38, 56, 184), rgb(255, 226, 58), rgb(190, 232, 255)
	-- A thunderhead for a foot: big lumps, lit on top.
	box(pen, v3(4.4, 1, 4), v3(0, 0.5, 0), cloudDark, v3(0, 10, 0))
	box(pen, v3(2.6, 1.1, 2.8), v3(0.8, 1.2, 0), cloud, v3(0, -12, 0))
	pen.Twin = true
	box(pen, v3(2.6, 1.05, 2.3), v3(-2.9, 0.52, 1.9), cloud, v3(0, 24, 0))
	box(pen, v3(1.5, 0.8, 1.4), v3(-4.6, 0.4, 2.5), cloudLight, v3(0, -18, 0))
	box(pen, v3(2.7, 1.5, 2.2), v3(0.6, 0.75, 2.9), cloud, v3(0, -16, 0))
	box(pen, v3(1.7, 1.1, 1.5), v3(1.7, 1.3, 2.3), cloudLight, v3(0, 20, 0))
	pen.Role = "Fork"
	-- Lightning prongs: out, a hard jog back in, out again, then a point.
	post(pen, v3(FORK_X, 1.3, 0.2), v3(0.9, 2.8, 3), 1.5, 1.6, blueDark)
	post(pen, v3(0.9, 2, 2.6), v3(0.9, 5.1, 4.6), 1.4, 1.5, blue)
	post(pen, v3(0.9, 5, 4.9), v3(0.8, 4.9, 3), 1.6, 0.95, blueDark)
	post(pen, v3(0.8, 4.7, 3), v3(0.7, 7.4, 4.5), 1.3, 1.35, blue)
	post(pen, v3(0.7, 7.3, 4.8), v3(0.7, 7.2, 3.1), 1.5, 0.85, blueDark)
	blade(pen, v3(0.7, 7.1, 3.4), v3(0.6, 9.4, 4.5), 1.2, 1.3, blue)
	-- A yellow bolt runs up the middle of each.
	post(pen, v3(0.9, 2.5, 2.95), v3(0.9, 4.8, 4.4), 1.55, 0.42, yellow, nil, true)
	post(pen, v3(0.8, 5.2, 3.3), v3(0.7, 7, 4.25), 1.45, 0.4, yellow, nil, true)
	-- Clouds snag on the elbows and small charges circle the tips.
	float(pen, v3(1, 3.6, 4.5), Vector3.zero, 0.14)
	box(pen, v3(2, 0.95, 1.5), v3(1, 3.4, 4.5), cloud, v3(0, 14, 0))
	box(pen, v3(1.3, 0.9, 1.1), v3(1.3, 3.95, 4.6), cloudLight, v3(0, -20, 0))
	float(pen, v3(0.65, 8.5, 4.1), v3(0, 4.2, 0), 0)
	gem(pen, v3(1.8, 8.5, 4.1), 0.42, 0.8, spark, true)
	gem(pen, v3(-0.5, 8.5, 4.1), 0.42, 0.8, yellow, true)
	sling(pen, v3(0, 7.2, 3.3), 0.74, spark, blue, cloudDark, blueDark)
	pen.Twin = false
	-- A bolt on the back of the cup.
	box(pen, v3(0.62, 0.85, 0.36), v3(-2.55, 4.5, 0.14), yellow, v3(-28, 0, 0), true)
	box(pen, v3(0.62, 0.85, 0.36), v3(-2.55, 3.82, -0.14), yellow, v3(-28, 0, 0), true)
end

function BUILD.Cosmic(pen)
	local deep, purple, violet = rgb(46, 22, 98), rgb(98, 42, 190), rgb(164, 84, 255)
	local pink, cyan, gold, cream = rgb(255, 92, 214), rgb(92, 240, 255), rgb(255, 214, 72), rgb(255, 246, 196)
	-- A broken moon hovering over its own glow.
	box(pen, v3(3.4, 0.25, 3.4), v3(0, 0.15, 0), pink, v3(0, 45, 0), true)
	box(pen, v3(3.2, 0.7, 3.2), v3(0, 0.6, 0), deep)
	box(pen, v3(3.2, 0.66, 3.2), v3(0, 0.6, 0), purple, v3(0, 45, 0))
	box(pen, v3(2, 0.9, 2.2), v3(FORK_X, 1.3, 0), deep, v3(0, 45, 0))
	pen.Twin = true
	blade(pen, v3(-2.2, 0.6, 2.1), v3(-4.6, 0.8, 3.6), 1.6, 0.8, purple)
	float(pen, v3(0, 0.75, 0), v3(0, 0.5, 0), 0)
	pen.Twin = false
	ring(pen, CFrame.new(0, 0.75, 0), 2.6, 0.42, gold, violet, true)
	pen.Role, pen.Twin = "Fork", true
	-- Two crescent moons, back to back: thick in the bend, sharp at both ends.
	post(pen, v3(FORK_X, 1.2, 0.2), v3(0.9, 2.5, 3), 1.4, 1.4, deep)
	blade(pen, v3(0.9, 2.6, 3.4), v3(0.9, 0.9, 1.5), 1.7, 1.5, purple)
	post(pen, v3(0.9, 2.2, 3.1), v3(0.9, 4.3, 4.3), 1.6, 1.6, purple)
	post(pen, v3(0.9, 3.9, 4.3), v3(0.8, 6.2, 4.2), 1.5, 1.5, violet)
	blade(pen, v3(0.8, 5.9, 4.3), v3(0.6, 8.2, 2.9), 1.35, 1.4, violet)
	-- Stars set into the bends.
	box(pen, v3(1.72, 0.5, 0.5), v3(0.9, 3.4, 3.8), cyan, v3(45, 0, 0), true)
	box(pen, v3(1.64, 0.38, 0.38), v3(0.85, 5.2, 4.3), pink, v3(45, 0, 0), true)
	box(pen, v3(1.7, 0.5, 1.7), v3(0.75, 6.7, 3.9), gold, v3(-32, 0, 0))
	-- A star turns over each tip, with a tilted ring and two moons around it.
	float(pen, v3(0.6, 8.3, 4), v3(0, 0.9, 0), 0.18)
	star(pen, v3(0.6, 8.3, 4), 1.15, gold, cream)
	local tilt = CFrame.new(0.6, 8.3, 4) * CFrame.Angles(math.rad(24), 0, math.rad(12))
	float(pen, v3(0.6, 8.3, 4), tilt.YVector * -1.6, 0.18)
	ring(pen, tilt, 1.3, 0.24, cyan, violet, true)
	float(pen, v3(0.9, 4.2, 4), v3(0, 0, 0), 0.3)
	gem(pen, v3(2.4, 4.6, 4.6), 0.7, 1.3, pink)
	gem(pen, v3(2.2, 2.9, 3.4), 0.5, 0.9, cyan)
	sling(pen, v3(0.1, 6.7, 3.4), 0.76, pink, violet, purple, deep)
	pen.Twin = false
	box(pen, v3(0.66, 0.9, 0.9), v3(-2.55, 4.15, 0), gold, v3(45, 0, 0))
	box(pen, v3(0.74, 0.45, 0.45), v3(-2.55, 4.15, 0), cream, v3(45, 0, 0), true)
end

function BUILD.Magma(pen)
	local black, basalt, worn = rgb(40, 34, 46), rgb(66, 56, 72), rgb(116, 100, 116)
	local red, lava, hot = rgb(255, 70, 40), rgb(255, 122, 24), rgb(255, 222, 84)
	-- A six-sided basalt column with a worn head: three beams a sixth of a turn
	-- apart, each a hair longer than the last so their ends never share a plane.
	local function column(from: Vector3, to: Vector3, width: number, color: Color3)
		local up = (to - from).Unit
		for turn = 0, 2 do
			local roll, more = turn * math.pi / 3, up * turn * 0.03
			post(pen, from, to + more, width * 0.866, width * 0.5, color, roll)
			post(pen, to - up * 0.1, to + up * 0.28 + more, width * 0.953, width * 0.55, worn, roll)
		end
	end
	-- A rock still molten inside.
	local function lump(at: Vector3, size: number, turn: Vector3)
		box(pen, v3(size, size * 0.8, size * 0.9), at, black, turn)
		box(pen, v3(size * 0.72, size * 1.02, size * 0.5), at, lava, turn, true)
		box(pen, v3(size * 1.12, size * 0.5, size * 0.6), at, basalt, turn + v3(24, 40, 0))
	end
	-- A causeway of broken columns standing in lava.
	box(pen, v3(4.6, 0.3, 4.6), v3(-0.6, 0.3, 0), lava, v3(0, 45, 0), true)
	box(pen, v3(3.2, 0.36, 3.2), v3(-0.6, 0.3, 0), hot, v3(0, 20, 0), true)
	column(v3(-2.9, 0, 0), v3(-2.9, 0.62, 0), 1.7, basalt)
	column(v3(FORK_X, 0, 0), v3(FORK_X, 1, 0), 2.5, black)
	-- The molten core, caged between the forks.
	box(pen, v3(1.25, 1.25, 1.25), v3(FORK_X, 1.75, 0), hot, v3(45, 35, 0), true)
	pen.Twin = true
	blade(pen, v3(1.9, 0.9, 0.75), v3(1.25, 2.7, 0.55), 0.7, 0.8, black)
	column(v3(-4.3, 0, 1.35), v3(-4.3, 0.42, 1.35), 1.4, black)
	column(v3(-3, 0, 2.5), v3(-3.1, 0.7, 2.6), 1.6, black)
	column(v3(-1.4, 0, 3), v3(-1.45, 0.8, 3.1), 1.6, basalt)
	column(v3(2.1, 0, 1.6), v3(2.2, 0.9, 1.7), 1.4, basalt)
	column(v3(0.4, 0, 3.6), v3(0.4, 1.5, 3.7), 1.5, black)
	pen.Role = "Fork"
	-- Organ pipes of basalt, packed around a vein of lava.
	post(pen, v3(FORK_X, 1.2, 0.3), v3(0.9, 2.9, 3), 1.8, 1.5, black)
	post(pen, v3(FORK_X, 1.55, 0.5), v3(0.9, 3.1, 2.8), 0.6, 1.35, lava, nil, true)
	post(pen, v3(0.75, 2, 3.4), v3(0.6, 6.5, 3.95), 1.15, 1.15, red, QUARTER, true)
	column(v3(0.75, 1.7, 3.05), v3(0.55, 6.9, 3.6), 1.35, basalt)
	column(v3(1.55, 1.9, 3.7), v3(1.6, 5.3, 4.2), 1.15, black)
	column(v3(0.75, 2.2, 4.3), v3(0.65, 4.7, 4.85), 1.1, black)
	column(v3(-0.05, 2.5, 3.8), v3(-0.2, 5.8, 4.3), 1.05, basalt)
	column(v3(1.75, 1.7, 2.85), v3(1.95, 3.7, 3.1), 0.95, basalt)
	-- The tallest pipe ends in a crater, and it has boiled over.
	post(pen, v3(0.55, 6.9, 3.6), v3(0.5, 7.45, 3.68), 1.05, 1.05, hot, QUARTER, true)
	for index = 0, 5 do
		local angle = index * math.pi / 3 + 0.3
		local out = v3(math.cos(angle), 0, math.sin(angle))
		local tall = if index % 2 == 0 then 1.05 else 0.7
		blade(pen, v3(0.53, 6.85, 3.65) + out * 0.62, v3(0.5, 7 + tall, 3.7) + out * 0.98, 0.6, 0.72, if index % 2 == 0 then black else basalt, -angle)
	end
	post(pen, v3(1.12, 7.2, 3.6), v3(1.3, 5.7, 3.5), 0.24, 0.5, lava, nil, true)
	post(pen, v3(1.3, 5.75, 3.5), v3(1.34, 4.5, 3.3), 0.22, 0.32, hot, nil, true)
	post(pen, v3(-0.05, 7.2, 3.45), v3(-0.2, 6.2, 3.3), 0.24, 0.44, lava, nil, true)
	-- Above each crater hangs a drop of the core, with a belt of rocks around it.
	local drop = v3(0.5, 8.65, 3.75)
	float(pen, drop, v3(0, -0.8, 0), 0.14)
	box(pen, v3(0.92, 0.92, 0.92), drop, hot, v3(45, 35, 0), true)
	box(pen, v3(0.86, 0.86, 0.86), drop, lava, v3(10, 0, 40), true)
	blade(pen, drop + v3(0.3, -0.35, 0.2), drop + v3(0.5, 0.75, 0.35), 0.5, 0.7, black, 0.6)
	blade(pen, drop + v3(-0.35, 0.35, -0.2), drop + v3(-0.5, -0.7, -0.35), 0.5, 0.7, black, 0.6)
	local tilt = CFrame.new(drop) * CFrame.Angles(math.rad(-20), 0, math.rad(-14))
	float(pen, drop, tilt.YVector * 1.1, 0.14)
	for index = 0, 4 do
		local at = tilt * CFrame.Angles(0, index * math.pi * 2 / 5, 0) * v3(1.32, 0, 0)
		lump(at, if index % 2 == 0 then 0.5 else 0.36, v3(index * 50, index * 72, 20))
	end
	-- Two bigger rocks drift beside the forks.
	float(pen, v3(2.35, 5.9, 4.5), v3(0.2, 0.5, 0), 0.3)
	lump(v3(2.35, 5.9, 4.5), 0.78, v3(20, 30, 10))
	float(pen, v3(2.45, 2.3, 4.5), v3(0, -0.6, 0.2), 0.22)
	lump(v3(2.45, 2.3, 4.5), 0.62, v3(-10, 50, 30))
	sling(pen, v3(0, 6.5, 3.35), 0.8, red, lava, basalt, black)
	pen.Twin = false
	-- An ember set into the pouch.
	box(pen, v3(0.62, 1.05, 1.05), v3(-2.55, 4.15, 0), black, v3(45, 0, 0))
	box(pen, v3(0.72, 0.62, 0.62), v3(-2.55, 4.15, 0), hot, v3(45, 0, 0), true)
end

-- A new model standing at the origin on y = 0, facing +X. Everything is anchored
-- and collides with nothing. Parts that move have a "Pivot" attribute.
function SlingshotModels.create(id: string): Model
	local model = Instance.new("Model")
	model.Name = id
	local pen: Pen = { Model = model, Role = nil, Twin = false, Pivot = Vector3.zero, Spin = Vector3.zero, Bob = 0 }
	local build = BUILD[id] or BUILD.Wooden
	build(pen)
	model.WorldPivot = CFrame.identity
	return model
end

return SlingshotModels
