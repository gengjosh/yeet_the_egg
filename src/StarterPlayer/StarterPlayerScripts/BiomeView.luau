--!strict
-- BiomeView: what the biomes look like from this player's camera.
--   Shows the scenery chunks near the camera and hides the rest, so the whole
--   20,000 m lane costs no more than the stretch you can make out.
--   Blends the light and sky toward the biome the camera is in. The camera
--   follows the egg, so this works for walking and flying.
--   Lays a mood over that light: BiomeView.setMood(key, { Color, Tint, Dark, Seconds }).
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)

local BiomeView = {}

local PER_FRAME = 2 -- chunks shown or hidden in one frame
local SKY_SPEED = 2.2

type Chunk = { Item: Instance, From: number, To: number, Shown: boolean }
local chunks: { Chunk } = {}

local function updateChunks(x: number, shown: Instance, hidden: Instance)
	local changes = 0
	-- Nearest first matters only when flying fast, so look ahead a little.
	for _, chunk in chunks do
		local away = math.max(chunk.From - x, x - chunk.To, 0)
		local show = away < Config.ViewRange + (if chunk.Shown then 60 else 0)
		if show ~= chunk.Shown then
			chunk.Shown = show
			chunk.Item.Parent = if show then shown else hidden
			changes += 1
			if changes >= PER_FRAME then
				return
			end
		end
	end
end

-- MOODS: a hatch can darken and tint the sky for a while. They lie on top of the
-- biome's light and never change it, so it always comes back. Each fades in and
-- out softly, and ends by itself after Seconds if nobody clears it.
type Mood = { Color: Color3, Tint: number, Dark: number, Until: number }
local MOOD_SPEED = 2.6
local DARK_EXPOSURE = 1.15 -- stops of exposure taken off at Dark = 1
local moods: { [any]: Mood } = {}
local moodColor, moodTint, moodDark = Color3.new(1, 1, 1), 0, 0
local baseExposure = 0

local function share(value: any): number
	return if type(value) == "number" and value == value then math.clamp(value, 0, 1) else 0
end
-- key: whatever stands for this mood, to change or clear it. nil clears it.
function BiomeView.setMood(key: any, mood: { Color: Color3, Tint: number, Dark: number, Seconds: number? }?)
	if mood then
		moods[key] = { Color = mood.Color, Tint = share(mood.Tint), Dark = share(mood.Dark), Until = os.clock() + (mood.Seconds or 12) }
	else
		moods[key] = nil
	end
end

-- Returns true while any mood shows.
local function updateMood(dt: number): boolean
	local now, tint, dark = os.clock(), 0, 0
	local color: Color3? = nil
	for key, mood in moods do
		if now > mood.Until then
			moods[key] = nil
		else
			if not color or mood.Tint > tint then
				color = mood.Color
			end
			tint, dark = math.max(tint, mood.Tint), math.max(dark, mood.Dark)
		end
	end
	if not color and moodTint == 0 and moodDark == 0 then
		return false
	end
	local k = 1 - math.exp(-dt * MOOD_SPEED)
	if color then
		-- From nothing the colour is simply there; it is still invisible.
		moodColor = if moodTint < 0.01 then color else moodColor:Lerp(color, k)
	end
	moodTint += (tint - moodTint) * k
	moodDark += (dark - moodDark) * k
	if not color and moodTint < 0.004 and moodDark < 0.004 then
		moodTint, moodDark = 0, 0 -- this last frame puts the biome's own light back
	end
	return true
end

local sky = table.clone(Config.Styles[1].Sky)
local settled = false
local lastIndex = 1
local function updateSky(x: number, dt: number)
	local index = GameConfig.getBiomeIndex(x * GameConfig.MetersPerStud)
	if index ~= lastIndex then
		lastIndex, settled = index, false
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
	Lighting.Brightness = sky.Brightness * light
	Lighting.ExposureCompensation = baseExposure - DARK_EXPOSURE * moodDark
	Lighting.Ambient = sky.Ambient:Lerp(moodColor, tint * 0.35)
	Lighting.OutdoorAmbient = sky.Outdoor:Lerp(moodColor, tint * 0.35)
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
		local hidden = ReplicatedStorage:WaitForChild("YeetScenery")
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
			end
		end)
	end)
end

return BiomeView
