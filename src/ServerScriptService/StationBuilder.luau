--!strict
-- StationBuilder: the launch pad and one slingshot station per player.
-- Map folder: YeetMap.Station. See docs/AGENTS.md.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)
local SlingshotModels = require(ReplicatedStorage.Modules.SlingshotModels)
local Kit = require(script.Parent.MapKit)
local Hub = GameConfig.Hub

local INK, WHITE = Kit.INK, Kit.WHITE
local WEDGE = Enum.PartType.Wedge
local rgb = Color3.fromRGB
local STONE, STONE_DEEP = rgb(122, 104, 158), rgb(78, 62, 112)
local YELLOW = rgb(255, 226, 60)

local STAND_X = -13.6 -- the pad's own standing tile
local SIGN_AT = Vector3.new(-9.2, 3.4, 7.3) -- beside the way in, clear of the view of the slingshot
local SIGN_FACING = Vector3.new(-1, 0.35, -0.3)

local StationBuilder = {}

type Sign = { Owner: TextLabel, Slingshot: TextLabel }
local station: Model? = nil
local current: { [number]: Model } = {}
local signs: { [number]: Sign } = {}

-- A studded block (or wedge) that never collides.
local function add(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3, shape: Enum.PartType?, shadow: boolean?): Part
	local p = Kit.deco(parent, name, size, at, color, nil, shape, shadow)
	p.MaterialVariant = Config.StudVariant
	return p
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

local function buildSign(parent: Instance, z: number, color: Color3): Sign
	local frame = CFrame.lookAlong(Vector3.new(SIGN_AT.X, SIGN_AT.Y, z + SIGN_AT.Z), SIGN_FACING)
	for _, side in { -1, 1 } do
		local foot = (frame * CFrame.new(side * 2, -1, 0.7)).Position
		add(parent, "SignLeg", Vector3.new(1, 2, 1), CFrame.new(foot.X, 2, foot.Z), STONE_DEEP)
	end
	add(parent, "SignBack", Vector3.new(6.6, 3.3, 0.6), frame, color, nil, true)
	add(parent, "SignCap", Vector3.new(7, 0.5, 1), frame * CFrame.new(0, 1.75, 0), color:Lerp(WHITE, 0.5))
	-- Front of a part is -Z
	local deep = color:Lerp(INK, 0.6)
	local upper = add(parent, "SignOwner", Vector3.new(6, 1.5, 0.3), frame * CFrame.new(0, 0.6, -0.35), deep)
	local lower = add(parent, "SignSlingshot", Vector3.new(5, 1, 0.3), frame * CFrame.new(0, -0.85, -0.35), deep)
	return { Owner = writeOn(upper, WHITE), Slingshot = writeOn(lower, YELLOW) }
end

-- The coloured floor lies just under the pad's chevrons (tops at y 1.58), and the
-- orange launch edge from x = 1.4 on stays bare: PadFX lights up both. Under the
-- slingshot it stays low so the slingshot's feet aren't buried.
local function buildPlatform(parent: Instance, z: number, color: Color3)
	local deep, pale = color:Lerp(INK, 0.4), color:Lerp(WHITE, 0.5)
	add(parent, "Runway", Vector3.new(6.9, 0.4, 7.9), CFrame.new(-3.55, 1.3, z), deep)
	for index, size in { Vector3.new(5, 0.4, 3), Vector3.new(3.4, 0.4, 4.4) } do -- a chunky plus to stand on
		add(parent, "StandTile", size, CFrame.new(STAND_X, 1.42 + index * 0.02, z), color)
	end
	for _, side in { -1, 1 } do
		add(parent, "Tread", Vector3.new(7.9, 0.6, 1.8), CFrame.new(-2.95, 1.32, z + side * 4.85), color)
		add(parent, "Foot", Vector3.new(8.3, 0.8, 1.9), CFrame.new(-2.95, 1.4, z + side * 6.65), STONE_DEEP)
		-- Three uneven stones, the middle one highest, with a slope at each end
		local at = z + side * 6.6
		add(parent, "Stone", Vector3.new(2.4, 0.7, 1.5), CFrame.new(-4.6, 2.05, at), STONE)
		add(parent, "Stone", Vector3.new(2.4, 1, 1.7), CFrame.new(-2.2, 2.2, at), color, nil, true)
		add(parent, "StoneCap", Vector3.new(1.6, 0.3, 1.1), CFrame.new(-2.2, 2.8, at), pale)
		add(parent, "Stone", Vector3.new(1.4, 0.7, 1.5), CFrame.new(-0.3, 2.05, at), STONE)
		-- A wedge is tall at its own +Z end, which has to touch the stones
		add(parent, "StoneEnd", Vector3.new(1.5, 0.7, 1.1), CFrame.new(-6.35, 2.05, at) * CFrame.Angles(0, math.rad(90), 0), color, WEDGE)
		add(parent, "StoneEnd", Vector3.new(1.5, 0.7, 0.8), CFrame.new(0.8, 2.05, at) * CFrame.Angles(0, math.rad(-90), 0), color, WEDGE)
	end
end

function StationBuilder.build(map: Instance)
	local hub = Kit.persistentModel("Station")
	station = hub
	table.clear(current) -- a rebuild destroyed the old ones along with the map
	local launch = Hub.LaunchPad
	local launchX, launchW = (launch.MinX + launch.MaxX) / 2, launch.MaxX - launch.MinX
	if not Kit.placePad(hub, "LaunchPad", Vector3.new(0, 1, 0)) then
		Kit.part(hub, "LaunchPad", Vector3.new(launchW, 0.5, launch.HalfWidth * 2), Vector3.new(launchX, 1.15, 0), rgb(255, 92, 130))
	end
	Kit.billboard(hub, Vector3.new(launchX, 27, 0), UDim2.fromScale(24, 4.6), "LAUNCH PAD", rgb(255, 130, 165), 260)
	for index = 1, GameConfig.MaxPlayers do
		local lane = Instance.new("Model")
		lane.Name = "Lane" .. index
		local z, color = GameConfig.getLaneZ(index), Kit.PEN_COLORS[index]
		buildPlatform(lane, z, color)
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
