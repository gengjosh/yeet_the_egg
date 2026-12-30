--!strict
-- ClientController: starts every client module, then handles charging, prompts
-- and small effects. It decides nothing: the server does.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))
local UIBuilder = require(script.Parent:WaitForChild("UIBuilder"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local Animator = require(script.Parent:WaitForChild("Animator"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Flight = require(script.Parent:WaitForChild("Flight"))
local GuideArrow = require(script.Parent:WaitForChild("GuideArrow"))
local HoldController = require(script.Parent:WaitForChild("HoldController"))
local MeteorShower = require(script.Parent:WaitForChild("MeteorShower"))
local PadFX = require(script.Parent:WaitForChild("PadFX"))
local PenLife = require(script.Parent:WaitForChild("PenLife"))
local SlingshotView = require(script.Parent:WaitForChild("SlingshotView"))
local BiomeView = require(script.Parent:WaitForChild("BiomeView"))
local CreatureEffects = require(script.Parent:WaitForChild("CreatureEffects"))
local MythicBeam = require(script.Parent:WaitForChild("MythicBeam"))
local Intro = require(script.Parent:WaitForChild("Intro"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local ui = UIBuilder.build()
Animator.start()
BiomeView.start()
for _, biome in GameConfig.Biomes do
	(require :: any)(script.Parent:WaitForChild(biome.Key .. "Life")).start()
end
Flight.start(ui)
HoldController.start(ui)
PenLife.start(ui)
CreatureEffects.start()
GuideArrow.start()
MeteorShower.start(ui)
ui.playIntro = function(from: number?)
	if not Intro.play(ui, from) then
		ui.toast("Finish what you're doing first", false)
	end
end
task.spawn(Intro.start, ui)

local Launch = GameConfig.Launch
local BASE_FOV = 70
local WHITE = Color3.new(1, 1, 1)

local charging: number? = nil -- os.clock() when the hold began
local released: { Charge: number, At: number }? = nil -- let go, waiting for the server's answer
local blockedUntil = 0 -- the server ignores charges while it cleans up an explosion

local effects = Instance.new("Folder")
effects.Name = "ClientEffects"
effects.Parent = workspace

local play, fanfare = Audio.play, Audio.fanfare

-- VFX ------------------------------------------------------------------------
local burst = VFX.burst
local OTHERS = 0.4 -- effect quality for other players' flights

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
		Slingshot = get("Slingshot", "Wooden"), OwnedSlingshots = get("OwnedSlingshots", "Wooden"),
		BestDistance = get("BestDistance", 0),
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
		ui.refreshSlingshots(stats)
		ui.refreshGoal(stats)
		-- Points to the shop while a better slingshot is affordable. HoldController's
		-- arrow to the pen goes first.
		local offer = ui.nextSlingshot(stats)
		local canBuy = offer ~= nil and (stats.Infinite or stats.Cash >= offer.Cost)
		GuideArrow.set("Shop", if canBuy then GameConfig.Hub.ShopStall - Vector3.new(0, 0, 12) else nil, 1)
		ui.refreshOdds(stats)
		if lastCash and stats.Cash > lastCash and not Flight.active then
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

-- PROMPTS: only your own ----------------------------------------------------
local function watchPrompt(prompt: Instance)
	local function refresh()
		(prompt :: ProximityPrompt).Enabled = prompt:GetAttribute("OwnerUserId") == player.UserId
	end
	refresh()
	prompt:GetAttributeChangedSignal("OwnerUserId"):Connect(refresh)
end
CollectionService:GetInstanceAddedSignal("OwnerPrompt"):Connect(watchPrompt)
for _, prompt in CollectionService:GetTagged("OwnerPrompt") do
	watchPrompt(prompt)
end

-- The shop stall's prompt opens the slingshot shop.
local function watchShop(prompt: Instance)
	(prompt :: ProximityPrompt).Triggered:Connect(function()
		if ui.OpenPanel ~= "Slingshots" then
			ui.togglePanel("Slingshots")
		end
	end)
end
CollectionService:GetInstanceAddedSignal("ShopPrompt"):Connect(watchShop)
for _, prompt in CollectionService:GetTagged("ShopPrompt") do
	watchShop(prompt)
end

-- LAUNCHES -------------------------------------------------------------------
Remotes.Launch.OnClientEvent:Connect(function(info: any)
	if info.UserId == player.UserId then
		charging, released = nil, nil
	end
	Flight.play(info)
end)

-- Frame-rate independent lerp amount.
local function ease(dt: number, rate: number): number
	return 1 - math.exp(-dt * rate)
end

-- landedAt: the ground where it hatched.
Remotes.Announce.OnClientEvent:Connect(function(who: string, pet: any, landedAt: Vector3, userId: number)
	local extra = (if pet.Size ~= "Normal" then pet.Size .. " " else "") .. (if pet.Mutation ~= "Normal" then pet.Mutation .. " " else "")
	ui.banner(`{who} hatched a {string.upper(pet.Tier)} {extra}{pet.Name}!{if GameConfig.isChance(pet.OneIn) then ` ({GameConfig.oneIn(pet.OneIn)})` else ""}`, pet.Tier)
	fanfare(6)
	if GameConfig.Tiers[pet.Tier].Rank >= GameConfig.AnnounceRank then
		MythicBeam.show(pet, landedAt, userId == player.UserId)
	end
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

local function release()
	if not charging then
		return
	end
	local charge = (os.clock() - charging) / Launch.ChargeTime
	charging = nil
	released = { Charge = math.min(charge, 1), At = os.clock() }
	ui.setCharge(charge) -- the marker stops exactly where it counts
	Remotes.ChargeRelease:FireServer(charge)
end

yeetAction.Pressed:Connect(function()
	if charging or released or Flight.active or os.clock() < blockedUntil or ui.OpenPanel or clickedOtherButton() then
		return
	end
	if not player:GetAttribute("Loaded") then
		ui.toast("Loading your save...", false)
	elseif player:GetAttribute("Pen") == 0 then
		ui.toast("All pens are taken on this server!", false)
	elseif HoldController.isBackpackFull() then
		ui.toast("Your backpack is full! Place or sell a creature first.", false)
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
	if Flight.active then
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
	local ready = onPad and (player:GetAttribute("Pen") or 0) > 0 and not Flight.active and (charging ~= nil or ui.OpenPanel == nil)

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
	local lane = player:GetAttribute("Pen") or 0 -- you always launch from your own slingshot
	local laneZ = GameConfig.getLaneZ(math.max(lane, 1))
	local pull = 0
	if ready and root then
		local egg = loadedEgg or PetFactory.createEgg(GameConfig.Biomes[1].Egg, 1)
		loadedEgg = egg
		egg.Parent = effects
		local charge = if charging then (os.clock() - charging) / Launch.ChargeTime else 0
		pull = if released then released.Charge else math.min(charge, 1)
		local jitter = if charge >= Launch.LetGoStart then math.random(-25, 25) / 60 else 0
		egg.Color = GameConfig.Biomes[1].Egg:Lerp(Color3.fromRGB(255, 60, 40), math.clamp((charge - 0.6) / 0.4, 0, 1))
		egg.Position = Vector3.new(0, jitter, laneZ + jitter) + Launch.LoadedAt + Launch.PullBack * pull
		if charging then
			VFX.charge(egg.Position, charge, Launch.LetGoStart, dt)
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

	SlingshotView.stretch(laneZ, pull)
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
	SlingshotView.step(dt)
end)
