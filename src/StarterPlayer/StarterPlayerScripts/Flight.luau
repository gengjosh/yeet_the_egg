--!strict
-- Flight: everything between letting go of the slingshot and "Click to continue":
-- the cinematic camera, the flight, the landing and the hatch. The server has
-- already decided it all; this only plays it. See docs/AGENTS.md.
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))
local BiomeConfig = require(Modules:WaitForChild("BiomeConfig"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local PadFX = require(script.Parent:WaitForChild("PadFX"))
local SlingshotView = require(script.Parent:WaitForChild("SlingshotView"))

local Flight = {}
Flight.active = false -- true while our own launch owns the camera

local player = Players.LocalPlayer
local Launch = GameConfig.Launch
local METERS = GameConfig.MetersPerStud
local BASE_FOV = 70
local WHITE = Color3.new(1, 1, 1)
local OTHERS = 0.4 -- effect quality for other players' flights
local GROW_FROM, GROW_TIME = 0.05, 0.75 -- a hatched giant's burst up to full size
local FACE_CAMERA = math.rad(90) -- pets face -Z; this turns them toward the launch line

local ui: any = nil
local reveal: any = nil
local anchoredRoot: BasePart? = nil
local shake = 0

local effects = Instance.new("Folder")
effects.Name = "FlightEffects"
effects.Parent = workspace

local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "FlightTint"
tint.Parent = Lighting

local burst = VFX.burst
-- Reduced-motion players get a hint of shake and soft flashes only.
local function setShake(amount: number)
	shake = if VFX.calm() then amount * 0.12 else amount
end
local function flash(color: Color3, strength: number, duration: number)
	ui.flash(color, if VFX.calm() then strength * 0.25 else strength, duration)
end
local function floorAt(position: Vector3): CFrame
	return CFrame.new(position.X, GameConfig.getGroundY(position.X) + 0.7, position.Z)
end

-- Waits a frame. Our own launch runs faster in fast mode and while clicking.
local ownThread: thread? = nil
local function tick(): number
	local dt = RunService.RenderStepped:Wait()
	if coroutine.running() == ownThread then
		dt *= reveal.speed()
		reveal.step(dt)
	end
	return dt
end
local function pause(seconds: number)
	while seconds > 0 do
		seconds -= tick()
	end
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

local function bouncePad(position: Vector3)
	local pad = Instance.new("Part")
	pad.Name = "BouncePad"
	pad.Shape = Enum.PartType.Cylinder
	pad.Material = Enum.Material.Neon
	pad.Color = Color3.fromRGB(90, 255, 120)
	pad.Anchored, pad.CanCollide, pad.CanQuery = true, false, false
	pad.Size = Vector3.new(1.2, 4, 4)
	pad.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	pad.Parent = effects
	TweenService:Create(pad, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Size = Vector3.new(1.2, 20, 20) }):Play()
	Debris:AddItem(pad, 2.5)
end

-- Frame-rate independent lerp amount.
local function ease(dt: number, rate: number): number
	return 1 - math.exp(-dt * rate)
end

local function aimCamera(cframe: CFrame, fov: number?)
	local camera = workspace.CurrentCamera :: Camera
	-- Respawning mid-flight hands the camera back to the default scripts.
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	camera.CFrame = cframe
	if fov then
		camera.FieldOfView = fov
	end
end

local function restoreCamera()
	Flight.active = false
	if anchoredRoot then
		anchoredRoot.Anchored = false
		anchoredRoot = nil
	end
	VFX.speedLines(0, WHITE, 0)
	Audio.wind(0)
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
	ui.setFlight(false)
	reveal.finish()
end

local CRACK_TIME = 0.9

-- A dent and a ring of thrown-up earth where the egg came down.
local function crater(position: Vector3, color: Color3, size: number, stage: Instance)
	local floor = GameConfig.getGroundY(position.X)
	local dark = color:Lerp(Color3.new(0, 0, 0), 0.45)
	local function piece(shape: Enum.PartType, cframe: CFrame, full: Vector3, tone: Color3)
		local part = Instance.new("Part")
		part.Shape = shape
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material = Enum.Material.SmoothPlastic
		part.Color, part.CFrame, part.Size = tone, cframe, full * 0.3
		part.Parent = stage
		TweenService:Create(part, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = full }):Play()
	end
	piece(Enum.PartType.Cylinder, CFrame.new(position.X, floor + 0.05, position.Z) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(0.2, size * 1.7, size * 1.7), dark)
	for index = 1, 9 do
		local angle = index / 9 * math.pi * 2 + math.random() * 0.3
		local chunk = size * (0.16 + math.random() * 0.12)
		local spot = CFrame.new(position.X + math.cos(angle) * size * 0.95, floor + chunk * 0.25, position.Z + math.sin(angle) * size * 0.95)
		piece(Enum.PartType.Block, spot * CFrame.Angles(0, -angle, 0.5), Vector3.one * chunk, if index % 2 == 0 then color else dark)
	end
end

-- Everything it builds goes in `stage`, which the caller always destroys.
-- Returns true once the hatch has been shown.
local function runFlight(info: any, stage: Folder): boolean
	local isMine = info.UserId == player.UserId
	local camera = workspace.CurrentCamera :: Camera
	local trailConfig = GameConfig.getTrail(info.Trail)
	local quality = if isMine then 1 else OTHERS
	local egg = PetFactory.createEgg(GameConfig.Biomes[1].Egg, 1)
	egg.Position = info.Origin
	local ribbon, light = addTrail(egg, trailConfig)
	egg.Parent = stage
	local wake = VFX.wake(egg, stage, trailConfig.Colors)

	if isMine then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root.Anchored = true
			anchoredRoot = root
		end
		ui.togglePanel(nil)
		ui.setFlight(true)
		ui.setBiome(GameConfig.Biomes[1])
		local gradeColors = {
			["PERFECT!"] = Color3.fromRGB(140, 255, 120), ["CLEAN!"] = Color3.fromRGB(190, 255, 180),
			["OVERCHARGED!"] = Color3.fromRGB(255, 80, 60), ["FRAME PERFECT!"] = Color3.fromRGB(255, 220, 40),
		}
		ui.callout(info.Grade, gradeColors[info.Grade] or Color3.fromRGB(215, 215, 225))
		local strong = info.Grade == "OVERCHARGED!" or info.Grade == "FRAME PERFECT!"
		setShake(if strong then 3.4 else 1.6)
		VFX.bloom(if strong then 0.7 else 0.25, 0.4)
		Audio.play("Whoosh", 0.8, 1)
		Audio.play("Boom", 1.8, 0.35)
	end
	local slingTrail = SlingshotView.decorate(egg, info.Slingshot)
	if isMine then
		reveal.begin(info)
		reveal.rollDie()
		pause(GameConfig.Reveal.Timing.Die)
	end
	local power = (Launch.Power[info.Grade] or 1) * (if isMine then 1 else 0.5)
	VFX.launch(info.Origin, trailConfig.Colors[1], power)
	PadFX.launch(info.Origin, power, isMine)
	SlingshotView.launch(info.Origin.Z, info.Slingshot, power, isMine, info.Charge)
	-- The egg starts where the bands held it and whips through the slingshot.
	local pulled = Vector3.new(0, 0, info.Origin.Z) + Launch.LoadedAt + Launch.PullBack * info.Charge
	local cameraFrom, fov = camera.CFrame, camera.FieldOfView
	egg.Position = pulled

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
	local debt = 0 -- hitstop time still to catch up, so we land with the server
	local lastX, fast = 0, 0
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
				bouncePad(Vector3.new(studs, firstGround - 1.6, info.Origin.Z))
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
				burst(spot, green, 90 * quality, 65, 2.6)
				VFX.shock(floorAt(spot), green, 46, 0.6, 4)
				VFX.shock(floorAt(spot), WHITE, 28, 0.45, 2.5)
				VFX.shards(spot, { green, WHITE, Color3.fromRGB(255, 226, 60) }, math.floor(34 * quality), 60, 1.6, { Drift = Vector3.new(40, 14, 0) })
				if isMine then
					setShake(3.8)
					VFX.bloom(1, 0.45)
					ui.callout("LUCKY RE-BOUNCE!", Color3.fromRGB(110, 255, 130), 0.7)
					Audio.play("Land", 1.5, 1)
					Audio.play("Whoosh", 1.4, 1)
				end
			end
		end

		local x = math.min(meters * perMeter, wallX)
		local position = Vector3.new(x, y, info.Origin.Z)
		if elapsed < Launch.ReleaseTime then
			position = pulled:Lerp(position, (elapsed / Launch.ReleaseTime) ^ 2)
			x = position.X
		end
		if hold <= 0 then -- keep the FOV kick through hitstop
			local speed = (x - lastX) / math.max(dt, 1 / 1000)
			fast += (math.clamp(speed / Launch.FullSpeed, 0, 1) - fast) * ease(dt, 8)
		end
		lastX = x
		egg.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, -elapsed * 11)
		wake.update(position, elapsed, fast)

		local index = GameConfig.getBiomeIndex(meters)
		if index > biomeIndex then
			biomeIndex = index
			local biome = GameConfig.Biomes[index]
			PetFactory.setEggBiome(egg, index)
			-- The trail gets hotter with every gate.
			ribbon.Lifetime = 0.35 + 0.12 * index
			ribbon.Color = ColorSequence.new(trailConfig.Colors[1], biome.Glow)
			wake.setBiome(index, biome.Glow)
			light.Color, light.Range = biome.Glow, 24 + index * 6
			VFX.gate(position, biome.Glow, index, quality)
			if isMine then
				hold = math.max(hold, 0.055)
				setShake(2.6 + index * 0.4)
				VFX.bloom(0.8 + index * 0.15, 0.5)
				ui.setBiome(biome)
				ui.callout(string.upper(biome.Name) .. "!", biome.Glow, 0.55)
				flash(biome.Glow, 0.35, 0.35)
				if index == #GameConfig.Biomes then
					VFX.glitch(0.55)
				end
				TweenService:Create(tint, TweenInfo.new(0.4), { TintColor = biome.Tint }):Play()
				Audio.play("Boom", 0.9 + index * 0.12, 0.6)
			end
		end

		if isMine then
			ui.setDistance(meters)
			-- Every release gets a rush of speed, then real speed takes over.
			local rush = math.max(fast, math.min(power * 0.6, 1) * (1 - math.min(elapsed / Launch.KickTime, 1)))
			Audio.wind(Launch.WindIdle + (1 - Launch.WindIdle) * rush)
			local eye = position + Vector3.new(-Launch.CameraBack - rush * Launch.CameraBackFast, Launch.CameraUp + rush * 3, Launch.CameraSide)
			eye = Vector3.new(eye.X, math.max(eye.Y, 6), eye.Z)
			local jitter = Vector3.new(math.noise(os.clock() * 30, 1), math.noise(os.clock() * 30, 2), math.noise(os.clock() * 30, 3)) * shake
			local wide = if VFX.calm() then Launch.CalmFov else Launch.FlightFov + (Launch.FastFov - Launch.FlightFov) * rush
			fov += (wide - fov) * ease(dt, 9)
			local whip = math.min(elapsed / Launch.CameraWhip, 1)
			local chase = CFrame.lookAt(eye + jitter, position + Vector3.new(16, 0, 0) + jitter * 0.5)
			aimCamera(cameraFrom:Lerp(chase, whip * whip * (3 - 2 * whip)), fov)
			VFX.speedLines(rush, GameConfig.Biomes[biomeIndex].Glow, dt)
			shake = math.max(shake - dt * 7, 0)
		end
	end

	-- LANDING + HATCH
	local landing = Vector3.new(math.min(info.Total * perMeter, wallX), ground, info.Origin.Z)
	-- Close to the platform the slingshots would block the view, so watch the
	-- hatch from down the lane instead: `back` flips the camera's side.
	local back = if landing.X < edge + 18 then -1 else 1
	local turn = if back < 0 then math.pi else 0
	egg.CFrame = CFrame.new(landing)
	wake.stop()
	slingTrail.stop()
	burst(landing, WHITE, 30 * quality, 30, 1.6)
	burst(landing - Vector3.new(0, 1.5, 0), Color3.fromRGB(235, 230, 245), 18 * quality, 22, 3.5, "Smoke")
	VFX.shock(floorAt(landing), GameConfig.Biomes[biomeIndex].Glow, 24, 0.5, 2)
	local groundColor = BiomeConfig.getStyle(biomeIndex).GroundA
	crater(landing, groundColor, Launch.CraterSize, stage)
	VFX.shards(landing, { groundColor, groundColor:Lerp(WHITE, 0.25) }, math.floor(20 * quality), 42, 1.5, { Material = Enum.Material.SmoothPlastic })
	if isMine then
		Audio.wind(0)
		Audio.play("Land", 0.8, 1)
		Audio.play("Boom", 1.1, 0.7)
		ui.setDistance(info.Total)
		setShake(Launch.LandShake)
		VFX.bloom(0.5, 0.3)
		VFX.speedLines(0, WHITE, 0)
		if info.NewBest then
			ui.setNewBest()
			ui.callout("NEW BEST!", Color3.fromRGB(255, 226, 60), 0.9)
			Audio.fanfare(5)
		elseif info.FirstThrow then
			ui.callout("BEGINNER'S LUCK!", Color3.fromRGB(140, 255, 120), 0.9)
			Audio.fanfare(4)
		end
	end
	-- A frozen beat with the egg squashed flat, then it springs back.
	local eggSize = egg.Size
	local function squash(amount: number)
		egg.Size = eggSize * Vector3.new(1 + amount * 0.35, 1 - amount * 0.45, 1 + amount * 0.35)
		egg.Position = landing - Vector3.new(0, eggSize.Y * amount * 0.225, 0)
	end
	squash(if VFX.calm() then 0.3 else 1)
	local frozen = 0
	while frozen < Launch.LandHold do
		frozen += tick()
	end
	squash(0)

	local wobble = 0
	while wobble < 0.55 do
		local dt = tick()
		wobble += dt
		egg.CFrame = CFrame.new(landing) * CFrame.Angles(0, 0, math.sin(wobble * 45) * 0.3)
		if isMine then
			local goal = CFrame.lookAt(landing + Vector3.new(-15 * back, 6, 9), landing + Vector3.new(0, 2, 0))
			aimCamera(camera.CFrame:Lerp(goal, ease(dt, 10)), camera.FieldOfView + (58 - camera.FieldOfView) * ease(dt, 8))
		end
	end

	local pet = info.Pet
	local tier = GameConfig.Tiers[pet.Tier]

	-- Light in the rarity colour splits the shell while the camera pushes in.
	local rays = Instance.new("Folder")
	rays.Name = "Rays"
	rays.Parent = stage
	local setCrack = VFX.crack(landing, tier.Color, rays, if isMine then 8 + tier.Rank else 5)
	if isMine then
		for index = 1, #info.Stages do
			reveal.showStage(index)
			pause(GameConfig.Reveal.Timing.Stage)
		end
		reveal.crack()
	end
	local cracking = 0
	while cracking < CRACK_TIME do
		local dt = tick()
		cracking += dt
		local s = math.min(cracking / CRACK_TIME, 1)
		setCrack(s)
		local rattle = (0.2 + s * 0.35) * (if VFX.calm() then 0.4 else 1)
		egg.CFrame = CFrame.new(landing + Vector3.new(0, s * s * 1.6, 0))
			* CFrame.Angles(math.sin(cracking * 53) * rattle * 0.6, 0, math.sin(cracking * (40 + s * 20)) * rattle)
		if isMine then
			setShake(s * 0.7)
			local jitter = Vector3.new(math.noise(os.clock() * 30, 1), math.noise(os.clock() * 30, 2), 0) * shake
			local goal = CFrame.lookAt(landing + Vector3.new(-15 * back, 6, 9) * (1 - s * 0.25), landing + Vector3.new(0, 1.5, 0))
			aimCamera(camera.CFrame:Lerp(goal, ease(dt, 10)) + jitter * 0.3, 58 - s * 14)
		end
	end
	rays:Destroy()
	egg:Destroy()

	local model = PetFactory.createPet(pet)
	local feet = Vector3.new(landing.X, GameConfig.getGroundY(landing.X), landing.Z)
	local rise = PetFactory.getHeight(pet)
	local base = CFrame.new(feet + Vector3.new(0, rise, 0))
	-- Giants start tiny and burst up to full size below. Animator only takes
	-- over once they stop growing, so it never learns a half-grown pose.
	local giant, height, fullScale = GameConfig.isGiant(pet), GameConfig.getPetHeight(pet), model:GetScale()
	model:SetAttribute("NoPop", true)
	if giant then
		model:RemoveTag("Pet")
		model:ScaleTo(fullScale * GROW_FROM)
		model:PivotTo(CFrame.new(feet + Vector3.new(0, rise * GROW_FROM, 0)) * CFrame.Angles(0, FACE_CAMERA, 0))
	else
		model:PivotTo(base * CFrame.Angles(0, math.rad(110) + turn, 0))
	end
	model.Parent = stage
	VFX.reveal(landing, tier.Color, tier.Rank, GameConfig.Biomes[biomeIndex].Egg, quality)

	if isMine then
		camera.FieldOfView = 64
		reveal.showCreature()
		VFX.bloom(0.4 + tier.Rank * 0.08, 0.35)
		Audio.play("Boom", 1.4, 0.5)
		Audio.fanfare(tier.Rank + 2)
		setShake(1 + tier.Rank * 0.3)
		if pet.Tier == "Secret" then
			VFX.glitch(1.1)
		end
		if tier.Rank >= GameConfig.AnnounceRank then
			-- Freeze frame: grey world, one white flash, then colour slams back.
			flash(WHITE, 0.55, 0.3)
			tint.Saturation = -1
			task.wait(0.38)
			TweenService:Create(tint, TweenInfo.new(0.2), { Saturation = 0.25 }):Play()
			setShake(5)
			Audio.play("Boom", 0.7, 1)
			burst(landing + Vector3.new(0, 4, 0), tier.Color, 160, 80, 3)
			VFX.shock(floorAt(landing), tier.Color, 70, 0.9, 5)
		end
	end

	local shown = 0
	local showFor = GameConfig.Reveal.Timing.Creature
	local reach = 13 + rise * 2.2
	local grown = not giant
	while shown < showFor do
		local dt = tick()
		shown += dt
		-- Hops and flips come from Animator; this is just the turntable.
		local size = 1
		if giant then
			local s = math.min(shown / GROW_TIME, 1)
			if not grown then
				size = GROW_FROM + (1 - GROW_FROM) * TweenService:GetValue(s, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
				model:ScaleTo(fullScale * size)
				if s == 1 then
					grown = true
					model:AddTag("Pet")
					VFX.shock(floorAt(feet), tier.Color, math.min(height, 70), 0.8, 4)
					if isMine then
						setShake(3)
						Audio.play("Boom", 0.6, 1)
					end
				end
			end
			model:PivotTo(CFrame.new(feet + Vector3.new(0, rise * size, 0)) * CFrame.Angles(0, FACE_CAMERA + math.sin(shown * 0.8) * 0.3, 0))
		else
			model:PivotTo(base * CFrame.Angles(0, math.rad(110) + turn + shown * 0.6, 0))
		end
		if isMine and giant then
			-- Pull back up the runway as it grows, staying between the walls.
			local angle = math.sin(shown * 0.45) * 0.3
			local away = 14 + height * 1.15 * math.min(size, 1)
			local jitter = Vector3.new(0, math.noise(os.clock() * 30, 1), math.noise(os.clock() * 30, 2)) * shake * away / 30
			local eye = feet + Vector3.new(-math.cos(angle) * away, 5 + height * 0.16 * size, math.sin(angle) * away)
			eye = Vector3.new(eye.X, eye.Y, math.clamp(eye.Z, -60, 60))
			aimCamera(CFrame.lookAt(eye + jitter, feet + Vector3.new(0, height * 0.46 * size, 0)), camera.FieldOfView + (62 - camera.FieldOfView) * ease(dt, 6))
			shake = math.max(shake - dt * 7, 0)
		elseif isMine then
			local angle = math.rad(200) + shown * 0.35
			local focus = base.Position + Vector3.new(0, 0.5, 0)
			local jitter = Vector3.new(math.noise(os.clock() * 30, 1), math.noise(os.clock() * 30, 2), 0) * shake
			aimCamera(CFrame.lookAt(focus + Vector3.new(math.cos(angle) * reach * back, 5, -math.sin(angle) * reach) + jitter, focus - Vector3.new(0, 2, 0)), camera.FieldOfView + (60 - camera.FieldOfView) * ease(dt, 6))
			shake = math.max(shake - dt * 7, 0)
		end
	end
	if isMine then
		reveal.waitForContinue()
	end
	return true
end

-- Plays one launch from start to end. Runs for every player's launches; only
-- our own takes the camera and tells the server when it is over.
function Flight.play(info: any)
	local isMine = info.UserId == player.UserId
	if isMine then
		Flight.active = true
		ownThread = coroutine.running()
	end
	local stage = Instance.new("Folder")
	stage.Name = "Flight"
	stage.Parent = effects
	local ok, problem = pcall(runFlight, info, stage)
	stage:Destroy()
	if not ok then
		warn("[Flight] " .. tostring(problem))
	end
	if isMine then
		restoreCamera()
		ReplicatedStorage.Remotes.RevealDone:FireServer()
	end
end

function Flight.start(givenUi: any)
	ui, reveal = givenUi, givenUi.reveal
end

return Flight
