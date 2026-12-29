--!strict
-- ClientController: input, flight camera and all the juice.
-- Purely cosmetic: the server has already decided every result it draws.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))
local BiomeConfig = require(Modules:WaitForChild("BiomeConfig"))
local UIBuilder = require(script.Parent:WaitForChild("UIBuilder"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local Animator = require(script.Parent:WaitForChild("Animator"))
local PadFX = require(script.Parent:WaitForChild("PadFX"))
local BiomeView = require(script.Parent:WaitForChild("BiomeView"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local ui = UIBuilder.build()
Animator.start()
BiomeView.start()

local Launch = GameConfig.Launch
local METERS = GameConfig.MetersPerStud
local BASE_FOV = 70
local WHITE = Color3.new(1, 1, 1)

local charging: number? = nil -- os.clock() when the hold began
local released: { Charge: number, At: number }? = nil -- let go, waiting for the server's answer
local flying = false
local blockedUntil = 0 -- the server ignores charges while it cleans up an explosion
local anchoredRoot: BasePart? = nil
local shake = 0
local GROW_FROM, GROW_TIME = 0.05, 0.75 -- a hatched giant's burst up to full size
local FACE_CAMERA = math.rad(90) -- pets face -Z; this turns them toward the launch line

local effects = Instance.new("Folder")
effects.Name = "ClientEffects"
effects.Parent = workspace

local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "FlightTint"
tint.Parent = Lighting

-- AUDIO ----------------------------------------------------------------------
-- Uses the sounds that ship with Roblox, pitched for variety. Replace the ids
-- with your own uploads when you have them.
local audioOut = Instance.new("AudioDeviceOutput")
audioOut.Parent = SoundService
local SOUNDS = {
	Boom = "rbxasset://sounds/impact_explosion_03.mp3",
	Whoosh = "rbxasset://sounds/action_jump.mp3",
	Land = "rbxasset://sounds/action_jump_land.mp3",
	Splat = "rbxasset://sounds/impact_water.mp3",
	Tick = "rbxasset://sounds/volume_slider.ogg",
}
local function play(name: string, pitch: number?, volume: number?)
	local audio = Instance.new("AudioPlayer")
	audio.Asset = SOUNDS[name]
	audio.PlaybackSpeed = pitch or 1
	audio.Volume = volume or 0.6
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = audioOut
	wire.Parent = audio
	audio.Parent = SoundService
	audio:Play()
	Debris:AddItem(audio, 5)
end
-- One looping wind sound, faded with the egg's speed. 0 stops it.
local wind = Instance.new("AudioPlayer")
wind.Name = "Wind"
wind.Asset = "rbxasset://sounds/action_falling.ogg"
wind.Looping = true
wind.Volume = 0
local windWire = Instance.new("Wire")
windWire.SourceInstance, windWire.TargetInstance = wind, audioOut
windWire.Parent = wind
wind.Parent = SoundService
local function setWind(amount: number)
	if amount <= 0 then
		wind:Stop()
		return
	end
	wind.Volume = Launch.WindVolume * amount
	wind.PlaybackSpeed = Launch.WindPitchMin + (Launch.WindPitchMax - Launch.WindPitchMin) * amount
	if not wind.IsPlaying then
		wind:Play()
	end
end
local function fanfare(rank: number)
	task.spawn(function()
		for note = 1, rank do
			play("Tick", 0.8 + note * 0.18, 1)
			task.wait(0.07)
		end
	end)
end

-- VFX ------------------------------------------------------------------------
local burst = VFX.burst
local OTHERS = 0.4 -- effect quality for other players' flights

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

local function popup(message: string, color: Color3, scale: number?)
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(5 * (scale or 1), 1.6 * (scale or 1))
	gui.StudsOffset = Vector3.new(math.random(-30, 30) / 10, 2.5, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	label.TextScaled = true
	label.Text = message
	label.TextColor3 = color
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(28, 20, 46)
	stroke.Parent = label
	gui.Parent = playerGui
	TweenService:Create(gui, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = gui.StudsOffset + Vector3.new(0, 4, 0) }):Play()
	task.delay(0.55, function()
		TweenService:Create(label, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.35), { Transparency = 1 }):Play()
	end)
	Debris:AddItem(gui, 1)
end

-- STATS ----------------------------------------------------------------------
local lastCash: number? = nil
local lastRebirths = -1
local function readStats(): any
	local function get(name: string, default: any): any
		local value = player:GetAttribute(name)
		return if value == nil then default else value
	end
	return {
		Cash = get("Cash", 0), Income = get("Income", 0), Strength = get("Strength", GameConfig.StartStrength),
		Level = get("Level", 1), XP = get("XP", 0), StrengthBought = get("StrengthBought", 0),
		Rebirths = get("Rebirths", 0), Trail = get("Trail", "Basic"), OwnedTrails = get("OwnedTrails", "Basic"),
		Infinite = get("InfiniteMoney", false),
	}
end
local refreshQueued = false
local function refreshStats()
	if refreshQueued then
		return
	end
	refreshQueued = true
	task.defer(function()
		refreshQueued = false
		local stats = readStats()
		ui.refresh(stats)
		if stats.Rebirths ~= lastRebirths then
			lastRebirths = stats.Rebirths
			ui.refreshOdds(stats.Rebirths)
		end
		if lastCash and stats.Cash > lastCash and not flying then
			popup("+$" .. GameConfig.format(stats.Cash - lastCash), Color3.fromRGB(110, 255, 120))
		end
		lastCash = if player:GetAttribute("Loaded") then stats.Cash else nil
	end)
end
player.AttributeChanged:Connect(refreshStats)
refreshStats()

ui.onPurchase = function(kind: string, id: string?)
	local ok, message = Remotes.Purchase:InvokeServer(kind, id)
	ui.toast(message, ok)
	if ok then
		play("Tick", 1.5, 1)
		if kind == "Rebirth" then
			ui.togglePanel(nil)
			flash(Color3.fromRGB(255, 150, 230), 0.8, 1)
			ui.callout("REBORN!", Color3.fromRGB(255, 120, 200), 1.4)
			play("Boom", 1.3)
		end
	end
end

-- Set by the server for the people in DevConfig. Others never get the button.
task.spawn(function()
	while not player:GetAttribute("DevPanel") do
		player:GetAttributeChangedSignal("DevPanel"):Wait()
	end
	require(script.Parent:WaitForChild("DevPanel")).start(ui)
end)

Remotes.Notify.OnClientEvent:Connect(function(message: string, good: boolean)
	ui.toast(message, good)
end)

local function refreshTraining()
	PadFX.setTraining(player:GetAttribute("Training") == true)
end
player:GetAttributeChangedSignal("Training"):Connect(refreshTraining)
refreshTraining()

Remotes.Rep.OnClientEvent:Connect(function(gained: number, levels: number)
	PadFX.rep()
	popup("+" .. GameConfig.format(gained) .. " XP", Color3.fromRGB(255, 226, 60))
	play("Tick", 0.9 + math.random() * 0.2, 0.5)
	if levels > 0 then
		ui.callout(`LEVEL UP! +{levels * GameConfig.StrengthPerLevel} STRENGTH`, Color3.fromRGB(255, 226, 60), 0.9)
		fanfare(4)
		local character = player.Character
		if character and character.PrimaryPart then
			burst(character.PrimaryPart.Position, Color3.fromRGB(255, 226, 60), 40, 30, 1.4)
		end
	end
end)

-- PROMPTS: only your own pen and pets, and only when they would do something --
local function refreshPrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local mine = prompt:GetAttribute("OwnerUserId") == player.UserId
	local carrying = player:GetAttribute("Carrying") == true
	local kind = prompt:GetAttribute("Kind")
	if kind == "PickUp" or kind == "SellPending" then
		prompt.Enabled = mine and not carrying
	elseif kind == "Place" then
		prompt.Enabled = mine and carrying
	else
		prompt.Enabled = mine
	end
end
local function watchPrompt(prompt: Instance)
	refreshPrompt(prompt)
	prompt.AttributeChanged:Connect(function()
		refreshPrompt(prompt)
	end)
end
CollectionService:GetInstanceAddedSignal("OwnerPrompt"):Connect(watchPrompt)
for _, prompt in CollectionService:GetTagged("OwnerPrompt") do
	watchPrompt(prompt)
end
player:GetAttributeChangedSignal("Carrying"):Connect(function()
	for _, prompt in CollectionService:GetTagged("OwnerPrompt") do
		refreshPrompt(prompt)
	end
end)

-- FLIGHT ---------------------------------------------------------------------
local hatchResults: { [number]: { Pet: any, At: number } } = {}
Remotes.Hatch.OnClientEvent:Connect(function(userId: number, pet: any)
	hatchResults[userId] = { Pet = pet, At = os.clock() }
end)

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
	flying = false
	if anchoredRoot then
		anchoredRoot.Anchored = false
		anchoredRoot = nil
	end
	VFX.speedLines(0, WHITE, 0)
	setWind(0)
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
	ui.hideHatch()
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
	hatchResults[info.UserId] = nil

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
		play("Whoosh", 0.8, 1)
		play("Boom", 1.8, 0.35)
	end
	local power = (Launch.Power[info.Grade] or 1) * (if isMine then 1 else 0.5)
	VFX.launch(info.Origin, trailConfig.Colors[1], power)
	PadFX.launch(info.Origin, power, isMine, info.Charge)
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
		local dt = RunService.RenderStepped:Wait()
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
					play("Land", 1.5, 1)
					play("Whoosh", 1.4, 1)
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
				play("Boom", 0.9 + index * 0.12, 0.6)
			end
		end

		if isMine then
			ui.setDistance(meters)
			-- Every release gets a rush of speed, then real speed takes over.
			local rush = math.max(fast, math.min(power * 0.6, 1) * (1 - math.min(elapsed / Launch.KickTime, 1)))
			setWind(Launch.WindIdle + (1 - Launch.WindIdle) * rush)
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
	burst(landing, WHITE, 30 * quality, 30, 1.6)
	burst(landing - Vector3.new(0, 1.5, 0), Color3.fromRGB(235, 230, 245), 18 * quality, 22, 3.5, "Smoke")
	VFX.shock(floorAt(landing), GameConfig.Biomes[biomeIndex].Glow, 24, 0.5, 2)
	local groundColor = BiomeConfig.getStyle(biomeIndex).GroundA
	crater(landing, groundColor, Launch.CraterSize, stage)
	VFX.shards(landing, { groundColor, groundColor:Lerp(WHITE, 0.25) }, math.floor(20 * quality), 42, 1.5, { Material = Enum.Material.SmoothPlastic })
	if isMine then
		setWind(0)
		play("Land", 0.8, 1)
		play("Boom", 1.1, 0.7)
		ui.setDistance(info.Total)
		setShake(Launch.LandShake)
		VFX.bloom(0.5, 0.3)
		VFX.speedLines(0, WHITE, 0)
		if info.NewBest then
			ui.setNewBest()
			ui.callout("NEW BEST!", Color3.fromRGB(255, 226, 60), 0.9)
			fanfare(5)
		elseif info.FirstThrow then
			ui.callout("BEGINNER'S LUCK!", Color3.fromRGB(140, 255, 120), 0.9)
			fanfare(4)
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
		frozen += RunService.RenderStepped:Wait()
	end
	squash(0)

	local waited, wobble = 0, 0
	while (not hatchResults[info.UserId] and waited < 5) or wobble < 0.55 do
		local dt = RunService.RenderStepped:Wait()
		waited += dt
		wobble += dt
		egg.CFrame = CFrame.new(landing) * CFrame.Angles(0, 0, math.sin(wobble * 45) * 0.3)
		if isMine then
			local jitter = Vector3.new(math.noise(os.clock() * 30, 1), math.noise(os.clock() * 30, 2), 0) * shake
			shake = math.max(shake - dt * 7, 0)
			local goal = CFrame.lookAt(landing + Vector3.new(-15 * back, 6, 9), landing + Vector3.new(0, 2, 0))
			aimCamera(camera.CFrame:Lerp(goal, ease(dt, 10)) + jitter * 0.4, camera.FieldOfView + (58 - camera.FieldOfView) * ease(dt, 8))
		end
	end

	local result = hatchResults[info.UserId]
	hatchResults[info.UserId] = nil
	if not result then
		return false
	end

	local pet = result.Pet
	local tier = GameConfig.Tiers[pet.Tier]

	-- Light in the rarity colour splits the shell while the camera pushes in.
	local rays = Instance.new("Folder")
	rays.Name = "Rays"
	rays.Parent = stage
	local setCrack = VFX.crack(landing, tier.Color, rays, if isMine then 8 + tier.Rank else 5)
	local cracking, nextTick = 0, 0
	while cracking < CRACK_TIME do
		local dt = RunService.RenderStepped:Wait()
		cracking += dt
		local s = math.min(cracking / CRACK_TIME, 1)
		setCrack(s)
		local rattle = (0.2 + s * 0.35) * (if VFX.calm() then 0.4 else 1)
		egg.CFrame = CFrame.new(landing + Vector3.new(0, s * s * 1.6, 0))
			* CFrame.Angles(math.sin(cracking * 53) * rattle * 0.6, 0, math.sin(cracking * (40 + s * 20)) * rattle)
		if isMine then
			if cracking >= nextTick then
				nextTick = cracking + 0.16 - s * 0.09
				play("Tick", 0.7 + s * 1.3, 0.7)
			end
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
		ui.showHatch(pet)
		VFX.bloom(0.4 + tier.Rank * 0.08, 0.35)
		play("Boom", 1.4, 0.5)
		fanfare(tier.Rank + 2)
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
			play("Boom", 0.7, 1)
			burst(landing + Vector3.new(0, 4, 0), tier.Color, 160, 80, 3)
			VFX.shock(floorAt(landing), tier.Color, 70, 0.9, 5)
		end
	end

	-- The server delivers the pet RevealTime after the hatch, so end with it.
	local shown = 0
	local showFor = math.max(result.At + Launch.RevealTime - os.clock(), 1.5)
	local reach = 13 + rise * 2.2
	local grown = not giant
	while shown < showFor do
		local dt = RunService.RenderStepped:Wait()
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
						play("Boom", 0.6, 1)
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
	return true
end

Remotes.Launch.OnClientEvent:Connect(function(info: any)
	local isMine = info.UserId == player.UserId
	if isMine then
		flying = true
		charging, released = nil, nil
	end
	local stage = Instance.new("Folder")
	stage.Name = "Flight"
	stage.Parent = effects
	local ok, result = pcall(runFlight, info, stage)
	stage:Destroy()
	if not ok then
		warn("[Flight] " .. tostring(result))
	end
	if isMine then
		restoreCamera()
		if ok and result then
			ui.toast("Your pet is by the launch pad - carry it to your pen!", true)
		end
	end
end)

Remotes.Announce.OnClientEvent:Connect(function(who: string, pet: any)
	local extra = (if pet.Size ~= "Normal" then pet.Size .. " " else "") .. (if pet.Mutation ~= "Normal" then pet.Mutation .. " " else "")
	ui.banner(`{who} hatched a {string.upper(pet.Tier)} {extra}{pet.Name}! (1 in {GameConfig.commas(pet.OneIn)})`, pet.Tier)
	fanfare(6)
end)

Remotes.Explode.OnClientEvent:Connect(function(userId: number, position: Vector3)
	local spot = position + Vector3.new(3, 1, 0)
	local isMine = userId == player.UserId
	local quality = if isMine then 1 else OTHERS
	local yellow = Color3.fromRGB(255, 205, 40)
	burst(spot, yellow, 120 * quality, 50, 2.6)
	burst(spot, Color3.fromRGB(255, 120, 40), 36 * quality, 30, 5, "Fire")
	burst(spot, Color3.fromRGB(240, 235, 245), 24 * quality, 20, 4.5, "Smoke")
	VFX.shock(floorAt(spot), yellow, 34, 0.55, 3)
	VFX.shock(floorAt(spot), WHITE, 20, 0.4, 2)
	VFX.shards(spot, { Color3.fromRGB(255, 252, 235), WHITE }, math.floor(28 * quality), 52, 1.6, { Flat = true, Material = Enum.Material.SmoothPlastic, Life = 1.8 })
	VFX.shards(spot, { yellow }, math.floor(20 * quality), 40, 1.1, { Material = Enum.Material.SmoothPlastic })
	for _ = 1, 9 do
		local yolk = Instance.new("Part")
		yolk.Shape = Enum.PartType.Cylinder
		local size = math.random(12, 40) / 10
		yolk.Size = Vector3.new(0.15, size, size)
		yolk.Color = if math.random() < 0.6 then Color3.fromRGB(255, 205, 40) else Color3.fromRGB(255, 252, 235)
		yolk.Anchored, yolk.CanCollide, yolk.CanQuery = true, false, false
		yolk.CFrame = CFrame.new(spot.X + math.random(-50, 50) / 10, 1.5, spot.Z + math.random(-50, 50) / 10) * CFrame.Angles(0, 0, math.rad(90))
		yolk.Parent = effects
		TweenService:Create(yolk, TweenInfo.new(1, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 1.6), { Transparency = 1 }):Play()
		Debris:AddItem(yolk, 2.7)
	end
	if isMine then
		charging, released = nil, nil
		VFX.bloom(1.2, 0.5)
		blockedUntil = os.clock() + 1.5
		ui.callout("SCRAMBLED!", Color3.fromRGB(255, 205, 40), 1)
		flash(yellow, 0.5, 0.45)
		play("Splat", 1.2, 1)
		play("Boom", 1.5, 0.6)
	end
end)

-- CHARGING -------------------------------------------------------------------
local inputs = Instance.new("Folder")
inputs.Name = "Inputs"
inputs.Parent = ReplicatedStorage
-- Sinks Space and click while you stand on the pad, so charging doesn't jump.
local context = Instance.new("InputContext")
context.Name = "LaunchContext"
context.Priority = 2000
context.Sink = true
context.Enabled = false
local yeetAction = Instance.new("InputAction")
yeetAction.Name = "Yeet"
yeetAction.Type = Enum.InputActionType.Bool
yeetAction.Parent = context
for _, key in { Enum.KeyCode.Space, Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 } do
	local binding = Instance.new("InputBinding")
	binding.KeyCode = key
	binding.Parent = yeetAction
end
local touch = Instance.new("InputBinding")
touch.UIButton = ui.YeetButton
touch.Parent = yeetAction
context.Parent = inputs

-- True when a click is meant for a menu button rather than the launcher.
local function clickedOtherButton(): boolean
	-- Gamepad: R2 also activates whatever is highlighted in UI selection mode.
	local selected = GuiService.SelectedObject
	if selected and selected ~= ui.YeetButton then
		return true
	end
	if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		return false
	end
	local mouse = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	for _, item in playerGui:GetGuiObjectsAtPosition(mouse.X, mouse.Y) do
		if item:IsA("GuiButton") and item ~= ui.YeetButton then
			return true
		end
	end
	return false
end

local function countPending(): number
	local count = 0
	for _, prompt in CollectionService:GetTagged("OwnerPrompt") do
		if prompt:GetAttribute("Kind") == "PickUp" and prompt:GetAttribute("OwnerUserId") == player.UserId then
			count += 1
		end
	end
	return count
end

local function release()
	if not charging then
		return
	end
	local charge = (os.clock() - charging) / Launch.ChargeTime
	charging = nil
	released = { Charge = math.min(charge, 1), At = os.clock() }
	Remotes.ChargeRelease:FireServer(charge)
end

yeetAction.Pressed:Connect(function()
	if charging or released or flying or os.clock() < blockedUntil or ui.OpenPanel or clickedOtherButton() then
		return
	end
	if not player:GetAttribute("Loaded") then
		ui.toast("Loading your save...", false)
	elseif player:GetAttribute("Pen") == 0 then
		ui.toast("All pens are taken on this server!", false)
	elseif player:GetAttribute("Carrying") then
		ui.toast("Put your pet in your pen first!", false)
	elseif countPending() >= GameConfig.MaxPending then
		ui.toast("Carry your waiting pets to your pen first!", false)
	else
		charging = os.clock()
		Remotes.ChargeStart:FireServer()
	end
end)
yeetAction.Released:Connect(release)

local loadedEgg: BasePart? = nil
local rumbling: Humanoid? = nil
local squeezed = false

-- Camera tightens and trembles with the charge, and always lets go after it.
local function feelCharge(humanoid: Humanoid?, charge: number?, dt: number)
	if rumbling and (not charge or rumbling ~= humanoid) then
		rumbling.CameraOffset = Vector3.zero
		rumbling = nil
	end
	if flying then
		squeezed = false -- the flight camera owns the field of view now
		return
	end
	local camera = workspace.CurrentCamera :: Camera
	if charge and humanoid then
		local s = math.clamp(charge, 0, 1)
		squeezed = true
		camera.FieldOfView += (BASE_FOV - (if VFX.calm() then 4 else Launch.ChargeFov) * s - camera.FieldOfView) * ease(dt, 10)
		if not VFX.calm() then
			rumbling = humanoid
			local t = os.clock() * 24
			humanoid.CameraOffset = Vector3.new(math.noise(t, 1), math.noise(t, 2), 0) * s * s * 0.45
		end
	elseif squeezed then
		camera.FieldOfView += (BASE_FOV - camera.FieldOfView) * ease(dt, 14)
		if math.abs(BASE_FOV - camera.FieldOfView) < 0.05 then
			camera.FieldOfView = BASE_FOV
			squeezed = false
		end
	end
end

local lastTick = 0
local jumpHumanoid: Humanoid? = nil
local jumpAllowed = true

-- A giant touching down behind a pen rumbles the ground for everyone near it.
local rumble = 0
Animator.onGiantLanded = function(position: Vector3, height: number)
	local distance = (position - (workspace.CurrentCamera :: Camera).CFrame.Position).Magnitude
	local nearness = math.clamp(1 - distance / 400, 0, 1)
	rumble = math.max(rumble, height / 100 * nearness * (if VFX.calm() then 0.1 else 0.9))
	if nearness > 0 then
		play("Boom", 0.6, nearness)
	end
end

RunService.RenderStepped:Connect(function(dt)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local onPad = root ~= nil and humanoid ~= nil and humanoid.Health > 0 and GameConfig.isOnPad(GameConfig.Hub.LaunchPad, root.Position)
	if rumble > 0 and humanoid then
		rumble = math.max(rumble - dt * 1.2, 0)
		local t = os.clock() * 30
		humanoid.CameraOffset = Vector3.new(math.noise(t, 1), math.noise(t, 2), math.noise(t, 3)) * rumble
	end
	if not onPad then
		release() -- left the pad mid-charge: tell the server so it drops the charge
	end
	-- A charge that has begun plays out even if a menu opens over it.
	local ready = onPad and not flying and (charging ~= nil or ui.OpenPanel == nil)

	context.Enabled = ready
	ui.setLaunchVisible(ready)
	if humanoid and (humanoid ~= jumpHumanoid or jumpAllowed == onPad) then
		jumpHumanoid, jumpAllowed = humanoid, not onPad
		-- Also covers places where the default jump isn't on InputActions yet.
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, not onPad)
	end

	-- The loaded egg stretches back on the slingshot while you charge, and
	-- stays there after you let go until the server answers.
	if released and (not ready or os.clock() - released.At > 1) then
		released = nil
	end
	local laneZ = if root then GameConfig.getNearestLaneZ(root.Position.Z) else 0
	local pull = 0
	if ready and root then
		local egg = loadedEgg or PetFactory.createEgg(GameConfig.Biomes[1].Egg, 1)
		loadedEgg = egg
		egg.Parent = effects
		local charge = if charging then (os.clock() - charging) / Launch.ChargeTime else 0
		pull = if released then released.Charge else math.min(charge, 1)
		local jitter = if charge >= Launch.OverchargeStart then math.random(-25, 25) / 60 else 0
		egg.Color = GameConfig.Biomes[1].Egg:Lerp(Color3.fromRGB(255, 60, 40), math.clamp((charge - 0.6) / 0.4, 0, 1))
		egg.Position = Vector3.new(0, jitter, laneZ + jitter) + Launch.LoadedAt + Launch.PullBack * pull
		if charging then
			VFX.charge(egg.Position, charge, Launch.OverchargeStart, dt)
		end
		ui.setCharge(charge)
		if charging and os.clock() - lastTick > 0.09 then
			lastTick = os.clock()
			play("Tick", 0.7 + charge, 0.45)
		end
		if charge > 1.005 then
			release() -- held too long: the server will scramble it
		end
	elseif loadedEgg then
		loadedEgg.Parent = nil
	end

	PadFX.stretch(laneZ, pull)
	if not charging then
		VFX.chargeStop()
	end
	feelCharge(humanoid, if charging then (os.clock() - charging) / Launch.ChargeTime else nil, dt)

	for _, grip in CollectionService:GetTagged("CurlGrip") do
		if grip:IsA("Weld") then
			local lift = 0.5 - 0.5 * math.cos(os.clock() * math.pi * 2 / GameConfig.Training.Interval)
			grip.C0 = CFrame.new(0, -0.6 + lift * 1.7, -1.7)
		end
	end
	PadFX.step(dt)
end)
