--!strict
-- Flight: from letting go of the slingshot to the landing: the slow-motion
-- release and the flight. DieShow rolls the die in the middle of the release and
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
local HatchConfig = require(Modules:WaitForChild("HatchConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local PadFX = require(script.Parent:WaitForChild("PadFX"))
local SlingshotView = require(script.Parent:WaitForChild("SlingshotView"))
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local DieShow = require(script.Parent:WaitForChild("DieShow"))
local Hatch = require(script.Parent:WaitForChild("Hatch"))

local Flight = {}
Flight.active = false -- true while our own launch owns the camera

local player = Players.LocalPlayer
local Launch = GameConfig.Launch
local METERS = GameConfig.MetersPerStud
local BASE_FOV = 70
local WHITE = Color3.new(1, 1, 1)

-- Other players' launches: a lighter show.
local OTHERS = 0.4 -- effect quality
local OTHERS_RANGE = 450 -- studs from the camera; further away the big effects are skipped

local CREEP_LEFT = 0.65 -- share of the pull still in the bands when the slow motion ends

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
local during, tick, ease, cutTo = HatchCamera.during, HatchCamera.tick, HatchCamera.ease, HatchCamera.cutTo
local setShake, keepClear = HatchCamera.setShake, HatchCamera.keepClear
local function flash(color: Color3, strength: number, duration: number)
	ui.flash(color, if VFX.calm() then strength * 0.25 else strength, duration)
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

local function bouncePad(position: Vector3, stage: Instance)
	local pad = Instance.new("Part")
	pad.Name = "BouncePad"
	pad.Shape = Enum.PartType.Cylinder
	pad.Material = Enum.Material.Neon
	pad.Color = Color3.fromRGB(90, 255, 120)
	pad.Anchored, pad.CanCollide, pad.CanQuery = true, false, false
	pad.Size = Vector3.new(1.2, 4, 4)
	pad.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	pad.Parent = stage
	TweenService:Create(pad, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Size = Vector3.new(1.2, 20, 20) }):Play()
	Debris:AddItem(pad, 2.5)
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

-- PIECES -----------------------------------------------------------------------
-- A part that is only there to be looked at.
local function prop(size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Material, part.Color, part.Size = material, color, size
	return part
end

-- The release, frozen in time: sparks and ribbons of light that open slowly
-- around the slingshot. Returns set(progress 0..1).
local function slowBurst(center: Vector3, colors: { Color3 }, stage: Instance): (number) -> ()
	local core = prop(Vector3.one, WHITE, Enum.Material.Neon)
	core.Transparency = 1
	core.CFrame = CFrame.new(center)
	local light = Instance.new("PointLight")
	light.Color, light.Range = colors[1], 26
	light.Parent = core
	local arcs: { any } = {}
	for index = 1, 3 do
		local from, to = Instance.new("Attachment"), Instance.new("Attachment")
		from.Parent, to.Parent = core, core
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = from, to
		beam.Color = ColorSequence.new(WHITE, colors[index % 2 + 1])
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 1, 0, 2
		beam.FaceCamera = true
		beam.Segments = 20
		beam.Parent = core
		arcs[index] = { From = from, To = to, Beam = beam, Turn = index * 2.1, Reach = 2.5 + index * 2 }
	end
	local sparks: { any } = {}
	for index = 1, 16 do
		local spark = prop(Vector3.one * (0.25 + math.random() * 0.4), if index % 3 == 0 then WHITE else colors[index % 2 + 1], Enum.Material.Neon)
		spark.CFrame = core.CFrame
		spark.Parent = stage
		local way = Vector3.new(math.random() * 1.4 - 0.4, math.random() * 1.6 - 0.6, math.random() * 2 - 1)
		sparks[index] = { Part = spark, Way = way * (4 + math.random() * 5), Turn = math.random() * 6 }
	end
	core.Parent = stage
	return function(progress: number)
		local open = 1 - (1 - progress) ^ 3
		light.Brightness = 1.3 * (1 - progress) + 0.3
		for _, arc in arcs do
			-- A half circle around the lane's direction, from one end to the other.
			local radius = 1 + arc.Reach * open
			local angle = arc.Turn + open * 2.4
			local out = Vector3.new(0, math.cos(angle), math.sin(angle))
			local along = Vector3.new(0, -math.sin(angle), math.cos(angle))
			arc.From.CFrame = CFrame.fromMatrix(out * radius, along, Vector3.xAxis)
			arc.To.CFrame = CFrame.fromMatrix(-out * radius, -along, Vector3.xAxis)
			arc.Beam.CurveSize0, arc.Beam.CurveSize1 = radius * 4 / 3, radius * 4 / 3
			arc.Beam.Width0, arc.Beam.Width1 = 0.1, 1.3 * (1 - progress * 0.6)
			arc.Beam.Transparency = NumberSequence.new(1, 0.1 + 0.9 * progress ^ 3)
		end
		for _, spark in sparks do
			local turn = spark.Turn + progress * 1.5
			spark.Part.CFrame = CFrame.new(center + spark.Way * (0.15 + 0.85 * open)) * CFrame.Angles(turn, turn * 0.7, 0)
		end
	end
end

-- THE SHOW ---------------------------------------------------------------------
-- Slow motion: light opens up around the slingshot and the egg creeps forward in
-- its bands. The die rolls in the middle of it. The egg stays on the line of the
-- pull, because SlingshotView keeps the bands taut on it until
-- SlingshotView.launch. Returns where the egg ends up.
local function slowRelease(egg: BasePart, wake: any, info: any, side: number, colors: { Color3 }, stage: Instance): Vector3
	local lane = Vector3.new(0, 0, info.Origin.Z)
	local loaded, pull = lane + Launch.LoadedAt, Launch.PullBack * info.Charge
	local set = slowBurst(loaded, colors, stage)
	local before, after = HatchConfig.Die.Before, HatchConfig.Die.After
	local passed = 0
	local function creep(seconds: number)
		during(seconds, function(dt)
			passed += dt
			local s = math.min(passed / (before + after), 1)
			local position = loaded + pull * (1 - (1 - CREEP_LEFT) * s)
			egg.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, -passed * 0.8)
			wake.update(position, passed * 0.3, 0)
			set(s)
			-- From down the lane, because the pad's spikes stand on both sides. It
			-- looks between the arms at the egg and the player behind it.
			local eye = lane + Vector3.new(19 - 5 * s, 8.5 - s, side * 5)
			cutTo(CFrame.lookAt(eye, lane + Vector3.new(-4, 5.4, 0)), 48 - 4 * s, dt)
		end)
	end
	creep(before)
	ui.callout("", WHITE, 0) -- the grade of the throw makes way for the die
	DieShow.play(info, stage, reveal)
	creep(after)
	return egg.Position
end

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

	-- SLOW MOTION, then the release
	local charge: number = info.Charge -- what is left of the pull at the release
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
		setShake(1.4)
		VFX.bloom(0.15, 0.4)
		flash(trailConfig.Colors[1]:Lerp(WHITE, 0.6), 0.45, 0.35)
		GuiService.TouchControlsEnabled = false
		reveal.begin(info)
		local loaded = Vector3.new(0, 0, info.Origin.Z) + Launch.LoadedAt
		VFX.streaks(loaded, trailConfig.Colors[1], 24, 70, 2.2)
		VFX.shock(CFrame.new(loaded) * CFrame.Angles(0, 0, math.pi / 2), WHITE, 12, 0.5, 1.6)
		local slow = Instance.new("Folder")
		slow.Name = "SlowMotion"
		slow.Parent = stage
		hideSigns()
		start = slowRelease(egg, wake, info, side, trailConfig.Colors, slow)
		showSigns()
		slow:Destroy()
		charge *= CREEP_LEFT
		-- Time snaps back to normal and the bands let go.
		VFX.bloom(if strong then 0.7 else 0.45, 0.4)
		setShake(if strong then 3.4 else 2.4)
	end
	if worthIt(info.Origin) then
		VFX.launch(info.Origin, trailConfig.Colors[1], power)
	end
	PadFX.launch(info.Origin, power, isMine)
	-- This also plays the slingshot's own release sound.
	SlingshotView.launch(info.Origin.Z, info.Slingshot, power, isMine, charge)

	-- FLIGHT
	-- A tiny throw is drawn a little longer than it scored, so the egg always
	-- clears the platform's edge instead of hatching inside it.
	local edge = GameConfig.PlatformEdge
	local perMeter = math.max(1 / METERS, (edge + 4) / info.Total)
	local studs = info.First * perMeter
	local peak = math.min(Launch.ArcBase + studs * Launch.ArcGrow, Launch.ArcMax)
	local bounceTime = if info.Bounced then Launch.BounceTime else 0
	local duration = info.FlightTime + bounceTime
	local elapsed, hold = 0, Launch.ReleaseHold -- a beat of hitstop on release
	local biomeIndex, bouncedYet, padShown = 1, false, false
	local debt = 0 -- hitstop time still to catch up, so the flight keeps its length
	local lastX, fast = start.X, 0
	local fov = HatchCamera.fov()
	-- Heights of an egg resting on the ground at the first and the last landing.
	local firstGround = GameConfig.getGroundY(studs) + 2.2
	local ground = GameConfig.getGroundY(info.Total * perMeter) + 2.2
	local wallX = GameConfig.MaxDistance / METERS - 10 -- stop short of the end wall

	while elapsed < duration do
		local dt = tick()
		if hold > 0 then
			hold -= dt
			debt += dt
		else
			local extra = math.min(debt, dt * 0.6)
			debt -= extra
			elapsed = math.min(elapsed + dt + extra, duration)
		end

		local meters, y
		if elapsed < info.FlightTime then
			local s = elapsed / info.FlightTime
			meters = info.First * (1 - (1 - s) ^ Launch.FlightEase)
			y = info.Origin.Y * (1 - s) + firstGround * s + 4 * peak * s * (1 - s)
			if info.Bounced and s > 0.86 and not padShown then
				padShown = true
				bouncePad(Vector3.new(studs, firstGround - 1.6, info.Origin.Z), stage)
			end
		else
			local s = if bounceTime > 0 then (elapsed - info.FlightTime) / bounceTime else 1
			meters = info.First + (info.Total - info.First) * s
			y = firstGround + (ground - firstGround) * s + 4 * math.max(peak * 0.45, 10) * s * (1 - s)
			if info.Bounced and not bouncedYet then
				bouncedYet = true
				hold = 0.09
				local spot = Vector3.new(studs, firstGround - 1.2, info.Origin.Z)
				local green = Color3.fromRGB(90, 255, 120)
				if worthIt(spot) then
					burst(spot, green, 90 * quality, 65, 2.6)
					VFX.shock(floorAt(spot), green, 46, 0.6, 4)
					VFX.shock(floorAt(spot), WHITE, 28, 0.45, 2.5)
					VFX.shards(spot, { green, WHITE, Color3.fromRGB(255, 226, 60) }, math.floor(34 * quality), 60, 1.6, { Drift = Vector3.new(40, 14, 0) })
				end
				if isMine then
					setShake(3.8)
					VFX.bloom(1, 0.45)
					ui.callout("LUCKY RE-BOUNCE!", Color3.fromRGB(110, 255, 130), 0.7)
					Audio.play("Land", 1.5, 1)
					Audio.play("Whoosh", 1.4, 1)
				end
			end
		end

		local position = Vector3.new(math.min(meters * perMeter, wallX), y, info.Origin.Z)
		if elapsed < Launch.ReleaseTime then
			position = start:Lerp(position, (elapsed / Launch.ReleaseTime) ^ 2)
		end
		if hold <= 0 then -- keep the FOV kick through hitstop
			local speed = (position.X - lastX) / math.max(dt, 1 / 1000)
			fast += (math.clamp(speed / Launch.FullSpeed, 0, 1) - fast) * ease(dt, 8)
		end
		lastX = position.X
		egg.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, -elapsed * 11)
		if wake then
			wake.update(position, elapsed, fast)
		end

		local index = GameConfig.getBiomeIndex(meters)
		if index > biomeIndex then
			biomeIndex = index
			local biome = GameConfig.Biomes[index]
			PetFactory.setEggBiome(egg, index)
			-- The trail gets hotter with every gate.
			ribbon.Lifetime = 0.35 + 0.12 * index
			ribbon.Color = ColorSequence.new(trailConfig.Colors[1], biome.Glow)
			light.Color, light.Range = biome.Glow, 24 + index * 6
			if worthIt(position) then
				VFX.gate(position, biome.Glow, index, quality)
			end
			if isMine then
				wake.setBiome(index, biome.Glow)
				hold = math.max(hold, 0.055)
				setShake(2.6 + index * 0.4)
				VFX.bloom(0.8 + index * 0.15, 0.5)
				ui.setBiome(biome)
				ui.callout(string.upper(biome.Name) .. "!", biome.Glow, 0.55)
				flash(biome.Glow, 0.35, 0.35)
				TweenService:Create(tint, TweenInfo.new(0.4), { TintColor = biome.Tint }):Play()
				Audio.play("Whoosh", 0.8 + index * 0.1, 0.8)
			end
		end

		if isMine then
			ui.setDistance(meters)
			-- Every release gets a rush of speed, then real speed takes over.
			local rush = math.max(fast, math.min(power * 0.6, 1) * (1 - math.min(elapsed / Launch.KickTime, 1)))
			Audio.wind(Launch.WindIdle + (1 - Launch.WindIdle) * rush)
			local eye = position + Vector3.new(-Launch.CameraBack - rush * Launch.CameraBackFast, Launch.CameraUp + rush * 3, Launch.CameraSide * side)
			-- Never behind the launch pad: the training pad's dumbbell stands there.
			eye = keepClear(Vector3.new(math.max(eye.X, -26), math.max(eye.Y, 6), eye.Z))
			local wide = if VFX.calm() then Launch.CalmFov else Launch.FlightFov + (Launch.FastFov - Launch.FlightFov) * rush
			fov += (wide - fov) * ease(dt, 9)
			-- A clean cut from the slow-motion shot: turning round this fast is dizzying.
			cutTo(CFrame.lookAt(eye, position + Vector3.new(16, 0, 0)), fov, dt)
			VFX.speedLines(rush, GameConfig.Biomes[biomeIndex].Glow, dt)
		end
	end

	-- LANDING: the rest is the hatch.
	if wake then
		wake.stop()
	end
	slingTrail.stop()
	ribbon.Enabled = false
	light.Brightness, light.Range = 0.8, 24
	if isMine then
		VFX.speedLines(0, WHITE, 0)
		hideSigns()
	end
	Hatch.play(isMine, {
		Info = info, Stage = stage, Egg = egg, Light = light, BiomeIndex = biomeIndex, Side = side,
		X = info.Total * perMeter, WallX = wallX,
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
