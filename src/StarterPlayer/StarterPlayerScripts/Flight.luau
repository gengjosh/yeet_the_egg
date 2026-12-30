--!strict
-- Flight: from letting go of the slingshot to the landing: the release, the
-- flight and its bounces. Time freezes in between while DiceShow rolls the dice, and
-- Hatch plays everything after the landing; HatchCamera is the clock and camera
-- they all use. The server has already decided it all; this only
-- plays it. See docs/AGENTS.md.
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local PadFX = require(script.Parent:WaitForChild("PadFX"))
local SlingshotView = require(script.Parent:WaitForChild("SlingshotView"))
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local DiceShow = require(script.Parent:WaitForChild("DiceShow"))
local Hatch = require(script.Parent:WaitForChild("Hatch"))

local Flight = {}
Flight.active = false -- true while our own launch owns the camera

local player = Players.LocalPlayer
local Launch = GameConfig.Launch
local BASE_FOV = 70
local WHITE = Color3.new(1, 1, 1)

-- Other players' launches: a lighter show.
local OTHERS = 0.4 -- effect quality
local OTHERS_RANGE = 450 -- studs from the camera; further away the big effects are skipped

local REST = 2.2 -- the egg's middle above the ground it rests on
local PAD = 1.2 -- how thick a bounce pad is
local PAD_LEAD = 0.35 -- seconds before the egg comes down that its pad pops up
local FLASH_GAP = 0.36 -- under three flashes a second
local GREENS = { Color3.fromRGB(90, 255, 120), Color3.fromRGB(150, 255, 90), Color3.fromRGB(215, 255, 80) } -- each bounce brighter
local GOLD, PALE_GOLD = Color3.fromRGB(255, 190, 30), Color3.fromRGB(255, 240, 150)
local FLAME, HOT = Color3.fromRGB(255, 110, 24), Color3.fromRGB(255, 214, 80)

local HANG = Vector3.new(14, 8, 0) -- where the egg hangs while the dice roll, from the lane's middle

local ui: any = nil
local reveal: any = nil
local anchoredRoot: BasePart? = nil

local effects = Instance.new("Folder")
effects.Name = "FlightEffects"
effects.Parent = workspace

local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "FlightTint"
tint.Parent = Lighting

local burst = VFX.burst
local tick, ease, cutTo = HatchCamera.tick, HatchCamera.ease, HatchCamera.cutTo
local setShake, keepClear = HatchCamera.setShake, HatchCamera.keepClear
local function flash(color: Color3, strength: number, duration: number)
	ui.flash(color, if VFX.calm() then strength * 0.25 else strength, duration)
end
-- Gates and bounces can come close together, and in fast mode closer still. They
-- share one clock, on real time, and what comes too soon goes without its flash.
local lastFlash = -1
local function mayFlash(): boolean
	local now = os.clock()
	if now - lastFlash < FLASH_GAP then
		return false
	end
	lastFlash = now
	return true
end
local function floorAt(position: Vector3): CFrame
	return CFrame.new(position.X, GameConfig.getGroundY(position.X) + 0.7, position.Z)
end

local function addTrail(egg: BasePart, trail: any): (Trail, PointLight)
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, bottom.Position = Vector3.new(0, trail.Width, 0), Vector3.new(0, -trail.Width, 0)
	top.Parent, bottom.Parent = egg, egg
	local ribbon = Instance.new("Trail")
	ribbon.Attachment0, ribbon.Attachment1 = top, bottom
	ribbon.Color = ColorSequence.new(trail.Colors[1], trail.Colors[2])
	ribbon.LightEmission = 0.6
	ribbon.FaceCamera = true
	ribbon.Transparency = NumberSequence.new(0.1, 1)
	ribbon.WidthScale = NumberSequence.new(1, 0.1)
	ribbon.Lifetime = 0.35
	ribbon.Parent = egg
	local light = Instance.new("PointLight")
	light.Color = trail.Colors[1]
	light.Range = 24
	light.Brightness = 2
	light.Parent = egg
	return ribbon, light
end

-- THE PATH ---------------------------------------------------------------------
-- Pure maths: one leg for the flight and one for each bounce. From and To in metres,
-- everything else in studs. Each leg starts exactly where the one before it ended.
type Leg = { From: number, To: number, FromX: number, ToX: number, Time: number, Peak: number, FromY: number, ToY: number, Turns: number, Mega: boolean }

-- Stretch is over 1 for tiny throws, see below.
-- A throw to the very end comes down in the open, not against the end wall: a Mythical
-- and the camera need the room.
local END_X = GameConfig.toX(GameConfig.MaxDistance) - 80
local function buildPath(info: any, stretch: number): { Leg }
	local bounces = info.Bounces
	local function xOf(meters: number): number
		return math.min(GameConfig.toX(meters) * stretch, END_X)
	end
	local function restAt(meters: number, onPad: boolean): number
		return GameConfig.getGroundY(xOf(meters)) + REST + (if onPad then PAD else 0)
	end
	local legs: { Leg } = { {
		From = 0, To = info.First, FromX = 0, ToX = xOf(info.First), Time = info.FlightTime, Mega = false,
		Peak = math.min(Launch.ArcBase + xOf(info.First) * Launch.ArcGrow, Launch.ArcMax),
		FromY = info.Origin.Y, ToY = restAt(info.First, #bounces > 0),
		Turns = math.max(math.round(info.FlightTime * 11 / (2 * math.pi)), 1),
	} }
	for index, bounce in bounces do
		local before = legs[index]
		local length = xOf(bounce.To) - before.ToX
		legs[index + 1] = {
			From = before.To, To = bounce.To, FromX = before.ToX, ToX = xOf(bounce.To), Mega = bounce.Mega,
			-- A rising run: each one a little quicker than the last.
			Time = if bounce.Mega then Launch.MegaBounceTime else Launch.BounceTime * (1 - 0.1 * (index - 1)),
			-- As high as fits its length; the camera flies up to 12 studs above the egg.
			Peak = if bounce.Mega then math.min(46 + length * 0.12, 74) else math.min(9 + length * 0.12, 30),
			FromY = before.ToY, ToY = restAt(bounce.To, index < #bounces),
			Turns = if bounce.Mega then 3 else 1,
		}
	end
	return legs
end

-- s = 0..1 through that leg. Returns x, height and how far the egg has rolled.
-- It always comes down upright, so that it squashes flat and not sideways, and it
-- only starts to roll once it has stretched off the pad.
local function alongLeg(leg: Leg, first: boolean, s: number): (number, number, number)
	if s >= 1 then
		return leg.ToX, leg.ToY, 0
	end
	local way = if first then 1 - (1 - s) ^ Launch.FlightEase else s
	local turn = s
	if not first then
		local r = math.clamp((s - 0.2) / 0.8, 0, 1)
		turn = r * r * (3 - 2 * r)
	end
	return leg.FromX + (leg.ToX - leg.FromX) * way,
		leg.FromY + (leg.ToY - leg.FromY) * s + 4 * leg.Peak * s * (1 - s),
		-turn * leg.Turns * 2 * math.pi
end

-- The egg's squash, `since` seconds after it touched a pad that holds it for `held`:
-- above 0 is flat, below 0 is stretched. Flat at once, then a spring that dies out.
local function flatAt(since: number, held: number, strength: number, rate: number): number
	if since < held then
		return strength * math.min(since / (held * 0.5), 1)
	end
	local swing = (since - held) * rate
	return if swing >= 4.5 * math.pi then 0 else strength * math.exp(-swing * 0.22) * math.cos(swing)
end
-- END OF THE PATH

-- Squashes and stretches the egg around its own size, keeping its volume.
local function newShape(egg: BasePart): any
	local layer = egg:FindFirstChild("Glow") :: BasePart? -- welded on; follows the shell
	local weld = if layer then layer:FindFirstChildOfClass("Weld") else nil
	local size, layerSize, offset = Vector3.one, Vector3.one, CFrame.identity
	local now = 0
	local shape = {}
	local function measure()
		size = egg.Size
		layerSize = if layer then layer.Size else layerSize
		offset = if weld then weld.C0 else offset
	end
	function shape.set(flat: number)
		if flat == now then
			return
		end
		now = flat
		local wide = 1 / math.sqrt(1 - flat)
		local scale = if flat == 0 then Vector3.one else Vector3.new(wide, 1 - flat, wide)
		egg.Size = size * scale
		if layer and weld then
			layer.Size = layerSize * scale
			weld.C0 = offset.Rotation + offset.Position * scale
		end
	end
	-- The egg of another biome may have another size.
	function shape.change(index: number)
		shape.set(0)
		PetFactory.setEggBiome(egg, index)
		measure()
	end
	-- How far its middle sinks to keep a flat egg on its pad, which gives way too.
	function shape.sink(): number
		return math.max(now, 0) * (size.Y / 2 + 1)
	end
	measure()
	return shape
end

-- A springy pad on the ground at x. Returns hit(), for when the egg lands on it.
local function bouncePad(x: number, z: number, index: number, mega: boolean, stage: Instance): () -> ()
	-- Neighbours can overlap on tiny throws: a hair higher each, so none flicker.
	local ground = GameConfig.getGroundY(x) + index * 0.05
	local discs: { any } = {}
	local function add(color: Color3, width: number, thick: number)
		local disc = Instance.new("Part")
		disc.Name = "BouncePad"
		disc.Shape = Enum.PartType.Cylinder
		disc.Material = Enum.Material.Neon
		disc.Color = color
		disc.Anchored, disc.CanCollide, disc.CanQuery, disc.CanTouch, disc.CastShadow = true, false, false, false, false
		table.insert(discs, { Part = disc, Width = width, Thick = thick })
	end
	-- Its size and place at this share of its width and thickness.
	local function posed(disc: any, width: number, thick: number): any
		local tall = disc.Thick * thick
		return {
			Size = Vector3.new(tall, disc.Width * width, disc.Width * width),
			CFrame = CFrame.new(x, ground + tall / 2, z) * CFrame.Angles(0, 0, math.pi / 2),
		}
	end
	local function snap(width: number, thick: number)
		for _, disc in discs do
			local pose = posed(disc, width, thick)
			disc.Part.Size, disc.Part.CFrame = pose.Size, pose.CFrame
		end
	end
	local function glide(width: number, thick: number, seconds: number, style: Enum.EasingStyle)
		for _, disc in discs do
			TweenService:Create(disc.Part, TweenInfo.new(seconds, style), posed(disc, width, thick)):Play()
		end
	end
	if mega then
		add(GOLD, 36, PAD)
		add(PALE_GOLD, 20, PAD + 0.25)
	else
		add(GREENS[math.min(index, #GREENS)], 18 + index * 2, PAD)
	end
	snap(0.2, 1)
	for _, disc in discs do
		disc.Part.Parent = stage
	end
	glide(1, 1, 0.2, Enum.EasingStyle.Back)
	return function()
		snap(1.12, 0.6)
		glide(1, 1, 0.55, Enum.EasingStyle.Elastic)
		task.delay(0.6, function()
			glide(0.02, 0.2, 0.25, Enum.EasingStyle.Quad)
			for _, disc in discs do
				Debris:AddItem(disc.Part, 0.25)
			end
		end)
	end
end

-- METEOR LAUNCHES: fire around the egg, flames and embers left in the air, and a hot
-- ribbon behind the bought trail.
local FIRES = {
	{ Texture = "fire_main.dds", Rate = 18, Size = 3.6, Life = 0.35, Speed = 4, Rise = 0, Locked = true },
	{ Texture = "fire_main.dds", Rate = 22, Size = 3.2, Life = 0.6, Speed = 7, Rise = 10, Locked = false },
	{ Texture = "sparkles_main.dds", Rate = 12, Size = 1, Life = 0.9, Speed = 16, Rise = -12, Locked = false },
}
local function fireTrail(egg: BasePart, amount: number, side: number): () -> ()
	local lit: { any } = {}
	for _, fire in FIRES do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/" .. fire.Texture
		emitter.Color = ColorSequence.new(HOT, Color3.fromRGB(230, 40, 18))
		emitter.LightEmission = 0.9
		emitter.Size = NumberSequence.new(fire.Size, 0)
		emitter.Transparency = NumberSequence.new(0.1, 0.5)
		emitter.Lifetime = NumberRange.new(fire.Life * 0.6, fire.Life)
		emitter.Speed = NumberRange.new(fire.Speed * 0.3, fire.Speed)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-200, 200)
		emitter.Acceleration = Vector3.new(0, fire.Rise, 0)
		emitter.LockedToPart = fire.Locked
		emitter.Rate = fire.Rate * amount
		emitter.Parent = egg
		table.insert(lit, emitter)
	end
	-- Off the middle, away from the camera, so it never fights with the bought trail.
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, bottom.Position = Vector3.new(0, 2.4, -side * 0.9), Vector3.new(0, -2.4, -side * 0.9)
	top.Parent, bottom.Parent = egg, egg
	local ribbon = Instance.new("Trail")
	ribbon.Attachment0, ribbon.Attachment1 = top, bottom
	ribbon.Color = ColorSequence.new(FLAME, Color3.fromRGB(200, 24, 40))
	ribbon.LightEmission = 1
	ribbon.LightInfluence = 0
	ribbon.FaceCamera = true
	ribbon.Transparency = NumberSequence.new(0.25, 1)
	ribbon.WidthScale = NumberSequence.new(1, 0.15)
	ribbon.Lifetime = 0.55
	ribbon.Parent = egg
	table.insert(lit, ribbon)
	return function()
		for _, item in lit do
			item.Enabled = false
			Debris:AddItem(item, 1)
		end
		Debris:AddItem(top, 1)
		Debris:AddItem(bottom, 1)
	end
end

local bonusShown = false
local function showBonus(visible: boolean)
	if visible ~= bonusShown then
		bonusShown = visible
		ui.showMeteorBonus(visible)
	end
end

-- WORLD TEXT --------------------------------------------------------------------
-- The map's floating signs clutter the close-ups. Shrinking MaxDistance hides
-- them without touching Enabled, which the server switches when players come
-- and go. The old distances are kept, also for signs that stream out meanwhile.
local HIDDEN = 0.05
local signs: { [BillboardGui]: number } = {}
local signLink: RBXScriptConnection? = nil
local function hideSign(item: Instance)
	if item:IsA("BillboardGui") then
		if not signs[item] then
			signs[item] = item.MaxDistance
		end
		item.MaxDistance = HIDDEN
	end
end
local function showSigns()
	if signLink then
		signLink:Disconnect()
		signLink = nil
	end
	for sign, distance in signs do
		sign.MaxDistance = distance
	end
	table.clear(signs)
end
local function hideSigns()
	showSigns()
	local map = workspace:FindFirstChild("YeetMap")
	if map then
		signLink = map.DescendantAdded:Connect(hideSign)
		for _, item in map:GetDescendants() do
			hideSign(item)
		end
	end
end

Flight.hideSigns, Flight.showSigns = hideSigns, showSigns

local function restoreCamera()
	Flight.active = false
	HatchCamera.letGo()
	local camera = workspace.CurrentCamera :: Camera
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = BASE_FOV
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	if root then
		-- Come back looking at the pen, where the pet needs to go.
		camera.CFrame = CFrame.lookAt(root.Position + Vector3.new(14, 9, 0), root.Position)
	end
	-- A tween, so it also replaces any tint tween still running.
	TweenService:Create(tint, TweenInfo.new(0.15), { TintColor = WHITE, Saturation = 0 }):Play()
	VFX.speedLines(0, WHITE, 0)
	Audio.wind(0)
	ui.setFlight(false)
end

-- Ends our own show. The last shot stays up until the server has moved us to
-- our pen, so nobody sees the empty launch pad in between.
local function handBack()
	GuiService.TouchControlsEnabled = true
	local ok, problem = pcall(reveal.finish)
	if not ok then
		warn("[Flight] " .. tostring(problem))
	end
	if anchoredRoot then
		anchoredRoot.Anchored = false
		anchoredRoot = nil
	end
	ReplicatedStorage.Remotes.RevealDone:FireServer()
	local waited = 0
	while waited < 1 do
		waited += RunService.RenderStepped:Wait()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and root.Position.X <= GameConfig.Hub.ReturnX + 6 then
			break
		end
	end
	showSigns()
	restoreCamera()
end

-- THE SHOW ---------------------------------------------------------------------
-- Everything it builds goes in `stage`, which the caller always destroys.
local function runFlight(info: any, stage: Folder)
	local isMine = info.UserId == player.UserId
	local trailConfig = GameConfig.getTrail(info.Trail)
	local quality = if isMine then 1 else OTHERS
	-- Sideways offsets point to the middle of the canyon, away from the walls.
	local side = if info.Origin.Z > 0 then -1 else 1
	local function worthIt(position: Vector3): boolean
		return isMine or ((workspace.CurrentCamera :: Camera).CFrame.Position - position).Magnitude < OTHERS_RANGE
	end

	local egg: BasePart = PetFactory.createEgg(GameConfig.Biomes[1].Egg, 1)
	-- The egg starts where the bands held it and whips through the slingshot.
	local start = Vector3.new(0, 0, info.Origin.Z) + Launch.LoadedAt + Launch.PullBack * info.Charge
	egg.Position = start
	local ribbon, light = addTrail(egg, trailConfig)
	egg.Parent = stage
	local wake: any = if isMine then VFX.wake(egg, stage, trailConfig.Colors) else nil
	local slingTrail = SlingshotView.decorate(egg, info.Slingshot)
	local power = (Launch.Power[info.Grade] or 1) * (if isMine then 1 else 0.5)

	-- A tiny throw is drawn a little longer than it scored, so the egg always
	-- clears the platform's edge instead of coming down inside it.
	local stretch = math.max(1, (GameConfig.PlatformEdge + 4) / GameConfig.toX(info.First))
	local studs = GameConfig.toX(info.First) * stretch
	-- THE RELEASE: the bands let go
	if isMine then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root.Anchored = true
			anchoredRoot = root
		end
		ui.togglePanel(nil)
		-- Before begin, which hides the distance again until the egg really flies.
		ui.setFlight(true)
		ui.setBiome(GameConfig.Biomes[1])
		local gradeColors = {
			["PERFECT!"] = Color3.fromRGB(140, 255, 120), ["CLEAN!"] = Color3.fromRGB(190, 255, 180),
			["OVERCHARGED!"] = Color3.fromRGB(255, 80, 60), ["FRAME PERFECT!"] = Color3.fromRGB(255, 220, 40),
		}
		ui.callout(info.Grade, gradeColors[info.Grade] or Color3.fromRGB(215, 215, 225))
		local strong = info.Grade == "OVERCHARGED!" or info.Grade == "FRAME PERFECT!"
		setShake(if strong then 3.4 else 2.4)
		if mayFlash() then
			VFX.bloom(if strong then 0.7 else 0.45, 0.4)
			flash(trailConfig.Colors[1]:Lerp(WHITE, 0.6), 0.45, 0.35)
		end
		GuiService.TouchControlsEnabled = false
		reveal.begin(info)
		hideSigns()
	end
	if worthIt(info.Origin) then
		VFX.launch(info.Origin, trailConfig.Colors[1], power, not isMine)
	end
	PadFX.launch(info.Origin, power, isMine)
	-- This also plays the slingshot's own release sound.
	SlingshotView.launch(info.Origin.Z, info.Slingshot, power, isMine, info.Charge)

	-- THE DICE: time stands still with the egg in the air. Others only see the launch.
	if isMine then
		local frozen = Instance.new("Folder")
		frozen.Name = "Dice"
		frozen.Parent = stage
		-- Short of where it lands, so a tiny throw never flies backwards.
		local hang = Vector3.new(math.min(HANG.X, studs * 0.6), HANG.Y, info.Origin.Z)
		DiceShow.play(info, frozen, reveal, { Egg = egg, From = start, Hang = hang, Side = side })
		start = egg.Position
		frozen:Destroy()
		showSigns()
		-- Time goes on: the egg blasts away down the lane.
		VFX.streaks(start, trailConfig.Colors[1], 24, 110, 2.4)
		if mayFlash() then
			VFX.bloom(0.3, 0.3)
		end
		setShake(2.4)
		Audio.play("Whoosh", 1.1, 1)
	end
	-- Phones and reduced motion get fewer particles.
	local amount = quality * HatchCamera.detail()
	local stopFire: (() -> ())? = nil
	if info.Meteor then
		stopFire = fireTrail(egg, amount, side)
		if worthIt(start) then
			burst(start, FLAME, 40 * amount, 55, 3, "Fire")
		end
		if isMine then
			showBonus(true)
			Audio.cue("MeteorLaunch")
		end
	end

	-- FLIGHT
	local legs = buildPath(info, stretch)
	local wallX = END_X
	local legIndex, legTime = 1, 0
	local elapsed, hold = 0, if isMine then 0 else Launch.ReleaseHold -- ours has just stood still long enough
	local debt = 0 -- hitstop time still to catch up, so the flight keeps its length
	local biomeIndex = 1
	local shape = newShape(egg)
	local since, held, strength, rate = math.huge, 0, 0, 1 -- the last bounce, for flatAt
	local hitPad: (() -> ())? = nil -- the pad waiting for the egg
	local lastX, fast = start.X, 0
	-- Every release gets a rush of speed, then real speed takes over. So does a bounce.
	local kick, kickAt = math.min(power * 0.6, 1), 0
	local rush = kick
	local fov = HatchCamera.fov()
	local quietUntil = 0 -- MEGA BOUNCE! stays up through the gates it flies through

	-- The egg touches down on pad `index` and springs off along `leg`.
	local function bounce(index: number, leg: Leg)
		local mega = leg.Mega
		since, held = 0, if mega then 0.2 else 0.08
		hold = math.max(hold, held)
		strength = if mega then 0.52 else 0.35 + index * 0.03
		rate = if mega then 15 else 17 + index * 1.5
		kick, kickAt = if mega then 1 else 0.35 + index * 0.1, elapsed
		if hitPad then
			hitPad()
			hitPad = nil
		end
		local color = if mega then GOLD else GREENS[math.min(index, #GREENS)]
		local spot = egg.Position
		local ring = floorAt(spot) + Vector3.new(0, PAD, 0)
		if worthIt(spot) then
			burst(spot, color, (if mega then 130 else 45 + index * 15) * amount, if mega then 95 else 52 + index * 8, if mega then 3.4 else 2.2 + index * 0.2)
			VFX.shock(ring, color, if mega then 80 else 36 + index * 6, if mega then 0.8 else 0.6, if mega then 6 else 4)
			VFX.shards(spot, { color, WHITE, Color3.fromRGB(255, 226, 60) }, math.floor((if mega then 70 else 18 + index * 6) * amount), if mega then 85 else 60, if mega then 2 else 1.5, { Drift = Vector3.new(40, if mega then 34 else 14, 0) })
		end
		if not isMine then
			return
		end
		VFX.shock(ring, WHITE, if mega then 50 else 22 + index * 4, 0.45, if mega then 4 else 2.5)
		setShake(if mega then 5.5 else 2.4 + index * 0.4)
		if mayFlash() then
			VFX.bloom(if mega then 1.1 else 0.4 + index * 0.12, 0.45)
			if mega then
				flash(GOLD, 0.35, 0.4)
			end
		end
		if mega then
			VFX.streaks(spot, PALE_GOLD, 40 * amount, 170, 4)
			ui.callout("MEGA BOUNCE!", Color3.fromRGB(255, 214, 50), 0.9)
			quietUntil = os.clock() + 1
			Audio.cue("MegaBounce")
		else
			Audio.cue("Bounce", index)
		end
		if leg.To > leg.From then -- not at the very end of the lane, where it only bounces on the spot
			ui.showBounce(index, leg.To - leg.From, mega)
		end
	end

	while true do
		local dt = tick()
		local leg = legs[legIndex]
		since += dt
		if hold > 0 then
			hold -= dt
			debt += dt
		else
			local extra = math.min(debt, dt * 0.6)
			debt -= extra
			legTime = math.min(legTime + dt + extra, leg.Time)
			elapsed += dt + extra
		end

		local x, y, roll = alongLeg(leg, legIndex == 1, legTime / leg.Time)
		local meters = if legTime >= leg.Time then leg.To else GameConfig.toMeters(x / stretch)
		local after = legs[legIndex + 1]
		if after and not hitPad and leg.Time - legTime < PAD_LEAD then
			local padX = math.min(leg.ToX, wallX)
			if worthIt(Vector3.new(padX, y, info.Origin.Z)) then
				hitPad = bouncePad(padX, info.Origin.Z, legIndex, after.Mega, stage)
			end
		end

		local position = Vector3.new(math.min(x, wallX), y, info.Origin.Z)
		if elapsed < Launch.ReleaseTime then
			position = start:Lerp(position, (elapsed / Launch.ReleaseTime) ^ 2)
		end
		if hold <= 0 then -- keep the FOV kick through hitstop
			local speed = (position.X - lastX) / math.max(dt, 1 / 1000)
			fast += (math.clamp(speed / Launch.FullSpeed, 0, 1) - fast) * ease(dt, 8)
		end
		lastX = position.X
		shape.set(flatAt(since, held, strength, rate))
		egg.CFrame = CFrame.new(position - Vector3.new(0, shape.sink(), 0)) * CFrame.Angles(0, 0, roll)
		if wake then
			wake.update(position, elapsed, fast)
		end

		local index = GameConfig.getBiomeIndex(meters)
		if index > biomeIndex then
			biomeIndex = index
			local biome = GameConfig.Biomes[index]
			shape.change(index)
			-- The trail gets hotter with every gate.
			ribbon.Lifetime = 0.35 + 0.12 * index
			ribbon.Color = ColorSequence.new(trailConfig.Colors[1], biome.Glow)
			light.Color, light.Range = biome.Glow, 24 + index * 6
			local near = worthIt(position)
			local lit = near and mayFlash()
			if lit then
				VFX.gate(position, biome.Glow, index, quality)
			elseif near then -- the same without its light and lightning
				VFX.shock(CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2), biome.Glow, 78, 0.55, 5)
				burst(position, biome.Glow, 80 * quality, 110, 3.4)
				VFX.streaks(position, biome.Glow, 50 * quality, 240, 5)
			end
			if isMine then
				wake.setBiome(index, biome.Glow)
				hold = math.max(hold, 0.055)
				setShake(2.6 + index * 0.4)
				ui.setBiome(biome)
				if os.clock() >= quietUntil then
					ui.callout(string.upper(biome.Name) .. "!", biome.Glow, 0.55)
				end
				if lit then
					VFX.bloom(0.8 + index * 0.15, 0.5)
					flash(biome.Glow, 0.35, 0.35)
				end
				TweenService:Create(tint, TweenInfo.new(0.4), { TintColor = biome.Tint }):Play()
				Audio.play("Whoosh", 0.8 + index * 0.1, 0.8)
			end
		end

		if isMine then
			ui.setDistance(meters)
			local goal = math.max(fast, kick * (1 - math.min((elapsed - kickAt) / Launch.KickTime, 1)))
			rush += (goal - rush) * ease(dt, 14) -- eased, or a bounce would jerk the camera back
			Audio.wind(Launch.WindIdle + (1 - Launch.WindIdle) * rush)
			local eye = position + Vector3.new(-Launch.CameraBack - rush * Launch.CameraBackFast, Launch.CameraUp + rush * 3, Launch.CameraSide * side)
			-- Never behind the launch pad: the training pad's dumbbell stands there.
			eye = keepClear(Vector3.new(math.max(eye.X, -26), math.max(eye.Y, 6), eye.Z))
			local wide = if VFX.calm() then Launch.CalmFov else Launch.FlightFov + (Launch.FastFov - Launch.FlightFov) * rush
			fov += (wide - fov) * ease(dt, 9)
			-- A clean cut from the shot of the dice: turning round this fast is dizzying.
			cutTo(CFrame.lookAt(eye, position + Vector3.new(16, 0, 0)), fov, dt)
			VFX.speedLines(rush, GameConfig.Biomes[biomeIndex].Glow, dt)
		end

		if legTime >= leg.Time then
			if not after then
				break
			end
			bounce(legIndex, after)
			legIndex, legTime = legIndex + 1, 0
		end
	end

	-- LANDING: the rest is the hatch, which needs the egg at its own size.
	shape.set(0)
	if stopFire then
		stopFire()
	end
	if wake then
		wake.stop()
	end
	slingTrail.stop()
	ribbon.Enabled = false
	light.Brightness, light.Range = 0.8, 24
	if isMine then
		showBonus(false)
		VFX.speedLines(0, WHITE, 0)
		hideSigns()
	end
	Hatch.play(isMine, {
		Info = info, Stage = stage, Egg = egg, Light = light, BiomeIndex = biomeIndex, Side = side,
		X = legs[#legs].ToX, WallX = wallX,
	})
end

-- Plays one launch from start to end. Runs for every player's launches; only
-- our own takes the camera and tells the server when it is over.
function Flight.play(info: any)
	local isMine = info.UserId == player.UserId
	if isMine then
		Flight.active = true
		Hatch.takeCamera()
	end
	local stage = Instance.new("Folder")
	stage.Name = "Flight"
	stage.Parent = effects
	local ok, problem = pcall(runFlight, info, stage)
	if not ok then
		warn("[Flight] " .. tostring(problem))
	end
	Hatch.clear(stage)
	if isMine then
		pcall(showBonus, false) -- also after an error; it must never keep the player here
		handBack()
	end
	stage:Destroy()
end

function Flight.start(givenUi: any)
	ui, reveal = givenUi, givenUi.reveal
	Hatch.start(ui)
	-- The first time an egg takes on another biome's shape, Roblox prepares that
	-- mesh for a quarter of a second. Do it now, not at the biome's border. It
	-- only counts for an egg in the world, so this one hides under the map.
	task.spawn(function()
		local egg = PetFactory.createEgg(GameConfig.Biomes[1].Egg, 1)
		egg.Position = Vector3.new(0, -80, 0)
		egg.Parent = effects
		-- A mesh that has not arrived yet does not count, so fetch them first.
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local eggs = assets and assets:FindFirstChild("Eggs")
		if eggs then
			ContentProvider:PreloadAsync({ eggs })
		end
		for index = 2, #GameConfig.Biomes do
			PetFactory.setEggBiome(egg, index)
			task.wait()
		end
		egg:Destroy()
	end)
end

return Flight
