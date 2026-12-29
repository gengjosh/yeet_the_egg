--!strict
-- DiceShow: the row of dice that multiply into your luck. The egg leaves the
-- slingshot in a white burst, time freezes with the egg hanging behind its shock
-- wave, and in front of the dimmed scene the dice drop in, roll one after another
-- and send their numbers up into the Luck counter. The server has already rolled;
-- every die ends on the side it was given. During a meteor shower a meteor then hits
-- the total. Times are in HatchConfig.Dice, the words in RevealUI.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local HatchConfig = require(Modules:WaitForChild("HatchConfig"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local prop = require(script.Parent:WaitForChild("HatchProp"))

local DiceShow = {}

local Config = HatchConfig.Dice
local rgb = Color3.fromRGB
local WHITE, BLACK, NAVY = Color3.new(1, 1, 1), Color3.new(0, 0, 0), rgb(22, 20, 52)
local FIRE = rgb(255, 130, 30)
local UP = Vector3.yAxis
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local TAU = math.pi * 2
local AWAY = 18 -- studs from the camera to the dice; the dark sheet is behind them
local CUT = 0.86 -- width of a side; the edges are notched

-- The colours of a die: sides, edges, pips. The last one in the row is special.
local PLAIN = { Side = rgb(226, 104, 30), Edge = rgb(140, 48, 20), Pip = rgb(255, 240, 205) }
local SPECIAL = { Side = rgb(112, 44, 214), Edge = rgb(52, 18, 118), Pip = rgb(255, 226, 70) }

-- Turns the die so that this side looks at the camera (its +Z). Opposite sides
-- always add up to 7.
local SHOW = {
	CFrame.identity, CFrame.Angles(0, -math.pi / 2, 0), CFrame.Angles(math.pi / 2, 0, 0),
	CFrame.Angles(-math.pi / 2, 0, 0), CFrame.Angles(0, math.pi / 2, 0), CFrame.Angles(0, math.pi, 0),
}
local PIPS = {
	{ { 0, 0 } },
	{ { -1, 1 }, { 1, -1 } },
	{ { -1, 1 }, { 0, 0 }, { 1, -1 } },
	{ { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } },
	{ { -1, 1 }, { 1, 1 }, { 0, 0 }, { -1, -1 }, { 1, -1 } },
	{ { -1, 1 }, { 1, 1 }, { -1, 0 }, { 1, 0 }, { -1, -1 }, { 1, -1 } },
}

local function smooth(s: number): number
	s = math.clamp(s, 0, 1)
	return s * s * (3 - 2 * s)
end

-- One anchored block with everything welded to it. Returns it and glow(0..1), which
-- turns the whole die white.
local function buildDie(size: number, look: any, stage: Instance): (BasePart, (number) -> ())
	local core = prop(Vector3.one * size * 0.93, look.Edge, PLASTIC)
	core.Name = "Die"
	local painted: { any } = { { Part = core, Color = look.Edge } }
	local function join(part: BasePart, offset: CFrame, color: Color3)
		part.Anchored, part.Massless = false, true
		part.CFrame = core.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = core, part, offset
		weld.Parent = part
		part.Parent = core
		table.insert(painted, { Part = part, Color = color })
	end
	for _, shape in { Vector3.new(1, CUT, CUT), Vector3.new(CUT, 1, CUT), Vector3.new(CUT, CUT, 1) } do
		join(prop(shape * size, look.Side, PLASTIC), CFrame.identity, look.Side)
	end
	for value, spots in PIPS do
		local out = SHOW[value]:Inverse()
		for _, spot in spots do
			local wide = size * (if value == 1 then 0.27 else 0.19)
			local pip = prop(Vector3.new(size * 0.06, wide, wide), look.Pip, PLASTIC) :: Part
			pip.Shape, pip.MaterialVariant = Enum.PartType.Cylinder, ""
			join(pip, out * CFrame.new(spot[1] * size * 0.24, spot[2] * size * 0.24, size * 0.5) * CFrame.Angles(0, math.pi / 2, 0), look.Pip)
		end
	end
	core.Parent = stage
	return core, function(amount: number)
		for _, item in painted do
			item.Part.Color = item.Color:Lerp(WHITE, amount)
		end
	end
end

-- The white star of the release: chunky spikes that shoot out and are gone again.
-- Returns set(0..1).
local function buildBurst(center: Vector3, stage: Instance): (number) -> ()
	local calm = HatchCamera.isCalm()
	local spikes: { any } = {}
	for index = 1, 16 do
		local spike = prop(Vector3.one * 0.05, if index % 4 == 0 then rgb(190, 236, 255) else WHITE, NEON, true)
		spike.Transparency = 1
		spike.Parent = stage
		-- Mostly up and forward, and none longer than its neighbour.
		local way = CFrame.new(center) * CFrame.Angles(math.random() * TAU, index / 16 * TAU, (index % 5 - 2) * 0.5)
		spikes[index] = { Part = spike, Way = way, Long = if index % 2 == 0 then 15 else 9, Wide = 2 + index % 3 }
	end
	return function(s: number)
		local open = 1 - (1 - math.min(s / 0.35, 1)) ^ 3
		for _, spike in spikes do
			local long = spike.Long * (0.15 + 0.85 * open)
			local thin = spike.Wide * (1 - s) ^ 1.5 + 0.05
			spike.Part.Size = Vector3.new(thin * 0.6, thin, long)
			spike.Part.CFrame = spike.Way * CFrame.new(0, 0, -long / 2 - 1)
			spike.Part.Transparency = if s >= 1 then 1 else (if calm then 0.75 else 0.1) + 0.2 * s
		end
	end
end

-- The shock wave the egg hangs behind: a crescent in front of it, with streaks that
-- trail back. Returns place(egg's position, how far it has opened 0..1).
local function buildWave(color: Color3, stage: Instance): (Vector3, number) -> ()
	local pieces: { any } = {}
	local COUNT = 13
	for index = 1, COUNT do
		local along = (index - (COUNT + 1) / 2) / ((COUNT - 1) / 2) -- -1 to 1
		local thick = 1 - along * along * 0.85 -- thin at both ends
		for layer = 1, 2 do
			local outer = layer == 1
			local part = prop(Vector3.new((if outer then 0.8 else 1.3) * thick, 1.5, 0.8), if outer then color:Lerp(NAVY, 0.55) else WHITE, if outer then PLASTIC else NEON)
			part.Transparency = if outer then 0 else 0.15
			part.Parent = stage
			table.insert(pieces, { Part = part, Angle = along * 1.35, Far = if outer then 1 else 0.87, Full = part.Size })
		end
		if index % 2 == 0 then
			local streak = prop(Vector3.new(0.25, 0.9 * thick, 3 + 3.5 * thick), WHITE:Lerp(color, 0.2), NEON, true)
			streak.Transparency = 0.35
			streak.Parent = stage
			table.insert(pieces, { Part = streak, Angle = along * 1.2, Far = 0.8, Full = streak.Size, Streak = true })
		end
	end
	return function(egg: Vector3, open: number)
		for _, piece in pieces do
			local out = Vector3.new(math.cos(piece.Angle) * 5.2, math.sin(piece.Angle) * 7.2, 0) * piece.Far * open
			local spot = egg + Vector3.new(-1.6, 0, 0) + out
			piece.Part.Size = piece.Full * math.max(open, 0.05)
			if piece.Streak then
				piece.Part.CFrame = CFrame.new(spot - Vector3.xAxis * piece.Full.Z * open * 0.5) * CFrame.Angles(0, -math.pi / 2, 0)
			else
				-- Each block lies along the curve.
				local way = Vector3.new(-math.sin(piece.Angle) * 5.2, math.cos(piece.Angle) * 7.2, 0)
				piece.Part.CFrame = CFrame.new(spot) * CFrame.Angles(0, 0, math.atan2(way.Y, way.X) - math.pi / 2)
			end
		end
	end
end

-- A chunky burning rock.
local function buildMeteor(stage: Instance): BasePart
	local core = prop(Vector3.one * 2.4, rgb(255, 120, 30), NEON)
	core.Name = "Meteor"
	for index = 1, 6 do
		local offset = SHOW[index]:Inverse() * CFrame.new(0, 0, 1) * CFrame.Angles(0.3 * index, 0.5 * index, 0.7 * index)
		local rock = prop(Vector3.new(1.9, 1.7, 1.2), if index % 2 == 0 then rgb(96, 60, 54) else rgb(66, 42, 46), PLASTIC)
		rock.Anchored, rock.Massless = false, true
		rock.CFrame = core.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = core, rock, offset
		weld.Parent = rock
		rock.Parent = core
	end
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Position, to.Position = UP * 1.1, UP * -1.1
	from.Parent, to.Parent = core, core
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = from, to
	trail.Color = ColorSequence.new(rgb(255, 230, 120), rgb(255, 60, 20))
	trail.LightEmission, trail.FaceCamera, trail.Lifetime = 1, true, 0.3
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = core
	return core
end

-- Plays it for our own launch and yields until time goes on. Everything it builds
-- goes in `stage`, which the caller destroys, also when something breaks.
--   given: { Egg, From, Hang, Side, Wake, Color }: the egg whips from From to Hang;
--   Side is the way to the middle of the canyon, where the camera has room.
function DiceShow.play(info: any, stage: Instance, reveal: any, given: any)
	local dice: { number } = info.Luck.Dice
	local count = #dice
	local egg: BasePart, hang: Vector3 = given.Egg, given.Hang
	local lane = Vector3.new(0, 0, info.Origin.Z)
	local amount = HatchCamera.detail()

	-- TWO SHOTS: the slingshot from down the lane, then the egg from the side.
	local near = CFrame.lookAt(lane + Vector3.new(19, 8, given.Side * 8), lane + Vector3.new(1, 5.4, 0))
	local shot = CFrame.lookAt(Vector3.new(14, 7.5, lane.Z + given.Side * 26), Vector3.new(14, 7, lane.Z))
	local fov = Config.Fov

	-- WHERE THE DICE GO: in the camera's own space, so the row is always in the middle
	-- of the screen, whatever its shape. Fewer dice are larger.
	local screen = (workspace.CurrentCamera :: Camera).ViewportSize
	local tall = 2 * math.tan(math.rad(fov / 2)) * AWAY
	local wide = tall * math.max(screen.X, 1) / math.max(screen.Y, 1)
	local size = math.min(tall * (Config.Size - Config.Smaller * count), wide * Config.Widest / (1 + (count - 1) * Config.Gap))
	local rowY = (0.5 - Config.RowAt) * tall
	local lean = CFrame.Angles(math.rad(12), math.rad(-14), 0) -- shows a bit of the top and side
	local rolling: { any } = {}
	for index = 1, count do
		local core, glow = buildDie(size, if index == count then SPECIAL else PLAIN, stage)
		core.CFrame = shot * CFrame.new(0, tall, 0) -- out of sight
		rolling[index] = {
			Core = core, Glow = glow, X = (index - (count + 1) / 2) * size * Config.Gap, Value = dice[index],
			Axis = Vector3.new(1, if index % 2 == 0 then 0.5 else -0.5, 0.25).Unit,
			Drop = Config.DropAt + (index - 1) * Config.DropEvery, White = 0, Hidden = true,
		}
	end
	local lamp = prop(Vector3.one, WHITE, PLASTIC)
	lamp.Transparency = 1
	lamp.CFrame = shot * CFrame.new(-4, 6, -AWAY * 0.45)
	local light = Instance.new("PointLight")
	light.Range, light.Brightness = 26, 0.35
	light.Parent = lamp
	lamp.Parent = stage
	-- The dark sheet that dims everything behind the dice.
	local sheet = prop(Vector3.new(wide * 2, tall * 2, 0.1), BLACK, NEON)
	sheet.CFrame = shot * CFrame.new(0, 0, -AWAY - 3)
	sheet.Transparency = 1
	sheet.Parent = stage

	local setBurst = buildBurst(lane + Vector3.new(1.5, 6, 0), stage)
	local setWave = buildWave(given.Color, stage)

	-- THE TIMETABLE. Every die takes as long as any other; fewer dice are just done
	-- sooner. All in seconds after the release.
	local spinAt = Config.DropAt + (count - 1) * Config.DropEvery + Config.DropTime + Config.DropBounce
	for index, die in rolling do
		die.Spin = spinAt + (index - 1) * Config.SpinEvery
		die.Done = die.Spin + Config.SpinTime
	end
	local totalAt = rolling[count].Done + Config.NumberStay + Config.NumberFly + 0.05
	local boosted = info.Luck.Boost > 1
	local meteorAt = totalAt + Config.MeteorAfter
	local hitAt = meteorAt + Config.MeteorFly
	local doneAt = (if boosted then hitAt else totalAt) + Config.TotalStay
	local goneAt = doneAt + Config.TotalShrink
	local endAt = goneAt + Config.After

	-- Runs something once, as soon as its time has come.
	local happened: { [string]: boolean } = {}
	local function once(name: string, now: number, at: number): boolean
		if now < at or happened[name] then
			return false
		end
		happened[name] = true
		return true
	end
	-- Puts a die on the screen: x and y in studs in the row, k times as large. Coming
	-- closer to the camera makes it larger without touching its parts.
	local function put(die: any, y: number, k: number, turn: CFrame)
		die.Core.CFrame = shot * (CFrame.new(Vector3.new(die.X, y, -AWAY) / k) * lean * turn)
	end
	local target = Vector3.new(0, (0.5 - Config.TotalAt) * tall * 0.7, -AWAY * 0.7)
	local meteor: BasePart? = nil

	reveal.rollDice()
	HatchCamera.during(endAt, function(dt, _, time)
		-- THE EGG shoots out and then all but stands still.
		local out = 1 - (1 - math.min(time / Config.EggOut, 1)) ^ 3
		local spot = given.From:Lerp(hang, out) + Vector3.xAxis * time * 0.12
		egg.CFrame = CFrame.new(spot) * CFrame.Angles(0, 0, -out * 5 - time * 0.12)
		given.Wake.update(spot, out * 0.4 + time * 0.05, 0)
		setBurst(math.min(time / Config.Burst, 1))
		setWave(spot, smooth((time - 0.08) / 0.25))

		-- THE CAMERA snaps to the side, and the scene goes dark.
		local swing = smooth((time - Config.Near) / Config.Swing)
		HatchCamera.cutTo(near:Lerp(shot, swing), fov, dt)
		local dim = smooth((time - Config.Near - Config.Swing) / 0.25) * (1 - smooth((time - goneAt) / Config.After))
		sheet.Transparency = 1 - Config.Dim * dim

		for index, die in rolling do
			local core: BasePart = die.Core
			if time < die.Drop then
				continue
			elseif time < die.Spin then
				-- IT DROPS IN and bounces once into the row.
				local fall = (time - die.Drop) / Config.DropTime
				local high = if fall < 1 then (1 - fall * fall) * tall * 0.75
					else math.max(4 * ((time - die.Drop - Config.DropTime) / Config.DropBounce) * (1 - (time - die.Drop - Config.DropTime) / Config.DropBounce), 0) * size * 0.45
				put(die, rowY + high, 1, CFrame.Angles(0, 0, math.min(fall, 1) * TAU / 4 - TAU / 4))
				if once("drop" .. index, time, die.Drop + Config.DropTime) then
					Audio.cue("DiceDrop", index)
				end
			elseif time < die.Done then
				-- IT JUMPS AND SPINS onto its number. Whole turns, so it starts and ends
				-- exactly right, and the same turns for every number.
				local s = (time - die.Spin) / Config.SpinTime
				local e = 1 - (1 - s) ^ 2
				local up = 4 * s * (1 - s)
				local turn = CFrame.fromAxisAngle(die.Axis, e * TAU * Config.Turns) * SHOW[1]:Lerp(SHOW[die.Value], smooth(s))
				put(die, rowY + up * size * Config.Jump, 1 + (Config.Grow - 1) * math.sin(s * math.pi), turn)
			else
				-- IT LANDS: a white pop, and its number jumps out above it.
				local since = time - die.Done
				local pop = math.max(1 - since / 0.2, 0)
				if since < 0.4 or core.CFrame ~= die.Rest then
					put(die, rowY, 1 + 0.22 * pop * pop, SHOW[die.Value])
					die.Rest = core.CFrame
				end
				if once("done" .. index, time, die.Done) then
					Audio.cue("DiceDing", index)
					local camera = workspace.CurrentCamera :: Camera
					local head = camera:WorldToViewportPoint((shot * CFrame.new(die.X, rowY + size * 1.05, -AWAY)).Position)
					reveal.diceResult(index, die.Value, head.X, head.Y, size / tall * screen.Y)
					VFX.burst(core.Position, if index == count then SPECIAL.Side else PLAIN.Edge, (if index == count then 18 else 7) * amount, 9, 0.5)
				end
				local white = pop * (if HatchCamera.isCalm() then 0.3 else 0.85)
				if white ~= die.White then
					die.White = white
					die.Glow(white)
				end
			end
		end
		if once("spin", time, spinAt) then
			Audio.cue("DiceSpin")
		end

		-- THE TOTAL. The only flash after the release.
		if once("total", time, totalAt) then
			reveal.diceTotal()
			Audio.cue("DiceTotal", count)
			HatchCamera.flash(Config.Flash)
			HatchCamera.addShake(Config.Shake)
			VFX.streaks((shot * CFrame.new(target)).Position, SPECIAL.Side, (6 + count * 2) * amount, 24, 0.9)
		end
		if boosted then
			if once("meteor", time, meteorAt) then
				meteor = buildMeteor(stage)
			end
			if meteor then
				local s = math.min((time - meteorAt) / Config.MeteorFly, 1)
				local from = Vector3.new(wide * 0.6, tall * 0.65, -AWAY)
				meteor.CFrame = shot * CFrame.new(from:Lerp(target, s * s)) * CFrame.Angles(s * 7, s * 5, 0)
				if not meteor.Parent then
					meteor.Parent = stage -- only now, or its trail would start somewhere else
				end
			end
			if once("hit", time, hitAt) then
				if meteor then
					meteor:Destroy()
					meteor = nil
				end
				local at = (shot * CFrame.new(target)).Position
				Audio.cue("MeteorHit")
				HatchCamera.addShake(Config.Shake * 1.6)
				HatchCamera.kick(-4)
				VFX.shards(at, { rgb(96, 60, 54), rgb(66, 42, 46), FIRE }, 18 * amount, 20, 0.7, { Material = PLASTIC, Life = 0.9 })
				VFX.burst(at, FIRE, 36 * amount, 22, 1.1)
				VFX.shock(CFrame.new(at) * shot.Rotation * CFrame.Angles(math.pi / 2, 0, 0), FIRE, 7, 0.4, 0.9)
				reveal.diceBoosted()
			end
		end

		-- It goes back up into the counter, and the dice are gone.
		if once("shrink", time, doneAt) then
			reveal.diceDone(Config.TotalShrink, Config.After)
		end
		if once("gone", time, goneAt) then
			for index, die in rolling do
				VFX.burst(die.Core.Position, if index == count then SPECIAL.Side else PLAIN.Edge, 6 * amount, 12, 0.6)
			end
		end
		if time >= goneAt then
			for _, die in rolling do
				die.Core.CFrame = shot * CFrame.new(0, tall * 3, 0)
			end
		end
	end)
end

return DiceShow
