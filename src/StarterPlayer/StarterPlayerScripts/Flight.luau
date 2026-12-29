--!strict
-- Flight: everything between letting go of the slingshot and "Click to continue":
-- the cinematic camera, the slow-motion release, the flight, the landing, the
-- growing egg and the hatch. The server has already decided it all; this only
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
local BiomeConfig = require(Modules:WaitForChild("BiomeConfig"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local PadFX = require(script.Parent:WaitForChild("PadFX"))
local SlingshotView = require(script.Parent:WaitForChild("SlingshotView"))

local Flight = {}
Flight.active = false -- true while our own launch owns the camera

local player = Players.LocalPlayer
local Launch = GameConfig.Launch
local Timing = GameConfig.Reveal.Timing
local METERS = GameConfig.MetersPerStud
local BASE_FOV = 70
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis

-- Other players' launches: a lighter show.
local OTHERS = 0.4 -- effect quality
local OTHERS_RANGE = 450 -- studs from the camera; further away the big effects are skipped
local OTHERS_GROW, OTHERS_CRACK, OTHERS_CREATURE = 0.5, 0.6, 2.2 -- seconds

local CREEP_LEFT = 0.65 -- share of the pull still in the bands when the slow motion ends
local WHITE_OUT = 0.2 -- seconds before the burst when the shell finally turns white
local CLOSE_FOV = 45 -- close-ups of the egg and small creatures; giants get a wider lens
local STAGE_POP = 0.38 -- how long one growth step takes; the rest of the stage it sits there
local GROW_TIME = 0.75 -- a hatched giant's burst up to full size
local HOP_TIME = 0.5 -- a small creature's jump out of the shell
local SAFE_Z, SAFE_Y = 60, 87 -- the camera stays inside this box over the lane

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
-- Calls step(dt, progress 0..1, seconds so far) every frame. The last call is
-- always at exactly 1.
local function during(seconds: number, step: (number, number, number) -> ())
	local time = 0
	while time < seconds do
		local dt = tick()
		time = math.min(time + dt, seconds)
		step(dt, time / seconds, time)
	end
end

-- Frame-rate independent lerp amount.
local function ease(dt: number, rate: number): number
	return 1 - math.exp(-dt * rate)
end
-- 0..1 that shoots a little past 1 and settles.
local function popOut(s: number): number
	return TweenService:GetValue(s, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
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

-- CAMERA -----------------------------------------------------------------------
local view, lens = CFrame.identity, BASE_FOV -- our shot, before shake

local function keepClear(position: Vector3): Vector3
	return Vector3.new(position.X, math.clamp(position.Y, GameConfig.getGroundY(position.X) + 1.5, SAFE_Y), math.clamp(position.Z, -SAFE_Z, SAFE_Z))
end

-- Eases the shot toward a goal and shows it. Shake turns the camera more than
-- it moves it, so it reads the same on a chick and on a giant.
local function shoot(goal: CFrame, fov: number, dt: number, rate: number)
	local amount = ease(dt, rate)
	view = view:Lerp(goal, amount)
	lens += (fov - lens) * amount
	shake = math.max(shake - dt * 7, 0)
	local t = os.clock() * 30
	local jitter = Vector3.new(math.noise(t, 1), math.noise(t, 2), math.noise(t, 3)) * shake
	local camera = workspace.CurrentCamera :: Camera
	-- Respawning mid-flight hands the camera back to the default scripts.
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	camera.CFrame = CFrame.new(keepClear(view.Position + jitter * 0.2)) * view.Rotation * CFrame.Angles(jitter.X * 0.02, jitter.Y * 0.02, jitter.Z * 0.014)
	camera.FieldOfView = lens
end
-- A hard cut.
local function cutTo(goal: CFrame, fov: number, dt: number)
	view, lens = goal, fov
	shoot(goal, fov, dt, 0)
end

-- How far back the camera has to be for something this big to fill `share` of
-- the screen's height and still fit its width, on phones held upright too.
local function standOff(height: number, width: number, share: number, fov: number): number
	local screen = (workspace.CurrentCamera :: Camera).ViewportSize
	local aspect = math.max(screen.X, 1) / math.max(screen.Y, 1)
	local tall = 2 * math.tan(math.rad(fov / 2))
	return math.clamp(math.max(height / (share * tall), width / (0.86 * tall * aspect)) + width * 0.4, 10, 420)
end

-- A shot of something standing at `feet`. back = 1 looks down the lane, -1
-- looks back at the hub; angle turns the camera around the subject. `raise`
-- lifts the subject above the middle, as a share of the screen's height.
local function frameShot(feet: Vector3, height: number, width: number, back: number, angle: number, share: number, raise: number, fov: number): CFrame
	local away = standOff(height, width, share, fov)
	local eye = feet + Vector3.new(-back * math.cos(angle) * away, math.max(4, height * 0.35), math.sin(angle) * away)
	local drop = raise * away * 2 * math.tan(math.rad(fov / 2))
	return CFrame.lookAt(keepClear(eye), feet + UP * (height / 2 - drop))
end

-- Bigger things fill more of the screen, so growth shows although the camera
-- backs away from it.
local function eggShare(scale: number): number
	return 0.66 - 0.36 / scale ^ 0.8
end
local function creatureShare(height: number): number
	return math.clamp(0.35 + 0.03 * math.log(height, 2), 0.36, 0.54)
end
local function creatureFov(height: number): number
	return CLOSE_FOV + math.min(height / 100, 1) * 15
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
	ownThread = nil
	shake = 0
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

-- Resizes an egg together with its welded glow layer: pose(scale, ground, tilt).
-- scale is per axis, 1 = the size it flew at; ground is the point under it.
local function eggPoser(egg: BasePart): (Vector3, Vector3, CFrame?) -> ()
	local size = egg.Size
	local layer = egg:FindFirstChild("Glow") :: BasePart?
	local weld = if layer then layer:FindFirstChildOfClass("Weld") else nil
	local layerSize = if layer then layer.Size else Vector3.one
	local offset = if weld then weld.C0 else CFrame.identity
	return function(scale: Vector3, ground: Vector3, tilt: CFrame?)
		egg.Size = size * scale
		if layer and weld then
			layer.Size = layerSize * scale
			weld.C0 = offset.Rotation + offset.Position * scale
		end
		egg.CFrame = CFrame.new(ground + UP * (size.Y * scale.Y / 2)) * (tilt or CFrame.identity)
	end
end

-- White cracks with an `edge` coloured rim that branch out from the side facing
-- `toward`. They are welded to the egg, which must stand straight right now.
-- Returns set(progress 0..1).
local function crackShell(egg: BasePart, toward: Vector3, branches: number, edge: Color3): (number) -> ()
	local half = egg.Size / 2
	local front = (toward + UP * 0.25).Unit
	local right = front:Cross(UP).Unit
	local up = right:Cross(front)
	local pieces: { any } = {}
	-- The point on the shell `reach` radians away from the middle of the cracks.
	local function onShell(angle: number, reach: number): Vector3
		local way = front * math.cos(reach) + (right * math.cos(angle) + up * math.sin(angle)) * math.sin(reach)
		return way / (way / half).Magnitude
	end
	local function branch(angle: number, reach: number, steps: number, width: number, start: number)
		local from = onShell(angle, reach)
		for step = 1, steps do
			reach += 0.2 + math.random() * 0.12
			angle += (math.random() - 0.5) * 0.9 / (1 + reach)
			local to = onShell(angle, reach)
			local wide = width * (1 - 0.7 * (step - 1) / steps)
			local middle = (from + to) / 2
			local offset = CFrame.lookAt(middle, to, middle.Unit)
			local long = (to - from).Magnitude
			local at = start + step * 0.11
			-- Deep enough to show even where the egg isn't a perfect ellipsoid.
			-- The rim is wider but lower, so the white always lies on top.
			for layer = 1, 2 do
				local rim = layer == 1
				local across = if rim then wide * 1.4 + half.X * 0.035 else wide
				local part = prop(Vector3.new(across, half.X * (if rim then 0.13 else 0.2), long + across * 0.6), if rim then edge else WHITE, if rim then Enum.Material.SmoothPlastic else Enum.Material.Neon)
				part.Name = "Crack"
				part.Transparency = 1
				part.Anchored, part.Massless = false, true
				part.CFrame = egg.CFrame * offset
				local weld = Instance.new("Weld")
				weld.Part0, weld.Part1, weld.C0 = egg, part, offset
				weld.Parent = part
				part.Parent = egg
				table.insert(pieces, { Part = part, Offset = offset, Weld = weld, At = at })
			end
			if steps > 4 and step == 3 then
				branch(angle + 0.5, reach, 2, wide * 0.7, at)
			end
			from = to
		end
	end
	for index = 1, branches do
		branch(index / branches * math.pi * 2 + math.random() * 0.4, 0, 6, half.X * 0.075, math.random() * 0.12 - 0.1)
	end
	local natural = egg.Size.Y
	return function(progress: number)
		local swell = egg.Size.Y / natural -- the shell bulges; stay on top of it
		for _, piece in pieces do
			piece.Part.Transparency = 1 - math.clamp((progress - piece.At) * 8, 0, 1)
			piece.Weld.C0 = piece.Offset.Rotation + piece.Offset.Position * swell
		end
	end
end

-- THE SHOW ---------------------------------------------------------------------
-- Slow motion while the die rolls: light opens up around the slingshot and the
-- egg creeps forward in its bands. It stays on the line of the pull, because
-- SlingshotView keeps the bands taut on it until SlingshotView.launch. Returns
-- where the egg ends up.
local function slowRelease(egg: BasePart, wake: any, info: any, side: number, colors: { Color3 }, stage: Instance): Vector3
	local lane = Vector3.new(0, 0, info.Origin.Z)
	local loaded, pull = lane + Launch.LoadedAt, Launch.PullBack * info.Charge
	local set = slowBurst(loaded, colors, stage)
	during(Timing.Die, function(dt, s, time)
		local position = loaded + pull * (1 - (1 - CREEP_LEFT) * s)
		egg.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, -time * 0.5)
		wake.update(position, time * 0.15, 0)
		set(s)
		-- From down the lane, because the pad's spikes stand on both sides. It looks
		-- between the arms at the egg and the player behind it, and aims above the
		-- egg to keep the upper screen free for the die.
		local eye = lane + Vector3.new(19 - 5 * s, 8.5 - s, side * 5)
		cutTo(CFrame.lookAt(eye, lane + Vector3.new(-4, 7.4, 0)), 48 - 4 * s, dt)
	end)
	return loaded + pull * CREEP_LEFT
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
		reveal.rollDie()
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
	local fov = lens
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
				Audio.play("Boom", 0.9 + index * 0.12, 0.6)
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

	-- LANDING
	local landing = Vector3.new(math.min(info.Total * perMeter, wallX), GameConfig.getGroundY(info.Total * perMeter), info.Origin.Z)
	local pet, tier = info.Pet, GameConfig.Tiers[info.Pet.Tier]
	local rank: number = tier.Rank
	local glow = GameConfig.Biomes[biomeIndex].Glow
	local stages = info.Stages
	local eggSize = egg.Size
	local poseEgg = eggPoser(egg)
	local scale: number = stages[1].Scale
	local lastScale: number = stages[#stages].Scale
	local height = GameConfig.getPetHeight(pet)
	local petWidth, petDepth, _, petFront = PetFactory.getFootprint(pet)

	-- Keeps something this wide off the platform and out of the canyon walls.
	local function clearSpot(reachX: number, reachZ: number): Vector3
		local room = math.max(SAFE_Z - reachZ, 0)
		local x = math.max(math.min(landing.X, wallX + 6 - reachX), edge + 2 + reachX)
		return Vector3.new(x, landing.Y, math.clamp(landing.Z, -room, room))
	end
	local function eggSpot(size: number): Vector3
		return clearSpot(eggSize.X * size / 2, eggSize.Z * size / 2)
	end

	-- Close to the hub there is no room behind the egg, and the slingshots would
	-- block the view. Then the camera cuts to the other side and looks back.
	local farthest = math.max(
		standOff(eggSize.Y * lastScale, eggSize.X * lastScale, eggShare(lastScale), CLOSE_FOV),
		standOff(height, petWidth, creatureShare(height), creatureFov(height))
	)
	local back = if landing.X - farthest < edge + 8 then -1 else 1
	local angle = 0.3 * side
	local function shootEgg(size: number, push: number, dt: number, rate: number)
		angle -= side * dt * 0.03 -- never quite still
		shoot(frameShot(eggSpot(size), eggSize.Y * size, eggSize.X * size, back, angle, eggShare(size) + push, 0.04, CLOSE_FOV), CLOSE_FOV, dt, rate)
	end

	if wake then
		wake.stop()
	end
	slingTrail.stop()
	ribbon.Enabled = false
	light.Brightness, light.Range = 0.8, 24
	if isMine then
		hideSigns()
	end
	local groundColor = BiomeConfig.getStyle(biomeIndex).GroundA
	local impact = landing + UP * 2
	crater(landing, groundColor, Launch.CraterSize, stage)
	if worthIt(landing) then
		burst(impact, groundColor, 24 * quality, 34, 1.6)
		burst(landing + UP, groundColor:Lerp(WHITE, 0.6), 26 * quality, 30, 4, "Smoke")
		VFX.shock(floorAt(landing), glow, 34, 0.6, 3)
		VFX.shards(impact, { groundColor, groundColor:Lerp(WHITE, 0.25) }, math.floor(24 * quality), 46, 1.6, { Material = Enum.Material.SmoothPlastic })
	end
	if isMine then
		VFX.shock(floorAt(landing), WHITE, 20, 0.4, 2.4)
		Audio.wind(0)
		Audio.play("Land", 0.8, 1)
		Audio.play("Boom", 1.1, 0.7)
		ui.setDistance(info.Total)
		setShake(Launch.LandShake)
		VFX.bloom(0.15, 0.2)
		VFX.speedLines(0, WHITE, 0)
		-- Low on the screen and gone before the egg's own words come.
		if info.NewBest or info.FirstThrow then
			ui.lowerCallouts(true)
		end
		if info.NewBest then
			ui.setNewBest()
			ui.callout("NEW BEST!", Color3.fromRGB(255, 226, 60), 0.4)
			Audio.fanfare(5)
		elseif info.FirstThrow then
			ui.callout("BEGINNER'S LUCK!", Color3.fromRGB(140, 255, 120), 0.4)
			Audio.fanfare(4)
		end
		if back < 0 then
			local wide = CLOSE_FOV + 12
			cutTo(frameShot(eggSpot(scale), eggSize.Y * scale, eggSize.X * scale, back, angle, 0.24, 0.04, wide), wide, 0)
		end
	end
	-- A frozen beat with the egg squashed flat, then it springs back.
	local function squash(amount: number, tilt: CFrame?)
		poseEgg(Vector3.new(1 + amount * 0.35, 1 - amount * 0.45, 1 + amount * 0.35) * scale, eggSpot(scale), tilt)
	end
	local flat = if VFX.calm() then 0.3 else 1
	squash(flat)
	during(Launch.LandHold, function(dt)
		if isMine then
			shoot(view, lens, dt, 0)
		end
	end)
	during(Timing.Settle, function(dt, s, time)
		local left = (1 - s) ^ 2 * flat
		squash(-math.sin(time * 26) * left * 0.6, CFrame.Angles(0, 0, math.sin(time * 34) * left * 0.25))
		if isMine then
			shootEgg(scale, 0, dt, 9)
		end
	end)

	-- THE EGG GROWS, one stage at a time
	local whiten: Highlight? = nil
	if isMine then
		local cover = Instance.new("Highlight")
		cover.FillColor, cover.FillTransparency, cover.OutlineTransparency = WHITE, 1, 1
		cover.DepthMode = Enum.HighlightDepthMode.Occluded
		cover.Parent = egg
		whiten = cover
		ui.callout("", WHITE, 0) -- in fast mode one may still be up
		ui.lowerCallouts(false)
		for index, item in stages do
			reveal.showStage(index)
			local from: number, to: number = scale, item.Scale
			scale = to
			local spot = eggSpot(to)
			-- Stage 1 is calm; every later one is louder. No bloom: a pale shell
			-- would burn out and lose its spots.
			if index > 1 then
				VFX.shock(floorAt(spot), glow, 9 + to * 7, 0.5, 1 + to * 0.4)
				burst(spot + UP, groundColor:Lerp(WHITE, 0.6), 8 + index * 4, 14 + to * 6, 2 + to, "Smoke")
				VFX.shards(spot + UP, { groundColor, WHITE }, 4 + index * 3, 24 + to * 7, 0.6 + to * 0.25, {
					Material = Enum.Material.SmoothPlastic, Spread = Vector3.new(eggSize.X * to, 0, eggSize.Z * to),
				})
			end
			setShake(0.15 + (index - 1) * 0.9)
			light.Range = math.min(24 + index * 8, 60)
			light.Brightness = 0.4 + index * 0.1
			local glare = (index - 1) * (if VFX.calm() then 0.02 else 0.06)
			local bump = if index == 1 then 0.03 else 0.06
			during(Timing.Stage, function(dt, _, time)
				local p = math.min(time / STAGE_POP, 1)
				local pulse = math.sin(p * math.pi)
				local size = from + (to - from) * popOut(p) + pulse * bump * to
				-- It stretches up as it pops, then breathes until the next stage.
				local stretch = pulse * bump * 1.6 + math.sin(time * 9) * 0.012 * p
				poseEgg(Vector3.new(size * (1 - stretch), size * (1 + stretch), size * (1 - stretch)), spot)
				cover.FillTransparency = 1 - glare * (1 - p)
				shootEgg(to, 0, dt, 9)
			end)
		end
	else
		local from = scale
		scale = lastScale
		during(OTHERS_GROW, function(_, s)
			poseEgg(Vector3.one * (from + (lastScale - from) * popOut(s)), eggSpot(lastScale))
		end)
	end

	-- CRACKS
	local spot = eggSpot(scale)
	local tall = eggSize.Y * scale
	local middle = spot + UP * (tall / 2)
	poseEgg(Vector3.one * scale, spot)
	local rays = Instance.new("Folder")
	rays.Name = "Rays"
	rays.Parent = stage
	local setRays = VFX.crack(middle, tier.Color, rays, if isMine then 8 + rank else 4)
	local setCracks: ((number) -> ())? = nil
	local rayLight: PointLight? = nil
	if isMine then
		-- Coloured and see-through, or they would hide the shell and its cracks.
		for _, item in rays:GetDescendants() do
			if item:IsA("Beam") then
				item.Color = ColorSequence.new(tier.Color)
				item.LightEmission, item.Brightness = 0.5, 0.8
				item.Transparency = NumberSequence.new(0.55, 1)
			elseif item:IsA("PointLight") then
				rayLight = item
			end
		end
		setCracks = crackShell(egg, Vector3.new(-back * math.cos(angle), 0, math.sin(angle)), 5 + math.floor(rank / 2), tier.Color:Lerp(Color3.new(0, 0, 0), 0.6))
		reveal.crack()
	end
	local gentle = if VFX.calm() then 0.3 else 1
	local crackTime = if isMine then Timing.Crack + Timing.RankCrack * rank else OTHERS_CRACK
	during(crackTime, function(dt, s, time)
		setRays(s)
		local rattle = (0.03 + s * 0.09) * gentle
		local swell = scale * (1 + s * s * 0.06)
		poseEgg(Vector3.one * swell, spot, CFrame.Angles(math.sin(time * 53) * rattle * 0.6, 0, math.sin(time * 41) * rattle))
		if setCracks and whiten then
			setCracks(math.min(s * 1.25, 1)) -- all open a moment before it bursts
			local last = math.clamp((time - crackTime + WHITE_OUT) / WHITE_OUT, 0, 1)
			whiten.FillTransparency = 1 - last * last * (if VFX.calm() then 0.3 else 0.7)
			if rayLight then
				rayLight.Brightness = s * 1.2 -- after setRays, which makes it far brighter
			end
			setShake(s * (0.6 + rank * 0.14))
			shootEgg(scale, s * 0.06, dt, 8)
		end
	end)

	-- THE EGG BURSTS
	local layer = egg:FindFirstChild("Glow")
	local shellColors = { egg.Color, if layer and layer:IsA("BasePart") then layer.Color else glow, egg.Color:Lerp(WHITE, 0.5) }
	rays:Destroy()
	egg:Destroy()
	if worthIt(middle) then
		VFX.shards(middle, shellColors, math.floor(54 * quality), 30 + tall * 2.6, 0.7 + tall * 0.17, {
			Material = Enum.Material.SmoothPlastic, Spread = eggSize * scale * 0.7, Life = 1.6,
		})
		VFX.reveal(middle, tier.Color, rank, shellColors[1], quality)
	end

	local model = PetFactory.createPet(pet)
	local rise = PetFactory.getHeight(pet)
	local giant, fullScale = GameConfig.isGiant(pet), model:GetScale()
	local home = clearSpot(math.max(petFront, petDepth - petFront), petWidth / 2)
	-- Pets look along -Z; this turns them to the camera.
	local facing = math.atan2(back * math.cos(angle), -math.sin(angle))
	-- Giants start as big as the egg was and burst up to full size. Animator only
	-- takes over once they stop growing, so it never learns a half-grown pose.
	local small = math.clamp(tall / height, 0.05, 0.6)
	model:SetAttribute("NoPop", true)
	if giant then
		model:RemoveTag("Pet")
		model:ScaleTo(fullScale * small)
		model:PivotTo(CFrame.new(spot + UP * rise * small) * CFrame.Angles(0, facing, 0))
	else
		model:PivotTo(CFrame.new(spot + UP * rise) * CFrame.Angles(0, facing, 0))
	end
	model.Parent = stage
	local born = os.clock()

	if isMine then
		reveal.showCreature()
		VFX.bloom(0.12 + rank * 0.03, 0.18)
		flash(WHITE, 0.6, 0.18)
		setShake(1.4 + rank * 0.35)
		if pet.Tier == "Secret" then
			VFX.glitch(1.1)
		end
		if rank >= GameConfig.AnnounceRank then
			-- Freeze frame: grey world, then colour slams back.
			tint.Saturation = if VFX.calm() then -0.4 else -1
			during(0.38, function(dt)
				shoot(view, lens, dt, 0)
			end)
			TweenService:Create(tint, TweenInfo.new(0.2), { Saturation = 0.25 }):Play()
			setShake(5)
			burst(middle, tier.Color, 160, 80, 3)
			VFX.shock(floorAt(spot), tier.Color, 70, 0.9, 5)
		end
	end

	-- THE CREATURE
	local shown, grown = 0, not giant
	-- Animator drops a new small creature in from 7 x this high in 0.6 seconds.
	-- Taking that off again leaves its twirl, on top of our jump out of the shell.
	local dropIn = 7 * math.max(model:GetAttribute("Scale") or 1, height / 6)
	local function present(dt: number)
		shown += dt
		local turn = CFrame.Angles(0, facing + math.sin(shown * 0.8) * 0.22, 0)
		local size = 1
		if giant then
			if not grown then
				local s = math.min(shown / GROW_TIME, 1)
				grown = s >= 1
				size = if grown then 1 else small + (1 - small) * popOut(s)
				model:ScaleTo(fullScale * size)
				if grown then
					model:AddTag("Pet")
					if worthIt(home) then
						VFX.shock(floorAt(home), tier.Color, math.min(height, 70), 0.8, 4)
					end
					if isMine then
						setShake(3)
						Audio.play("Boom", 0.6, 1)
					end
				end
			end
			model:PivotTo(CFrame.new(spot:Lerp(home, math.min(size, 1)) + UP * rise * size) * turn)
		else
			local s = math.min(shown / HOP_TIME, 1)
			local left = math.max(1 - (os.clock() - born) / 0.6, 0)
			local lift = math.sin(s * math.pi) * height * 0.6 - left * left * dropIn
			model:PivotTo(CFrame.new(spot:Lerp(home, s) + UP * (rise + lift)) * turn)
		end
		if isMine then
			local now = math.min(size, 1)
			local orbit = angle + math.sin(shown * 0.4) * 0.1
			local fov = creatureFov(height)
			shoot(frameShot(spot:Lerp(home, now), height * now, petWidth * now, back, orbit, creatureShare(height), 0.03, fov), fov, dt, 7)
		end
	end
	local showFor = if isMine then Timing.Creature + Timing.RankCreature * rank else OTHERS_CREATURE
	while shown < showFor do
		present(tick())
	end

	if isMine then
		-- The words wait for a click in their own thread, so the camera and the
		-- creature keep moving meanwhile. They step themselves: no tick() here.
		local done = false
		task.spawn(function()
			local ok, problem = pcall(reveal.waitForContinue)
			if not ok then
				warn("[Flight] " .. tostring(problem))
			end
			done = true
		end)
		local waited = 0
		while not done and waited < 21 do -- it continues by itself after 20
			local dt = RunService.RenderStepped:Wait()
			waited += dt
			present(dt)
		end
	end
end

-- Plays one launch from start to end. Runs for every player's launches; only
-- our own takes the camera and tells the server when it is over.
function Flight.play(info: any)
	local isMine = info.UserId == player.UserId
	if isMine then
		Flight.active = true
		ownThread = coroutine.running()
		local camera = workspace.CurrentCamera :: Camera
		view, lens = camera.CFrame, camera.FieldOfView
	end
	local stage = Instance.new("Folder")
	stage.Name = "Flight"
	stage.Parent = effects
	local ok, problem = pcall(runFlight, info, stage)
	if not ok then
		warn("[Flight] " .. tostring(problem))
	end
	if isMine then
		handBack()
	end
	stage:Destroy()
end

function Flight.start(givenUi: any)
	ui, reveal = givenUi, givenUi.reveal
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
