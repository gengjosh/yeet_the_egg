--!strict
-- Intro: the cinematic intro. This is the director: loading, the clock, the camera, skipping and
-- putting everything back. What there is to see and hear is in IntroPlayer, IntroEgg, IntroFinale,
-- IntroScreen and IntroSound; every time and place is in IntroConfig. See docs/AGENTS.md.
--
-- Each part has build(stage), event(name, index, late), step(...) and stop(). They follow the
-- clock they are given, so the intro can start at any shot. `late` events lie before that shot:
-- set things up as they would be afterwards, without playing them.
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("IntroConfig"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local BiomeView = require(script.Parent:WaitForChild("BiomeView"))
local Flight = require(script.Parent:WaitForChild("Flight"))
local GuideArrow = require(script.Parent:WaitForChild("GuideArrow"))
local LifeClock = require(script.Parent:WaitForChild("LifeClock"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local IntroPlayer = require(script.Parent:WaitForChild("IntroPlayer"))
local IntroEgg = require(script.Parent:WaitForChild("IntroEgg"))
local IntroFinale = require(script.Parent:WaitForChild("IntroFinale"))
local IntroScreen = require(script.Parent:WaitForChild("IntroScreen"))
local IntroSound = require(script.Parent:WaitForChild("IntroSound"))

local Intro = {}
Intro.playing = false

local player = Players.LocalPlayer
local WHITE = Color3.new(1, 1, 1)
local BASE_FOV = 70
local STEP = "YeetIntro"

-- CURVES ---------------------------------------------------------------------------
-- A smooth line through points that never shoots past one (monotone cubic).
type Curve = { At: { number }, Value: { number }, Slope: { number } }
local function curve(points: { any }, read: (any) -> number): Curve
	local at, value, slope = {}, {}, {}
	for index, point in points do
		at[index], value[index] = point.At, read(point)
	end
	local count = #at
	local steep = {}
	for index = 1, count - 1 do
		steep[index] = (value[index + 1] - value[index]) / math.max(at[index + 1] - at[index], 1e-4)
	end
	for index = 1, count do
		local a, b = steep[index - 1], steep[index]
		if not a or not b then
			slope[index] = a or b or 0
		elseif a * b <= 0 then
			slope[index] = 0
		else
			local left, right = at[index] - at[index - 1], at[index + 1] - at[index]
			local w1, w2 = 2 * right + left, right + 2 * left
			slope[index] = (w1 + w2) / (w1 / a + w2 / b)
		end
	end
	return { At = at, Value = value, Slope = slope }
end
local function sample(line: Curve, time: number): number
	local at, value = line.At, line.Value
	local count = #at
	if time <= at[1] then
		return value[1]
	elseif time >= at[count] then
		return value[count]
	end
	local index = 1
	while time > at[index + 1] do
		index += 1
	end
	local span = at[index + 1] - at[index]
	local s = (time - at[index]) / span
	local s2, s3 = s * s, s * s * s
	return (2 * s3 - 3 * s2 + 1) * value[index] + (s3 - 2 * s2 + s) * span * line.Slope[index]
		+ (3 * s2 - 2 * s3) * value[index + 1] + (s3 - s2) * span * line.Slope[index + 1]
end
type Path = { X: Curve, Y: Curve, Z: Curve }
local function path(points: { any }, read: (any) -> Vector3): Path
	return {
		X = curve(points, function(p) return read(p).X end),
		Y = curve(points, function(p) return read(p).Y end),
		Z = curve(points, function(p) return read(p).Z end),
	}
end
local function along(line: Path, time: number): Vector3
	return Vector3.new(sample(line.X, time), sample(line.Y, time), sample(line.Z, time))
end

-- PLAN: everything worked out from the config before the first frame ------------------
type Shot = { From: number, Frame: string, Eye: Path, Look: Path, Fov: Curve, Roll: Curve }
type Moment = { At: number, Name: string, Index: number }

local function byTime(a: any, b: any): boolean
	return a.At < b.At
end
local function planEgg(): Path
	local points: { any } = table.clone(Config.Egg.Path)
	-- Around the real track of the roller coaster.
	local Coaster = Config.Coaster
	local track = CollectionService:GetTagged("RainbowTrack")[1]
	if track and track:GetAttribute(`P{Coaster.To}`) then
		local count = Coaster.To - Coaster.From
		for step = 0, count, 2 do
			local s = step / count
			local rail: CFrame = track:GetAttribute(`P{Coaster.From + step}`)
			local at = (rail * CFrame.Angles(0, 0, s * Coaster.Turns * math.pi * 2) * CFrame.new(0, Coaster.Radius, 0)).Position
			table.insert(points, { At = Coaster.Start + (Coaster.End - Coaster.Start) * s, X = at.X, Y = at.Y, Z = at.Z })
		end
	end
	table.sort(points, byTime)
	return path(points, function(p)
		return Vector3.new(p.X, p.Y, p.Z)
	end)
end
local function planMoments(): { Moment }
	local moments: { Moment } = {}
	for name, at in Config.Events do
		table.insert(moments, { At = at, Name = name, Index = 0 })
	end
	for index, stop in Config.Tour do
		table.insert(moments, { At = stop.Enter, Name = "Enter", Index = index })
		table.insert(moments, { At = stop.Best, Name = "Best", Index = index })
	end
	for index, creature in Config.Creatures do
		table.insert(moments, { At = creature.Rise, Name = "Rise", Index = index })
	end
	table.sort(moments, byTime)
	return moments
end
local function planShots(): { Shot }
	local keys = {}
	for _, key in Config.Camera do
		table.insert(keys, key)
	end
	local Solo = Config.Solo
	for index, creature in Config.Creatures do
		local height = IntroFinale.height(index)
		local turn = CFrame.new(creature.At) * CFrame.Angles(0, math.rad(creature.Turn), 0)
		local look = turn * (Solo.Look * height)
		table.insert(keys, { At = creature.Rise, Frame = "World", Eye = turn * (Solo.Eye * height), Look = look, Fov = Solo.Fov, Roll = if index % 2 == 0 then -4 else 4, Cut = true })
		table.insert(keys, { At = creature.Rise + Solo.Seconds, Frame = "World", Eye = turn * (Solo.EyeEnd * height), Look = look, Fov = Solo.FovEnd, Roll = 0 })
	end
	-- Two keys at the same time keep their order: the end of one shot, then the cut.
	for index, key in keys do
		keys[index] = { At = key.At, Order = index, Key = key }
	end
	table.sort(keys, function(a: any, b: any)
		if a.At ~= b.At then
			return a.At < b.At
		elseif (a.Key.Cut == true) ~= (b.Key.Cut == true) then
			return not a.Key.Cut
		end
		return a.Order < b.Order
	end)
	local shots: { Shot } = {}
	local group: { any } = {}
	local function close()
		if #group > 0 then
			table.insert(shots, {
				From = group[1].At, Frame = group[1].Frame,
				Eye = path(group, function(k) return k.Eye end), Look = path(group, function(k) return k.Look end),
				Fov = curve(group, function(k) return k.Fov end), Roll = curve(group, function(k) return k.Roll or 0 end),
			})
			group = {}
		end
	end
	for _, item: any in keys do
		if item.Key.Cut then
			close()
		end
		table.insert(group, item.Key)
	end
	close()
	return shots
end

-- CLEANING UP ------------------------------------------------------------------------
-- Everything the intro changes puts its own undoing here. They run last first, each on its own,
-- so one that fails can't keep the player from the others.
local undo: { () -> () } = {}
local function later(job: () -> ())
	table.insert(undo, job)
end
local run = 0 -- the number of the intro that plays now

local function finish(told: boolean)
	run += 1
	pcall(RunService.UnbindFromRenderStep, RunService, STEP)
	for index = #undo, 1, -1 do
		local ok, problem = pcall(undo[index])
		if not ok then
			warn("[Intro] " .. tostring(problem))
		end
	end
	table.clear(undo)
	if told then
		ReplicatedStorage.Remotes.Intro:FireServer("Done")
	end
	Intro.playing = false
	-- However it ended: someone who has never launched is shown where to go.
	if player:GetAttribute("BestDistance") == 0 then
		GuideArrow.set("Launch", Vector3.new(Config.Pad.X, 1, GameConfig.getLaneZ(math.max(player:GetAttribute("Pen") or 3, 1))), 3)
	end
end

-- Ends it now, from anywhere. Safe to call twice.
function Intro.stop()
	if Intro.playing then
		finish(true)
	end
end

-- Hides everybody and every menu, and takes the camera and the controls.
local function takeOver(ui: any)
	local camera = workspace.CurrentCamera :: Camera
	later(function()
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = BASE_FOV
	end)
	Flight.active = true
	later(function()
		Flight.active = false
	end)
	local touch = GuiService.TouchControlsEnabled
	GuiService.TouchControlsEnabled = false
	later(function()
		GuiService.TouchControlsEnabled = touch
	end)
	local prompts = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	later(function()
		ProximityPromptService.Enabled = prompts
	end)
	local names = player.NameDisplayDistance
	player.NameDisplayDistance = 0
	later(function()
		player.NameDisplayDistance = names
	end)
	pcall(function()
		StarterGui:SetCore("ResetButtonCallback", false)
	end)
	later(function()
		StarterGui:SetCore("ResetButtonCallback", true)
	end)
	for _, item in Enum.CoreGuiType:GetEnumItems() do
		if item ~= Enum.CoreGuiType.All and StarterGui:GetCoreGuiEnabled(item) then
			StarterGui:SetCoreGuiEnabled(item, false)
			later(function()
				StarterGui:SetCoreGuiEnabled(item, true)
			end)
		end
	end
	if ui.OpenPanel then
		ui.togglePanel(nil)
	end
	for _, gui in player.PlayerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled and gui.Name ~= "YeetIntro" and gui.Name ~= "TouchGui" and gui.Name ~= "YeetScreenFX" then
			gui.Enabled = false
			later(function()
				gui.Enabled = true
			end)
		end
	end
	Flight.hideSigns()
	later(Flight.showSigns)
	BiomeView.setReach(Config.ViewRange, Config.ChunksPerFrame)
	later(function()
		BiomeView.setReach()
	end)
	later(function()
		VFX.speedLines(0, WHITE, 0)
	end)
end

-- Characters are only hidden here; the server keeps ours safe where it stands.
local hidden: { [Instance]: boolean } = {}
local function hideCharacters()
	for _, other in Players:GetPlayers() do
		local character = other.Character
		if character then
			for _, part in character:GetDescendants() do
				if part:IsA("BasePart") or part:IsA("Decal") then
					(part :: any).LocalTransparencyModifier = 1
					hidden[part] = true
				end
			end
		end
	end
end
local function showCharacters()
	for part in hidden do
		(part :: any).LocalTransparencyModifier = 0
	end
	table.clear(hidden)
end
-- The end of the map makes room for the crater, so nothing stands in front of the creatures.
local function hideEnd(away: boolean)
	local map = workspace:FindFirstChild("YeetMap")
	for _, names in Config.Cleared do
		local item: Instance? = map
		for _, name in names do
			item = item and item:FindFirstChild(name)
		end
		for _, part in if item then item:GetDescendants() else {} do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = if away then 1 else 0
			elseif part:IsA("SurfaceGui") then
				part.Enabled = not away
			elseif part:IsA("ParticleEmitter") or part:IsA("Beam") then
				(part :: any).Enabled = not away
			end
		end
	end
end

-- LOADING ----------------------------------------------------------------------------
-- Builds the parts and flies the hidden camera through every biome once, so that its scenery,
-- light and textures are there. Returns false when it takes too long.
local function load(stage: Folder, home: Vector3, quick: boolean, began: number): boolean
	local mine = run
	local jobs, done = 0, 0
	local broken: string? = nil
	local function start(job: () -> ())
		jobs += 1
		task.spawn(function()
			local ok, problem = pcall(job)
			if not ok then
				broken = tostring(problem)
			end
			done += 1
		end)
	end
	start(function()
		IntroPlayer.build(stage, home)
	end)
	start(function()
		IntroEgg.build(stage)
	end)
	start(function()
		IntroFinale.build(stage)
		ContentProvider:PreloadAsync({ stage })
	end)
	start(function()
		IntroSound.build()
	end)
	local camera = workspace.CurrentCamera :: Camera
	local stops = if quick then {} else Config.LoadStops
	local passed = 0
	start(function()
		for index, x in stops do
			camera.CFrame = CFrame.lookAt(Vector3.new(x, 60, 0), Vector3.new(x + 200, 20, 0))
			task.wait(Config.LoadStopSeconds)
			passed = index
		end
	end)
	while done < jobs do
		RunService.RenderStepped:Wait()
		if run ~= mine then
			return false
		end
		IntroScreen.loading((done / jobs + passed / math.max(#stops, 1)) / 2, false)
		if broken then
			error(broken)
		elseif os.clock() - began > Config.LoadLimit then
			warn("[Intro] Loading took too long: starting the game without it")
			return false
		end
	end
	if not quick then
		local since = 0
		while since < Config.LogoAtLoad and run == mine do
			since += RunService.RenderStepped:Wait()
			local s = since / Config.LogoAtLoad
			camera.FieldOfView = 70
			camera.CFrame = CFrame.lookAt(Config.LogoEye + Vector3.new(6 * s, 1.5 * s, 0), Config.LogoLook)
			IntroScreen.loading(1, true)
		end
	end
	return run == mine
end

-- PLAY -------------------------------------------------------------------------------
local shake, flashLeft, flashAt = 0, 0, -10

local function show(ui: any, from: number, stage: Folder, home: Vector3)
	local mine = run
	local egg, moments, shots = planEgg(), planMoments(), planShots()
	local comet = path(Config.Comet, function(p)
		return Vector3.new(p.X, p.Y, p.Z)
	end)
	local camera = workspace.CurrentCamera :: Camera
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "IntroGrade"
	grade.Parent = Lighting
	later(function()
		grade:Destroy()
	end)
	later(function()
		LifeClock.hold()
	end)
	shake, flashLeft, flashAt = 0, 0, -10
	local time, next, shot = from, 1, 1
	local lastEgg = along(egg, from)
	local cupAt: Vector3? = nil
	local skipShown = false
	local parts = { IntroPlayer, IntroEgg, IntroFinale, IntroScreen, IntroSound } :: { any }

	local function fire(moment: Moment)
		local late = moment.At < from - 0.01
		local name, index = moment.Name, moment.Index
		for _, part in parts do
			part.event(name, index, late)
		end
		if name == "Clear" then
			hideEnd(true)
			later(function()
				hideEnd(false)
			end)
		elseif name == "Home" then
			hideEnd(false)
		elseif name == "Curtain" then
			-- The game's own screens slide in while the bars slide away.
			ui.slideHud(true)
			ui.Screen.Enabled = true
			ui.slideHud(false)
			IntroScreen.hideSkip()
		end
		if late then
			return
		end
		local strength = (Config.Shakes[name] or 0) + (if name == "Best" then index * Config.Shakes.BestGrows else 0)
		shake = math.max(shake, strength * (if VFX.calm() then 0.1 else 1))
		local flash = Config.Flashes[name]
		if flash and not VFX.calm() and os.clock() - flashAt >= Config.Flashes.Gap then
			flashAt, flashLeft = os.clock(), flash
		end
	end

	local function step(dt: number)
		dt = math.min(dt, 0.1)
		time = math.min(time + dt, Config.Length)
		while moments[next] and moments[next].At <= time do
			fire(moments[next])
			next += 1
		end
		hideCharacters()

		-- The ground rumbles until it bursts.
		if time > Config.Events.Rumble and time < Config.Events.Erupt then
			shake = math.max(shake, Config.Shakes.Rumble * (0.3 + 0.7 * (time - Config.Events.Rumble) / (Config.Events.Erupt - Config.Events.Rumble)) * (if VFX.calm() then 0.1 else 1))
		end
		for tag, clock in Config.Clocks do
			LifeClock.hold(tag, if time < Config.Events.Impact then clock.Is + (time - clock.At) * clock.Rate else nil)
		end

		-- WHERE EVERYTHING IS
		local cup = IntroPlayer.step(dt, time)
		cupAt = cup or cupAt
		local release = Config.Events.Release
		local at = along(egg, time)
		if cup then
			at = cup
		elseif cupAt and time < release + 0.3 then
			at = cupAt:Lerp(at, math.clamp((time - release) / 0.3, 0, 1)) -- out of the cup onto its path
		end
		local speed = (at - lastEgg).Magnitude / math.max(dt, 0.001)
		lastEgg = at
		local flown = math.clamp((time - Config.Events.Snap) / (Config.Events.Impact - Config.Events.Snap), 0, 1)
		local size = Config.Egg.Size + (Config.Egg.EndSize - Config.Egg.Size) * flown
		if time < release + 0.6 then
			size = Config.Egg.HeldSize + (Config.Egg.Size - Config.Egg.HeldSize) * math.clamp((time - release) / 0.6, 0, 1)
		end
		local visible = time >= Config.Hands.Appear and time < Config.Events.Impact
		local cometAt = if time < Config.Events.Slam then along(comet, time) else nil
		IntroEgg.step(dt, time, if visible then at else nil, size, speed, cometAt)
		IntroFinale.step(dt, time)
		IntroScreen.step(dt, time)
		IntroSound.step(dt, time)

		-- THE CAMERA
		while shots[shot + 1] and shots[shot + 1].From <= time do
			shot += 1
		end
		local view = shots[shot]
		local origin = if view.Frame == "Comet" then along(comet, time)
			elseif view.Frame == "Egg" then at
			elseif view.Frame == "Pad" then Config.Pad
			elseif view.Frame == "Home" then home
			elseif view.Frame == "Stage" then Config.Stage
			elseif view.Frame == "Crater" then Config.Crater.At
			else Vector3.zero
		local eye, look = origin + along(view.Eye, time), origin + along(view.Look, time)
		eye = Vector3.new(eye.X, math.max(eye.Y, GameConfig.getGroundY(eye.X) + 1.1), eye.Z)
		shake *= math.exp(-dt * 4.5)
		local t = time * 22
		local jolt = CFrame.Angles(math.noise(t, 1) * shake * 0.09, math.noise(t, 2) * shake * 0.09, math.noise(t, 3) * shake * 0.12)
		camera.CameraType = Enum.CameraType.Scriptable
		local fov = sample(view.Fov, time)
		camera.FieldOfView = if VFX.calm() then BASE_FOV + (fov - BASE_FOV) * 0.4 else fov
		camera.CFrame = CFrame.lookAt(eye, look) * CFrame.Angles(0, 0, math.rad(sample(view.Roll, time) * (if VFX.calm() then 0.2 else 1))) * jolt
		VFX.speedLines(if view.Frame == "Egg" and time < Config.Events.Impact then math.clamp((speed - 250) / 900, 0, 1) else 0, WHITE, dt)

		flashLeft = math.max(flashLeft - dt / Config.Flashes.Fade, 0)
		grade.Brightness = flashLeft
		if not skipShown and time - from >= Config.SkipAfter and time < Config.Events.Curtain then
			skipShown = true
			IntroScreen.showSkip()
		end
	end

	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value + 10, function(dt)
		if run ~= mine then
			return
		end
		local ok, problem = pcall(step, dt)
		if not ok then
			warn("[Intro] " .. tostring(problem))
			finish(true)
		elseif time >= Config.Length then
			finish(true)
		end
	end)
end

-- from: seconds, to start at a later shot. since: when the player began waiting. Returns false if it can't play now.
function Intro.play(ui: any, from: number?, since: number?): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if Intro.playing or Flight.active or not character or not humanoid or humanoid.Health <= 0 or not character:FindFirstChild("HumanoidRootPart") then
		return false
	end
	Intro.playing = true
	run += 1
	local mine = run
	local ok, problem = pcall(function()
		local stage = Instance.new("Folder")
		stage.Name = "Intro"
		later(function()
			stage:Destroy()
		end)
		later(showCharacters)
		for _, part in { IntroPlayer, IntroEgg, IntroFinale, IntroScreen, IntroSound } :: { any } do
			later(part.stop)
		end
		stage.Parent = workspace
		local gone = character.AncestryChanged:Connect(Intro.stop)
		local died = humanoid.Died:Connect(Intro.stop)
		later(function()
			gone:Disconnect()
			died:Disconnect()
		end)
		IntroScreen.onSkip = Intro.stop
		IntroScreen.loading(0, false)
		takeOver(ui);
		(workspace.CurrentCamera :: Camera).CameraType = Enum.CameraType.Scriptable
		ReplicatedStorage.Remotes.Intro:FireServer("Start")
		local home = Vector3.new(Config.HomeX, 1, GameConfig.getLaneZ(math.max(player:GetAttribute("Pen") or 3, 1)))
		local ready = load(stage, home, (from or 0) > 0, since or os.clock())
		if run ~= mine then
			return
		end
		if not ready then
			finish(true)
			return
		end
		IntroScreen.loaded()
		show(ui, from or 0, stage, home)
	end)
	if not ok then
		warn("[Intro] " .. tostring(problem))
		if run == mine then
			finish(true)
		end
	end
	return ok
end

-- Plays it for someone who joins for the first time. Until the save is there nobody knows who
-- that is, so the loading screen covers the wait.
function Intro.start(ui: any)
	player:GetAttributeChangedSignal("BestDistance"):Connect(function()
		if (player:GetAttribute("BestDistance") or 0) > 0 then
			GuideArrow.set("Launch", nil)
		end
	end)
	local began = os.clock()
	local function waiting(): boolean
		return os.clock() - began < Config.LoadLimit
	end
	IntroScreen.loading(0, false)
	while not player:GetAttribute("Loaded") and waiting() do
		task.wait()
	end
	if player:GetAttribute("NewHere") then
		while not (player.Character and player.Character:FindFirstChild("HumanoidRootPart") and player.Character:FindFirstChildOfClass("Humanoid")) and waiting() do
			task.wait()
		end
		if not player:HasAppearanceLoaded() then
			local since = os.clock()
			while not player:HasAppearanceLoaded() and os.clock() - since < 2 do
				task.wait()
			end
		end
		if Intro.play(ui, nil, began) then
			return
		end
		ReplicatedStorage.Remotes.Intro:FireServer("Done")
	end
	IntroScreen.stop()
end

return Intro
