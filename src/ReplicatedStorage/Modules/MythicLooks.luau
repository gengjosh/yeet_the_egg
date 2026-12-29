--!strict
-- MythicLooks: the four giant mythical creatures, built from parts.
--
-- Each look is Custom: PetFactory adds no default body, head, eyes or feet, so
-- Build makes everything through kit.add. Points below are in one shared space
-- per creature (feet at y = 0, facing -Z, 16 to 18 studs tall); the rig turns
-- them into offsets from whichever part a piece rides on.

type Kit = { [string]: any }

local v = Vector3.new
local rgb = Color3.fromRGB
local UP, BACK = v(0, 1, 0), v(0, 0, 1)
local SIDES = { -1, 1 }

-- RIG ------------------------------------------------------------------------
-- The `turn` that points a part's own X, Y and Z axes along x, y and z.
local function turnFor(x: Vector3, y: Vector3, z: Vector3): Vector3
	if math.abs(z.X) > 0.9999 then
		return v(math.deg(math.atan2(y.Z, y.Y)), if z.X > 0 then 90 else -90, 0)
	end
	return v(math.deg(math.atan2(-z.Y, z.Z)), math.deg(math.asin(math.clamp(z.X, -1, 1))), math.deg(math.atan2(-y.X, x.X)))
end

local function newRig(k: Kit): Kit
	local rig: Kit = {}
	local origins: { [string]: Vector3 } = { Root = Vector3.zero }

	-- An unturned part that others can ride on. Moving parts swing around `pivot`.
	function rig.hub(on: string, name: string, shape: string, size: Vector3, at: Vector3, color: any, pivot: Vector3?)
		k[name] = k.add(on, name, shape, size, at - origins[on], color, nil, (pivot or at) - origins[on])
		origins[name] = at
	end

	function rig.part(on: string, name: string, shape: string, size: Vector3, at: Vector3, color: any, turn: Vector3?)
		k.add(on, name, shape, size, at - origins[on], color, turn)
	end

	-- A Block or Wedge from a to b. `depth` is measured towards `face` (default
	-- back) and `width` across it. A Wedge narrows to a point at b, on its
	-- `face` side. Blocks run on a little so bent joints have no gaps.
	function rig.bar(on: string, name: string, shape: string, a: Vector3, b: Vector3, width: number, depth: number, color: any, face: Vector3?)
		local along = (b - a).Unit
		local toward = face or BACK
		if math.abs(along:Dot(toward.Unit)) > 0.95 then
			toward = UP
		end
		local z = (toward - along * toward:Dot(along)).Unit
		local extra = if shape == "Block" then math.min(width, depth) * 0.3 else 0
		rig.part(on, name, shape, v(width, (b - a).Magnitude + extra, depth), (a + b) / 2, color, turnFor(along:Cross(z), along, z))
	end

	-- A flat triangle of any shape, made from two wedges.
	function rig.tri(on: string, name: string, a: Vector3, b: Vector3, c: Vector3, thick: number, color: any)
		-- The wedges meet under c, so c has to stand over the edge from a to b.
		if (c - a):Dot(b - a) <= 0.01 then
			a, b, c = b, c, a
		elseif (c - b):Dot(a - b) <= 0.01 then
			a, b, c = c, a, b
		end
		local base = (b - a).Unit
		local foot = a + base * (c - a):Dot(base)
		local rise = (c - foot).Unit
		for _, corner in { a, b } do
			local z = (foot - corner).Unit
			rig.part(on, name, "Wedge", v(thick, (c - foot).Magnitude, (foot - corner).Magnitude), (corner + c) / 2, color, turnFor(rise:Cross(z), rise, z))
		end
	end

	-- A symmetrical point: horns, crystals and claws that show from the front.
	function rig.spike(on: string, name: string, base: Vector3, tip: Vector3, width: number, thick: number, color: any, across: Vector3?)
		local along = (tip - base).Unit
		local flat = across or v(1, 0, 0)
		local side = (flat - along * flat:Dot(along)).Unit * (width / 2)
		rig.tri(on, name, base - side, base + side, tip, thick, color)
	end

	-- Bars through every point, thinning from `from` to `to`; ends in a wedge
	-- when `pointed`.
	function rig.chain(on: string, name: string, points: { Vector3 }, from: number, to: number, color: any, pointed: boolean?, face: Vector3?)
		local count = #points - 1
		for index = 1, count do
			local thick = from + (to - from) * (index - 1) / math.max(count - 1, 1)
			rig.bar(on, name, if pointed and index == count then "Wedge" else "Block", points[index], points[index + 1], thick, thick, color, face)
		end
	end
	return rig
end

-- COSMIC STAG ----------------------------------------------------------------
local function buildStag(k: Kit)
	local r = newRig(k)
	r.hub("Root", "Body", "Block", v(2.3, 2.5, 4.4), v(0, 6.7, 0.8), "Main")
	r.part("Body", "Extra", "Block", v(2.8, 3.1, 2.2), v(0, 6.9, -1.4), "Main", v(-14, 0, 0)) -- chest
	r.part("Body", "Extra", "Block", v(2.7, 2.8, 2.1), v(0, 6.8, 2.5), "Main", v(12, 0, 0)) -- haunches
	r.bar("Body", "Extra", "Block", v(0, 7.5, -1.6), v(0, 10.6, -2.9), 1.6, 1.9, "Main") -- neck
	-- Shaggy violet ruff down the throat and chest.
	r.spike("Body", "Extra", v(0, 9.9, -3.4), v(0, 7.6, -3.5), 2.1, 0.9, "Accent")
	r.spike("Body", "Extra", v(0, 8.6, -2.8), v(0, 5.3, -3.1), 2.9, 1, "Accent")
	r.bar("Body", "Extra", "Wedge", v(0, 8, 0.2), v(0, 11, -1.9), 0.7, 1.3, "Accent", v(0, 0.4, -1)) -- nape mane

	r.hub("Body", "Head", "Block", v(1.7, 1.7, 1.9), v(0, 11.3, -3.3), "Main", v(0, 10.4, -2.7))
	r.bar("Head", "Beak", "Block", v(0, 11.1, -4), v(0, 10.7, -5.6), 1.1, 1, "Main", UP)
	r.part("Head", "Beak", "Block", v(1.2, 0.5, 0.5), v(0, 10.95, -5.8), "Detail") -- nose
	r.part("Head", "Beak", "Block", v(0.8, 0.35, 1.5), v(0, 10.15, -4.8), "Accent", v(-12, 0, 0)) -- jaw
	r.spike("Head", "Glow", v(0, 11.9, -4.3), v(0, 11.35, -5.3), 0.55, 0.14, "Glow") -- blaze
	for _, side in SIDES do
		local function p(x: number, y: number, z: number): Vector3
			return v(x * side, y, z)
		end
		r.part("Head", "Eyes", "Block", v(0.2, 0.42, 0.62), p(0.84, 11.5, -3.9), "Glow", v(-14, 0, 0))
		r.part("Head", "Extra", "Block", v(0.36, 0.26, 1.1), p(0.8, 11.9, -3.8), "Accent", v(-20, 0, 0)) -- brow
		r.bar("Head", "EarPart", "Wedge", p(0.7, 11.7, -2.9), p(2.1, 12, -2.4), 0.4, 0.8, "Accent", UP)
		-- Antlers: one sweeping beam with tines rising from it.
		r.chain("Head", "Antler", { p(0.45, 11.9, -3.1), p(1.5, 13.2, -2.6), p(2.9, 14.2, -2.3), p(3.5, 15.9, -2.3), p(2.9, 17.7, -2.7) }, 0.62, 0.42, "Glow", true, v(side, 0, 0))
		r.bar("Head", "Antler", "Wedge", p(1, 12.6, -2.9), p(1.3, 14.4, -4.5), 0.5, 0.5, "Glow", v(side, 0, 0)) -- brow tine
		r.bar("Head", "Antler", "Wedge", p(1.6, 13.2, -2.6), p(1.3, 16.4, -2.4), 0.45, 0.6, "Glow", v(-side, 0, 0))
		r.bar("Head", "Antler", "Wedge", p(2.7, 14.1, -2.3), p(2.2, 16.8, -2.2), 0.4, 0.55, "Glow", v(-side, 0, 0))
		r.bar("Head", "Antler", "Wedge", p(2.8, 14.1, -2.3), p(4.9, 15.4, -2.5), 0.4, 0.55, "Glow", UP)
		r.bar("Head", "Antler", "Wedge", p(3.45, 15.7, -2.3), p(4.7, 17.3, -2.5), 0.36, 0.5, "Glow", UP)
		-- Legs stay on the ground: long, with a hock bend at the back.
		for _, leg in { { 6.6, -1.6, 3.4, -1.8, -1.6 }, { 6.6, 2.6, 3.7, 3.3, 2.7 } } do
			local top, knee, foot = p(0.95, leg[1], leg[2]), p(1.05, leg[3], leg[4]), p(1.05, 0.6, leg[5])
			r.bar("Root", "Leg", "Block", top, knee, 1.05, 1.4, "Main")
			r.bar("Root", "Leg", "Block", knee, foot, 0.7, 0.8, "Main")
			r.part("Root", "Leg", "Block", v(0.95, 0.8, 1.2), foot - v(0, 0.2, 0.1), "Detail") -- hoof
			r.part("Root", "Glow", "Block", v(0.9, 0.22, 1), foot + v(0, 0.55, 0), "Glow")
		end
		-- A constellation on each flank.
		for _, star in { { 1.36, 7.6, -1.5, 0.75 }, { 1.12, 6.4, 0.2, 0.5 }, { 1.12, 7.3, 1.1, 0.62 }, { 1.36, 7.3, 2.5, 0.8 } } do
			r.part("Body", "Glow", "Block", v(0.16, star[4], star[4]), p(star[1], star[2], star[3]), "Glow", v(45, 0, 0))
		end
	end
	r.hub("Body", "Tail", "Block", v(0.8, 0.9, 0.9), v(0, 7.7, 3.7), "Accent", v(0, 7.7, 3.3))
	r.bar("Tail", "TailPart", "Wedge", v(0, 7.7, 3.8), v(0, 5.7, 4.5), 0.75, 0.8, "Glow")
	r.part("Head", "Spark", "Block", v(0.8, 0.8, 0.3), v(0, 12.4, -3.6), "Glow", v(0, 0, 45)) -- crown star
	r.part("Body", "Spark", "Block", v(0.8, 0.8, 0.3), v(0, 7.7, -3.62), "Glow", v(0, 0, 45)) -- heart star
end

-- FROSTQUAKE MAMMOTH ---------------------------------------------------------
local function buildMammoth(k: Kit)
	local r = newRig(k)
	r.hub("Root", "Body", "Block", v(4.5, 5.2, 4.8), v(0, 6, 1.1), "Main")
	r.part("Body", "Extra", "Block", v(4.9, 3.4, 2.9), v(0, 8, -0.4), "Main", v(-8, 0, 0)) -- shoulder hump
	r.part("Body", "Extra", "Block", v(4.2, 4.2, 1.8), v(0, 5.8, 3), "Main", v(10, 0, 0)) -- rump

	r.hub("Body", "Head", "Block", v(3.5, 3.4, 2.4), v(0, 8.7, -2.6), "Main", v(0, 8.6, -1.5))
	r.part("Head", "Extra", "Block", v(2.4, 1.4, 2), v(0, 10.7, -2.4), "Accent", v(-8, 0, 0)) -- domed crown
	r.spike("Head", "Extra", v(0, 11.2, -3.45), v(0, 9.3, -4), 2.3, 0.5, "Accent") -- fringe
	r.chain("Head", "Beak", { v(0, 8.7, -3.7), v(0, 6.6, -4.4), v(0, 4.4, -4.5), v(0, 2.6, -4.7), v(0, 2.5, -5.4) }, 1.6, 0.85, "Main") -- trunk
	r.part("Head", "Glow", "Block", v(1.85, 0.26, 1.8), v(0, 6.2, -4.45), "Glow", v(8, 0, 0))
	r.part("Head", "Glow", "Block", v(1.45, 0.24, 1.5), v(0, 4.8, -4.48), "Glow")
	for _, side in SIDES do
		local function p(x: number, y: number, z: number): Vector3
			return v(x * side, y, z)
		end
		r.part("Head", "Eyes", "Block", v(0.6, 0.42, 0.25), p(1.15, 9.1, -3.82), "Glow", v(0, 0, 12 * side))
		r.part("Head", "Extra", "Block", v(1.1, 0.4, 0.7), p(1.1, 9.55, -3.75), "Accent", v(0, 0, 14 * side)) -- heavy brow
		r.part("Head", "EarPart", "Block", v(0.45, 2.3, 1.7), p(2.05, 8.6, -2.1), "Accent", v(0, 24 * side, 12 * side))
		-- Tusks sweep down, out and back up.
		r.chain("Head", "Tusk", { p(1.15, 7.9, -3.3), p(1.75, 5.9, -4.1), p(2.2, 4.4, -4.8), p(2, 4.5, -5.4), p(1.1, 7.1, -5.8) }, 1.05, 0.8, "Detail", true, v(-side, 0, 0))
		for _, z in { -0.7, 3 } do
			r.bar("Root", "Leg", "Block", p(1.35, 6, z), p(1.35, 0.9, z), 2, 2.1, "Main")
			r.part("Root", "Leg", "Block", v(2.25, 1.1, 2.35), p(1.35, 0.55, z), "Accent")
			r.part("Root", "Glow", "Block", v(1.7, 0.5, 0.3), p(1.35, 0.3, z - 1.25), "Glow") -- ice toes
		end
		-- Ragged fur hangs over the legs in points.
		for index, z in { -1.1, 0.35, 1.8, 3.22 } do
			r.bar("Body", "Extra", "Wedge", p(2.35, 7.6 - index * 0.2, z), p(2.45, if index % 2 == 0 then 2 else 2.9, z), 0.5, 1.9, "Accent")
		end
		r.bar("Body", "Extra", "Wedge", p(1.5, 7.3, -1.7), p(1.3, 3.6, -1.9), 0.6, 1.7, "Accent", v(-side, 0, 0)) -- chest fur
		r.spike("Body", "Glow", p(1.4, 9, -0.3), p(3, 12.2, 0), 1.7, 1, "Glow", v(0.7, 0, 0.7 * side))
		r.spike("Body", "Extra", p(1.3, 7.8, 2.2), p(2.6, 10.8, 2.9), 1.6, 1, "Detail", v(0.7, 0, 0.7 * side))
	end
	-- The ridge: huge ice crystals, tallest over the shoulders.
	r.spike("Body", "Glow", v(0, 9, -0.6), v(0, 15.8, -0.4), 2.7, 1, "Glow", v(0.8, 0, 0.6))
	r.spike("Body", "Extra", v(0.8, 8.6, 0.8), v(1.8, 14, 1.2), 2.1, 1.1, "Detail", v(0.7, 0, 0.7))
	r.spike("Body", "Extra", v(-0.8, 8.6, 0.8), v(-1.8, 14, 1.2), 2.1, 1.1, "Detail", v(0.7, 0, -0.7))
	r.spike("Body", "Glow", v(0, 8.2, 1.8), v(0, 13, 2.7), 2.4, 1.2, "Glow", v(0.6, 0, -0.8))
	r.spike("Body", "Glow", v(0, 7.4, 3), v(0, 10.4, 4.3), 1.9, 1, "Glow", v(0.6, 0, 0.8))
	r.hub("Body", "Tail", "Block", v(0.7, 0.9, 0.7), v(0, 7, 3.9), "Main", v(0, 7, 3.6))
	r.bar("Tail", "TailPart", "Wedge", v(0, 7, 4), v(0, 4.2, 4.5), 0.7, 0.7, "Accent")
	r.part("Body", "Spark", "Block", v(0.7, 0.7, 0.7), v(0, 11.6, 0.7), "Glow", v(45, 0, 45))
	r.part("Head", "Spark", "Block", v(0.8, 0.8, 0.3), v(0, 10.8, -3.75), "Glow", v(0, 0, 45)) -- brow crystal
end

-- HELLWING DRAGON ------------------------------------------------------------
local function buildDragon(k: Kit)
	local r = newRig(k)
	r.hub("Root", "Body", "Block", v(3, 3.6, 2.8), v(0, 5.6, 0.6), "Main")
	r.part("Body", "Extra", "Block", v(3.8, 3, 2.9), v(0, 8, -0.2), "Main", v(-12, 0, 0)) -- chest
	for index = 0, 2 do -- belly plates
		r.part("Body", "Belly", "Block", v(2.4 - index * 0.25, 1.15, 0.6), v(0, 8 - index * 1.25, -1.65 + index * 0.45), "Accent", v(-14, 0, 0))
	end
	r.chain("Body", "Extra", { v(0, 8.8, -0.4), v(0, 10.6, -0.9), v(0, 12.2, -2) }, 2, 1.6, "Main") -- neck

	r.hub("Body", "Head", "Block", v(2.2, 1.7, 2), v(0, 12.7, -2.6), "Main", v(0, 11.9, -1.8))
	r.part("Head", "Beak", "Block", v(1.5, 0.8, 2), v(0, 12.6, -4.3), "Main", v(-8, 0, 0)) -- snout
	r.part("Head", "Glow", "Block", v(1.1, 0.4, 1.9), v(0, 12.05, -3.9), "Glow") -- fire in the mouth
	r.part("Head", "Beak", "Block", v(1.35, 0.5, 2), v(0, 11.6, -3.9), "Detail", v(-14, 0, 0)) -- jaw
	for _, side in SIDES do
		local function p(x: number, y: number, z: number): Vector3
			return v(x * side, y, z)
		end
		local wing = if side < 0 then "WingL" else "WingR"
		r.part("Head", "Eyes", "Block", v(0.65, 0.36, 0.3), p(0.75, 13.05, -3.55), "Glow", v(0, 0, 18 * side))
		r.part("Head", "Extra", "Block", v(1.1, 0.4, 0.9), p(0.75, 13.45, -3.4), "Detail", v(0, 0, 20 * side)) -- brow
		r.chain("Head", "Horns", { p(0.75, 13.2, -2.4), p(1.7, 14.2, -1.8), p(1.5, 16, -1.5) }, 0.8, 0.75, "Accent", true, v(-side, 0, 0))
		r.bar("Head", "Beak", "Wedge", p(0.66, 12.4, -5), p(0.66, 11.6, -5.1), 0.28, 0.35, "Accent") -- fang
		-- Legs: heavy thighs, bent back at the hock.
		r.bar("Root", "Leg", "Block", p(1.35, 5.4, 0.7), p(1.75, 3, -0.3), 1.8, 2.2, "Main")
		r.bar("Root", "Leg", "Block", p(1.75, 3, -0.2), p(1.75, 0.9, 0.7), 1.1, 1.2, "Main")
		r.part("Root", "Leg", "Block", v(1.6, 0.8, 2.1), p(1.75, 0.4, 0.1), "Detail")
		for _, x in { 1.35, 2.15 } do
			r.bar("Root", "Leg", "Wedge", p(x, 0.32, -0.8), p(x, 0.32, -1.8), 0.5, 0.6, "Accent", v(0, -1, 0))
		end
		r.bar("Body", "Arm", "Block", p(1.8, 8, -0.9), p(2.3, 6.3, -1.2), 0.95, 1, "Main")
		r.bar("Body", "Arm", "Block", p(2.3, 6.4, -1.2), p(1.8, 5.9, -2.8), 0.75, 0.8, "Detail")
		r.bar("Body", "Arm", "Wedge", p(1.8, 6, -2.8), p(1.6, 5, -3.6), 0.7, 0.5, "Accent")
		r.part("Body", "Glow", "Block", v(0.16, 1.7, 0.3), p(1.92, 8.1, 0.4), "Glow", v(32, 0, 0)) -- lava cracks
		r.part("Body", "Glow", "Block", v(0.16, 1.5, 0.28), p(1.5, 6.3, 1), "Glow", v(-36, 0, 0))
		-- Bat wings: arm, three finger bones and the skin stretched between them.
		local shoulder, elbow, wrist, root = p(1.5, 8.9, 0.8), p(3, 10.9, 1.3), p(3.9, 13.4, 1.4), p(1.3, 6.6, 1.4)
		r.hub("Body", wing, "Block", v(1.2, 1.2, 1.2), shoulder, "Detail", shoulder)
		r.bar(wing, "WingPart", "Block", shoulder, elbow, 0.8, 0.8, "Detail")
		r.bar(wing, "WingPart", "Block", elbow, wrist, 0.65, 0.65, "Detail")
		local tips = { p(6.4, 17.2, 1.8), p(7.3, 12.2, 2.2), p(5.2, 7.4, 2.1) }
		for _, tip in tips do
			r.bar(wing, "WingPart", "Block", wrist, tip, 0.42, 0.5, "Detail")
		end
		local skin = rgb(236, 92, 30)
		for index = 1, 2 do
			r.tri(wing, "WingPart", wrist, wrist:Lerp(tips[index], 0.88), wrist:Lerp(tips[index + 1], 0.88), 0.14, skin)
		end
		r.tri(wing, "WingPart", wrist, wrist:Lerp(tips[3], 0.88), root, 0.14, skin)
		r.tri(wing, "WingPart", wrist, shoulder, root, 0.14, skin)
	end
	r.hub("Body", "Tail", "Block", v(1.8, 1.7, 1.6), v(0, 4.6, 2.2), "Main", v(0, 4.6, 1.6))
	r.chain("Tail", "TailPart", { v(0, 4.5, 2.6), v(0, 2.4, 4.6), v(0, 3.4, 6.1) }, 1.4, 1, "Main")
	r.spike("Tail", "TailPart", v(0, 3.2, 5.9), v(0, 6, 6.5), 1.7, 0.5, "Glow")
	r.bar("Tail", "TailPart", "Wedge", v(0, 3.3, 3.4), v(0, 4.7, 4.4), 0.4, 1, "Accent")
	for index, at in { v(0, 11.6, -0.7), v(0, 9.7, 0.7), v(0, 7.4, 1.7) } do -- spine
		r.bar("Body", "Extra", "Wedge", at, at + v(0, 1.4, 1.2), 0.4, 1.3, "Accent")
	end
	r.part("Body", "Spark", "Block", v(0.9, 0.9, 0.3), v(0, 9.1, -1.95), "Glow", v(0, 0, 45)) -- burning heart
	r.part("Head", "Spark", "Block", v(0.7, 0.3, 0.3), v(0, 12.05, -4.9), "Glow")
end

-- STORMFEATHER PHOENIX -------------------------------------------------------
local function buildPhoenix(k: Kit)
	local r = newRig(k)
	r.hub("Root", "Body", "Block", v(2.8, 3.4, 2.8), v(0, 6.8, 0.2), "Main")
	r.part("Body", "Extra", "Block", v(3.2, 2.7, 2.6), v(0, 7.7, -0.5), "Main", v(-16, 0, 0)) -- breast
	r.bar("Body", "Extra", "Block", v(0, 6.4, 0.6), v(0, 5.1, 2.4), 2.2, 2, "Main") -- rump
	r.bar("Body", "Extra", "Block", v(0, 8.8, -0.4), v(0, 11.1, -0.9), 1.6, 1.7, "Main") -- neck
	-- Breast feathers overlap downwards.
	r.spike("Body", "Belly", v(0, 9.7, -1.7), v(0, 7.3, -2.2), 2.4, 0.4, "Accent")
	r.spike("Body", "Belly", v(0, 8.3, -1.75), v(0, 5.2, -1.7), 2.9, 0.4, "Detail")

	r.hub("Body", "Head", "Block", v(1.9, 1.8, 2), v(0, 11.7, -1.3), "Main", v(0, 11, -0.9))
	r.bar("Head", "Beak", "Block", v(0, 11.7, -2.2), v(0, 11.5, -3.2), 1, 0.8, rgb(255, 176, 40), UP)
	r.bar("Head", "Beak", "Wedge", v(0, 11.7, -3.2), v(0, 10.6, -3.6), 0.8, 0.8, rgb(255, 176, 40), v(0, 0, -1))
	for index, tip in { v(0, 15.2, 0.6), v(0, 14.4, 1.8), v(0, 13.2, 2.5) } do -- crest
		r.bar("Head", "Extra", "Wedge", v(0, 12.6 - index * 0.35, -1.4 + index * 0.4), tip, 1.1 - index * 0.2, 0.9, if index == 2 then "Accent" else "Glow", if index == 1 then v(1, 0, 0) else BACK)
	end
	for _, side in SIDES do
		local function p(x: number, y: number, z: number): Vector3
			return v(x * side, y, z)
		end
		local wing = if side < 0 then "WingL" else "WingR"
		r.part("Head", "Eyes", "Block", v(0.24, 0.42, 0.6), p(0.95, 11.95, -1.9), "Glow", v(-16, 0, 0))
		r.bar("Head", "Extra", "Wedge", p(0.85, 12.1, -2.3), p(1.3, 13.1, -0.2), 0.45, 0.6, "Detail", UP) -- brow plume
		r.bar("Head", "Extra", "Wedge", p(0.7, 12.4, -1), p(1.5, 14.5, 0.8), 0.6, 0.7, "Accent", v(side, 0, 0))
		-- Feathered thighs over strong yellow legs.
		r.bar("Root", "Leg", "Block", p(0.95, 6, 0.3), p(1.1, 3.3, 0), 1.5, 1.7, "Detail")
		r.bar("Root", "Leg", "Block", p(1.1, 3.5, 0.1), p(1.1, 0.5, 0.3), 0.7, 0.7, rgb(255, 176, 40))
		for _, toe in { { 0.55, -1.7 }, { 1.1, -2 }, { 1.65, -1.7 }, { 1.1, 1.7 } } do
			r.bar("Root", "Leg", "Wedge", p(1.1, 0.3, 0.3), p(toe[1], 0.3, toe[2]), 0.5, 0.6, rgb(255, 176, 40), v(0, -1, 0))
		end
		-- Wings: bones, long flight feathers behind, short bright ones in front.
		local shoulder, elbow, wrist = p(1.5, 8.6, 0.3), p(3.1, 10.4, 0.5), p(4, 12.8, 0.6)
		r.hub("Body", wing, "Block", v(1.3, 1.5, 1.2), shoulder, "Main", shoulder)
		r.bar(wing, "WingPart", "Block", shoulder, elbow, 0.9, 0.9, "Main")
		r.bar(wing, "WingPart", "Block", elbow, wrist, 0.75, 0.75, "Main")
		local tips = { p(5.1, 17.3, 0.9), p(6.5, 15.9, 1), p(7.1, 13.9, 1.1), p(6.9, 11.8, 1.2), p(6.1, 9.7, 1.3), p(4.7, 7.7, 1.4) }
		for index, tip in tips do
			local from = wrist:Lerp(elbow, (index - 1) / 5)
			r.bar(wing, "WingPart", "Wedge", from + v(0, 0, index * 0.1), tip, 0.2, 2.3, if index % 2 == 0 then "Detail" else "Main", UP)
			if index % 2 == 1 then
				r.bar(wing, "Glow", "Wedge", from - v(0, 0, 0.1), from:Lerp(tip, 0.92) - v(0, 0, 0.1), 0.2, 0.6, "Glow", UP)
			end
		end
		for index = 1, 4 do
			local from = wrist:Lerp(shoulder, (index - 1) / 4)
			r.bar(wing, "WingPart", "Wedge", from, from:Lerp(tips[index + 1], 0.6) - v(0, 0, 0.35), 0.3, 1.9, "Accent", UP)
		end
	end
	r.hub("Body", "Tail", "Block", v(1.7, 1.2, 1.2), v(0, 5, 2.6), "Detail", v(0, 5, 2.2))
	for _, side in { -1, 0, 1 } do
		local bend = v(side * 1.6, 3.6 + math.abs(side) * 0.5, 4.9)
		r.bar("Tail", "TailPart", "Block", v(side * 0.5, 4.9, 2.8), bend, 1.1, 0.5, if side == 0 then "Main" else "Accent", UP)
		r.bar("Tail", "TailPart", "Wedge", bend, v(side * 2.8, 7 + math.abs(side) * 1.2, 7.4), 1.2, 1.1, "Glow", v(side, 0, 1))
	end
	-- A lightning bolt down the breast.
	r.bar("Body", "Glow", "Wedge", v(0.25, 8.2, -2.2), v(-0.35, 6.3, -2.1), 0.3, 0.9, "Glow", v(1, 0, 0))
	r.bar("Body", "Glow", "Wedge", v(0.15, 7, -2.1), v(-0.3, 4.9, -2), 0.3, 0.8, "Glow", v(-1, 0, 0))
	r.part("Body", "Spark", "Block", v(0.8, 0.8, 0.3), v(0, 9.1, -2.15), "Glow", v(0, 0, 45))
	r.part("Head", "Spark", "Block", v(0.6, 0.6, 0.3), v(0, 12.5, -2.25), "Glow", v(0, 0, 45))
end

return {
	["Cosmic Stag"] = { Main = rgb(52, 44, 142), Accent = rgb(132, 84, 226), Detail = rgb(222, 212, 255), Glow = rgb(96, 226, 255), Custom = true, Build = buildStag },
	["Frostquake Mammoth"] = { Main = rgb(58, 88, 158), Accent = rgb(134, 176, 226), Detail = rgb(236, 246, 255), Glow = rgb(88, 224, 255), Custom = true, Build = buildMammoth },
	["Hellwing Dragon"] = { Main = rgb(172, 30, 34), Accent = rgb(250, 214, 164), Detail = rgb(58, 24, 36), Glow = rgb(255, 112, 20), Custom = true, Build = buildDragon },
	["Stormfeather Phoenix"] = { Main = rgb(36, 84, 196), Accent = rgb(120, 194, 255), Detail = rgb(24, 38, 98), Glow = rgb(255, 226, 50), Custom = true, Build = buildPhoenix },
} :: { [string]: any }
