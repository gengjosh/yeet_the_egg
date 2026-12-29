--!strict
-- ShopBuilder: the slingshot shop stall.
-- Map folder: YeetMap.Shop. See docs/AGENTS.md.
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

local ShopBuilder = {}

function ShopBuilder.build(map: Instance)
	local shop = persistentModel("Shop")
	local counter = part(shop, "Counter", Vector3.new(16, 4, 3), Hub.ShopStall + Vector3.new(0, 2, 0), rgb(168, 104, 58))
	billboard(shop, Hub.ShopStall + Vector3.new(0, 18, 0), UDim2.fromScale(26, 5), "SLINGSHOTS", rgb(255, 206, 40), 320)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Browse", "Slingshots"
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	CollectionService:AddTag(prompt, "ShopPrompt") -- the client opens the shop
	prompt.Parent = counter
	shop.Parent = map
end

return ShopBuilder
