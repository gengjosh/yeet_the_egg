--!strict
-- HoldController: holding a creature, the placement preview and the backpack's
-- data. It only asks; CreatureService on the server decides. See docs/AGENTS.md.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local GuideArrow = require(script.Parent:WaitForChild("GuideArrow"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local HoldController = {}

local player = Players.LocalPlayer
-- What the server last told us: { Backpack = { pet }, Held = uid | false, Slots = { pet | false } }
HoldController.pets = { Backpack = {}, Held = false, Slots = {} } :: any

function HoldController.isBackpackFull(): boolean
	return #HoldController.pets.Backpack >= GameConfig.MaxBackpack
end

function HoldController.start(ui: any)
	Remotes.Pets.OnClientEvent:Connect(function(pets: any)
		HoldController.pets = pets
		ui.refreshBackpack(pets)
		local pen = player:GetAttribute("Pen") or 0
		GuideArrow.set("Pen", if pets.Held and pen > 0 then Vector3.new(GameConfig.Hub.PenFrontX, 1, GameConfig.getLaneZ(pen)) else nil, 2)
	end)
end

return HoldController
