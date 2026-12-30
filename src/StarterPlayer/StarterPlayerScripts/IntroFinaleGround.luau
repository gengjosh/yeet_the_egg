--!strict
-- IntroFinaleGround: the land behind the end of the lane, and all that happens to it: the egg's
-- crash, the cracks, the swelling, the eruption, the crater and its smoke. Only on this device;
-- the map itself is not touched. Everything is placed by the time alone, in studs from the
-- middle of the crater. Angles: 0 is toward the lane, a quarter turn is to the right (+Z).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("IntroConfig"))
local Kit = require(script.Parent:WaitForChild("IntroFinaleKit"))

local Ground = {}

local rgb, v = Color3.fromRGB, Vector3.new
local AWAY, UPRIGHT, ramp, out, backOut = Kit.AWAY, Kit.UPRIGHT, Kit.ramp, Kit.out, Kit.backOut
local TAU = math.pi * 2
local Events, CENTER, RADIUS = Config.Events, Config.Crater.At, Config.Crater.Radius

local MARBLE = { rgb(238, 226, 214), rgb(206, 194, 212) } -- as the Sky Temple's floor
local GOLD = { rgb(255, 184, 40), rgb(255, 224, 112) }
local ROCK = { rgb(74, 56, 72), rgb(58, 44, 60), rgb(96, 74, 88) }
local HILL = { rgb(222, 210, 224), rgb(244, 234, 230), rgb(190, 178, 212) }
local CLOUD = { rgb(186, 216, 255), rgb(250, 252, 255) }
local BURNT = rgb(112, 92, 112) -- the slope around the crater
local LAVA, HOT, CRUST = rgb(255, 98, 18), rgb(255, 196, 60), rgb(66, 42, 46)
local SMOKE, DUST = rgb(104, 92, 116), rgb(232, 222, 222)

local TILE = 37.5
local SWELL, RIM, SLOPE = 34, 15, 150 -- how high the land swells; the crater's edge, and where its slope ends
local LAKE = 12.5 -- how high the molten rock stands
local GRAVITY = 115
local CLEAR_TIME = 0.4 -- the common roar blows the smoke away in this time

type Tile = { Top: BasePart, Low: BasePart?, X: number, Z: number, R: number, Way: Vector3, Seed: Vector3, Blown: boolean, Near: number, Color: Color3, Last: number }
type Crack = { Part: BasePart, R0: number, A0: number, R1: number, A1: number, Wide: number, Drawn: number, Stream: boolean }
type Rock = { Part: BasePart, Way: Vector3, Up: number, Spin: Vector3, Small: boolean }
type Rim = { Part: BasePart, At: CFrame, Way: Vector3, Smashed: boolean, Color: Color3, Star: number, Tint: number }
type Puff = { Part: BasePart, Angle: number, R: number, Y: number, Size: number, Phase: number, Clear: number, Tint: number, Dust: number }
export type Land = {
	Folder: Folder, Tiles: { Tile }, Phase: number, Discs: { { Part: BasePart, R: number, Drop: number } }, Cracks: { Crack }, Rocks: { Rock }, Rims: { Rim },
	Ember: BasePart, Lake: BasePart, Crust: { { Part: BasePart, X: number, Z: number, Seed: number } }, Column: { BasePart }, Puffs: { Puff },
	Hook: BasePart, Ring: Kit.Ring, Fan: Kit.Fan, Fire: ParticleEmitter, Sparks: ParticleEmitter, Dust: ParticleEmitter, Detail: number,
	Colors: { Color3 }, RimPhase: number, RocksGone: boolean, ColumnGone: boolean, Turn: number, Burnt: boolean,
}

local function around(angle: number, reach: number, high: number): Vector3
	return v(-math.cos(angle) * reach, high, math.sin(angle) * reach)
end

-- How high the land is at this distance from the middle.
local function heightAt(r: number, time: number, calm: boolean): number
	local swelling = ramp(time, Events.Rumble + 0.1, Events.Erupt + 0.1) ^ 1.3
	local dome = 0
	if time < Events.Erupt + 0.3 then
		local throb = if calm then 0 else math.sin(time * 21) * 0.05 * swelling
		dome = SWELL * (swelling + throb) * math.exp(-(r / 75) ^ 2) * math.max(1 - r / 175, 0)
	end
	local after = ramp(time, Events.Erupt, Events.Erupt + 0.25)
	return dome * (1 - after) + RIM * (1 - ramp(r, RADIUS, SLOPE)) * after
end

-- BUILD ----------------------------------------------------------------------------------
-- colors: the light of each creature, in their order.
function Ground.new(folder: Folder, detail: number, colors: { Color3 }): Land
	local few = detail < 0.7
	local rng = Random.new(23)
	local origin = CFrame.new(CENTER)
	local function still(size: Vector3, at: CFrame, color: Color3, studs: string?): BasePart
		local part = Kit.block(folder, size, color, false, nil, studs or "Stud4")
		part.CFrame = origin * at
		return part
	end

	-- THE LAND that stays as it is: a strip under the end of the lane, wide tiles, hills around it
	still(v(60, 4, 150), CFrame.new(-168, -2.25, 0), MARBLE[1])
	still(v(330, 6, 330), CFrame.new(0, -19, 0), ROCK[2], "Stud16")
	for column = 0, 7 do
		for row = 0, 11 do
			local x, z = -150 + (column + 0.5) * 75, -450 + (row + 0.5) * 75
			if x > 150 or math.abs(z) > 150 then
				still(v(75, 16, 75), CFrame.new(x, -8, z), MARBLE[(column + row) % 2 + 1])
			end
		end
	end
	for index = 1, 26 do
		local angle = math.rad(52 + 256 * (index - 1) / 25)
		local reach, high = 385 + index % 3 * 22, 24 + index * 37 % 5 * 9
		local turn = CFrame.lookAt(around(angle, reach, 0), Vector3.zero)
		still(v(92, high, 70), turn * CFrame.new(0, high / 2, 0), HILL[index % 3 + 1], "Stud16")
		if index % 2 == 0 then
			still(v(70, high * 0.55, 52), turn * CFrame.new(6, high * 1.25, 4), HILL[(index + 1) % 3 + 1], "Stud16")
			still(v(74, 5, 56), turn * CFrame.new(6, high * 1.5, 4), GOLD[1], "Stud8")
		end
	end
	for index = 1, 14 do
		local angle = math.rad(58 + 244 * (index - 1) / 13)
		local high = 46 + index * 53 % 4 * 14
		still(v(190, high, 80), CFrame.lookAt(around(angle, 540, high / 2 - 8), Vector3.zero), CLOUD[index % 2 + 1], "Stud16")
	end

	-- THE TILES that swell and break
	local tiles: { Tile } = {}
	local last = Config.Creatures[#Config.Creatures].At - CENTER
	for column = 0, 7 do
		for row = 0, 7 do
			local x, z = -150 + (column + 0.5) * TILE, -150 + (row + 0.5) * TILE
			local r = math.sqrt(x * x + z * z)
			local gold = (column * 3 + row * 5) % 11 == 0
			local index = (column + row) % 2 + 1
			local near = (v(x, 0, z) - v(last.X, 0, last.Z)).Magnitude
			local low = nil
			if r < 172 then
				low = Kit.block(folder, v(TILE - 1, 12, TILE - 1), ROCK[(column + row * 2) % 3 + 1], false, nil, "Stud8")
			end
			local color = if gold then GOLD[index] else MARBLE[index]
			table.insert(tiles, {
				Color = color, Last = -1, Top = Kit.block(folder, v(TILE, 4, TILE), color, false, nil, "Stud4"), Low = low,
				X = x, Z = z, R = r, Way = v(x, 0, z).Unit, Blown = r < 72, Near = near,
				Seed = v(rng:NextNumber(-1, 1), rng:NextNumber(0.75, 1.2), rng:NextNumber(-1, 1)),
			})
		end
	end
	local discs = {}
	for _, r in { 142, 116, 92 } do
		table.insert(discs, { Part = Kit.block(folder, v(16, r * 2, r * 2), ROCK[2], false, "Disc", "Stud16"), R = r, Drop = 4 })
	end

	-- GLOWING CRACKS, and afterwards streams of lava down the slope
	local cracks: { Crack } = {}
	local function line(angle: number, stops: { number }, wide: number, stream: boolean)
		local before = angle
		for index = 1, #stops - 1 do
			local now = angle + rng:NextNumber(-0.16, 0.16) * (if stream then 0.7 else 1)
			local share = (index - 1) / (#stops - 1)
			table.insert(cracks, {
				Part = Kit.block(folder, Vector3.one, if stream then LAVA elseif index % 2 == 0 then LAVA else rgb(255, 140, 34), true),
				R0 = stops[index], A0 = before, R1 = stops[index + 1], A1 = now, Wide = wide * (1 - share * 0.55), Drawn = 0, Stream = stream,
			})
			before = now
		end
	end
	local rays = if few then 7 else 10
	for index = 1, rays do
		line((index + 0.35) / rays * TAU + rng:NextNumber(-0.12, 0.12), { 9, 42, 74, 108, rng:NextNumber(132, 158) }, 4.6, false)
	end
	line(math.rad(9), { 58, 84, 112, 146 }, 19, true)
	line(math.rad(48), { 58, 82, 112 }, 12, true)
	line(math.rad(-112), { 58, 84, 118 }, 14, true)

	-- ROCKS that fly, the ragged edge of the crater
	local rocks: { Rock } = {}
	for index = 1, if few then 9 else 18 do
		local size = rng:NextNumber(5, 14)
		local hot = index % 3 == 0
		table.insert(rocks, {
			Part = Kit.block(folder, v(size, size * rng:NextNumber(0.7, 1.1), size * 0.9), if hot then LAVA else ROCK[index % 3 + 1], hot, if index % 4 == 1 then "Wedge" else nil, "Stud4"),
			Way = around(math.rad(rng:NextNumber(48, 312)), rng:NextNumber(22, 80), 0), Up = rng:NextNumber(120, 235),
			Spin = v(rng:NextNumber(-6, 6), rng:NextNumber(-6, 6), rng:NextNumber(-6, 6)), Small = false,
		})
	end
	for index = 1, 10 do -- the small crater of the egg
		local size = rng:NextNumber(7, 11)
		table.insert(rocks, {
			Part = Kit.block(folder, v(size * 1.5, size, size), if index % 3 == 0 then ROCK[1] else MARBLE[index % 2 + 1], false, nil, "Stud"),
			Way = around(index / 10 * TAU, 19, 0), Up = rng:NextNumber(150, 220), Spin = v(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6)), Small = true,
		})
	end
	local rims: { Rim } = {}
	local many = if few then 15 else 23
	for index = 1, many do
		local degrees = 24 + 312 * (index - 1) / (many - 1)
		local angle = math.rad(degrees + rng:NextNumber(-4, 4))
		local front = degrees < 80 or degrees > 280
		local size = v(rng:NextNumber(17, 28), rng:NextNumber(26, 38), rng:NextNumber(13, 19))
		local top = RIM + (if front then rng:NextNumber(0, 5) else rng:NextNumber(6, 19))
		local at = around(angle, rng:NextNumber(68, 77), 0)
		-- Whose light falls on it: the nearest creature's.
		local star, best = 1, math.huge
		for which, spot in Config.Creatures do
			local gap = ((spot.At - CENTER) * v(1, 0, 1) - at).Magnitude
			if gap < best then
				star, best = which, gap
			end
		end
		local color = if index % 4 == 0 then HILL[3] else ROCK[index % 3 + 1]
		table.insert(rims, {
			Part = Kit.block(folder, size, color, false, if index % 3 == 0 then "Wedge" else nil, "Stud8"), Color = color, Star = star, Tint = 0,
			At = CFrame.lookAt(at, at * 2) * CFrame.Angles(math.rad(-rng:NextNumber(8, 24)), rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.22, 0.22)) + v(0, top - size.Y / 2, 0),
			Way = at.Unit, Smashed = star == 1 and best < 38,
		})
	end

	-- MOLTEN ROCK
	local ember = Kit.block(folder, v(1.6, 30, 30), rgb(255, 206, 90), true, "Disc")
	local lake = Kit.block(folder, v(3, RADIUS * 2 + 12, RADIUS * 2 + 12), LAVA, true, "Disc")
	local crust = {}
	for index = 1, 12 do
		local angle, reach = index * 2.4, 14 + index * 3.7
		local size = rng:NextNumber(9, 20)
		table.insert(crust, {
			Part = Kit.block(folder, v(size, 2.4, size * 0.7), if index % 3 == 0 then HOT else CRUST, index % 3 == 0, nil, "Stud4"),
			X = -math.cos(angle) * reach, Z = math.sin(angle) * reach, Seed = index,
		})
	end
	local column: { BasePart } = {}
	for index = 1, 10 do
		local part = Kit.block(folder, Vector3.one, if index % 2 == 1 then LAVA else HOT, true)
		part.Transparency = if index % 2 == 1 then 0.25 else 0
		table.insert(column, part)
	end

	-- SMOKE: round puffs, first as the dust of the crash. They stay beside and behind.
	local puffs: { Puff } = {}
	local clouds = if few then 14 else 26
	for index = 1, clouds do
		table.insert(puffs, {
			Part = Kit.block(folder, Vector3.one, DUST, false, "Ball", "Stud8"),
			Angle = math.rad(114 + 136 * (index - 1) / (clouds - 1)), R = rng:NextNumber(178, 235), Y = rng:NextNumber(10, 80), Size = rng:NextNumber(38, 64),
			Phase = 0, Clear = 0, Tint = -1, Dust = rng:NextNumber(5, 10),
		})
	end

	-- LIGHT AND PARTICLES
	local hook = Kit.hook(folder, "Crater")
	local function emitter(texture: string, a: Color3, b: Color3, size: number, life: NumberRange, speed: NumberRange, spread: number): ParticleEmitter
		local made = Instance.new("ParticleEmitter")
		made.Texture, made.LightInfluence, made.LightEmission = texture, 0, 0.35
		made.Color = ColorSequence.new(a, b)
		made.Size = NumberSequence.new(size, size * 0.2)
		made.Lifetime, made.Speed, made.SpreadAngle = life, speed, Vector2.new(spread, spread)
		made.Rotation, made.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-90, 90)
		made.Drag, made.Rate, made.Enabled = 1.5, 0, false
		made.Parent = hook
		return made
	end
	local sparks = emitter(Kit.TEXTURES.Spark, rgb(255, 250, 210), rgb(255, 170, 50), 9, NumberRange.new(0.6, 1.3), NumberRange.new(110, 300), 50)
	local dust = emitter(Kit.TEXTURES.Smoke, DUST, rgb(206, 194, 212), 13, NumberRange.new(0.3, 0.6), NumberRange.new(40, 130), 75)
	dust.LightEmission, dust.Drag = 0, 4
	dust.Transparency = NumberSequence.new(0.35, 1)
	local top = Kit.hook(folder, "Column")
	table.insert(column, top)
	local fire = emitter(Kit.TEXTURES.Fire, rgb(255, 214, 90), rgb(255, 80, 20), 20, NumberRange.new(0.4, 0.8), NumberRange.new(20, 46), 20)
	fire.Rate, fire.Parent = 18 * detail, top

	return {
		Folder = folder, Tiles = tiles, Phase = -1, Discs = discs, Cracks = cracks, Rocks = rocks, Rims = rims,
		Ember = ember, Lake = lake, Crust = crust, Column = column, Puffs = puffs,
		Hook = hook, Ring = Kit.newRing(hook, rgb(255, 226, 170)), Fan = Kit.newFan(folder, rgb(255, 210, 110), if few then 8 else 12, 10, 330, 44, 170, 0.25),
		Fire = fire, Sparks = sparks, Dust = dust, Detail = detail, Colors = colors, RimPhase = -1, RocksGone = true, ColumnGone = true, Turn = 0, Burnt = false,
	}
end

function Ground.burst(land: Land, name: string)
	land.Hook.CFrame = CFrame.new(CENTER + v(0, 4, 0))
	if name == "Impact" then
		land.Dust:Emit(math.floor(26 * land.Detail))
	elseif name == "Erupt" then
		land.Sparks:Emit(math.floor(60 * land.Detail))
	end
end

-- EVERY FRAME ------------------------------------------------------------------------------
-- eye and face: nothing that flies may come between them; face is nil when nobody has risen.
-- riding: how high the feet of a creature are that the column carries, if there is one.
function Ground.step(land: Land, time: number, calm: boolean, eye: Vector3, face: Vector3?, riding: number?, move: Kit.Move)
	local origin = CFrame.new(CENTER)
	local since = time - Events.Erupt
	local rises = {}
	for index, spot in Config.Creatures do
		rises[index] = spot.Rise
	end
	local lastRise = rises[#rises]

	-- 0 when it is in the way, 1 when it is not.
	local sight = if face then face - eye else Vector3.zero
	local long = math.max(sight:Dot(sight), 1)
	local function open(at: Vector3, big: number): number
		if not face then
			return 1
		end
		local from = at - eye
		local s = from:Dot(sight) / long
		if s <= 0 or s >= 1 then
			return 1
		end
		local gap = (from - sight * s).Magnitude - big - 20 * s
		return math.clamp(gap / 8, 0, 1)
	end

	-- THE TILES move only while the land swells, bursts, and lets the last creature out.
	local swelling = time > Events.Rumble and since < 0.4
	local opening = time > lastRise and time < lastRise + 0.8
	local phase = if time <= Events.Rumble then 0 elseif since < 0 then 1 elseif since < 0.4 then 2 elseif time <= lastRise then 3 else 4
	local flying = since >= 0 and since < 1.5 -- gone from 0.8 on: the next shot begins without them
	local fresh = phase ~= land.Phase
	local redo = swelling or opening or fresh
	local few = land.Detail < 0.7
	land.Turn = 1 - land.Turn
	if (since >= 0) ~= land.Burnt then
		land.Burnt = not land.Burnt
		for _, tile in land.Tiles do
			if tile.R < 118 and not tile.Blown then
				tile.Top.Color = if land.Burnt then tile.Color:Lerp(BURNT, if tile.R < 100 then 0.95 else 0.6) else tile.Color
			end
		end
	end
	land.Phase = phase
	for index, tile in land.Tiles do
		if tile.Blown and since > 0 then
			if flying or fresh then
				-- Off they go, turning over; what was below comes loose and flies its own way.
				if few and fresh and tile.Low then
					move(tile.Low, AWAY)
				end
				local a = since
				local gone = since >= 0.8
				for layer = 1, if tile.Low and not few then 2 else 1 do
					local part = if layer == 1 then tile.Top else tile.Low :: BasePart
					local force = tile.Seed.Y * (if layer == 1 then 1 else 0.72)
					local at = v(tile.X, heightAt(tile.R, Events.Erupt, calm) - (if layer == 1 then 2 else 10), tile.Z)
						+ tile.Way * ((if layer == 1 then 50 else 78) * force * a) + v(0, 165 * force * a - GRAVITY / 2 * a * a, 0)
					if tile.Way.X < 0 then
						at -= v(at.X - tile.X, 0, 0) * 0.8 -- not into the camera
					end
					local spin = a * (if layer == 1 then 3.4 else -4.6)
					move(part, if gone or at.Y < -24 then AWAY else origin * CFrame.new(at) * CFrame.Angles(tile.Seed.X * spin, 0, tile.Seed.Z * spin))
				end
			end
		elseif redo then
			local h = heightAt(tile.R, time, calm)
			local pushed = tile.Near < 60 and time > lastRise
			if not fresh and not (opening and pushed) and (math.abs(h - tile.Last) < 0.12 or (few and index % 2 == land.Turn)) then
				continue -- as good as still
			end
			tile.Last = h
			local slope = (heightAt(tile.R + 3, time, calm) - heightAt(math.max(tile.R - 3, 0), time, calm)) / 6
			local face2 = CFrame.lookAt(Vector3.zero, tile.Way)
			local loose = math.min(h / 12, 1) * 0.075
			local place = origin * CFrame.new(tile.X, h, tile.Z) * (face2 * CFrame.Angles(math.atan(slope), 0, 0) * face2:Inverse()) * CFrame.Angles(tile.Seed.X * loose, 0, tile.Seed.Z * loose)
			if pushed then
				-- Pushed aside by the biggest one.
				local s = out(time - lastRise, 0.6)
				local spot = (Config.Creatures[#rises].At - CENTER) * v(1, 0, 1)
				local way = (v(tile.X, 0, tile.Z) - spot).Unit
				local turn = CFrame.lookAt(Vector3.zero, way)
				place = CFrame.new(way * 30 * s + v(0, 3 * s, 0)) * place * (turn * CFrame.Angles(math.rad(-26) * s, 0, 0) * turn:Inverse())
			end
			move(tile.Top, place * CFrame.new(0, -2, 0))
			if tile.Low then
				move(tile.Low, place * CFrame.new(0, -10, 0))
			end
		end
	end
	if swelling or fresh then
		for _, disc in land.Discs do
			move(disc.Part, origin * CFrame.new(0, heightAt(disc.R, time, calm) - disc.Drop - 8, 0) * UPRIGHT)
		end
	end

	-- CRACKS race outward; the ones in the middle go with the ground.
	for _, crack in land.Cracks do
		local front = if crack.Stream then 58 + 95 * math.max(since - 0.3, 0) else 9 + 185 * out(time - Events.Rumble, 1.05)
		local s = math.clamp((front - crack.R0) / (crack.R1 - crack.R0), 0, 1)
		if time < Events.Rumble or (since > 0 and crack.R1 < 80 and not crack.Stream) then
			s = 0
		end
		if (s > 0 and swelling) or s ~= crack.Drawn or (redo and s > 0) then
			crack.Drawn = s
			if s <= 0 then
				move(crack.Part, AWAY)
			else
				local r, a = crack.R0 + (crack.R1 - crack.R0) * s, crack.A0 + (crack.A1 - crack.A0) * s
				local lift = if crack.Stream then 0.2 else 0.9
				local from, to = around(crack.A0, crack.R0, heightAt(crack.R0, time, calm) + lift), around(a, r, heightAt(r, time, calm) + lift)
				local size = v(crack.Wide, 5, (to - from).Magnitude + crack.Wide * 0.5)
				if (crack.Part.Size - size).Magnitude > 0.2 then
					crack.Part.Size = size
				end
				move(crack.Part, origin * CFrame.lookAt((from + to) / 2, to))
			end
		end
	end

	-- THE EGG'S small crater: stones around a hole that glows. They fly with the rest.
	local hit = time - Events.Impact
	local small = hit >= 0 and since < 0
	if small then
		move(land.Ember, origin * CFrame.new(0, heightAt(0, time, calm) + 0.2, 0) * UPRIGHT)
	end
	if hit >= 0 and since < 4.5 then
		land.RocksGone = false
		for _, rock in land.Rocks do
			if since < 0 then
				if rock.Small then
					local pop = backOut(hit / 0.16)
					local at = rock.Way * pop + v(0, heightAt(19, time, calm) + 1.5, 0)
					move(rock.Part, origin * CFrame.lookAt(at, at + rock.Way) * CFrame.Angles(0.7, 0, 0))
				end
			else
				local a = since
				local at = rock.Way * (if rock.Small then 1 + 2.2 * a else 0.3 + a) + v(0, 12 + rock.Up * a - GRAVITY / 2 * a * a, 0)
				if at.Y < -12 then
					move(rock.Part, AWAY)
				else
					local clear = 1 - open(CENTER + at, 8)
					if math.abs(rock.Part.Transparency - clear) > 0.04 then
						rock.Part.Transparency = clear
					end
					move(rock.Part, origin * CFrame.new(at) * CFrame.Angles(rock.Spin.X * a, rock.Spin.Y * a, rock.Spin.Z * a))
				end
			end
		end
	elseif not land.RocksGone then
		land.RocksGone = true
		for _, rock in land.Rocks do
			move(rock.Part, AWAY)
		end
	end
	if not small and land.Ember.Position.Y > -300 then
		move(land.Ember, AWAY)
	end

	-- THE CRATER: its edge comes up as the ground bursts; the first creature smashes a piece of it.
	local smash = time - rises[1] - 0.5
	local edge = if since < 0 then 0 elseif since < 0.5 then 1 elseif smash < 0 then 2 elseif smash < 2.6 then 3 else 4
	if edge == 1 or edge == 3 or edge ~= land.RimPhase then
		for _, rim in land.Rims do
			if edge == 0 or (rim.Smashed and edge == 4) then
				move(rim.Part, AWAY)
			elseif rim.Smashed and edge == 3 then
				local a = smash
				local side = if rim.At.Z < Config.Creatures[1].At.Z then -1 else 1
				local at = v(-34 * a, 46 * a - GRAVITY / 2 * a * a, 78 * side * a)
				move(rim.Part, if at.Y < -60 then AWAY else origin * (rim.At + at) * CFrame.Angles(-2.6 * a, 0, a))
			elseif edge ~= 3 or edge ~= land.RimPhase then
				move(rim.Part, origin * (rim.At - v(0, 34 * (1 - backOut(since / 0.35)), 0)))
			end
		end
	end
	land.RimPhase = edge
	-- Each creature's own colour falls on the stones beside it.
	for _, rim in land.Rims do
		local tint = 0.45 * ramp(time, rises[rim.Star] + 0.2, rises[rim.Star] + 0.6)
		if math.abs(tint - rim.Tint) > 0.05 or (tint ~= rim.Tint and (tint == 0 or tint == 0.45)) then
			rim.Tint = tint
			rim.Part.Color = rim.Color:Lerp(land.Colors[rim.Star], tint)
		end
	end

	-- MOLTEN ROCK in the crater
	if since >= 0 or land.Lake.Position.Y > -300 then
		local level = LAKE - 24 * (1 - out(since, 0.4)) + (if calm then 0 else math.sin(time * 2.2) * 0.4)
		move(land.Lake, if since < 0 then AWAY else origin * CFrame.new(0, level - 1.5, 0) * UPRIGHT)
		for _, item in if few and not fresh and since > 0.5 then {} else land.Crust do
			local bob = if few then 0 else math.sin(time * 1.7 + item.Seed * 2) * 0.7
			move(item.Part, if since < 0 then AWAY else origin * CFrame.new(item.X, level + bob - 0.4, item.Z) * CFrame.Angles(bob * 0.06, item.Seed + time * 0.1, 0))
		end
	end

	-- THE COLUMN OF FIRE: shoots up, carries the second creature, stands for the third to wind
	-- around it, and is gone before the last.
	local tall = 205 * out(since, 0.4) - 85 * ramp(since, 0.45, 0.85)
	if riding then
		tall = math.clamp(riding, 4, 150)
	end
	tall *= 1 - ramp(time, lastRise - 0.3, lastRise - 0.02)
	if since > 0 and tall > 2 then
		land.ColumnGone = false
		local count = 5
		local step = tall / count
		for index = 1, count do
			local wobble = if calm then 1 else 1 + 0.13 * math.sin(time * 17 + index * 1.9)
			local wide = (32 - index * 3.2) * wobble * math.min(since / 0.12, 1)
			local place = origin * CFrame.new(0, LAKE + (index - 0.5) * step, 0) * CFrame.Angles(0, time * 2.4 + index * 0.6, 0)
			local outer, inner = land.Column[index * 2 - 1], land.Column[index * 2]
			outer.Size, inner.Size = v(wide, step + 2, wide), v(wide * 0.62, step + 4, wide * 0.62)
			move(outer, place)
			move(inner, place)
		end
		move(land.Column[11], origin * CFrame.new(0, LAKE + tall, 0))
		land.Fire.Enabled = not riding -- under a creature it would lick at its face
	elseif not land.ColumnGone then
		land.ColumnGone = true
		land.Fire.Enabled = false
		for _, part in land.Column do
			move(part, AWAY)
		end
	end

	-- DUST AND SMOKE
	local blown = time - Events.Wide
	for index, puff in land.Puffs do
		local now = if hit >= 0 and hit < 0.7 then 1 elseif since >= 0.02 and blown < CLEAR_TIME then 2 else 0
		if now ~= puff.Phase then
			puff.Phase, puff.Tint = now, -1
			puff.Part.Size = Vector3.one * (if now == 1 then puff.Dust else puff.Size)
			puff.Part.Color = DUST
			if now == 0 then
				move(puff.Part, AWAY)
			end
		end
		if now == 0 then
			continue
		end
		local at: Vector3
		local clear: number
		if now == 1 then
			-- Low and round, away from where the egg hit.
			at = around(index / #land.Puffs * TAU, 13 + 72 * (1 - math.exp(-5 * hit)), 3 + 13 * hit)
			clear = 0.15 + 0.85 * ramp(hit, 0.2, 0.68)
		else
			local up = out(since - 0.02, 0.9)
			local gust = if blown > 0 then out(blown, CLEAR_TIME) else 0
			at = around(puff.Angle + 0.035 * math.sin(time * 0.8 + index), puff.R * (0.35 + 0.65 * up) + 260 * gust, puff.Y * up + 5 * since + 20 * gust)
			clear = math.max(0.12, gust)
			-- Lit by whoever is rising beside it.
			local star, tint = 1, 0
			for which, rise in rises do
				if time >= rise then
					star, tint = which, 0.62 * ramp(time, rise, rise + 0.35)
				end
			end
			local key = star + tint
			if math.abs(key - puff.Tint) > 0.06 then
				puff.Tint = key
				local gap = ((Config.Creatures[star].At - CENTER) * v(1, 0, 1) - at * v(1, 0, 1)).Magnitude
				puff.Part.Color = SMOKE:Lerp(land.Colors[star], tint * math.clamp(1.35 - gap / 260, 0.4, 1))
			end
		end
		clear = 1 - (1 - clear) * open(CENTER + at, puff.Part.Size.X / 2)
		if math.abs(clear - puff.Clear) > 0.04 or (clear >= 1 and puff.Clear < 1) then
			puff.Clear = clear
			puff.Part.Transparency = clear
		end
		move(puff.Part, origin * CFrame.new(at))
	end

	-- LIGHT into the sky, and the waves over the ground
	local shines = if since >= 0 and since < 0.95 then math.min(since * 9, 1) * (1 - since / 0.95) * (if calm then 0.5 else 1) else 0
	Kit.drawFan(land.Fan, origin * CFrame.new(10, 40, 0) * CFrame.Angles(0, -math.pi / 2, 0), since * 0.4, shines, move)
	local ring, wide = -1, 12
	if hit >= 0 and hit < 0.45 then
		ring, wide = hit / 0.45, 6
	elseif since >= 0 and since < 0.7 then
		ring, wide = since / 0.7, 20
	elseif blown >= 0 and blown < 0.6 then
		ring, wide = blown / 0.6, 16
	end
	if ring >= 0 then
		move(land.Hook, origin * CFrame.new(0, 4, 0))
	end
	Kit.drawRing(land.Ring, 15 + (if wide == 6 then 90 else 330) * out(ring, 1), wide * (1 - ring) + 0.5, if ring >= 0 then (1 - ring) * (if calm then 0.5 else 1) else 0)
end

return Ground
