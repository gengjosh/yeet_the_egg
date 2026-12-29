--!strict
-- HatchCracks: the cracks in the egg, and the shell that breaks apart along them.
-- Eight starting points lie evenly over the whole egg, like the corners of a box.
-- From each one three jagged arms, with a side branch each, grow toward its
-- neighbours. Stage 1 opens two of them, stage 2 four around the egg, stage 3 all
-- eight, and there the arms meet. The six areas between them are the six pieces of
-- the broken shell.
--
-- To look at one without playing the show:
--   require(HatchCracks).preview(biomeIndex, rarity, height, cframe, 1 | 2 | 3 | "Broken")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local prop = require(script.Parent:WaitForChild("HatchProp"))

local HatchCracks = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local UP = Vector3.yAxis
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon

-- THE SHELL'S REAL SURFACE, measured from the egg models (shell and raised pattern
-- together), because the eggs are neither ellipsoids nor alike. Radius holds the
-- distance from the egg's middle in 19 rows from tip to foot, 24 directions each:
-- A is 1.35 studs, every next letter (A to Z, a to z) 0.02 more. A new egg model
-- needs a new entry; without one the first is used.
local ROWS, COLUMNS = 18, 24
local SURFACES: { [string]: { Size: Vector3, Radius: string } } = {
	EggBackyard = {
		Size = Vector3.new(3.416, 4.371, 3.416),
		Radius = "qqqqqqqqqqqqqqqqqqqqqqqqppppppppppppppppppppppppkmnnnmkklklkkklklmmklklkffhihffffffffffffhhhffffbaaaaaaacdaaaaaaabcaaaabXWWWWWVWWWWWVWYXWWVWWWWYSTTTTVSTTTTTSTVTTTSTWTTTRRRSRSRRRSTURRRSRRRTUTRRQRTRRRQRRRTTQRRRTSQRTRRRRSTSSSRUSSSTRSSSUURSSSSSTUUUUUTWWUUUTVUUWVTUUUWUWXXXZXWXXXXXWaXXXXWXXXZXbbbbebbbbbbbbdbbbbbdbbbbgffgfffffiiffffgfffhfgfflljkjjjjjkjjjjjmljjjjkjjmmmnmpppmnmmmmmpommmmnmmpppppprqppppppppppppppppqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq",
	},
	EggNeonCity = {
		Size = Vector3.new(3.416, 4.371, 3.416),
		Radius = "qqqqqqqqqqqqqqqqqqqqqqqqppppppppppppppppppppppppkklklkkknomkkklklkkklklkffffffffijffffffffffffffdaaaaaaaaaaaaaaaaaaaaaddYWWWWWVWWWWWZZZWZZZWWWZZWTWWWTSTWWWTVTWTWTVTWWWTTRVUVURRVSVRUUUVUUURUSRUUUURRRUUURURTRRRRRTRURRRRSSSSSRSSSVVUSSSSSUSVSSSTUUUUUTUUUUUTUUUUUTUUUUUWXXXXXWXXXXXWXXXXXWXXXXXbbbbbbbbbbbbbbbbbbbbbbbbjjjjjjjjjjjjjjjjjjjjjjjjjjjkjjjjjkjjjjjkjjjjjkjjmmmnmmmmmnmmmmmnmmmmmnmmppppppppppppppppppppppppqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq",
	},
	EggLavaCanyon = {
		Size = Vector3.new(3.428, 4.371, 3.473),
		Radius = "qqqqqqqqqqqqqqqqqqqqqqqqpupoooooooppqrppppppppppkkqmkkqpkkmnqonlrrlllrllfhljhekeeeehliigmggggmgfagccbeYZZbZfZaabhefdhbbaWWYVVVaUYYXbVWWXdcaZXdXWVTZSSSRXUVSSYTTUUWUaaaUWURXXQQVQWTQRRRUSZSSTTZSVTWQQWVVPPWWWQRVVYSSSSSSURWRRRUWQQRRXRRVVZTSTTZTSZZZTVWYSSTTVTUUVbVVVYbZaXYdXWYYVWWWZcXYYeYYbdeYYbgbaaafZaadgdhhcdcccfdcbflifeejeeehkffgiggggghggjmpjiiioijjjpjkmqomkkqkknmqmmmrppomsmmnntqnnntnnpuopoorrrrooopppppppppppqqqqqqpqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq",
	},
	EggCyberTundra = {
		Size = Vector3.new(3.429, 4.435, 3.387),
		Radius = "rrrqqqqqqqqrrrrqqqqqqqqrklmmmlmmmmmmnmmmmllkllllijrrjjkrkjjljhggijhghjpiddeegdefdddehcabelgbcefgeaaXZaYZYabXaWXXYZXdZXZYYWYUVWVXUTTUUSWUVXUYVTWVQRSQUQRTPOORSPSQQSQUSRUSOQPQRNQQOMLPPNNNOOQQRQRQPROSOMRQNNLSPNLMONTQTPQRRXQVPMQPQQOVQQLNRRQPROQRRXRUUPRPSVSYTTOPYQPPRQRQVWVVUVTRUYWUVVSTWTRSUVURaccZYfYWYcZXdYabZaVWbdYWbdgdbhdffdaaieiddebcfdaYejhedhijjjiheehddfghfbbbkqkhimqlltlhhjoihinnhddgnrmlkllkklklmtvommmmkiikstsoonnmmmmmnooonnnnooooxxwwqqqqqqtwxxwwqqqqqqtw",
	},
	EggGlitchVoid = {
		Size = Vector3.new(3.831, 4.4, 3.429),
		Radius = "rqqqqpppqqqqrqqqqpppqqqqqqqqqpooonnnnnnnooopqqqqnnmmlkjjihggggghijjklmmnjjiihgfdcbbaaabbcdfghiijeeedcbaYYYYYYYYYYYabcdeeTTTUUZWWXXYdYYYXXWWVUUTTddcaYURPMJTUUUTJMPRUYacdedcZXTQSKHGFEFGHKRQTXZcdddcZVSPRTVVVVVVVTRPSVZcdHHIKMORUWZbbcbbZWUROMKIHedcfYWTQOMLKJKLMOQTWYacdhggjbZWTRPONMNOPRTWZbhggXXXXXYaceghijlhgecaYXXXXYYZabdfijklmmmlkjhfdbaZYllllkjjihhhggghhhijjklllooonnnmmmllkkkllmmmnnnooqqqpppoonnnnnnnnnoopppqqqqqqqqqpppppppppppqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq",
	},
}

type Surface = { Size: Vector3, Radius: string }

local function surfaceOf(biomeIndex: number): Surface
	local biome: any = GameConfig.Biomes[biomeIndex]
	return SURFACES[biome and biome.EggAsset or ""] or SURFACES.EggBackyard
end

-- The point of the shell in this direction from its middle.
local function onShell(surface: Surface, way: Vector3): Vector3
	local function read(row: number, column: number): number
		local code = string.byte(surface.Radius, row * COLUMNS + column % COLUMNS + 1)
		return 1.35 + 0.02 * (if code >= 97 then code - 71 else code - 65)
	end
	local down = math.acos(math.clamp(way.Y, -1, 1)) / math.pi * ROWS
	local round = math.atan2(way.Z, way.X) / (math.pi * 2) * COLUMNS % COLUMNS
	local row, column = math.min(math.floor(down), ROWS - 1), math.floor(round)
	local a, b = down - row, round - column
	local upper = read(row, column) * (1 - b) + read(row, column + 1) * b
	local lower = read(row + 1, column) * (1 - b) + read(row + 1, column + 1) * b
	return way * (upper * (1 - a) + lower * a)
end

-- Straight out of the shell there.
local function outward(surface: Surface, way: Vector3): Vector3
	local side = way:Cross(if math.abs(way.Y) > 0.9 then Vector3.xAxis else UP).Unit
	local other = way:Cross(side)
	local function at(step: Vector3): Vector3
		return onShell(surface, (way + step * 0.12).Unit)
	end
	local out = (at(side) - at(-side)):Cross(at(other) - at(-other)).Unit
	return if out:Dot(way) < 0 then -out else out
end

-- Along the great circle from one direction to another, stepping aside by `off`.
local function between(from: Vector3, to: Vector3, s: number, off: number): Vector3
	local angle = math.acos(math.clamp(from:Dot(to), -1, 1))
	local way = (from * math.sin((1 - s) * angle) + to * math.sin(s * angle)) / math.sin(angle)
	return (way + from:Cross(to).Unit * off).Unit
end

-- THE NET --------------------------------------------------------------------------
-- { slot around the egg, upper or lower half }. 1 and 2 are left and right of the
-- side that faces the camera, 1 to 4 alternate high and low all the way around.
local STARTS = { { 0, 1 }, { 1, -1 }, { 2, 1 }, { 3, -1 }, { 1, 1 }, { 0, -1 }, { 3, 1 }, { 2, -1 } }
local OPENS_IN = { 1, 1, 2, 2, 3, 3, 3, 3 } -- the stage in which each start opens
-- The six pieces, by their four corners.
local FACES = { { 1, 5, 3, 7 }, { 6, 2, 8, 4 }, { 1, 5, 2, 6 }, { 5, 3, 8, 2 }, { 3, 7, 4, 8 }, { 7, 1, 6, 4 } }
local STEPS = 4 -- straight stretches in a line from one start to the next
local APART = math.rad(50) -- the least angle between two starts, seen from the middle
-- How far an arm reaches at levels 0 to 3, by the stage its start opens in. At a
-- half it meets the arm from the other side.
local REACH = { { 0, 0.27, 0.38, 0.5 }, { 0, 0, 0.36, 0.5 }, { 0, 0, 0, 0.5 } }

local function spread(yaw: number, random: Random): { Vector3 }
	local function pick(loose: number): { Vector3 }
		local ways = {}
		for index, start in STARTS do
			local around = yaw + (start[1] - 0.5) * math.pi / 2 + random:NextNumber(-loose, loose)
			local high = start[2] * math.rad(35) + random:NextNumber(-loose, loose)
			ways[index] = Vector3.new(math.cos(around) * math.cos(high), math.sin(high), math.sin(around) * math.cos(high))
		end
		return ways
	end
	for _ = 1, 20 do
		local ways, good = pick(0.24), true
		for a = 1, #ways do
			for b = a + 1, #ways do
				good = good and math.acos(math.clamp(ways[a]:Dot(ways[b]), -1, 1)) >= APART
			end
		end
		if good then
			return ways
		end
	end
	return pick(0) -- exactly even
end

-- Cracks for `egg`, which must be the egg of this biome. toward: from the egg to
-- the camera, in the world. fine = false is the cheap version for other players.
--   cracks.grow(level, color, speed)  opens them up to this stage (0 to 3, also in
--                                     between), at `speed` stages a second
--   cracks.step(dt)                   every frame, after the egg has moved
--   cracks.Light                      how far the light leaks out, 0 to 1
--   cracks.point(start)               where a start is in the world, and which way is out
--   cracks.touches(position)          is something on the shell in the way of a crack?
--   cracks.shatter(...)               breaks the shell; see there
function HatchCracks.new(egg: BasePart, biomeIndex: number, parent: Instance, toward: Vector3, fine: boolean, seed: number?): any
	local surface = surfaceOf(biomeIndex)
	local random = Random.new(seed or math.random(1, 1e6))
	local natural = egg.Size / surface.Size -- how much larger this egg is than its model
	local large = (natural.X * natural.Y * natural.Z) ^ (1 / 3)
	local facing = egg.CFrame:VectorToObjectSpace(toward)
	local starts = spread(math.atan2(facing.Z, facing.X), random)

	local folder = Instance.new("Folder")
	folder.Name = "Cracks"
	folder.Parent = parent
	local cracks: any = { Light = 0, Level = 0 }
	local goal, speed, color = 0, 4, WHITE
	local pieces: { any } = {}
	local shown: { any } = {}
	local parts: { BasePart }, places: { CFrame } = {}, {}

	-- A straight stretch of crack, from a to b on the shell. It is drawn while the
	-- arm of `start` grows from `from` to `to`. The dark rim is wider but lower, so
	-- the bright core always lies on top. Both are sunk in: no gap, no floating.
	local function stretch(a: Vector3, b: Vector3, start: number, from: number, to: number, wide: number, edge: string, rim: boolean)
		local up = outward(surface, (a + b).Unit)
		for layer = if rim then 1 else 2, 2 do
			local core = layer == 2
			local part = prop(Vector3.one, if core then WHITE else BLACK, if core then NEON else PLASTIC)
			part.Name = if core then "Light" else "Rim"
			table.insert(pieces, {
				Part = part, Core = core, A = onShell(surface, a), B = onShell(surface, b), Up = up, Start = start, From = from, To = to, Edge = edge,
				Wide = if core then wide else wide * 1.5 + 0.06, Deep = if core then 0.26 else 0.22, High = if core then 0.05 else 0.03, Done = 0,
			})
		end
	end

	-- Every line between two neighbours, as directions from one to the other.
	local lines: { [string]: { Vector3 } } = {}
	local function draw(a: number, b: number)
		local key = a .. "-" .. b
		local line, flip = { starts[a] }, if random:NextNumber() < 0.5 then 1 else -1
		for index = 1, STEPS - 1 do
			local off = flip * (if index % 2 == 0 then -1 else 1) * random:NextNumber(0.1, 0.22)
			table.insert(line, between(starts[a], starts[b], (index + random:NextNumber(-0.22, 0.22)) / STEPS, off))
		end
		table.insert(line, starts[b])
		lines[key] = line
		local halves = if fine then 2 else 1 -- shorter stretches hug the curve better
		for index = 1, STEPS do
			local from, to = line[index], line[index + 1]
			for half = 1, halves do
				local s, e = (index - 1 + (half - 1) / halves) / STEPS, (index - 1 + half / halves) / STEPS
				local p, q = from:Lerp(to, (half - 1) / halves).Unit, from:Lerp(to, half / halves).Unit
				-- Each half of the line grows from its own end, and gets thinner on the way.
				if e <= 0.5 then
					stretch(p, q, a, s, e, 0.16 - 0.17 * s, key, fine)
				else
					stretch(q, p, b, 1 - e, 1 - s, 0.16 - 0.17 * (1 - e), key, fine)
				end
			end
		end
		if fine then
			-- A side branch on each arm, on the outside of its first bend.
			for _, side in { { 2, a, 1 }, { STEPS, b, STEPS + 1 } } do
				local bend, root = line[side[1]], line[side[3]]
				local middle = between(starts[a], starts[b], 0.5, 0)
				local away = (bend - root).Unit + (bend - middle:Lerp(root, 0.5)).Unit * 0.9
				local tip = (bend + away.Unit * random:NextNumber(0.2, 0.34)).Unit
				stretch(bend, tip, side[2], 0.25, 0.36, 0.075, key, false)
			end
		end
	end
	for _, face in FACES do
		for index = 1, 4 do
			local a, b = face[index], face[index % 4 + 1]
			if not lines[a .. "-" .. b] and not lines[b .. "-" .. a] then
				draw(a, b)
			end
		end
	end

	-- LIGHT leaks out of every open start in a soft beam.
	local shafts: { any } = {}
	for index, way in starts do
		local out = outward(surface, way)
		-- Bent sideways where it would point at the camera and hide the shell.
		local flat = facing.Unit
		local along = (out - flat * math.max(out:Dot(flat), 0) * 0.85).Unit
		local root, tip = Instance.new("Attachment"), Instance.new("Attachment")
		root.Parent, tip.Parent = egg, egg
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = root, tip
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 0.6, 0, 1
		beam.FaceCamera, beam.Enabled = true, false
		beam.Transparency = NumberSequence.new(0.45, 1)
		beam.Parent = egg
		shafts[index] = { Beam = beam, Root = root, Tip = tip, Spot = onShell(surface, way), Along = along * 5.5 * large, Out = out, Pop = 0 }
	end

	function cracks.grow(level: number, newColor: Color3, newSpeed: number?)
		if newColor ~= color then
			color = newColor
			for _, item in pieces do
				item.Part.Color = if item.Core then color:Lerp(WHITE, 0.35) else color:Lerp(BLACK, 0.72)
			end
			for _, shaft in shafts do
				shaft.Beam.Color = ColorSequence.new(color)
			end
		end
		goal, speed = math.clamp(level, 0, 3), newSpeed or 4
	end

	function cracks.point(start: number): (Vector3, Vector3)
		local shaft = shafts[(start - 1) % #shafts + 1]
		return egg.CFrame:PointToWorldSpace(shaft.Spot * (egg.Size / surface.Size)), egg.CFrame:VectorToWorldSpace(shaft.Out)
	end
	-- How many starts are open by now.
	function cracks.open(): number
		return if goal > 2 then 8 elseif goal > 1 then 4 elseif goal > 0 then 2 else 0
	end
	function cracks.touches(position: Vector3): boolean
		local way = (egg.CFrame:PointToObjectSpace(position) / (egg.Size / surface.Size)).Unit
		for _, item in shown do
			if item.Core and (way:Dot(item.A.Unit) > 0.99 or way:Dot(((item.A + item.B) / 2).Unit) > 0.99) then
				return true
			end
		end
		return false
	end

	local function reachOf(start: number): number
		local list = REACH[OPENS_IN[start]]
		local below = math.min(math.floor(cracks.Level), 2)
		return list[below + 1] + (list[below + 2] - list[below + 1]) * (cracks.Level - below)
	end
	local function spreadOut()
		for _, item in pieces do
			local share = math.clamp((reachOf(item.Start) - item.From) / (item.To - item.From), 0, 1)
			if share > 0 and share ~= item.Done then
				if item.Done == 0 then
					item.Part.Parent = folder
					table.insert(shown, item)
					table.insert(parts, item.Part)
				end
				item.Done = share
				local tip = item.A:Lerp(item.B, share)
				local long = math.max((tip - item.A).Magnitude, 0.02)
				local at = CFrame.lookAt((item.A + tip) / 2, tip, item.Up)
				item.Turn = at.Rotation
				item.At = at.Position + at.UpVector * (item.High - item.Deep / 2)
				item.Part.Size = Vector3.new(item.Wide, item.Deep, long + item.Wide * 0.5) * large
			end
		end
	end

	function cracks.step(dt: number)
		if cracks.Level ~= goal then
			cracks.Level = if goal > cracks.Level then math.min(cracks.Level + dt * speed, goal) else goal
			spreadOut()
		end
		-- The shell bulges and squashes; stay on it.
		local scale, frame = egg.Size / surface.Size, egg.CFrame
		for index, item in shown do
			places[index] = frame * (item.Turn + item.At * scale)
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
		end
		for index, shaft in shafts do
			local open = cracks.Level > OPENS_IN[index] - 1
			if open and not shaft.Beam.Enabled then
				shaft.Beam.Enabled, shaft.Pop = true, 1
			end
			if open then
				shaft.Pop *= math.exp(-dt * 5)
				local strength = cracks.Light + shaft.Pop * 0.35
				shaft.Beam.Width0, shaft.Beam.Width1 = 0.22 * strength * large, 2.2 * strength * large
				shaft.Root.Position = shaft.Spot * scale
				shaft.Tip.Position = shaft.Spot * scale + shaft.Along
			end
		end
	end

	function cracks.destroy()
		folder:Destroy()
		for _, item in pieces do
			item.Part:Destroy()
		end
	end

	-- THE SHELL BREAKS along those lines, into curved pieces that still have the
	-- glowing edge on them. Hide the egg yourself. colors: the shell's own shades and,
	-- last, its pattern. force: studs a second. gap: moves them apart at once, for a
	-- look at them standing still. Returns step(dt).
	function cracks.shatter(colors: { Color3 }, force: number, gap: number): (number) -> ()
		if cracks.Level < 3 then
			cracks.Level, goal = 3, 3
			spreadOut()
		end
		local scale, frame = egg.Size / surface.Size, egg.CFrame
		local thick = 0.16 * large
		local chunks: { any } = {}
		local taken: { [string]: boolean } = {}
		for index, face in FACES do
			local border: { Vector3 }, edges: { [string]: boolean } = {}, {}
			local sum = Vector3.zero
			for corner = 1, 4 do
				local a, b = face[corner], face[corner % 4 + 1]
				local key = if lines[a .. "-" .. b] then a .. "-" .. b else b .. "-" .. a
				local line = lines[key]
				for step = 1, STEPS do
					table.insert(border, if line[1] == starts[a] then line[step] else line[STEPS + 2 - step])
				end
				if not taken[key] then
					taken[key], edges[key] = true, true
				end
				sum += starts[a]
			end
			local way = sum.Unit
			local middle = onShell(surface, way) * scale
			local chunk: any = { Parts = {}, Offsets = {}, Frame = frame * CFrame.new(middle), Age = 0, Life = 1.5 + random:NextNumber() * 0.5 }
			local function keep(part: BasePart, offset: CFrame)
				part.CFrame = chunk.Frame * offset
				part.Parent = folder
				table.insert(chunk.Parts, part)
				table.insert(chunk.Offsets, offset)
			end
			local function at(direction: Vector3): Vector3
				return onShell(surface, direction) * scale - middle
			end
			-- Any triangle is two wedges back to back along its longest side.
			local function triangle(a: Vector3, b: Vector3, c: Vector3)
				local ab, ac, bc = b - a, c - a, c - b
				if ab.Magnitude > ac.Magnitude and ab.Magnitude > bc.Magnitude then
					a, c = c, a
				elseif ac.Magnitude > bc.Magnitude then
					a, b = b, a
				end
				ab, ac, bc = b - a, c - a, c - b
				local right = ac:Cross(ab)
				if right.Magnitude < 1e-4 then
					return
				end
				right = right.Unit
				local up, back = bc:Cross(right).Unit, bc.Unit
				local high = math.abs(ab:Dot(up))
				local out = if right:Dot(a + middle) < 0 then -right else right
				local sunk = out * thick / 2 -- its outside lies exactly on the shell
				local tone = if random:NextNumber() < 0.18 then colors[#colors] else colors[random:NextInteger(1, math.max(#colors - 1, 1))]
				local one = prop(Vector3.new(thick, high, math.abs(ab:Dot(back))), tone, PLASTIC, true)
				local two = prop(Vector3.new(thick, high, math.abs(ac:Dot(back))), tone, PLASTIC, true)
				keep(one, CFrame.fromMatrix((a + b) / 2 - sunk, right, up, back))
				keep(two, CFrame.fromMatrix((a + c) / 2 - sunk, -right, up, -back))
			end
			local count = #border
			if fine then
				-- A smaller square inside, so the piece is round and not a pyramid.
				local inner: { Vector3 } = {}
				for corner = 1, 4 do
					inner[corner] = at((way * 0.55 + starts[face[corner]] * 0.45).Unit)
				end
				for corner = 1, 4 do
					local first, near, far = (corner - 1) * STEPS, inner[corner], inner[corner % 4 + 1]
					local half = STEPS // 2
					for step = 1, STEPS do
						triangle(if step <= half then near else far, at(border[first + step]), at(border[(first + step) % count + 1]))
					end
					triangle(near, at(border[first + half + 1]), far)
					triangle(Vector3.zero, near, far)
				end
			else
				for step = 1, count do
					triangle(Vector3.zero, at(border[step]), at(border[step % count + 1]))
				end
			end
			for _, item in shown do
				if edges[item.Edge] then
					keep(item.Part, item.Turn + (item.At * scale - middle))
				end
			end
			local out = frame:VectorToWorldSpace(way)
			if out.Y < -0.75 then
				chunk.Speed, chunk.Spin = Vector3.zero, Vector3.zero -- the bottom stays lying there like a bowl
			else
				chunk.Speed = (out + UP * 0.5) * force * random:NextNumber(0.75, 1.15)
				chunk.Spin = random:NextUnitVector() * random:NextNumber(3, 7)
			end
			chunk.Frame += out * gap
			chunks[index] = chunk
		end
		table.clear(shown)
		table.clear(parts)

		local function show(dt: number)
			for index = #chunks, 1, -1 do
				local chunk = chunks[index]
				chunk.Age += dt
				if chunk.Age >= chunk.Life then
					for _, part in chunk.Parts do
						part:Destroy()
					end
					table.remove(chunks, index)
					continue
				end
				if chunk.Speed ~= Vector3.zero then
					chunk.Speed -= UP * 70 * dt
					local spot = chunk.Frame.Position + chunk.Speed * dt
					local floor = GameConfig.getGroundY(spot.X) + 0.9
					if spot.Y < floor and chunk.Speed.Y < 0 then
						spot = Vector3.new(spot.X, floor, spot.Z)
						chunk.Speed *= Vector3.new(0.6, -0.35, 0.6)
						chunk.Spin *= 0.5
					end
					local spin = chunk.Spin * dt
					chunk.Frame = CFrame.new(spot) * CFrame.Angles(spin.X, spin.Y, spin.Z) * chunk.Frame.Rotation
				end
				local spots = table.create(#chunk.Parts)
				for place, offset in chunk.Offsets do
					spots[place] = chunk.Frame * offset
				end
				workspace:BulkMoveTo(chunk.Parts, spots, Enum.BulkMoveMode.FireCFrameChanged)
				local left = (chunk.Life - chunk.Age) / 0.3
				if left < 1 then
					for _, part in chunk.Parts do
						part.Transparency = 1 - left
					end
				end
			end
		end
		show(0)
		return show
	end
	return cracks
end

-- An egg to look at, standing still: no camera, no timing, no sound. cframe is the
-- egg's middle; it looks along its -Z, which is the side the show's camera sees.
-- stage: 1, 2, 3 or "Broken". Destroy the model it returns when you are done.
function HatchCracks.preview(biomeIndex: number, rarity: string, height: number, cframe: CFrame, stage: number | string): Model
	local PetFactory = require(Modules:WaitForChild("PetFactory")) :: any
	local HatchLook = require(script.Parent:WaitForChild("HatchLook")) :: any
	local model = Instance.new("Model")
	model.Name = "EggPreview"
	model.Parent = workspace
	local egg: BasePart = PetFactory.createEgg(GameConfig.Biomes[biomeIndex].Egg, biomeIndex)
	local bigger = height / egg.Size.Y
	egg.Size *= bigger
	for _, item in egg:GetDescendants() do
		if item:IsA("BasePart") then
			item.Size *= bigger
		elseif item:IsA("Weld") then
			item.C0 = item.C0.Rotation + item.C0.Position * bigger
		end
	end
	egg.CFrame = cframe
	egg.Parent = model
	local look = HatchLook.new(egg, model, 0)
	look.set(rarity)
	look.step(1)
	local cracks = HatchCracks.new(egg, biomeIndex, model, cframe.LookVector, true, 7)
	cracks.Light = 0.25
	cracks.grow(if type(stage) == "number" then stage else 3, GameConfig.Tiers[rarity].Color)
	cracks.step(5)
	if type(stage) == "number" then
		look.shed(cracks.touches)
		look.step(5)
	else
		look.destroy()
		cracks.shatter(HatchCracks.colors(egg), 0, height * 0.12)
		egg:Destroy()
	end
	return model
end

-- The shades of this egg's shell, and last the colour of its pattern.
function HatchCracks.colors(egg: BasePart): { Color3 }
	local layer = egg:FindFirstChild("Glow") :: BasePart?
	local shell = egg.Color
	return { shell, shell:Lerp(BLACK, 0.12), shell:Lerp(WHITE, 0.15), if layer then layer.Color else shell:Lerp(BLACK, 0.3) }
end

return HatchCracks
