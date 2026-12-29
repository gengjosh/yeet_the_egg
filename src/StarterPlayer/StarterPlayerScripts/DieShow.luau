--!strict
-- DieShow: the golden die that rolls the starting multiplier. It has its own
-- little stage high above the launch pad: a dark floor with a glowing ring. The
-- server has already rolled; the face that ends up on top is that roll, and the
-- other faces only carry a star, because a die with six sides can't show all
-- eight results. During a meteor shower a meteor then hits the multiplier.
-- Numbers are in HatchConfig.Die, the words in RevealUI.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local HatchConfig = require(Modules:WaitForChild("HatchConfig"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local HatchPieces = require(script.Parent:WaitForChild("HatchPieces"))

local DieShow = {}

local Config, StrikeGap = HatchConfig.Die, HatchConfig.Flash.StrikeGap
local rgb = Color3.fromRGB
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local GOLD, DEEP_GOLD = rgb(255, 196, 40), rgb(196, 120, 14)
local FLOOR, PLATE, STEP = rgb(20, 15, 42), rgb(52, 40, 104), rgb(34, 26, 72)
local UP = Vector3.yAxis
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local HIGH = 260 -- above the clouds, so nothing else is in the picture
local CUT = 0.86 -- width of a face; the edges are notched
local LOW = 0.13 -- the die sits this far below the middle, under the multiplier
local WORD_AT = 0.27 -- where RevealUI writes the multiplier, as a share of the screen's height

local prop = HatchPieces.prop
local during, shoot = HatchCamera.during, HatchCamera.shoot

-- Six faces as frames whose look direction points out of the die. The first one
-- is the top, with its writing upright for somebody looking down the lane.
local FACES = {
	CFrame.lookAt(Vector3.zero, UP, Vector3.xAxis),
	CFrame.lookAt(Vector3.zero, -UP, Vector3.xAxis),
	CFrame.lookAt(Vector3.zero, Vector3.xAxis),
	CFrame.lookAt(Vector3.zero, -Vector3.xAxis),
	CFrame.lookAt(Vector3.zero, Vector3.zAxis),
	CFrame.lookAt(Vector3.zero, -Vector3.zAxis),
}

-- One anchored block with everything else welded to it. Returns the block to move
-- and paint(color), which gives the whole die a new colour, and hideNumber(), which
-- puts a star in place of the multiplier.
local function buildDie(size: number, multiplier: number, stage: Instance): (BasePart, (Color3) -> (), () -> ())
	local core = prop(Vector3.one * size * 0.93, DEEP_GOLD, PLASTIC)
	core.Name = "Die"
	core.CastShadow = true
	core.Parent = stage
	local sides: { BasePart }, plates: { BasePart }, topStar: { BasePart } = {}, {}, {}
	local gui = Instance.new("SurfaceGui")
	local function join(part: BasePart, offset: CFrame)
		part.Anchored, part.Massless = false, true
		part.CFrame = core.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = core, part, offset
		weld.Parent = part
		part.Parent = core
	end
	for _, shape in { Vector3.new(1, CUT, CUT), Vector3.new(CUT, 1, CUT), Vector3.new(CUT, CUT, 1) } do
		local side = prop(shape * size, GOLD, PLASTIC)
		side.CastShadow = true
		join(side, CFrame.identity)
		table.insert(sides, side)
	end
	for index, face in FACES do
		local out = face * CFrame.new(0, 0, -size / 2)
		local plate = prop(Vector3.new(size * 0.7, size * 0.7, 0.14), DEEP_GOLD, PLASTIC)
		plate.MaterialVariant = "" -- studs would make the number hard to read
		join(plate, out)
		table.insert(plates, plate)
		if index == 1 then
			gui.Face = Enum.NormalId.Front
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 60
			gui.LightInfluence = 0
			Kit.text(gui, { Text = "x" .. multiplier, Position = UDim2.fromScale(0.05, 0.1), Size = UDim2.fromScale(0.9, 0.8) }, 7)
			gui.Parent = plate
		end
		-- A star: two crossed squares.
		for turn = 0, 1 do
			local star = prop(Vector3.new(size * 0.3, size * 0.3, 0.12), rgb(255, 244, 190), PLASTIC)
			star.MaterialVariant = ""
			join(star, out * CFrame.new(0, 0, -0.1 - turn * 0.02) * CFrame.Angles(0, 0, turn * math.pi / 4))
			if index == 1 then
				star.Transparency = 1
				table.insert(topStar, star)
			end
		end
	end
	return core, function(color: Color3)
		core.Color = color:Lerp(BLACK, 0.45)
		for _, side in sides do
			side.Color = color
		end
		for _, plate in plates do
			plate.Color = color:Lerp(BLACK, 0.45)
		end
	end, function()
		gui.Enabled = false
		for _, star in topStar do
			star.Transparency = 0
		end
	end
end

-- The floor and its glowing ring. Returns light(color, strength 0..1).
local function buildFloor(middle: Vector3, stage: Instance): (Color3, number) -> ()
	local function disc(wide: number, high: number, top: number, color: Color3)
		local part = prop(Vector3.new(high, wide, wide), color, PLASTIC) :: Part
		part.Shape = Enum.PartType.Cylinder
		part.CFrame = CFrame.new(middle + UP * (top - high / 2)) * CFrame.Angles(0, 0, math.pi / 2)
		part.Parent = stage
	end
	local R = Config.Ring
	disc(180, 2, -1.2, FLOOR)
	disc(R * 2 + 9, 2, -0.6, STEP)
	disc(R * 2 + 3, 2, 0, PLATE)
	disc(R * 0.95, 2, 0.05, PLATE:Lerp(WHITE, 0.12))
	local ring: { any } = {}
	for index = 1, 24 do
		local place = CFrame.new(middle) * CFrame.Angles(0, index / 24 * math.pi * 2, 0)
		local main = index % 2 == 0
		local part = prop(Vector3.new(if main then 1.5 else 1, if main then 0.9 else 0.6, 2 * math.pi * R / 24 * 0.8), GOLD, NEON)
		part.CFrame = place * CFrame.new(R, 0.2, 0)
		part.Parent = stage
		table.insert(ring, { Part = part, Main = main })
		if index % 3 == 0 then
			local mark = prop(Vector3.new(3.4, 0.5, 0.9), GOLD, NEON)
			mark.CFrame = place * CFrame.new(R + 8, -1, 0)
			mark.Parent = stage
			table.insert(ring, { Part = mark, Main = false })
		end
	end
	local shine = Instance.new("PointLight")
	shine.Range = 34
	local lamp = prop(Vector3.one, WHITE, PLASTIC)
	lamp.Transparency = 1
	lamp.CFrame = CFrame.new(middle + UP * 9)
	shine.Parent = lamp
	lamp.Parent = stage
	return function(color: Color3, strength: number)
		shine.Color, shine.Brightness = color:Lerp(WHITE, 0.3), 0.6 + strength
		for _, item in ring do
			item.Part.Color = color:Lerp(if item.Main then WHITE else BLACK, if item.Main then 0.25 * strength else 0.45 * (1 - strength))
		end
	end
end

-- A chunky burning rock.
local function buildMeteor(stage: Instance): BasePart
	local core = prop(Vector3.one * 3.4, rgb(255, 120, 30), NEON)
	core.Name = "Meteor"
	for index = 1, 6 do
		local offset = FACES[index] * CFrame.new(0, 0, -1.4) * CFrame.Angles(0.3 * index, 0.5 * index, 0.7 * index)
		local rock = prop(Vector3.new(2.6, 2.4, 1.7), if index % 2 == 0 then rgb(96, 60, 54) else rgb(66, 42, 46), PLASTIC)
		rock.Anchored, rock.Massless = false, true
		rock.CFrame = core.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = core, rock, offset
		weld.Parent = rock
		rock.Parent = core
	end
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Position, to.Position = UP * 1.6, UP * -1.6
	from.Parent, to.Parent = core, core
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = from, to
	trail.Color = ColorSequence.new(rgb(255, 230, 120), rgb(255, 60, 20))
	trail.LightEmission, trail.FaceCamera, trail.Lifetime = 1, true, 0.35
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = core
	local fire = Instance.new("ParticleEmitter")
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.LightEmission = 0.7
	fire.Lifetime = NumberRange.new(0.25, 0.5)
	fire.Speed = NumberRange.new(1, 5)
	fire.SpreadAngle = Vector2.new(180, 180)
	fire.Size = NumberSequence.new(3, 0.5)
	fire.Rate = 50 * HatchCamera.detail()
	fire.Parent = core
	core.Parent = stage
	return core
end

-- The height of the die's middle when it touches the floor turned like this.
local function support(turn: CFrame, size: number): number
	local a, b, c = math.abs(turn.XVector.Y), math.abs(turn.YVector.Y), math.abs(turn.ZVector.Y)
	return size / 2 * (CUT * (a + b + c) + (1 - CUT) * math.max(a, b, c)) + 0.1
end

-- Rolls the die for our own launch and yields until its multiplier has been shown.
-- Everything it builds goes in `stage`.
function DieShow.play(info: any, stage: Instance, reveal: any)
	local luck, S = info.Luck, Config.Size
	local face = 1
	for index, side in GameConfig.LuckDie do
		if side.Multiplier == luck.Die then
			face = index
		end
	end
	local color: Color3 = GameConfig.LuckDie[face].Color
	local big = luck.Die >= Config.BigFrom
	local amount = HatchCamera.detail()

	local folder = Instance.new("Folder")
	folder.Name = "Die"
	folder.Parent = stage
	local middle = Vector3.new(info.Origin.X, HIGH, info.Origin.Z)
	local lightRing = buildFloor(middle, folder)
	lightRing(GOLD, 0)
	local die, paint, hideNumber = buildDie(S, luck.Die, folder)

	-- The camera looks down the lane (+X), so right is +Z. The die lies turned a
	-- little, so it doesn't look placed.
	local base = CFrame.new(middle) * CFrame.Angles(0, math.rad(11), 0)
	-- Rolling to the right is a turn around X. At angle 0 the result is on top; the
	-- die got there by tipping over its left bottom edge.
	local TUMBLE = Vector3.new(0.3, 1, 0.5).Unit
	local function place(angle: number, along: number?, hop: number, tumble: number): Vector3
		local roll = CFrame.Angles(-angle, 0, 0)
		local turn = roll * CFrame.fromAxisAngle(TUMBLE, tumble)
		local z = along or (roll * Vector3.new(0, S / 2, S / 2)).Z - S / 2
		local spot = Vector3.new(0, support(turn, S) + hop, z)
		die.CFrame = base * (CFrame.new(spot) * turn)
		return die.Position
	end

	local fov = Config.Fov
	local function shot(target: Vector3, away: number, pitch: number): CFrame
		local angle = math.rad(pitch)
		local back = Vector3.new(-math.cos(angle), math.sin(angle), 0)
		-- The multiplier needs the upper half, so the die sits a little low. Phones
		-- held upright stand further back.
		local screen = (workspace.CurrentCamera :: Camera).ViewportSize
		away *= math.max(1, 1.15 * screen.Y / math.max(screen.X, 1))
		local high = Vector3.new(math.sin(angle), math.cos(angle), 0) * (LOW * away * 2 * math.tan(math.rad(fov / 2)))
		return CFrame.lookAt(target + high + back * away, target + high)
	end

	-- IT DROPS IN AND HOPS. The hops are arcs between touches; how far it has turned
	-- follows from the whole time, so it slows down evenly.
	HatchCamera.free = true
	reveal.rollDie()
	Audio.cue("DieDrop")
	local touches = { -19, -13.5, -9.5, -6.9, -S } -- along the roll, in studs
	local whole = Config.Drop
	for _, hop in Config.Hops do
		whole += hop.Time
	end
	local passed = 0
	HatchCamera.cutTo(shot(middle, 34, 58), fov, 0)
	local seen = middle -- what the camera looks at
	for index = 0, #Config.Hops do
		local hop = Config.Hops[index]
		local seconds = if hop then hop.Time else Config.Drop
		local from: number, to: number = touches[index + 1], touches[index + 2] or -S
		if index == #Config.Hops then
			to = -S -- however many hops there are, the last one ends beside its place
		end
		during(seconds, function(dt, s)
			local left = 1 - (passed + seconds * s) / whole
			local high = if hop then 4 * s * (1 - s) * hop.Height else Config.DropHeight * (1 - s * s)
			local spin = math.pi * 2 * Config.Turns * (0.75 * left * left + 0.25 * left)
			local spot = place(math.pi / 2 + spin, from + (to - from) * s, high, 2.6 * left ^ 1.5)
			seen = seen:Lerp(middle:Lerp(Vector3.new(spot.X, middle.Y, spot.Z), 0.4), HatchCamera.ease(dt, 6))
			shoot(shot(seen, 32 - 8 * (1 - left), 56 - 8 * (1 - left)), fov, dt, 6)
		end)
		passed += seconds
		Audio.cue("DieBounce", index + 1)
		HatchCamera.addShake(Config.Shake.Bounce * (1 - index * 0.2))
		VFX.shock(CFrame.new(die.Position.X, HIGH + 0.3, die.Position.Z), GOLD, 7 - index, 0.4, 1)
	end

	-- IT TEETERS on an edge, the result half in sight.
	during(Config.Rise, function(dt, s)
		local spot = place(math.pi / 4 + math.pi / 4 * (1 - s) ^ 2, nil, 0, 0)
		seen = seen:Lerp(Vector3.new(middle.X, middle.Y + 1.5, spot.Z), HatchCamera.ease(dt, 8))
		shoot(shot(seen, 21, 38), fov, dt, 8)
	end)
	Audio.cue("DieTeeter")
	local tilt = math.pi / 4
	during(Config.Teeter, function(dt, s, time)
		tilt = math.pi / 4 + math.rad(Config.Wobble) * math.sin(time * 10) * (1 - 0.5 * s)
		place(tilt, nil, 0, 0)
		seen = seen:Lerp(middle + UP * 2, HatchCamera.ease(dt, 5))
		shoot(shot(seen, 18 - s, 36), fov, dt, 7)
	end)
	local tipped = tilt
	during(Config.Fall, function(dt, s)
		place(tipped * (1 - s * s), nil, 0, 0)
		shoot(shot(middle + UP * 2, 17, 44), fov, dt, 7)
	end)

	-- IT LANDS: the result is on top, the die and the ring take its colour.
	place(0, nil, 0, 0)
	paint(color)
	lightRing(color, 1)
	Audio.cue("DieLand", face)
	HatchCamera.addShake(if big then Config.Shake.Big else Config.Shake.Land)
	HatchCamera.kick(5)
	local floor = CFrame.new(middle + UP * 0.4)
	VFX.shock(floor, color, Config.Ring, 0.5, 1.6)
	VFX.burst(middle + UP * 2, color, (12 + face * 6) * amount, 16 + face * 3, 1 + face * 0.1)
	during(Config.Freeze, function(dt)
		HatchCamera.hold(dt)
	end)

	-- THE MULTIPLIER slams in.
	reveal.dieLanded(face)
	hideNumber() -- the big one is on the screen now; twice would overlap
	local close = shot(middle + UP * 2, 15.5, 60)
	if face >= 4 then
		VFX.streaks(middle + UP * 3, color, (10 + face * 4) * amount, 40 + face * 6, 1.6)
		VFX.shock(floor, WHITE, Config.Ring * 1.6, 0.6, 1.4)
	end
	if big then
		HatchCamera.flash(0.35)
		VFX.shards(middle + UP * 4, { GOLD, rgb(255, 236, 130), DEEP_GOLD }, 46 * amount, 46, 1.1, { Material = PLASTIC, Drift = UP * 16, Life = 1.7 })
		VFX.burst(middle + UP * 4, GOLD, 90 * amount, 50, 2)
		VFX.flare(middle + UP * 6, GOLD, 50, 0.6)
	end
	local struck, lastStrike = 0, -10
	during(Config.Show + (if big then Config.BigExtra else 0), function(dt)
		if big and struck < Config.Bolts and os.clock() - lastStrike >= StrikeGap and not HatchCamera.isCalm() then
			lastStrike = os.clock()
			struck += 1
			-- On the ring, to the left and right and behind, never in front of the die.
			local way = (if struck % 2 == 0 then 1 else -1) * (0.4 + struck * 0.32)
			local spot = middle + Vector3.new(math.cos(way), 0, math.sin(way)) * Config.Ring
			VFX.lightning(spot + Vector3.new(6, 46, math.random() * 16 - 8), spot, if struck % 2 == 0 then GOLD else color, 0.7, 4)
			VFX.shock(CFrame.new(spot + UP * 0.5), color, 6, 0.35, 1)
			Audio.cue("Bolt")
			HatchCamera.addShake(1.1)
		end
		shoot(close, fov, dt, 9)
	end)

	-- A METEOR hits it, and the multiplier grows.
	if luck.Boost > 1 then
		local meteor = buildMeteor(folder)
		-- The words are flat on the screen; aim at the spot in the world behind them.
		local tall = 2 * math.tan(math.rad(fov / 2))
		local target = (close * CFrame.new(0, (0.5 - WORD_AT) * tall * 13, -13)).Position
		local from = (close * CFrame.new(26, 24, -46)).Position
		during(Config.MeteorFly, function(dt, s)
			meteor.CFrame = CFrame.new(from:Lerp(target, s * s)) * CFrame.Angles(s * 9, s * 6, 0)
			shoot(close, fov, dt, 9)
		end)
		meteor:Destroy()
		local fire = rgb(255, 130, 30)
		Audio.cue("MeteorHit")
		HatchCamera.flash(0.25)
		HatchCamera.addShake(Config.Shake.Meteor)
		HatchCamera.kick(-5)
		VFX.shards(target, { rgb(96, 60, 54), rgb(66, 42, 46), fire }, 22 * amount, 30, 1, { Material = PLASTIC, Life = 1.2 })
		VFX.burst(target, fire, 50 * amount, 34, 1.8)
		VFX.burst(target, fire, 12 * amount, 14, 2.4, "Fire")
		VFX.shock(CFrame.new(target) * close.Rotation * CFrame.Angles(math.pi / 2, 0, 0), fire, 11, 0.45, 1.5)
		lightRing(fire, 1)
		during(Config.MeteorFreeze, function(dt)
			HatchCamera.hold(dt)
		end)
		reveal.dieBoosted()
		during(Config.MeteorShow, function(dt)
			shoot(close, fov, dt, 9)
		end)
	end

	reveal.dieDone()
	HatchCamera.free = false
	folder:Destroy()
end

return DieShow
