--!strict
-- StationBuilder: the launch pad and one slingshot station per player.
-- Map folder: YeetMap.Station. See docs/AGENTS.md.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Kit = require(script.Parent.MapKit)
local Hub = GameConfig.Hub

local INK, WHITE, UPRIGHT, CANDY = Kit.INK, Kit.WHITE, Kit.UPRIGHT, Kit.CANDY
local NEON = Enum.Material.Neon
local BALL, CYLINDER = Enum.PartType.Ball, Enum.PartType.Cylinder
local rgb = Color3.fromRGB
local part, deco, drum, orb, bar = Kit.part, Kit.deco, Kit.drum, Kit.orb, Kit.bar
local billboard, signText, persistentModel, placeMesh, placePad = Kit.billboard, Kit.signText, Kit.persistentModel, Kit.placeMesh, Kit.placePad
local SlingshotModels = require(ReplicatedStorage.Modules.SlingshotModels)

local StationBuilder = {}

local station: Model? = nil
local current: { [number]: Model } = {}

function StationBuilder.build(map: Instance)
	local hub = persistentModel("Station")
	station = hub
	-- Launch pad with one slingshot per lane
	local launch = Hub.LaunchPad
	local launchX, launchW = (launch.MinX + launch.MaxX) / 2, launch.MaxX - launch.MinX
	local sculpted = placePad(hub, "LaunchPad", Vector3.new(0, 1, 0)) ~= nil
	if not sculpted then
		part(hub, "LaunchPad", Vector3.new(launchW, 0.5, launch.HalfWidth * 2), Vector3.new(launchX, 1.15, 0), rgb(255, 92, 130))
	end
	billboard(hub, Vector3.new(launchX, 27, 0), UDim2.fromScale(24, 4.6), "LAUNCH PAD", rgb(255, 130, 165), 260)
	for index = 1, GameConfig.MaxPlayers do
		local z = GameConfig.getLaneZ(index)
		part(hub, "LaneSpot", Vector3.new(0.3, 9, 9), Vector3.new(launchX, 1.35, z), rgb(255, 190, 210), nil, { Shape = CYLINDER, Orientation = Vector3.new(0, 0, 90) })
		deco(hub, "LaneBullseye", Vector3.new(0.3, 5, 5), CFrame.new(launchX, 1.42, z) * UPRIGHT, CANDY[index], nil, CYLINDER)
	end

	hub.Parent = map
	for index = 1, GameConfig.MaxPlayers do
		StationBuilder.setSlingshot(index, GameConfig.Slingshots[1].Id)
	end
end

-- Puts this slingshot on a lane's spot. Every client sees it.
function StationBuilder.setSlingshot(lane: number, id: string)
	if current[lane] then
		current[lane]:Destroy()
	end
	local model = SlingshotModels.create(id)
	model:PivotTo(CFrame.new(0, 1, GameConfig.getLaneZ(lane)))
	model:SetAttribute("Lane", lane)
	model:SetAttribute("Slingshot", id)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	CollectionService:AddTag(model, "Slingshot")
	model.Parent = station
	current[lane] = model
end

-- player is nil when the lane is free.
function StationBuilder.setOwner(_lane: number, _player: Player?)
end

return StationBuilder
