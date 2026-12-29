--!strict
-- BiomeView: what the biomes look like from this player's camera.
--   Shows the scenery chunks near the camera and hides the rest, so the whole
--   20,000 m lane costs no more than the stretch you can make out.
--   Blends the light and sky toward the biome the camera is in. The camera
--   follows the egg, so this works for walking and flying.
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

local sky = table.clone(Config.Styles[1].Sky)
local settled = false
local lastIndex = 1
local function updateSky(x: number, dt: number)
	local index = GameConfig.getBiomeIndex(x * GameConfig.MetersPerStud)
	if index ~= lastIndex then
		lastIndex, settled = index, false
	end
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if settled or not air then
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
	Lighting.ClockTime = sky.Clock
	Lighting.Brightness = sky.Brightness
	Lighting.Ambient, Lighting.OutdoorAmbient = sky.Ambient, sky.Outdoor
	air.Haze, air.Density = sky.Haze, sky.Density
	air.Color, air.Decay = sky.Air, sky.Decay
end

function BiomeView.start()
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
