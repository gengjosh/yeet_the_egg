--!strict
-- StationBuilder: the launch pad and one slingshot station per player.
-- Map folder: YeetMap.Station. See docs/AGENTS.md.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local SlingshotModels = require(ReplicatedStorage.Modules.SlingshotModels)
local Kit = require(script.Parent.MapKit)
local LaunchPadBuilder = require(script.Parent.LaunchPadBuilder)
local Hub, Look = GameConfig.Hub, LaunchPadBuilder.Look

local INK, WHITE = Kit.INK, Kit.WHITE
local rgb = Color3.fromRGB
local YELLOW = rgb(255, 226, 60)

local SIGN_AT = Vector3.new(-9.2, 3.4, 7.3) -- beside the way in, clear of the view of the slingshot
local SIGN_FACING = Vector3.new(-1, 0.35, -0.3)

local StationBuilder = {}

type Sign = { Owner: TextLabel, Slingshot: TextLabel }
local station: Model? = nil
local current: { [number]: Model } = {}
local signs: { [number]: Sign } = {}

-- A studded block that never collides.
local function add(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3, shadow: boolean?): Part
	return Kit.deco(parent, name, size, at, color, nil, nil, shadow)
end

-- MapKit.signText is too coarse for a player's name read from close by.
local function writeOn(panel: Part, color: Color3): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.MaxDistance = 160
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.92, 0.84)
	label.Position = UDim2.fromScale(0.04, 0.08)
	label.BackgroundTransparency = 1
	label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	label.TextScaled = true
	label.Text = ""
	label.TextColor3 = color
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = INK
	stroke.Parent = label
	gui.Parent = panel
	return label
end

-- A plank board like the signs at the pens, with a strip of the lane's colour.
local function buildSign(parent: Instance, z: number, color: Color3): Sign
	local frame = CFrame.lookAlong(Vector3.new(SIGN_AT.X, SIGN_AT.Y, z + SIGN_AT.Z), SIGN_FACING)
	for _, side in { -1, 1 } do
		local foot = (frame * CFrame.new(side * 2.3, -1, 0.7)).Position
		add(parent, "SignLeg", Vector3.new(0.9, 2.4, 0.9), CFrame.new(foot.X, 2.2, foot.Z), Look.WoodDark)
	end
	add(parent, "SignBack", Vector3.new(6.6, 3.3, 0.6), frame, Look.Wood[1], true)
	add(parent, "SignStrip", Vector3.new(6.6, 0.4, 0.8), frame * CFrame.new(0, 1.75, 0), color:Lerp(Look.Stone, 0.15))
	add(parent, "SignCap", Vector3.new(7.2, 0.45, 1.1), frame * CFrame.new(0, 2.15, 0), Look.WoodDark)
	-- Front of a part is -Z
	local upper = add(parent, "SignOwner", Vector3.new(6, 1.5, 0.3), frame * CFrame.new(0, 0.6, -0.35), Look.WoodDeep)
	local lower = add(parent, "SignSlingshot", Vector3.new(5, 1, 0.3), frame * CFrame.new(0, -0.85, -0.35), Look.WoodDeep)
	return { Owner = writeOn(upper, WHITE), Slingshot = writeOn(lower, YELLOW) }
end

function StationBuilder.build(map: Instance)
	local hub = Kit.persistentModel("Station")
	station = hub
	table.clear(current) -- a rebuild destroyed the old ones along with the map
	local launch = Hub.LaunchPad
	LaunchPadBuilder.build(hub)
	Kit.billboard(hub, Vector3.new((launch.MinX + launch.MaxX) / 2, 27, 0), UDim2.fromScale(24, 4.6), "LAUNCH PAD", WHITE, 260)
	for index = 1, GameConfig.MaxPlayers do
		local lane = Instance.new("Model")
		lane.Name = "Lane" .. index
		local z, color = GameConfig.getLaneZ(index), Kit.PEN_COLORS[index]
		LaunchPadBuilder.buildStand(lane, z, color)
		signs[index] = buildSign(lane, z, color)
		lane.Parent = hub
	end

	hub.Parent = map
	for index = 1, GameConfig.MaxPlayers do
		StationBuilder.setOwner(index, nil)
		StationBuilder.setSlingshot(index, GameConfig.Slingshots[1].Id)
	end
end

-- Puts this slingshot on a lane's spot. Every client sees it.
function StationBuilder.setSlingshot(lane: number, id: string)
	local old = current[lane]
	if old and old:GetAttribute("Slingshot") == id then
		return
	end
	-- The new one is complete before anyone sees it, and the old one leaves in the
	-- same step, so the spot is never empty.
	local model = SlingshotModels.create(id)
	model:PivotTo(CFrame.new(0, 1, GameConfig.getLaneZ(lane)))
	model:SetAttribute("Lane", lane)
	model:SetAttribute("Slingshot", id)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	CollectionService:AddTag(model, "Slingshot")
	model.Parent = station
	current[lane] = model
	if old then
		old:Destroy()
	end
	local sign = signs[lane]
	if sign then
		sign.Slingshot.Text = string.upper(GameConfig.getSlingshot(id).Name)
	end
end

-- player is nil when the lane is free.
function StationBuilder.setOwner(lane: number, player: Player?)
	local sign = signs[lane]
	if sign then
		sign.Owner.Text = if player then player.DisplayName else "OPEN LANE"
	end
end

return StationBuilder
