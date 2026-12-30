--!strict
-- BiomeView: what the biomes look like from this player's camera.
--   Shows the scenery chunks near the camera and hides the rest, so the
--   whole lane costs no more than the stretch you can make out.
--   Blends the light and sky toward the biome the camera is in. The camera
--   follows the egg, so this works for walking and flying.
--   Lays a mood over that light: BiomeView.setMood(key, { Color, Tint, Dark, Dome, Seconds }).
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)
local Audio = require(script.Parent:WaitForChild("Audio"))

local BiomeView = {}

local PER_FRAME = 2 -- chunks shown or hidden in one frame
local SKY_SPEED = 2.2

type Chunk = { Item: Instance, From: number, To: number, Shown: boolean }
local chunks: { Chunk } = {}

local reach, perFrame = Config.ViewRange, PER_FRAME
-- For the intro: a wider view that is filled faster. Without numbers it is back to normal.
function BiomeView.setReach(range: number?, changes: number?)
	reach, perFrame = range or Config.ViewRange, changes or PER_FRAME
end

local function updateChunks(x: number, shown: Instance, hidden: Instance)
	local changes = 0
	-- Nearest first matters only when flying fast, so look ahead a little.
	for _, chunk in chunks do
		local away = math.max(chunk.From - x, x - chunk.To, 0)
		local show = away < reach + (if chunk.Shown then 60 else 0)
		if show ~= chunk.Shown then
			chunk.Shown = show
			chunk.Item.Parent = if show then shown else hidden
			changes += 1
			if changes >= perFrame then
				return
			end
		end
	end
end

-- MOODS: a hatch can darken and tint the sky for a while. They lie on top of the
-- biome's light and never change it, so it always comes back. Each fades in and
-- out softly, and ends by itself after Seconds if nobody clears it.
-- Dome (0 to 1) also draws a coloured sky around the camera, over the real one.
type Mood = { Color: Color3, Tint: number, Dark: number, Dome: number, Until: number }
local MOOD_SPEED = 2.6
local DARK_EXPOSURE = 1.15 -- stops of exposure taken off at Dark = 1
local moods: { [any]: Mood } = {}
local moodColor, moodTint, moodDark, moodDome = Color3.new(1, 1, 1), 0, 0, 0
local baseExposure = 0

local function share(value: any): number
	return if type(value) == "number" and value == value then math.clamp(value, 0, 1) else 0
end
-- key: whatever stands for this mood, to change or clear it. nil clears it.
function BiomeView.setMood(key: any, mood: { Color: Color3, Tint: number, Dark: number, Dome: number?, Seconds: number? }?)
	if mood then
		moods[key] = { Color = mood.Color, Tint = share(mood.Tint), Dark = share(mood.Dark), Dome = share(mood.Dome), Until = os.clock() + (mood.Seconds or 12) }
	else
		moods[key] = nil
	end
end

-- Returns true while any mood shows.
local function updateMood(dt: number): boolean
	local now, tint, dark, dome = os.clock(), 0, 0, 0
	local color: Color3? = nil
	for key, mood in moods do
		if now > mood.Until then
			moods[key] = nil
		else
			if not color or mood.Tint > tint then
				color = mood.Color
			end
			tint, dark, dome = math.max(tint, mood.Tint), math.max(dark, mood.Dark), math.max(dome, mood.Dome)
		end
	end
	if not color and moodTint == 0 and moodDark == 0 and moodDome == 0 then
		return false
	end
	local k = 1 - math.exp(-dt * MOOD_SPEED)
	if color then
		-- From nothing the colour is simply there; it is still invisible.
		moodColor = if moodTint < 0.01 then color else moodColor:Lerp(color, k)
	end
	moodTint += (tint - moodTint) * k
	moodDark += (dark - moodDark) * k
	moodDome += (dome - moodDome) * k
	if not color and moodTint < 0.004 and moodDark < 0.004 and moodDome < 0.004 then
		moodTint, moodDark, moodDome = 0, 0, 0 -- this last frame puts the biome's own light back
	end
	return true
end

-- THE DOME: ten tall panels and a lid that move with the camera, brighter near the
-- horizon. What is closer than DOME_FAR stands in front of it. The panels only just
-- touch: where two half clear ones overlap you would see a dark seam.
local DOME_FAR, DOME_SIDES = 1400, 10
local DOME_BANDS = { -680, 270, 610, 1690 } -- the edges of the three bands, in studs from the eye
local DOME_SOLID = 0.9 -- from this strength on it is simply opaque
local dome: { any } = {}
local domeParts: { BasePart }, domeAt: { CFrame } = {}, {}
local domeFolder: Folder? = nil
local function buildDome()
	local folder = Instance.new("Folder")
	folder.Name = "MoodSky"
	local function panel(size: Vector3, offset: CFrame, deep: number)
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material, part.Size, part.Transparency = Enum.Material.Neon, size, 1
		part.Parent = folder
		table.insert(dome, { Part = part, Offset = offset, Deep = deep })
		table.insert(domeParts, part)
	end
	local wide = 2 * (DOME_FAR - 1) * math.tan(math.pi / DOME_SIDES) -- they meet on the inside
	for side = 1, DOME_SIDES do
		local turn = CFrame.Angles(0, side / DOME_SIDES * math.pi * 2, 0)
		-- Three bands, each darker than the one below it.
		for band = 1, 3 do
			local from, to = DOME_BANDS[band], DOME_BANDS[band + 1]
			panel(Vector3.new(wide, to - from, 2), turn * CFrame.new(0, (from + to) / 2, -DOME_FAR), 0.16 * (band - 1))
		end
	end
	-- The lid is four parts, because one can't be wider than 2048 studs.
	local quarter = DOME_FAR * 1.06
	for corner = 0, 3 do
		panel(Vector3.new(quarter, 2, quarter), CFrame.new((corner % 2 - 0.5) * quarter, DOME_BANDS[4] + 1, (corner // 2 - 0.5) * quarter), 0.44)
	end
	domeFolder = folder
end
local function updateDome(eye: Vector3)
	if moodDome <= 0 then
		if domeFolder and domeFolder.Parent then
			domeFolder.Parent = nil
		end
		return
	end
	if not domeFolder then
		buildDome()
	end
	local base = CFrame.new(eye)
	for index, item in dome do
		domeAt[index] = base * item.Offset
		item.Part.Color = moodColor:Lerp(Color3.new(), math.min(item.Deep + 0.45 * moodDark, 0.9))
		item.Part.Transparency = if moodDome >= DOME_SOLID then 0 else 1 - moodDome
	end
	workspace:BulkMoveTo(domeParts, domeAt, Enum.BulkMoveMode.FireCFrameChanged)
	local folder = domeFolder :: Folder
	if not folder.Parent then
		folder.Parent = workspace
	end
end

-- In the dark every biome is equally dark: what is brighter than `most` comes down to it.
local DARK_BRIGHTNESS, DARK_AMBIENT = 0.45, 0.14
local function dimmed(color: Color3, dark: number): Color3
	local top = math.max(color.R, color.G, color.B)
	local most = 1 + (DARK_AMBIENT - 1) * dark
	return if top > most then Color3.new():Lerp(color, most / top) else color
end

local sky = table.clone(Config.Styles[1].Sky)
local settled = false
local lastIndex = 1
local function updateSky(x: number, dt: number)
	local index = GameConfig.getBiomeIndex(GameConfig.toMeters(x))
	if index ~= lastIndex then
		lastIndex, settled = index, false
		Audio.place(GameConfig.Biomes[index].Key)
	end
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if not air then
		return
	end
	local moody = updateMood(dt)
	if settled and not moody then
		return
	end
	local goal = Config.Styles[index].Sky
	local k = 1 - math.exp(-dt * SKY_SPEED)
	if math.abs(goal.Clock - sky.Clock) < 0.01 and math.abs(goal.Haze - sky.Haze) < 0.01 then
		k, settled = 1, true
	end
	sky.Clock += (goal.Clock - sky.Clock) * k
	sky.Brightness += (goal.Brightness - sky.Brightness) * k
	sky.Haze += (goal.Haze - sky.Haze) * k
	sky.Density += (goal.Density - sky.Density) * k
	sky.Ambient = sky.Ambient:Lerp(goal.Ambient, k)
	sky.Outdoor = sky.Outdoor:Lerp(goal.Outdoor, k)
	sky.Air = sky.Air:Lerp(goal.Air, k)
	sky.Decay = sky.Decay:Lerp(goal.Decay, k)
	local tint, light = moodTint, 1 - 0.6 * moodDark
	local deep = moodColor:Lerp(Color3.new(), 0.35 + 0.5 * moodDark)
	Lighting.ClockTime = sky.Clock
	local bright, dark = sky.Brightness * light, math.min(moodDark * 1.4, 1)
	Lighting.Brightness = bright + math.min(DARK_BRIGHTNESS - bright, 0) * dark
	Lighting.ExposureCompensation = baseExposure - DARK_EXPOSURE * moodDark
	Lighting.Ambient = dimmed(sky.Ambient:Lerp(moodColor, tint * 0.35), dark)
	Lighting.OutdoorAmbient = dimmed(sky.Outdoor:Lerp(moodColor, tint * 0.35), dark)
	-- Thicker air is what lets the sky itself take the colour.
	air.Haze, air.Density = sky.Haze + 1.6 * tint, sky.Density + 0.12 * tint
	air.Color, air.Decay = sky.Air:Lerp(deep, tint), sky.Decay:Lerp(deep, tint)
end

function BiomeView.start()
	baseExposure = Lighting.ExposureCompensation
	local shown = Instance.new("Folder")
	shown.Name = "NearScenery"
	shown.Parent = workspace
	local function add(item: Instance)
		-- Chunks this module puts back are already listed.
		for _, chunk in chunks do
			if chunk.Item == item then
				return
			end
		end
		table.insert(chunks, { Item = item, From = item:GetAttribute("From") :: number, To = item:GetAttribute("To") :: number, Shown = false })
	end
	task.spawn(function()
		local hidden = ReplicatedStorage:WaitForChild("YeetScenery", 300) :: Instance -- the server needs a few seconds to build nine biomes
		hidden.ChildAdded:Connect(add)
		for _, item in hidden:GetChildren() do
			add(item)
		end
		RunService.RenderStepped:Connect(function(dt)
			local camera = workspace.CurrentCamera
			if camera then
				local x = camera.CFrame.X
				updateChunks(x, shown, hidden)
				updateSky(x, dt)
				updateDome(camera.CFrame.Position)
			end
		end)
	end)
end

return BiomeView
