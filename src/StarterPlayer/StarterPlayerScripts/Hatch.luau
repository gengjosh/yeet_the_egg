--!strict
-- Hatch: everything from the egg's landing to "Click to continue": the buildup,
-- the cracks, the burst, the creature. Flight plays the launch before it and
-- shares this file's clock and camera. All amounts are in HatchConfig, the words
-- in RevealUI. The server has already decided it all; this only plays it.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))
local BiomeConfig = require(Modules:WaitForChild("BiomeConfig"))
local Config = require(Modules:WaitForChild("HatchConfig"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Animator = require(script.Parent:WaitForChild("Animator"))
local BiomeView = require(script.Parent:WaitForChild("BiomeView"))

local Hatch = {}

local Timing, Shake, EggMoves, Lens, Sound = Config.Timing, Config.Shake, Config.Egg, Config.Camera, Config.Sound
local Amounts, Glow = Config.Amounts, Config.Glow
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local CASH, GOLD = Color3.fromRGB(96, 220, 90), Color3.fromRGB(255, 214, 70)
local UP = Vector3.yAxis
local SAFE_Z, SAFE_Y = 60, 87 -- the camera stays inside this box over the lane
local OTHERS = 0.4 -- effect quality of other players' hatches
local OTHERS_RANGE = 450 -- studs from the camera; further away their big effects are skipped
local STRIKE_GAP = 0.36 -- real seconds between lightning strikes, so they never strobe
local CRACK_LINE = 4 -- pieces in one crack

local ui: any = nil
local reveal: any = nil

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "HatchGrade"
grade.Enabled = false
grade.Parent = Lighting

local glowFolder = Instance.new("Folder")
glowFolder.Name = "HatchGlow"
glowFolder.Parent = workspace

local calm, calmAt = false, -1
local function isCalm(): boolean
	if os.clock() - calmAt > 0.25 then
		calm, calmAt = VFX.calm(), os.clock()
	end
	return calm
end

-- Share of the particles this device should show.
local function detail(): number
	local ok, level = pcall(function(): number
		return (UserSettings() :: any):GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	local amount = 1
	if not ok or level == 0 then -- automatic: guess from the kind of device
		amount = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then Amounts.MediumQuality else 1
	elseif level <= 3 then
		amount = Amounts.LowQuality
	elseif level <= 6 then
		amount = Amounts.MediumQuality
	end
	return if isCalm() then math.min(amount, Amounts.Calm) else amount
end

-- CLOCK AND CAMERA, shared with Flight ------------------------------------------
local owner: thread? = nil -- the thread that plays our own launch
local view, lens = CFrame.identity, 70 -- our shot, before shake
local shake, punch = 0, 0
local flashAt, flashSize = -10, 0
local grey = 0 -- how much colour the slow motion takes away

-- Waits a frame. Our own launch runs faster in fast mode and while clicking.
function Hatch.tick(): number
	local dt = RunService.RenderStepped:Wait()
	if coroutine.running() == owner then
		dt *= reveal.speed()
		reveal.step(dt)
	end
	return dt
end
local tick = Hatch.tick
-- Calls step(dt, progress 0..1, seconds so far) every frame. The last call is
-- always at exactly 1.
function Hatch.during(seconds: number, step: (number, number, number) -> ())
	local time = 0
	while time < seconds do
		local dt = tick()
		time = math.min(time + dt, seconds)
		step(dt, time / seconds, time)
	end
end
local during = Hatch.during

-- Frame-rate independent lerp amount.
function Hatch.ease(dt: number, rate: number): number
	return 1 - math.exp(-dt * rate)
end
local ease = Hatch.ease

-- Reduced-motion players get a hint of shake only.
function Hatch.setShake(amount: number)
	shake = if isCalm() then amount * Shake.Calm else amount
end
local function addShake(amount: number)
	shake = math.max(shake, if isCalm() then amount * Shake.Calm else amount)
end
-- Tightens the view for a moment (degrees); a negative amount throws it wider.
local function kick(amount: number)
	if not isCalm() then
		punch = math.clamp(punch + amount, -10, 10)
	end
end
-- A soft full-screen flash. Runs on real time, so clicking can't turn several of
-- them into a flicker.
local function flash(strength: number)
	local now = os.clock()
	if isCalm() or now - flashAt < Config.Flash.Gap then
		return
	end
	flashAt, flashSize = now, math.clamp(strength, 0, 0.6)
end
local function updateGrade()
	local age, level = os.clock() - flashAt, 0
	if age < Config.Flash.Rise then
		level = age / Config.Flash.Rise
	elseif age < Config.Flash.Rise + Config.Flash.Fall then
		level = (1 - (age - Config.Flash.Rise) / Config.Flash.Fall) ^ 2
	end
	grade.Brightness, grade.Saturation = flashSize * level, -grey
	grade.Enabled = level > 0 or grey > 0
end

function Hatch.keepClear(position: Vector3): Vector3
	return Vector3.new(position.X, math.clamp(position.Y, GameConfig.getGroundY(position.X) + 1.5, SAFE_Y), math.clamp(position.Z, -SAFE_Z, SAFE_Z))
end
local keepClear = Hatch.keepClear

-- Eases the shot toward a goal and shows it. Shake turns the camera more than
-- it moves it, so it reads the same on a chick and on a giant.
function Hatch.shoot(goal: CFrame, fov: number, dt: number, rate: number)
	local amount = ease(dt, rate)
	view = view:Lerp(goal, amount)
	lens += (fov - lens) * amount
	shake = math.max(shake - dt * 7, 0)
	punch *= math.exp(-dt * 8)
	local t = os.clock() * 30
	local jitter = Vector3.new(math.noise(t, 1), math.noise(t, 2), math.noise(t, 3)) * shake
	local camera = workspace.CurrentCamera :: Camera
	-- Respawning mid-flight hands the camera back to the default scripts.
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	camera.CFrame = CFrame.new(keepClear(view.Position + jitter * 0.2)) * view.Rotation * CFrame.Angles(jitter.X * 0.02, jitter.Y * 0.02, jitter.Z * 0.014)
	camera.FieldOfView = math.clamp(lens - punch, 20, 115)
	updateGrade()
end
local shoot = Hatch.shoot
-- A hard cut.
function Hatch.cutTo(goal: CFrame, fov: number, dt: number)
	view, lens = goal, fov
	shoot(goal, fov, dt, 0)
end
function Hatch.fov(): number
	return lens
end

-- Flight calls these around our own launch, from the thread that plays it.
function Hatch.takeCamera()
	owner = coroutine.running()
	local camera = workspace.CurrentCamera :: Camera
	view, lens = camera.CFrame, camera.FieldOfView
	shake, punch, grey, flashAt = 0, 0, 0, -10
	BiomeView.setMood(glowFolder, nil) -- somebody else's sky ends where our show begins
end
function Hatch.letGo()
	owner = nil
	shake, punch, grey, flashAt = 0, 0, 0, -10
	grade.Brightness, grade.Saturation, grade.Enabled = 0, 0, false
end

-- FRAMING ------------------------------------------------------------------------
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
	return Lens.Fov + math.min(height / 100, 1) * (Lens.GiantFov - Lens.Fov)
end

-- PIECES -------------------------------------------------------------------------
-- A part that is only there to be looked at.
local function prop(size: Vector3, color: Color3, material: Enum.Material, wedge: boolean?): BasePart
	local part: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Material, part.Color, part.Size = material, color, size
	if material == Enum.Material.SmoothPlastic then
		part.MaterialVariant = BiomeConfig.StudVariant
	end
	return part
end

local function floorAt(position: Vector3): CFrame
	return CFrame.new(position.X, GameConfig.getGroundY(position.X) + 0.7, position.Z)
end

-- 0 to 1 from a creature's id, the same on every client.
local function luckOf(uid: any): number
	local total, text = 7, tostring(uid)
	for index = 1, #text do
		total = (total * 31 + string.byte(text, index)) % 1000003
	end
	return total / 1000003
end

-- A dent and a ring of thrown-up earth where the egg came down.
local function crater(position: Vector3, color: Color3, size: number, stage: Instance)
	local floor = GameConfig.getGroundY(position.X)
	local dark = color:Lerp(BLACK, 0.45)
	local function piece(shape: Enum.PartType, cframe: CFrame, full: Vector3, tone: Color3)
		local part = prop(full * 0.3, tone, Enum.Material.SmoothPlastic) :: Part
		part.Shape, part.CFrame = shape, cframe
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

-- The egg as something soft: it rocks on its foot, squashes and springs back.
-- Set the fields, then call step every frame.
local function eggBody(egg: BasePart): any
	local size = egg.Size
	-- A welded glow layer changes size along with the shell.
	local layer = egg:FindFirstChild("Glow") :: BasePart?
	local weld = if layer then layer:FindFirstChildOfClass("Weld") else nil
	local layerSize = if layer then layer.Size else Vector3.one
	local offset = if weld then weld.C0 else CFrame.identity
	local body: any = {
		Size = size, Scale = 1, Ground = egg.Position, Lift = 0, Shift = Vector3.zero,
		Rock = 0, Speed = EggMoves.SpeedMin, -- how far and how fast it rocks
		Squash = 0, Push = 0, -- a spring; above 0 is flat, below 0 is stretched
	}
	local phase = 0
	function body.hit(amount: number)
		body.Push += amount * 34 -- squashes by about `amount` before it springs back
	end
	function body.step(dt: number)
		-- Short steps keep the spring steady at low frame rates.
		local left = math.min(dt, 0.25)
		while left > 0 do
			local short = math.min(left, 1 / 60)
			body.Push -= (body.Squash * 420 + body.Push * 15) * short
			body.Squash += body.Push * short
			left -= short
		end
		phase += dt * body.Speed
		local flat = math.clamp(body.Squash, -0.4, 0.5)
		local scale = Vector3.new(1 + flat * 0.55, 1 - flat, 1 + flat * 0.55) * math.max(body.Scale, 0.05)
		egg.Size = size * scale
		if layer and weld then
			layer.Size = layerSize * scale
			weld.C0 = offset.Rotation + offset.Position * scale
		end
		local tilt = CFrame.Angles(math.sin(phase * 0.83 + 1) * body.Rock * 0.6, 0, math.sin(phase) * body.Rock)
		egg.CFrame = CFrame.new(body.Ground + body.Shift + UP * body.Lift) * tilt * CFrame.new(0, size.Y * scale.Y / 2, 0)
	end
	return body
end

-- Long jagged cracks in the side of the shell that faces `toward`, each with
-- shafts of light coming out. open(index, color) adds one and returns where it is.
local function shellCracks(egg: BasePart, toward: Vector3): any
	local natural = egg.Size
	local half = natural / 2
	local front = (toward + UP * 0.25).Unit
	local right = front:Cross(UP).Unit
	local up = right:Cross(front)
	local pieces: { any } = {}
	local shafts: { any } = {}
	local poppedAt = -10
	local cracks: any = { Light = 0 } -- how bright the shafts are

	-- The point on the shell that lies x to the right of and y above the middle,
	-- both in radians.
	local function onShell(x: number, y: number): Vector3
		local reach = math.sqrt(x * x + y * y)
		local way = front
		if reach > 0.001 then
			local far = math.min(reach, 1.35)
			way = front * math.cos(far) + (right * x + up * y) / reach * math.sin(far)
		end
		return way / math.max((way / half).Magnitude, 0.001)
	end
	local function piece(from: Vector3, to: Vector3, wide: number, color: Color3, wait: number)
		local middle = (from + to) / 2
		local long = (to - from).Magnitude
		if long < 0.02 then
			return
		end
		local offset = CFrame.lookAt(middle, to, middle.Unit)
		-- Deep enough to show even where the egg isn't a perfect ellipsoid. The dark
		-- rim is wider but lower, so the bright core always lies on top.
		for layer = 1, 2 do
			local rim = layer == 1
			local across = if rim then wide * 1.4 + half.X * 0.035 else wide
			local part = prop(Vector3.new(across, half.X * (if rim then 0.13 else 0.2), long + across * 0.6), if rim then color:Lerp(BLACK, 0.65) else color:Lerp(WHITE, 0.6), if rim then Enum.Material.SmoothPlastic else Enum.Material.Neon)
			part.Name = "Crack"
			part.Transparency = 1
			part.Anchored, part.Massless = false, true
			part.CFrame = egg.CFrame * offset
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = egg, part, offset
			weld.Parent = part
			part.Parent = egg
			table.insert(pieces, { Part = part, Weld = weld, Offset = offset, Wait = wait, Rim = rim })
		end
	end

	function cracks.open(index: number, color: Color3): Vector3
		-- All light turns to the newest colour.
		for _, item in pieces do
			if not item.Rim then
				item.Part.Color = color:Lerp(WHITE, 0.6)
			end
		end
		for _, shaft in shafts do
			shaft.Beam.Color = ColorSequence.new(color)
		end
		local angle = 0.8 + index * 2.4 -- spreads any number of them evenly
		local reach = if index == 1 then 0.08 else 0.3 + 0.32 * (index * 0.618 % 1)
		local x, y = math.cos(angle) * reach, math.sin(angle) * reach
		local heading = angle + 1.2 + math.random() * 0.7
		local alongX, alongY = math.cos(heading), math.sin(heading)
		local step = 0.24 + 0.018 * index
		local function corner(at: number): Vector3
			local along = (at - CRACK_LINE / 2) * step
			local jag = (if at % 2 == 0 then 1 else -1) * (0.05 + math.random() * 0.06)
			return onShell(x + alongX * along - alongY * jag, y + alongY * along + alongX * jag)
		end
		local from = corner(0)
		for at = 1, CRACK_LINE do
			local to = corner(at)
			local off = math.abs(at - 0.5 - CRACK_LINE / 2) -- from the middle outward
			piece(from, to, half.X * 0.085 * (1 - off * 0.24), color, off * 0.045)
			if at == 2 then
				piece(to, onShell(x - alongY * 0.38, y + alongX * 0.38), half.X * 0.05, color, 0.09)
			end
			from = to
		end
		local spot = onShell(x, y)
		-- When hurrying, the cracks come too fast for a burst of light each.
		local now = os.clock()
		local pop = if isCalm() or now - poppedAt < STRIKE_GAP then 0 else 1
		if pop > 0 then
			poppedAt = now
		end
		for side = -1, 1, 2 do
			-- Mostly sideways: a shaft aimed at the camera would hide the shell.
			local way = (spot.Unit + (right * math.cos(angle + side * 0.35) + up * math.sin(angle + side * 0.35)) * 1.5).Unit
			local root, tip = Instance.new("Attachment"), Instance.new("Attachment")
			root.Position, tip.Position = spot, spot + way * natural.Y * 1.5
			root.Parent, tip.Parent = egg, egg
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = root, tip
			beam.Color = ColorSequence.new(color)
			beam.LightEmission, beam.LightInfluence, beam.Brightness = 0.6, 0, 1
			beam.FaceCamera = true
			beam.Transparency = NumberSequence.new(0.5, 1)
			beam.Width0, beam.Width1 = 0, 0
			beam.Parent = egg
			table.insert(shafts, { Beam = beam, Root = root, Tip = tip, Spot = spot, Way = way * natural.Y * 1.5, Pop = pop })
		end
		return egg.CFrame:PointToWorldSpace(spot)
	end
	function cracks.step(dt: number)
		-- The shell bulges and squashes; stay on top of it.
		local scale = egg.Size / natural
		for _, item in pieces do
			if item.Wait > 0 then
				item.Wait -= dt
			else
				item.Part.Transparency = 0
			end
			item.Weld.C0 = item.Offset.Rotation + item.Offset.Position * scale
		end
		for _, shaft in shafts do
			shaft.Pop *= math.exp(-dt * 5)
			local open = cracks.Light + shaft.Pop * 0.9
			shaft.Beam.Width0, shaft.Beam.Width1 = half.X * 0.14 * open, half.X * 1.3 * open
			shaft.Root.Position = shaft.Spot * scale
			shaft.Tip.Position = shaft.Spot * scale + shaft.Way
		end
	end
	return cracks
end

-- Dark jagged cracks in the ground with light in them, and slabs of earth pushed
-- up beside them. Returns set(progress 0..1), which spreads them outward.
local function groundCracks(center: Vector3, inner: number, reach: number, arms: number, color: Color3, earth: Color3, wallX: number, stage: Instance): (number) -> ()
	local floor = GameConfig.getGroundY(center.X)
	local middle = Vector3.new(center.X, floor, center.Z)
	local pieces: { any } = {}
	for arm = 1, arms do
		local angle = arm / arms * math.pi * 2 + math.random() * 0.5
		local from = middle + Vector3.new(math.cos(angle), 0, math.sin(angle)) * inner
		for part = 1, 3 do
			angle += (if (arm + part) % 2 == 0 then 1 else -1) * (0.25 + math.random() * 0.35)
			local long = (reach - inner) / 3 * (0.8 + math.random() * 0.4)
			local to = from + Vector3.new(math.cos(angle), 0, math.sin(angle)) * long
			-- Not under the platform, into the end wall or up the canyon.
			if to.X < GameConfig.PlatformEdge + 2 or to.X > wallX or math.abs(to.Z) > GameConfig.RunwayHalfWidth - 4 then
				break
			end
			local wide = math.max(inner * (0.55 - 0.12 * part), 0.3)
			local base = CFrame.lookAt(from, to)
			local lift = arm * 0.006 -- so crossing arms never flicker
			for layer = 1, 2 do
				local lit = layer == 2
				local piece = prop(Vector3.new(0.05, 0.3, 0.05), if lit then color else color:Lerp(BLACK, 0.88), if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic)
				piece.Transparency = 1
				piece.Parent = stage
				table.insert(pieces, { Part = piece, Base = base * CFrame.new(0, (if lit then 0.12 else 0.04) + lift, 0), Wide = if lit then wide * 0.45 else wide, Long = long + wide * 0.4, At = (part - 1) / 3 })
			end
			if part == 1 then
				local slab = prop(Vector3.new(0.05, 0.05, 0.05), earth:Lerp(BLACK, 0.2), Enum.Material.SmoothPlastic, true)
				slab.Transparency = 1
				slab.Parent = stage
				table.insert(pieces, { Part = slab, Base = base * CFrame.new(wide, 0, -long / 2) * CFrame.Angles(0, math.pi / 2, 0), Slab = Vector3.new(long * 0.6, inner * 0.3, inner * 0.5), At = 0.15 })
			end
			from = to
		end
	end
	return function(progress: number)
		for _, piece in pieces do
			local s = math.clamp((progress - piece.At) * 3, 0, 1)
			if s > 0 and piece.Done ~= s then
				piece.Done = s
				piece.Part.Transparency = 0
				if piece.Slab then
					local size = Vector3.new(piece.Slab.X, math.max(piece.Slab.Y * s, 0.05), piece.Slab.Z)
					piece.Part.Size = size
					piece.Part.CFrame = piece.Base * CFrame.new(0, size.Y / 2, 0)
				else
					local long = math.max(piece.Long * s, 0.05)
					piece.Part.Size = Vector3.new(piece.Wide * (0.4 + 0.6 * s), 0.3, long)
					piece.Part.CFrame = piece.Base * CFrame.new(0, 0, -long / 2)
				end
			end
		end
	end
end

-- Stones that come loose and circle the egg. Returns set(progress 0..1, dt).
local function floatingStones(center: Vector3, radius: number, height: number, count: number, earth: Color3, stage: Instance): (number, number) -> ()
	local stones: { any } = {}
	for index = 1, count do
		local size = radius * (0.14 + math.random() * 0.16)
		local part = prop(Vector3.new(size, size * 0.8, size * 1.2), if index % 2 == 0 then earth else earth:Lerp(BLACK, 0.35), Enum.Material.SmoothPlastic)
		part.CFrame = CFrame.new(center)
		part.Parent = stage
		stones[index] = { Part = part, Angle = index / count * math.pi * 2, Far = radius * (1.15 + math.random() * 0.5), High = height * (0.15 + math.random() * 0.75), Turn = math.random() * 6 }
	end
	return function(progress: number, dt: number)
		local up = progress * progress * (3 - 2 * progress)
		for _, stone in stones do
			stone.Angle += dt * (0.3 + 1.6 * progress)
			stone.Turn += dt * 2
			local spot = center + Vector3.new(math.cos(stone.Angle) * stone.Far, stone.High * up, math.sin(stone.Angle) * stone.Far)
			stone.Part.CFrame = CFrame.new(spot) * CFrame.Angles(stone.Turn, stone.Turn * 0.7, 0)
		end
	end
end

-- The broken shell. It runs on the show's own clock, unlike VFX.shards, so it can
-- hang in the air in slow motion. Returns step(dt).
local function shellChunks(center: Vector3, spread: Vector3, colors: { Color3 }, count: number, size: number, speed: number, stage: Instance): (number) -> ()
	local chunks: { any } = {}
	for index = 1, count do
		local turn, y = index * 2.399, 1 - 1.7 * (index - 0.5) / count
		local around = math.sqrt(math.max(1 - y * y, 0))
		local way = Vector3.new(math.cos(turn) * around, y, math.sin(turn) * around)
		local wide = size * (0.6 + math.random() * 0.8)
		local full = Vector3.new(wide, size * 0.28, wide * (0.6 + math.random() * 0.6))
		local part = prop(full, colors[index % #colors + 1], Enum.Material.SmoothPlastic, index % 3 == 0)
		-- Lying on the shell, the way they did before it burst.
		part.CFrame = CFrame.lookAt(center + way * spread / 2, center + way * spread) * CFrame.Angles(math.pi / 2, math.random() * 6, 0)
		part.Parent = stage
		chunks[index] = {
			Part = part, Size = full, Age = 0, Life = 1.2 + math.random() * 0.6,
			Speed = (way + UP * 0.45) * speed * (0.55 + math.random() * 0.6),
			Spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 16,
		}
	end
	return function(dt: number)
		for index = #chunks, 1, -1 do
			local chunk = chunks[index]
			chunk.Age += dt
			if chunk.Age >= chunk.Life then
				chunk.Part:Destroy()
				table.remove(chunks, index)
			else
				chunk.Speed -= UP * 70 * dt
				local position = chunk.Part.Position + chunk.Speed * dt
				local floor = GameConfig.getGroundY(position.X) + 0.3
				if position.Y < floor and chunk.Speed.Y < 0 then
					position = Vector3.new(position.X, floor, position.Z)
					chunk.Speed *= Vector3.new(0.6, -0.4, 0.6)
				end
				local spin = chunk.Spin * dt
				chunk.Part.CFrame = CFrame.new(position) * chunk.Part.CFrame.Rotation * CFrame.Angles(spin.X, spin.Y, spin.Z)
				local left = (chunk.Life - chunk.Age) * 3
				if left < 1 then
					chunk.Part.Size = chunk.Size * math.max(left, 0.05)
				end
			end
		end
	end
end

-- A pillar of light that everyone on the server can see, even from the hub. Fog
-- and draw distance would hide it from far away, so there it is drawn closer to
-- the camera, in the same direction and just as big. It ends by itself.
local function skyGlow(position: Vector3, color: Color3, seconds: number, tintSky: boolean)
	-- A bright core and two softer, wider layers around it.
	local layers: { any } = {
		{ Wide = 0.3, Clear = 0.35, Color = WHITE:Lerp(color, 0.35) },
		{ Wide = 0.8, Clear = 0.72, Color = color },
		{ Wide = 2, Clear = 0.9, Color = color },
	}
	for index, layer in layers do
		local part = prop(Vector3.one, layer.Color, Enum.Material.Neon) :: Part
		part.Name = "Glow" .. index
		part.Shape = Enum.PartType.Cylinder
		part.Transparency = 1
		part.Parent = glowFolder
		layer.Part = part
	end
	if tintSky then
		BiomeView.setMood(glowFolder, { Color = color, Tint = Glow.Tint, Dark = 0.12, Seconds = seconds - 1 })
	end
	local startedAt = os.clock()
	local link: RBXScriptConnection
	link = RunService.RenderStepped:Connect(function()
		local age = os.clock() - startedAt
		local camera = workspace.CurrentCamera
		if age >= seconds or not camera then
			link:Disconnect()
			for _, layer in layers do
				layer.Part:Destroy()
			end
			return
		end
		local eye = camera.CFrame.Position
		local away = Vector3.new(position.X - eye.X, 0, position.Z - eye.Z).Magnitude
		local closer = if away > Glow.Reach then Glow.Reach / away else 1
		local width = Glow.Width * closer
		if closer < 1 then
			width = math.max(width, Glow.MinWidth)
		end
		local shown = math.min(age / 0.5, 1) * math.clamp((seconds - age) / 1.5, 0, 1)
		local foot = eye + (position - eye) * closer
		local cframe = CFrame.new(foot + UP * 500) * CFrame.Angles(0, 0, math.pi / 2)
		for _, layer in layers do
			local wide = math.max(width * layer.Wide * (0.4 + 0.6 * shown), 0.1)
			layer.Part.Size = Vector3.new(1000, wide, wide)
			layer.Part.CFrame = cframe
			layer.Part.Transparency = 1 - (1 - layer.Clear) * shown
		end
	end)
end

-- Animator owns every creature's joints; an older one may not know poses yet.
local function pose(model: Model, kind: string, seconds: number)
	local play = (Animator :: any).pose
	if play then
		local ok, problem = pcall(play, model, kind, math.max(seconds, 0.2))
		if not ok then
			warn("[Hatch] " .. tostring(problem))
		end
	end
end

-- THE SHOW -----------------------------------------------------------------------
-- Everything both versions of the show need to know about this hatch.
-- given: { Info, Stage, Egg, Light, BiomeIndex, Side, X, WallX }
local function prepare(given: any): any
	local info, egg = given.Info, given.Egg
	local pet, stages = info.Pet, info.Stages
	local show = table.clone(given)
	local tier = GameConfig.Tiers[pet.Tier]
	show.Pet, show.Stages, show.Color, show.Rank = pet, stages, tier.Color, tier.Rank
	show.Look = Config.Rarities[pet.Tier] or Config.Rarities.Common
	show.Earth = BiomeConfig.getStyle(given.BiomeIndex).GroundA
	show.Landing = Vector3.new(math.min(given.X, given.WallX), GameConfig.getGroundY(given.X), info.Origin.Z)
	show.Height = GameConfig.getPetHeight(pet)
	local width, depth, _, front = PetFactory.getFootprint(pet)
	show.Width, show.Depth, show.Front = width, depth, front
	show.FakeOut = show.Rank >= 2 and luckOf(pet.Uid) < Config.FakeOutChance
	local size = egg.Size

	-- Keeps something this wide off the platform and out of the canyon walls.
	function show.clearSpot(reachX: number, reachZ: number): Vector3
		local room = math.max(SAFE_Z - reachZ, 0)
		local x = math.max(math.min(show.Landing.X, given.WallX + 6 - reachX), GameConfig.PlatformEdge + 2 + reachX)
		return Vector3.new(x, show.Landing.Y, math.clamp(show.Landing.Z, -room, room))
	end
	function show.eggSpot(scale: number): Vector3
		return show.clearSpot(size.X * scale / 2, size.Z * scale / 2)
	end
	show.Home = show.clearSpot(math.max(front, depth - front), width / 2)

	-- Close to the hub there is no room behind the egg, and the slingshots would
	-- block the view. Then the camera cuts to the other side and looks back.
	local last = stages[#stages].Scale
	local farthest = math.max(
		standOff(size.Y * last, size.X * last, eggShare(last), Lens.Fov),
		standOff(show.Height, width, creatureShare(show.Height), creatureFov(show.Height))
	)
	show.Back = if show.Landing.X - farthest < GameConfig.PlatformEdge + 8 then -1 else 1
	show.Angle = 0.3 * given.Side
	local layer = egg:FindFirstChild("Glow")
	show.ShellColors = { egg.Color, if layer and layer:IsA("BasePart") then layer.Color else egg.Color:Lerp(BLACK, 0.2), egg.Color:Lerp(WHITE, 0.5) }
	return show
end

-- Puts the creature in the world, leaping out of the egg at `spot`. Returns the
-- model and present(dt), which moves it and tells how big it is now (0 to 1), how
-- high above the ground, and whether it has landed.
local function hatchCreature(show: any, spot: Vector3, tall: number, leap: number): (Model, (number) -> (number, number, boolean))
	local pet, height, home = show.Pet, show.Height, show.Home
	local model = PetFactory.createPet(pet)
	local rise = PetFactory.getHeight(pet)
	local giant, fullScale = GameConfig.isGiant(pet), model:GetScale()
	-- Pets look along -Z; this turns them to the camera.
	local facing = math.atan2(show.Back * math.cos(show.Angle), -math.sin(show.Angle))
	-- Giants start as big as the egg was and grow in the air. Animator only takes
	-- over once they have landed, so it never learns a half-grown pose.
	local small = if giant then math.clamp(tall / height, 0.05, 0.6) else 1
	model:SetAttribute("NoPop", true)
	if giant then
		model:RemoveTag("Pet")
		model:ScaleTo(fullScale * small)
	end
	model:PivotTo(CFrame.new(spot + UP * rise * small) * CFrame.Angles(0, facing, 0))
	model.Parent = show.Stage

	local born, shown, size, landed, scaledAt = os.clock(), 0, small, false, 0
	-- Animator drops a new small creature in from 7 x this high in 0.6 seconds.
	-- Taking that off again leaves its twirl, on top of our jump out of the shell.
	local dropIn = 7 * math.max(model:GetAttribute("Scale") or 1, height / 6)
	local arc = if giant then math.min(height * 0.3, 18) else height * 0.9
	return model, function(dt: number): (number, number, boolean)
		shown += dt
		local s = math.min(shown / leap, 1)
		local lift = 4 * s * (1 - s) * arc
		local now = os.clock()
		if giant and not landed and (s >= 1 or now - scaledAt >= 1 / 30) then
			scaledAt = now -- rescaling a whole model is too costly for every frame
			size = small + (1 - small) * (1 - (1 - s) ^ 3)
			model:ScaleTo(fullScale * size)
		end
		local taken = 0
		if not giant then
			local left = math.max(1 - (os.clock() - born) / 0.6, 0)
			taken = left * left * dropIn
		end
		local turn = CFrame.Angles(0, facing + math.sin(shown * 0.8) * 0.22 * s, 0)
		model:PivotTo(CFrame.new(spot:Lerp(home, s) + UP * (rise * size + lift - taken)) * turn)
		if s >= 1 and not landed then
			landed = true
			if giant then
				model:AddTag("Pet")
			end
		end
		return size, lift, landed
	end
end

-- Another player's hatch: the same story in three seconds, without touching our
-- camera, screen or ears.
local function playOthers(show: any)
	local stage, spot, color, rank = show.Stage, show.Landing, show.Color, show.Rank
	local function near(): boolean
		return ((workspace.CurrentCamera :: Camera).CFrame.Position - spot).Magnitude < OTHERS_RANGE
	end
	crater(spot, show.Earth, EggMoves.CraterSize, stage)
	if near() then
		VFX.burst(spot + UP, show.Earth:Lerp(WHITE, 0.6), 10, 30, 4, "Smoke")
		VFX.shock(floorAt(spot), WHITE, 30, 0.6, 3)
		VFX.shards(spot + UP * 2, { show.Earth }, 9, 46, 1.6, { Material = Enum.Material.SmoothPlastic })
	end
	local body = eggBody(show.Egg)
	local from: number, to: number = show.Stages[1].Scale, show.Stages[#show.Stages].Scale
	body.Scale, body.Ground = from, show.eggSpot(to)
	body.hit(EggMoves.Squash)
	during(Timing.OthersGrow, function(dt, s)
		body.Scale = from + (to - from) * s * s * (3 - 2 * s)
		body.Lift = 4 * s * (1 - s) * body.Size.Y * to * 0.25
		body.step(dt)
	end)
	body.hit(EggMoves.Squash)

	local tall = body.Size.Y * to
	local middle = body.Ground + UP * (tall / 2)
	local rays = Instance.new("Folder")
	rays.Name = "Rays"
	rays.Parent = stage
	local setRays = VFX.crack(middle, color, rays, 4)
	local setGround = if show.Look.GroundCracks > 0 and near()
		then groundCracks(body.Ground, tall * 0.35, tall * 0.35 + 24, show.Look.GroundCracks, color, show.Earth, show.WallX + 8, stage)
		else nil
	local function shakeEgg(seconds: number, first: number, last: number)
		during(seconds, function(dt, s)
			local wild = first + (last - first) * s
			body.Rock = EggMoves.RockMin + (EggMoves.RockMax - EggMoves.RockMin) * wild
			body.Speed = EggMoves.SpeedMin + (EggMoves.SpeedMax - EggMoves.SpeedMin) * wild
			body.step(dt)
			setRays(wild)
			if setGround then
				setGround(wild)
			end
		end)
	end
	if show.FakeOut then
		shakeEgg(Timing.OthersShake * 0.5, 0.1, 0.5)
		body.Rock = 0
		during(Timing.OthersFakeOut, function(dt)
			body.step(dt)
		end)
		shakeEgg(Timing.OthersShake * 0.5, 0.6, 1)
	else
		shakeEgg(Timing.OthersShake, 0.1, 1)
	end
	rays:Destroy()
	show.Egg:Destroy()

	if show.Look.Glow > 0 then
		skyGlow(show.Home, color, show.Look.Glow, owner == nil)
	end
	if near() then
		VFX.shards(middle, show.ShellColors, 20, 30 + tall * 2.6, 0.7 + tall * 0.17, {
			Material = Enum.Material.SmoothPlastic, Spread = body.Size * to * 0.7, Life = 1.6,
		})
		VFX.reveal(middle, color, rank, show.ShellColors[1], OTHERS)
	end
	local model, present = hatchCreature(show, body.Ground, tall, show.Look.Leap)
	local shown, posed = 0, false
	while shown < Timing.OthersCreature do
		local dt = tick()
		shown += dt
		local _, _, landed = present(dt)
		if landed and not posed then
			posed = true
			if near() then
				VFX.shock(floorAt(show.Home), color, math.clamp(show.Height * 1.2, 8, 70), 0.6, 2)
			end
			task.delay(0.15, pose, model, "Signature", Timing.Signature)
		end
	end
end

-- Our own hatch, in full.
local function playMine(show: any)
	local info, look, stage, stages = show.Info, show.Look, show.Stage, show.Stages
	local egg, light, rank, back = show.Egg, show.Light, show.Rank, show.Back
	local size = egg.Size
	local amount = detail()
	local function some(count: number): number
		return math.max(math.floor(count * amount + 0.5), 1)
	end

	-- Things that happen a moment later. They run on the show's clock, so they
	-- keep up when the player hurries it.
	local cues: { { Wait: number, Run: () -> () } } = {}
	local function cue(wait: number, run: () -> ())
		table.insert(cues, { Wait = wait, Run = run })
	end
	local function stepCues(dt: number)
		for index = #cues, 1, -1 do
			local item = cues[index]
			item.Wait -= dt
			if item.Wait <= 0 then
				table.remove(cues, index)
				item.Run()
			end
		end
	end
	-- Hurrying must not turn the sounds into a buzz: each one rests a moment.
	local lastSound: { [string]: number } = {}
	local function sound(name: string, pitch: number, volume: number)
		local now = os.clock()
		if now - (lastSound[name] or -1) >= 0.045 then
			lastSound[name] = now
			Audio.play(name, pitch, volume * Sound.Volume)
		end
	end
	local function jolt(strength: number)
		addShake(strength * look.Shake)
	end

	local tone = WHITE -- the colour the egg shines in so far
	local body = eggBody(egg)
	body.Scale = stages[1].Scale
	body.Ground = show.eggSpot(body.Scale)
	local cracks: any = nil
	-- Goals the egg eases toward: how wild it is, and how far the camera is in.
	local wild, tension, tensionNow = 0, 0, 0
	local beatIn, beating = 0.3, true
	local wander, angle = 0.03, show.Angle

	local function heartbeat(dt: number)
		beatIn -= dt
		if not beating or beatIn > 0 then
			return
		end
		beatIn = Sound.HeartSlow + (Sound.HeartFast - Sound.HeartSlow) * tensionNow
		local volume = Sound.HeartVolume * (0.45 + 0.55 * tensionNow)
		sound("Land", 0.48, volume)
		cue(Sound.HeartGap, function()
			sound("Land", 0.4, volume * 0.75)
		end)
		body.hit(0.05 + 0.05 * tensionNow)
		kick(Lens.BeatPunch * (0.5 + tensionNow))
	end
	local function frameEgg(dt: number, rate: number)
		angle -= show.Side * dt * wander -- never quite still
		local scale = body.Scale
		local share = math.min(eggShare(scale) + Lens.Push * tensionNow, 0.62)
		-- It looks up a little when the egg leaves the ground.
		local feet = body.Ground + UP * body.Lift * 0.5
		shoot(frameShot(feet, size.Y * scale, size.X * scale, back, angle, share, 0.04, Lens.Fov), Lens.Fov, dt, rate)
	end
	-- One frame of the egg being alive.
	local function live(dt: number)
		stepCues(dt)
		tensionNow += (tension - tensionNow) * ease(dt, 3)
		heartbeat(dt)
		local k = ease(dt, 10)
		body.Rock += (EggMoves.RockMin + (EggMoves.RockMax - EggMoves.RockMin) * wild - body.Rock) * k
		body.Speed += (EggMoves.SpeedMin + (EggMoves.SpeedMax - EggMoves.SpeedMin) * wild - body.Speed) * k
		body.step(dt)
		if cracks then
			cracks.step(dt)
		end
		frameEgg(dt, 9)
	end
	-- The egg comes back down: dust, stones, a thud.
	local function slam(strength: number)
		local ground, scale = body.Ground, body.Scale
		body.hit(EggMoves.Squash * math.min(0.5 + strength * 0.25, 1.4))
		VFX.shock(floorAt(ground), tone, 7 + scale * 6 + strength * 2, 0.45, 0.8 + scale * 0.4)
		VFX.burst(ground + UP * 0.6, show.Earth:Lerp(WHITE, 0.6), some(Amounts.StageDust + strength * 3), 12 + scale * 6, 1.6 + scale * 0.8, "Smoke")
		VFX.shards(ground + UP, { show.Earth, show.Earth:Lerp(WHITE, 0.3) }, some(Amounts.StageChunks + strength * 2), 20 + scale * 6, 0.5 + scale * 0.22, {
			Material = Enum.Material.SmoothPlastic, Spread = Vector3.new(size.X * scale, 0, size.Z * scale),
		})
		jolt(Shake.Stage * strength)
		sound("Land", math.max(0.85 - strength * 0.06, 0.5), 0.6 + strength * 0.08)
	end

	-- 1. IT LANDS: a frozen beat, squashed flat, then it wobbles upright.
	local landing = show.Landing
	crater(landing, show.Earth, EggMoves.CraterSize, stage)
	VFX.burst(landing + UP, show.Earth:Lerp(WHITE, 0.6), some(Amounts.LandDust), 30, 4, "Smoke")
	VFX.shock(floorAt(landing), WHITE, 28, 0.55, 2.8)
	VFX.shards(landing + UP * 2, { show.Earth, show.Earth:Lerp(WHITE, 0.25) }, some(Amounts.LandChunks), 46, 1.6, { Material = Enum.Material.SmoothPlastic })
	Audio.wind(0)
	Audio.play("Land", 0.8, 1)
	Audio.play("Boom", 1.1, 0.7)
	ui.setDistance(info.Total)
	addShake(Shake.Land)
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
		local wide = Lens.Fov + 12
		Hatch.cutTo(frameShot(body.Ground, size.Y * body.Scale, size.X * body.Scale, back, angle, 0.24, 0.04, wide), wide, 0)
	end
	body.Squash = 0.42
	body.step(0)
	during(Timing.LandHold, function(dt)
		shoot(view, lens, dt, 0)
	end)
	body.Rock = 0.24
	body.Speed = 26
	during(Timing.Settle, live)
	ui.callout("", WHITE, 0) -- in fast mode one may still be up
	ui.lowerCallouts(false)

	-- 2. IT GROWS: every step hops higher and slams down harder.
	for index, item in stages do
		reveal.showStage(index)
		local from: number, to: number = body.Scale, item.Scale
		local start, spot = body.Ground, show.eggSpot(to)
		local hop = size.Y * to * EggMoves.Hop * (0.35 + index * 0.16)
		local down = false
		wild, tension = 0.05 + index * 0.07, 0.03 + index * 0.035
		light.Range = math.min(24 + index * 8, 60)
		body.hit(0.12) -- crouches before it jumps
		during(Timing.Stage, function(dt, s)
			local p = math.min(s / Timing.StageHit, 1)
			body.Lift = 4 * p * (1 - p) * hop
			body.Scale = from + (to - from) * p * p * (3 - 2 * p)
			body.Ground = start:Lerp(spot, p)
			if p >= 1 and not down then
				down = true
				slam(index)
			end
			live(dt)
		end)
	end

	-- 3. IT CRACKS. The light climbs through the rarity colours with every crack
	-- and stops at the real one, so nobody knows until it stops climbing.
	local scale: number = body.Scale
	local tall, lastStrike = size.Y * scale, -10
	cracks = shellCracks(egg, Vector3.new(-back * math.cos(angle), 0, math.sin(angle)))
	local function strike(wide: number): boolean
		local now = os.clock()
		if isCalm() or now - lastStrike < STRIKE_GAP then
			return false
		end
		lastStrike = now
		-- Behind the egg and to its sides, never in front of it.
		local way = math.atan2(-math.sin(angle), back * math.cos(angle)) + (math.random() - 0.5) * 2.6
		local far = tall * 0.7 + 6 + math.random() * 8
		local spot = body.Ground + Vector3.new(math.cos(way) * far, 0.3, math.sin(way) * far)
		spot = Vector3.new(spot.X, spot.Y, math.clamp(spot.Z, -70, 70)) -- not inside the canyon wall
		VFX.lightning(spot + Vector3.new(math.random() * 20 - 10, 70 + tall, math.random() * 20 - 10), spot, tone, wide, 5)
		VFX.shock(floorAt(spot), tone, 9 + tall * 0.3, 0.35, 1.4)
		VFX.burst(spot, tone, some(8), 26, 1.4)
		sound("Boom", 1.7 + math.random() * 0.4, 0.45)
		jolt(0.7)
		return true
	end
	local function setSky(share: number)
		if look.Sky.Tint > 0 or look.Sky.Dark > 0 then
			BiomeView.setMood(stage, { Color = tone, Tint = look.Sky.Tint, Dark = look.Sky.Dark * share, Seconds = 30 })
		end
	end
	for index = 1, look.Cracks do
		local tier = math.min(index, rank)
		local name = GameConfig.TierOrder[tier]
		tone = GameConfig.Tiers[name].Color
		local force = 1 + (index - 1) * Shake.CrackGrow
		tension = 1 - 0.76 ^ index
		wild = 0.12 + 0.62 * tension
		TweenService:Create(light, TweenInfo.new(0.3), { Color = tone }):Play()
		light.Brightness = 0.5 + index * 0.12
		cracks.Light = 0.12 + 0.05 * index
		local spot = cracks.open(index, tone)
		reveal.crack(index)
		VFX.burst(spot, tone, some(Amounts.CrackSparks + index), 16 + tall * 1.4, 0.7 + tall * 0.04)
		VFX.shards(spot, show.ShellColors, some(Amounts.CrackChunks + index * 0.5), 18 + tall * 1.5, 0.3 + tall * 0.05, { Material = Enum.Material.SmoothPlastic, Life = 1 })
		body.hit(-0.1 - 0.02 * index)
		jolt(Shake.Crack * force)
		kick(Lens.CrackPunch * math.min(force, 1.8))
		-- A pop: something sharp, something hard, and more weight each time.
		sound("Land", 1.35 + index * 0.13, 0.55 + index * 0.06)
		sound("Splat", 2 + index * 0.1, 0.35)
		sound("Boom", 2.3 - index * 0.17, 0.2 + index * 0.08)
		-- The sky joins in once the light is purple, gold, or beyond.
		local sky = Config.Rarities[name].Sky
		if index <= rank and (sky.Tint > 0 or sky.Dark > 0) then
			BiomeView.setMood(stage, { Color = tone, Tint = sky.Tint, Dark = math.min(sky.Dark, 0.35), Seconds = 30 })
			strike(0.5 + scale * 0.12)
		end
		local hop, down = tall * EggMoves.Hop * 0.22 * math.min(force, 1.6), index == 1
		during(Timing.CrackGaps[index] or 0.6, function(dt, _, time)
			local p = math.min(time / 0.3, 1)
			if index > 1 then
				body.Lift = 4 * p * (1 - p) * hop
			end
			if p >= 1 and not down then
				down = true
				slam(0.6 + index * 0.25)
			end
			if look.Glitch and index == look.Cracks and not isCalm() then
				body.Shift = if math.noise(time * 9, 3) > 0.2 then Vector3.new(0, 0, math.noise(time * 40, 5) * tall * 0.5) else Vector3.zero
			end
			live(dt)
		end)
		body.Lift, body.Shift = 0, Vector3.zero
	end

	-- 4. MYTHIC AND UP: the sky goes dark, the ground splits, the egg rises.
	if look.Omen > 0 then
		setSky(1)
		local setGround = groundCracks(body.Ground, tall * 0.35, tall * 0.35 + math.clamp(tall * 1.6, 12, 34), look.GroundCracks, tone, show.Earth, show.WallX + 8, stage)
		local stones = Instance.new("Folder")
		stones.Name = "Stones"
		stones.Parent = stage
		local setStones = floatingStones(body.Ground, size.X * scale * 0.7, tall * 1.2, math.max(some(Amounts.Rocks), 3), show.Earth, stones)
		sound("Boom", 0.45, 1)
		wild, tension = 0.3, 0.72
		cracks.Light = 0.55
		wander = 0.16
		local dropped = 0
		during(look.Omen, function(dt, s, time)
			setGround(s * 1.35)
			if s < 0.84 then
				local up = math.min(s / 0.6, 1)
				body.Lift = tall * 0.42 * up * up * (3 - 2 * up)
				wild = 0.2 + 0.5 * s
				setStones(math.min(s / 0.7, 1), dt)
				if s > 0.2 then
					strike(0.7 + scale * 0.15)
				end
				jolt(0.25 + s * 0.7) -- the ground rumbles
			else
				-- It hangs for a blink, then comes down like a hammer.
				local fall = math.clamp((s - 0.84) / 0.1, 0, 1)
				body.Lift = tall * 0.42 * (1 - fall * fall)
				if fall >= 1 and dropped == 0 then
					dropped = 1
					stones:Destroy()
					slam(4)
					VFX.shock(floorAt(body.Ground), tone, 46, 0.7, 4)
					VFX.shards(body.Ground + UP * tall * 0.6, { show.Earth, show.Earth:Lerp(BLACK, 0.35) }, some(12), 34, 0.6 + tall * 0.1, { Material = Enum.Material.SmoothPlastic, Spread = Vector3.new(tall * 1.6, tall * 0.5, tall * 1.6) })
					sound("Boom", 0.6, 1)
				end
			end
			if look.Glitch and not isCalm() then
				body.Shift = if math.noise(time * 7, 8) > 0.25 then Vector3.new(0, 0, math.noise(time * 38, 2) * tall * 0.6) else Vector3.zero
			end
			live(dt)
		end)
		body.Lift, body.Shift = 0, Vector3.zero
		wander = 0.03
	end

	-- 5. SOMETIMES IT PLAYS DEAD: no sound, no light, no movement.
	if show.FakeOut then
		beating = false
		wild, body.Rock = 0, 0
		body.Squash, body.Push = 0, 0
		cracks.Light = 0
		light.Brightness = 0.1
		during(Timing.FakeOut, function(dt)
			stepCues(dt)
			body.Rock = 0
			body.step(dt)
			cracks.step(dt)
			shoot(view, lens, dt, 0)
		end)
		beating, beatIn = true, 0
	end

	-- 6. THE BIGGEST SHAKE, up to white.
	local cover = Instance.new("Highlight")
	cover.FillColor, cover.FillTransparency, cover.OutlineTransparency = WHITE, 1, 1
	cover.DepthMode = Enum.HighlightDepthMode.Occluded
	cover.Parent = egg
	wild, tension = 1, 1
	local ticked, struck, final = 0, 0, look.Final
	during(final, function(dt, s, time)
		cracks.Light = 0.35 + s * 0.65
		light.Brightness = 0.8 + s * 0.8
		body.Scale = scale * (1 + s * s * EggMoves.Swell)
		jolt(Shake.Final * (0.35 + 0.65 * s))
		local step = math.floor(time / 0.075)
		if step > ticked then
			ticked = step
			sound("Tick", 0.8 + 1.5 * s, 0.35 + 0.45 * s)
		end
		if struck < look.Bolts and s >= struck / math.max(look.Bolts, 1) and strike(0.6 + scale * 0.15) then
			struck += 1
		end
		local last = math.clamp((time - final + Timing.WhiteOut) / Timing.WhiteOut, 0, 1)
		cover.FillTransparency = 1 - last * last * (if isCalm() then 0.3 else 0.75)
		live(dt)
	end)
	-- The frozen beat right before it goes: everything holds its breath.
	shake = 0
	sound("Whoosh", 1.7, 0.7)
	during(look.Freeze, function(dt)
		shoot(view, lens, dt, 0)
	end)

	-- 7. IT BURSTS.
	local spot, middle = body.Ground, body.Ground + UP * (tall / 2)
	show.Angle = angle -- the creature faces the camera, wherever it drifted to
	table.clear(cues)
	egg:Destroy()
	tone = show.Color
	setSky(0.45) -- lighter again, so the creature shows
	flash(look.Flash)
	local stepShells = shellChunks(middle, size * scale, show.ShellColors, math.max(some(look.Shells), 8), tall * 0.2, 20 + tall * 2.4, stage)
	VFX.shock(floorAt(spot), WHITE, 16 + tall * 1.5, 0.6, 2 + tall * 0.1)
	sound("Boom", 1.25 - rank * 0.07, 0.75 + rank * 0.04)
	sound("Land", 1.1, 1)
	jolt(Shake.Burst)
	kick(-Lens.BurstPunch)

	local model, present = hatchCreature(show, spot, tall, look.Leap)
	local height = show.Height
	local function frameCreature(dt: number, grown: number, lift: number, along: number, orbit: number, rate: number)
		local fov = creatureFov(height)
		-- The jump is part of the picture, so its head never leaves the screen.
		shoot(frameShot(spot:Lerp(show.Home, along), height * grown + lift, show.Width * grown, back, orbit, creatureShare(height), 0.03, fov), fov, dt, rate)
	end
	if look.SlowMotion > 0 then
		-- The shell hangs around it while the camera glides past.
		during(look.SlowMotion, function(dt, s)
			local slow = 0.1 + 0.12 * s * s
			stepShells(dt * slow)
			local grown, lift = present(dt * slow)
			if isCalm() then
				shoot(view, lens, dt, 0)
			else
				grey = 0.55 * math.min(s * 6, (1 - s) * 5, 1)
				angle -= show.Side * dt * 0.22
				frameCreature(dt, grown, lift, 0, angle, 4)
			end
		end)
		grey = 0
		sound("Boom", 0.95 - rank * 0.05, 1)
		jolt(Shake.Burst * 1.2)
		kick(-Lens.BurstPunch * 0.6)
	end

	-- Time snaps back: everything at once, and the rarity's name.
	reveal.burst()
	VFX.burst(middle, tone, some(look.Sparks), 34 + tall * 1.5 + rank * 4, 1.4 + tall * 0.05)
	VFX.streaks(middle, tone, some(look.Streaks), 60 + tall * 2 + rank * 8, 1.8 + tall * 0.06)
	VFX.burst(spot + UP, show.Earth:Lerp(WHITE, 0.6), some(look.Dust), 18 + tall, 2.4 + tall * 0.15, "Smoke")
	if not isCalm() then
		VFX.flare(middle, tone, 30 + rank * 4, 0.5)
	end
	for ring = 1, look.Rings do
		cue((ring - 1) * 0.11, function()
			VFX.shock(floorAt(spot), if ring % 2 == 0 then WHITE else tone, 16 + tall * 1.4 + ring * 8, 0.65, 1.6 + tall * 0.12)
		end)
	end
	-- Behind the creature, so the light draws its outline and not its face.
	local far = (show.Depth + show.Width) / 2 + math.max(height * look.Pillar, Glow.Width) * 0.6
	local behind = show.Home + Vector3.new(back * math.cos(angle), 0, -math.sin(angle)) * far
	if look.Pillar > 0 then
		VFX.pillar(behind, tone, math.clamp(height * look.Pillar, 5, 40), look.Leap + 0.9)
	end
	if look.Glow > 0 then
		skyGlow(behind, tone, look.Glow, false)
	end
	if look.Glitch then
		VFX.glitch(1.1)
	end

	-- 8. THE CREATURE leaps, lands hard and shows off.
	local shown, landed = 0, false
	local function perform(dt: number)
		stepCues(dt)
		stepShells(dt)
		shown += dt
		local grown, lift, down = present(dt)
		local along = math.min(shown / look.Leap, 1)
		if down and not landed then
			landed = true
			local home = show.Home
			local weight = math.clamp(height / 30, 0.4, 2)
			VFX.shock(floorAt(home), tone, math.clamp(height * 1.3, 8, 80), 0.6, math.clamp(height * 0.08, 0.8, 4.5))
			VFX.burst(home + UP * 0.6, show.Earth:Lerp(WHITE, 0.6), some(Amounts.CreatureDust), 16 + height * 0.8, 1.6 + math.min(height * 0.08, 5), "Smoke")
			jolt(Shake.Creature * weight)
			kick(-2)
			sound("Land", math.clamp(1.1 - height * 0.006, 0.5, 1.1), 1)
			sound("Boom", math.clamp(1.6 - height * 0.012, 0.5, 1.6), 0.4 + math.min(height * 0.01, 0.6))
			-- A giant only joins Animator now, so give it a moment.
			local speed = math.max(reveal.speed(), 1)
			cue(0.06, function()
				pose(model, "Land", Timing.SignatureDelay / speed)
			end)
			cue(0.06 + Timing.SignatureDelay, function()
				pose(model, "Signature", Timing.Signature / speed)
				sound("Whoosh", math.clamp(1.5 - height * 0.008, 0.6, 1.5), 0.8)
			end)
		end
		frameCreature(dt, grown, lift, along, angle + math.sin(shown * 0.4) * 0.1, 7)
	end
	during(look.Leap, perform)
	if not landed then
		perform(0.001) -- rounding must never leave it hanging in the air
	end

	-- 9. THE PAYOFF: RevealUI slams the name in and counts the money up.
	reveal.showCreature()
	local crown = show.Home + UP * (height * 0.75)
	local toCamera = Vector3.new(-back * math.cos(angle), 0, math.sin(angle))
	local reach = math.max(height, 6)
	local function party(colors: { Color3 }, count: number, piece: number)
		-- From beside and above it, so the pieces rain past and not over its face.
		for side = -1, 1, 2 do
			local across = toCamera:Cross(UP) * side * (show.Width / 2 + reach * 0.25)
			VFX.shards(crown + across, colors, math.max(some(count / 2), 2), 10 + reach * 0.8, piece, {
				Flat = true, Gravity = 20 + reach * 0.35, Life = 2.2, Drift = Vector3.new(0, 6 + reach * 0.35, 0), Material = Enum.Material.SmoothPlastic,
			})
		end
	end
	local piece = 0.35 + reach * 0.028
	cue(0.02, function()
		party({ tone, WHITE, GOLD, tone:Lerp(BLACK, 0.2) }, look.Confetti, piece)
	end)
	cue(look.Payoff * (Config.Words.Count + Config.Words.CountFor), function()
		party({ CASH, CASH:Lerp(BLACK, 0.25), CASH:Lerp(WHITE, 0.4) }, look.Cash, piece * 1.5)
		jolt(0.6)
	end)
	during(look.Payoff, perform)

	-- The words wait for a click in their own thread, so the camera and the
	-- creature keep moving meanwhile. They step themselves: no tick() here.
	local done = false
	task.spawn(function()
		local ok, problem = pcall(reveal.waitForContinue)
		if not ok then
			warn("[Hatch] " .. tostring(problem))
		end
		done = true
	end)
	local waited = 0
	while not done and waited < Timing.AutoContinue + 1 do
		local dt = RunService.RenderStepped:Wait()
		waited += dt
		perform(dt)
	end
end

-- Plays the hatch and yields until it is over. Flight calls clear(stage) after
-- it, also when something broke.
function Hatch.play(isMine: boolean, given: any)
	local show = prepare(given)
	if isMine then
		playMine(show)
	else
		playOthers(show)
	end
end
function Hatch.clear(stage: Instance)
	BiomeView.setMood(stage, nil)
end

function Hatch.start(givenUi: any)
	ui, reveal = givenUi, givenUi.reveal
end

return Hatch
