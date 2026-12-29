--!strict
-- HatchCamera: the clock and the camera of our own launch, shared by Flight,
-- DiceShow and Hatch. Shake, flashes and the framing of shots live here, so the
-- "Reduce shake and flashes" setting is obeyed in one place.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Config = require(Modules:WaitForChild("HatchConfig"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local HatchClear = require(script.Parent:WaitForChild("HatchClear"))

local HatchCamera = {}

local Shake, Lens, Amounts = Config.Shake, Config.Camera, Config.Amounts
local UP = Vector3.yAxis
local SAFE_Z, SAFE_Y = 60, 87 -- the camera stays inside this box over the lane
HatchCamera.SAFE_Z = SAFE_Z

local reveal: any = nil

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "HatchGrade"
grade.Enabled = false
grade.Parent = Lighting

local calm, calmAt = false, -1
function HatchCamera.isCalm(): boolean
	if os.clock() - calmAt > 0.25 then
		calm, calmAt = VFX.calm(), os.clock()
	end
	return calm
end
local isCalm = HatchCamera.isCalm

-- Share of the particles this device should show.
function HatchCamera.detail(): number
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

-- CLOCK --------------------------------------------------------------------------
local owner: thread? = nil -- the thread that plays our own launch

-- Waits a frame. Our own launch runs faster in fast mode and while clicking.
function HatchCamera.tick(): number
	local dt = RunService.RenderStepped:Wait()
	if coroutine.running() == owner then
		dt *= reveal.speed()
		reveal.step(dt)
	end
	return dt
end
local tick = HatchCamera.tick
-- Calls step(dt, progress 0..1, seconds so far) every frame. The last call is
-- always at exactly 1.
function HatchCamera.during(seconds: number, step: (number, number, number) -> ())
	local time = 0
	while time < seconds do
		local dt = tick()
		time = math.min(time + dt, seconds)
		step(dt, time / seconds, time)
	end
end
-- True while our own launch plays.
function HatchCamera.busy(): boolean
	return owner ~= nil
end

-- Frame-rate independent lerp amount.
function HatchCamera.ease(dt: number, rate: number): number
	return 1 - math.exp(-dt * rate)
end
local ease = HatchCamera.ease

-- SHAKE AND FLASHES ----------------------------------------------------------------
local view, lens = CFrame.identity, 70 -- our shot, before shake
local shake, punch = 0, 0
local flashAt, flashSize = -10, 0
local grey = 0 -- how much colour the slow motion takes away
local dim, dimGoal = 0, 0 -- how much darker the picture is than the world

-- Reduced-motion players get a hint of shake only.
function HatchCamera.setShake(amount: number)
	shake = if isCalm() then amount * Shake.Calm else amount
end
-- A kick: it never adds up with one that is still settling.
function HatchCamera.addShake(amount: number)
	shake = math.max(shake, if isCalm() then amount * Shake.Calm else amount)
end
-- Tightens the view for a moment (degrees); a negative amount throws it wider.
function HatchCamera.kick(amount: number)
	if not isCalm() then
		punch = math.clamp(punch + amount, -10, 10)
	end
end
function HatchCamera.setGrey(amount: number)
	grey = amount
end
-- Darkens the picture softly (0 to 1), until 0 or the end of the show.
function HatchCamera.setDim(amount: number)
	dimGoal = amount
end
-- A soft full-screen flash. Runs on real time, so clicking can't turn several of
-- them into a flicker.
function HatchCamera.flash(strength: number)
	local now = os.clock()
	if isCalm() or now - flashAt < Config.Flash.Gap then
		return
	end
	flashAt, flashSize = now, math.clamp(strength, 0, 0.6)
end
local function updateGrade(dt: number)
	dim += (dimGoal - dim) * ease(dt, 2.6)
	if math.abs(dimGoal - dim) < 0.004 then
		dim = dimGoal
	end
	local age, level = os.clock() - flashAt, 0
	if age < Config.Flash.Rise then
		level = age / Config.Flash.Rise
	elseif age < Config.Flash.Rise + Config.Flash.Fall then
		level = (1 - (age - Config.Flash.Rise) / Config.Flash.Fall) ^ 2
	end
	grade.Brightness, grade.Saturation = flashSize * level, -grey
	grade.TintColor = Color3.new(1 - dim, 1 - dim, 1 - dim)
	grade.Enabled = level > 0 or grey > 0 or dim > 0
end

-- SHOTS ----------------------------------------------------------------------------
function HatchCamera.keepClear(position: Vector3): Vector3
	return Vector3.new(position.X, math.clamp(position.Y, GameConfig.getGroundY(position.X) + 1.5, SAFE_Y), math.clamp(position.Z, -SAFE_Z, SAFE_Z))
end
local keepClear = HatchCamera.keepClear

-- Eases the shot toward a goal and shows it. Shake turns the camera more than
-- it moves it, so it reads the same on a chick and on a giant.
function HatchCamera.shoot(goal: CFrame, fov: number, dt: number, rate: number)
	local amount = ease(dt, rate)
	view = view:Lerp(goal, amount)
	lens += (fov - lens) * amount
	shake *= math.exp(-dt * Shake.Settle)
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
	updateGrade(dt)
end
local shoot = HatchCamera.shoot
-- A hard cut.
function HatchCamera.cutTo(goal: CFrame, fov: number, dt: number)
	view, lens = goal, fov
	shoot(goal, fov, dt, 0)
end
-- Holds the shot where it is.
function HatchCamera.hold(dt: number)
	shoot(view, lens, dt, 0)
end
function HatchCamera.fov(): number
	return lens
end

local function reset()
	shake, punch, grey, flashAt = 0, 0, 0, -10
	dim, dimGoal = 0, 0
end
-- Around our own launch, from the thread that plays it.
function HatchCamera.take()
	owner = coroutine.running()
	local camera = workspace.CurrentCamera :: Camera
	view, lens = camera.CFrame, camera.FieldOfView
	reset()
end
function HatchCamera.letGo()
	owner = nil
	HatchClear.restore()
	reset()
	grade.Brightness, grade.Saturation, grade.TintColor, grade.Enabled = 0, 0, Color3.new(1, 1, 1), false
end

-- How far back the camera has to be for something this big to fill `share` of
-- the screen's height and still fit its width, on phones held upright too.
function HatchCamera.standOff(height: number, width: number, share: number, fov: number): number
	local screen = (workspace.CurrentCamera :: Camera).ViewportSize
	local aspect = math.max(screen.X, 1) / math.max(screen.Y, 1)
	local tall = 2 * math.tan(math.rad(fov / 2))
	return math.clamp(math.max(height / (share * tall), width / (0.86 * tall * aspect)) + width * 0.4, 10, 420)
end

-- A shot of something standing at `feet`. back = 1 looks down the lane, -1
-- looks back at the hub; angle turns the camera around the subject. `raise`
-- lifts the subject above the middle, as a share of the screen's height. `high`: how
-- far the camera is above the feet, if not as usual.
function HatchCamera.frame(feet: Vector3, height: number, width: number, back: number, angle: number, share: number, raise: number, fov: number, high: number?): CFrame
	local away = HatchCamera.standOff(height, width, share, fov)
	local eye = feet + Vector3.new(-back * math.cos(angle) * away, high or math.max(4, height * 0.35), math.sin(angle) * away)
	local drop = raise * away * 2 * math.tan(math.rad(fov / 2))
	return CFrame.lookAt(keepClear(eye), feet + UP * (height / 2 - drop))
end

-- How far the camera may turn around something it stands `away` from before it would
-- leave the lane. Giants need it: past this they would no longer look at the camera.
function HatchCamera.widestAngle(away: number): number
	return math.asin(math.min((SAFE_Z - 20) / away, 1))
end

-- Bigger creatures fill more of the screen, so growth shows although the camera
-- backs away from it.
function HatchCamera.creatureShare(height: number): number
	return math.clamp(0.35 + 0.03 * math.log(height, 2), 0.36, 0.54)
end
function HatchCamera.creatureFov(height: number): number
	return Lens.Fov + math.min(height / 100, 1) * (Lens.GiantFov - Lens.Fov)
end

-- THE CIRCLE around a Mythical, s from 0 to 1. It starts low and close behind it, rises
-- until all of it is in the picture, and ends in the usual shot at `finish` (an angle).
-- The lane is too narrow to go around something this big, so the camera goes as far as
-- the walls allow and the creature turns the rest of the way. Returns the shot and how
-- far the creature is turned away from it. side: 1 or -1, where the camera starts.
function HatchCamera.circle(feet: Vector3, height: number, width: number, back: number, finish: number, side: number, s: number, raise: number, fov: number): (CFrame, number)
	local Circle = Config.Mythic.Circle
	local e = s * s * (3 - 2 * s)
	local share = HatchCamera.creatureShare(height) / (Circle.Close + (1 - Circle.Close) * e)
	local away = HatchCamera.standOff(height, width, share, fov)
	local wide = math.min(math.asin(math.min((SAFE_Z - 4) / away, 1)), math.rad(Circle.Widest))
	local from = side * wide
	local usual = math.max(4, height * 0.35)
	local top = math.max(math.min(height * Circle.Top, SAFE_Y - feet.Y), usual)
	local high = Circle.Low + (usual - Circle.Low) * e + (top - usual) * math.sin(math.pi * s) ^ 2
	-- Both turn the same way around, so together they make one long circle.
	local turn = -side * back * math.rad(if isCalm() then Circle.CalmTurn else Circle.Turn) * (1 - e)
	return HatchCamera.frame(feet, height, width, back, from + (finish - from) * e, share, raise, fov, high), turn
end

function HatchCamera.start(givenReveal: any)
	reveal = givenReveal
end

return HatchCamera
