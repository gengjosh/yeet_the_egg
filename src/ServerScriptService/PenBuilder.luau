--!strict
-- PenBuilder: the five pens, and what is written on them.
-- Map folder: YeetMap.Pens. See docs/AGENTS.md for what the game expects here.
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

local PenBuilder = {}

-- Set by GameService. Called when a player buys the upgrade on their pen's sign.
PenBuilder.onUpgrade = function(_player: Player) end

local labels: { TextLabel } = {}

function PenBuilder.build(map: Instance)
	local pens = Instance.new("Folder")
	pens.Name = "Pens"
	local colors = Kit.PEN_COLORS
	for index = 1, GameConfig.MaxPlayers do
		local pen = persistentModel("Pen" .. index)
		local x, z, color = Hub.PenCenterX, GameConfig.getLaneZ(index), colors[index]
		local halfD, halfW = Hub.PenDepth / 2, Hub.PenWidth / 2
		local pale, deep = color:Lerp(WHITE, 0.55), color:Lerp(INK, 0.3)
		part(pen, "Floor", Vector3.new(Hub.PenDepth, 0.4, Hub.PenWidth), Vector3.new(x, 1.1, z), color:Lerp(WHITE, 0.6))
		deco(pen, "Aisle", Vector3.new(Hub.PenDepth - 2, 0.1, 5), CFrame.new(x, 1.36, z), color:Lerp(WHITE, 0.78))
		-- Fence on three sides; the front stays open toward the runway.
		part(pen, "FenceBack", Vector3.new(1, 5, Hub.PenWidth), Vector3.new(x - halfD, 3.5, z), color)
		deco(pen, "FenceCap", Vector3.new(1.6, 0.7, Hub.PenWidth + 0.6), CFrame.new(x - halfD, 6.2, z), pale)
		for _, side in { -1, 1 } do
			part(pen, "FenceSide", Vector3.new(Hub.PenDepth, 3, 0.8), Vector3.new(x, 2.5, z + halfW * side), color)
			deco(pen, "FenceCap", Vector3.new(Hub.PenDepth, 0.6, 1.3), CFrame.new(x, 4.2, z + halfW * side), pale)
			for post = 1, 3 do
				local spot = Vector3.new(x - halfD + post * 9, 1, z + (halfW - 0.1) * side)
				if not placeMesh(pen, "PenFencePost", spot) then
					deco(pen, "FencePost", Vector3.new(1.3, 4.6, 1.3), CFrame.new(spot + Vector3.new(0, 2.3, 0)), deep)
					orb(pen, "FenceKnob", spot + Vector3.new(0, 5, 0), 1.4, pale)
				end
			end
			part(pen, "GatePost", Vector3.new(1.6, 7, 1.6), Vector3.new(x + halfD, 4.5, z + (halfW - 0.4) * side), color)
			part(pen, "GateBulb", Vector3.new(2.2, 2.2, 2.2), Vector3.new(x + halfD, 8.6, z + (halfW - 0.4) * side), WHITE, NEON, { Shape = BALL })
			-- Little flowers in the strip between the slots and the fence
			for flower = 1, 3 do
				local at = Vector3.new(x + halfD - 10 - flower * 8, 1.3, z + (halfW - 1.7) * side)
				drum(pen, "Stem", at, 1.1, 0.25, rgb(70, 190, 80))
				orb(pen, "Bloom", at + Vector3.new(0, 1.3, 0), 1, CANDY[(flower + index) % #CANDY + 1])
			end
		end
		-- Number badge and egg crest on the back wall
		local badge = deco(pen, "Badge", Vector3.new(0.6, 7, 7), CFrame.new(x - halfD + 0.2, 9.4, z), deep, nil, CYLINDER)
		deco(pen, "BadgeRim", Vector3.new(0.5, 8, 8), CFrame.new(x - halfD, 9.4, z), pale, nil, CYLINDER)
		signText(badge, Enum.NormalId.Right, tostring(index), WHITE)
		local label = billboard(pen, Vector3.new(x + halfD, 13, z), UDim2.fromScale(22, 4), "Empty Pen", color:Lerp(WHITE, 0.35), 220)
		label.Name = "OwnerLabel"
		labels[index] = label

		for slotIndex = 1, Hub.SlotsPerPen do
			local column, row = (slotIndex - 1) % 2, math.floor((slotIndex - 1) / 2)
			local slot = part(pen, "Slot" .. slotIndex, Vector3.new(6, 0.5, 6), Vector3.new(x + halfD - 6 - row * 8, 1.5, z + (if column == 0 then -7 else 7)), color:Lerp(WHITE, 0.15))
			deco(pen, "SlotRim", Vector3.new(6.8, 0.25, 6.8), CFrame.new(slot.Position.X, 1.42, slot.Position.Z), deep)
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Place pet"
			prompt.ObjectText = "Slot " .. slotIndex
			prompt.HoldDuration = 0.15
			prompt.MaxActivationDistance = 9
			prompt.RequiresLineOfSight = false
			prompt:SetAttribute("OwnerUserId", 0)
			prompt:SetAttribute("Kind", "Place")
			CollectionService:AddTag(prompt, "OwnerPrompt")
			prompt.Parent = slot
		end
		pen.Parent = pens
	end
	pens.Parent = map
end

-- player is nil when the pen is free.
function PenBuilder.setOwner(index: number, player: Player?)
	labels[index].Text = if player then player.DisplayName .. "'s Pen" else "Empty Pen"
end

-- Everything the pen earns, in $ per second.
function PenBuilder.setIncome(_index: number, _income: number)
end

-- The strength upgrade on the sign: "10 > 15", "$25".
function PenBuilder.setUpgrade(_index: number, _strength: number, _nextStrength: number, _cost: number)
end

return PenBuilder
