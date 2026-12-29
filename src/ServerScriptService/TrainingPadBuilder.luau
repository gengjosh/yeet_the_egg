--!strict
-- TrainingPadBuilder: the training pad, in the same wood, stone and grass as the
-- launch pad. Sunny yellow is its one bright colour: the star you stand on, the
-- giant dumbbell and the tips of the corner posts. MapBuilder calls it.
-- PadFX makes "Glow" pulse and "Feature..." parts jump, all but the stand.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Kit = require(script.Parent.MapKit)
local Pad = require(script.Parent.LaunchPadBuilder)

local rgb = Color3.fromRGB
local v3 = Vector3.new
local Look, box, grassEdge, collider = Pad.Look, Pad.box, Pad.grassEdge, Pad.collider

-- The Meadow's yellow, as on its flags and flowers
local ACCENT, ACCENT_LOW, ACCENT_TOP = rgb(255, 204, 44), rgb(236, 150, 30), rgb(255, 226, 60)
local GLOW = rgb(255, 196, 40)
local FEATURE: { [string]: Color3 } = {
	FeatureStandLow = Look.StoneLow, FeatureStand = Look.Stone, FeatureStandLight = Look.Wood[2],
	FeatureWeightLow = ACCENT_LOW, FeatureWeight = ACCENT, FeatureWeightLight = ACCENT_TOP,
	FeatureBar = Look.StoneTop, FeatureGrip = Look.WoodDark,
}

-- LAYOUT (studs), from the middle of the pad on the ground
local FLOOR = 0.6 -- the walking height
local HALF_X, HALF_Z = 13, 22
local DECK_X, DECK_Z = 11, 20
local FEATURE_Z = 17
local FOOT = v3(0, FLOOR, FEATURE_Z) -- the dumbbell bounces from here

local TrainingPadBuilder = {}
TrainingPadBuilder.FeatureColors = FEATURE -- GameService paints the dumbbell in the hand the same

-- FLOOR ----------------------------------------------------------------------------
local function buildFloor(pad: Instance, at: Vector3, rng: Random)
	box(pad, "Dirt", at + v3(-HALF_X, -0.1, -HALF_Z), at + v3(HALF_X, FLOOR - 0.12, HALF_Z), Look.DirtLow)
	for _, side in { -1, 1 } do
		local x, z = side * HALF_X, side * HALF_Z
		grassEdge(pad, at + v3(x, FLOOR - 0.06, -HALF_Z), at + v3(x, FLOOR - 0.06, HALF_Z), v3(side, 0, 0), 0.55, 2.9, rng)
		grassEdge(pad, at + v3(-HALF_X, FLOOR - 0.06, z), at + v3(HALF_X, FLOOR - 0.06, z), v3(0, 0, side), 0.55, 2.9, rng)
	end
	local count = 18
	local pitch = DECK_Z * 2 / count
	for index = 1, count do
		local z = -DECK_Z + (index - 1) * pitch
		local reach = DECK_X + rng:NextNumber(-0.3, 0.5)
		box(pad, "Plank", at + v3(-reach, 0.1, z), at + v3(reach, FLOOR + rng:NextNumber(-0.04, 0.03), z + pitch - 0.14), Look.Plank[rng:NextInteger(1, #Look.Plank)])
	end
end

-- An eight-sided ring of stones around dark planks, with the glowing star.
local function buildStar(pad: Instance, at: Vector3, template: Instance?)
	for index = 0, 1 do -- crossed, so the corners are cut off
		local size = if index == 0 then v3(11, 0.5, 9) else v3(7, 0.5, 13)
		Kit.deco(pad, "Inset", size, CFrame.new(at + v3(0, FLOOR - 0.18 - index * 0.02, 0)), Look.WoodDeep)
	end
	local corners = { v3(-6, 0, -4.4), v3(-3.6, 0, -7), v3(3.6, 0, -7), v3(6, 0, -4.4), v3(6, 0, 4.4), v3(3.6, 0, 7), v3(-3.6, 0, 7), v3(-6, 0, 4.4) }
	for index, from in corners do
		local to = corners[index % #corners + 1]
		local parts = if (to - from).Magnitude > 5 then 3 else 1
		for piece = 1, parts do
			local a, b = from:Lerp(to, (piece - 1) / parts), from:Lerp(to, piece / parts)
			local top = FLOOR + 0.16 + (index + piece) % 2 * 0.06
			Kit.deco(pad, "Rim", v3(1.2, top, (b - a).Magnitude + (if parts == 1 then 0.5 else -0.08)), CFrame.lookAt(at + (a + b) / 2, at + b) + v3(0, top / 2, 0), if (index + piece) % 2 == 0 then Look.Stone else Look.StoneLow)
		end
	end
	local star = template and template:FindFirstChild("Glow")
	if star and star:IsA("BasePart") then
		local glow = star:Clone()
		glow.Anchored = true
		glow.CanCollide, glow.CanQuery, glow.CanTouch, glow.CastShadow = false, false, false, false
		glow.CFrame += at + v3(0, 0.12, 0) -- just above the inset
		glow.Color = GLOW
		glow:SetAttribute("Pivot", nil)
		glow.Parent = pad
	else
		for index = 0, 3 do
			local size = v3(if index % 2 == 0 then 9 else 6, 0.14, 1.8)
			Kit.deco(pad, "Glow", size, CFrame.new(at + v3(0, FLOOR + 0.05 + index * 0.01, 0)) * CFrame.Angles(0, index * math.pi / 4, 0), GLOW, Enum.Material.Neon)
		end
	end
end

-- CORNERS ------------------------------------------------------------------------------
-- A fence post with a yellow tip, between two short stone walls.
local function buildCorner(pad: Instance, at: Vector3, i: number, j: number, rng: Random)
	local x, z = at.X + i * 12, at.Z + j * 21
	local y = at.Y
	local lean = CFrame.Angles(0, rng:NextNumber(-0.1, 0.1), 0)
	local function piece(name: string, size: Vector3, foot: number, color: Color3)
		Kit.deco(pad, name, size, CFrame.new(x, y + foot + size.Y / 2, z) * lean, color, nil, nil, name == "Post")
	end
	piece("PostFoot", v3(2.1, 1.3, 2.1), 0, Look.WoodDark)
	piece("Post", v3(1.6, 2.6, 1.6), 1.3, Look.Wood[2])
	piece("PostCap", v3(2.2, 0.5, 2.2), 3.9, Look.WoodDark)
	piece("PostTip", v3(1.5, 0.6, 1.5), 4.4, ACCENT)
	for index, reach in { 1.9, 3.7 } do
		local h = if index == 1 then 1.25 else 0.85
		local tones = if index == 1 then { Look.Stone, Look.StoneLow } else { Look.StoneLow, Look.Stone }
		local shake = CFrame.Angles(0, rng:NextNumber(-0.12, 0.12), 0)
		Kit.deco(pad, "Stone", v3(1.7, h + 0.1, 1.5), CFrame.new(x - i * reach, y + h / 2, z) * shake, tones[1])
		Kit.deco(pad, "Stone", v3(1.5, h, 1.7), CFrame.new(x, y + h / 2, z - j * reach) * shake, tones[2])
	end
end

-- DUMBBELL -----------------------------------------------------------------------------
local function buildFeature(pad: Instance, at: Vector3, template: Instance?)
	local found = false
	for _, item in if template then template:GetChildren() else {} do
		local color = FEATURE[item.Name]
		if color and item:IsA("BasePart") then
			found = true
			local copy = item:Clone()
			copy.Anchored = true
			copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.CastShadow = false, false, false, true
			copy.Color = color
			copy.CFrame += at -- stored around the origin
			copy:SetAttribute("Pivot", at + ((item:GetAttribute("Pivot") :: Vector3?) or FOOT))
			copy.Parent = pad
		end
	end
	if found then
		return
	end
	-- Without the sculpted one: weights on a bar, standing on end
	local function piece(name: string, width: number, y0: number, y1: number)
		local p = Kit.deco(pad, name, v3(width, y1 - y0, width), CFrame.new(at + v3(0, (y0 + y1) / 2, FEATURE_Z)), FEATURE[name], nil, nil, true)
		p:SetAttribute("Pivot", at + FOOT)
	end
	piece("FeatureStandLow", 6, 0.4, 1.4)
	piece("FeatureStand", 5, 1.4, 2.4)
	piece("FeatureBar", 1.8, 2.4, 16.5)
	piece("FeatureGrip", 2.3, 7, 9.8)
	for _, weight in { { "FeatureWeightLow", 5, 2.5, 4 }, { "FeatureWeight", 6, 4, 6 }, { "FeatureWeight", 6, 11, 13 }, { "FeatureWeightLight", 5, 13, 14.6 } } :: { { any } } do
		piece(weight[1], weight[2], weight[3], weight[4])
	end
end

-- BUILD --------------------------------------------------------------------------------
-- The boxes players have always walked on and bumped into here.
local function buildColliders(pad: Instance, at: Vector3)
	collider(pad, at + v3(0, 0.1, 0), v3(26, 0.2, 44))
	collider(pad, at + v3(0, 0.2, 0), v3(24.6, 0.4, 42.6))
	collider(pad, at + v3(0, 0.3, 0), v3(23.2, 0.6, 41.2))
	for _, i in { -1, 1 } do
		for _, j in { -1, 1 } do
			collider(pad, at + v3(i * 12, 1.6, j * 21), v3(2, 3.2, 2))
			collider(pad, at + v3(i * 12, 0.6, j * 18), v3(2, 1.2, 4))
			collider(pad, at + v3(i * 9, 0.6, j * 21), v3(4, 1.2, 2))
		end
	end
	collider(pad, at + v3(0, 1.4, 17), v3(6, 2.8, 9.8))
	collider(pad, at + v3(0, 5, 16.2), v3(5.6, 5.2, 6.6))
	collider(pad, at + v3(0, 9.2, 17.1), v3(2.4, 4, 3))
	collider(pad, at + v3(0, 14, 18.4), v3(5.6, 6, 5.6))
end

function TrainingPadBuilder.build(parent: Instance): Model
	local area = GameConfig.Hub.TrainingPad
	local at = v3((area.MinX + area.MaxX) / 2, 1, 0)
	local rng = Random.new(52)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local pads = assets and assets:FindFirstChild("Pads")
	local template = pads and pads:FindFirstChild("TrainingPad")

	local pad = Kit.persistentModel("TrainingPad")
	buildColliders(pad, at)
	buildFloor(pad, at, rng)
	buildStar(pad, at, template)
	for _, i in { -1, 1 } do
		for _, j in { -1, 1 } do
			buildCorner(pad, at, i, j, rng)
		end
	end
	buildFeature(pad, at, template)

	-- Plants tucked in beside the stones, out of the way
	Pad.prop(pad, "Bush", at + v3(8.6, FLOOR - 0.2, 19.2), 40, 0.5)
	Pad.rock(pad, at + v3(-8.4, FLOOR - 0.2, 19.4), 100, 0.45)
	Pad.bush(pad, at + v3(-9.4, FLOOR, -19.2), 20, 0.8)
	Pad.flowers(pad, at + v3(-6.4, FLOOR - 0.1, 19.6), 30, 0.7, ACCENT)
	Pad.flowers(pad, at + v3(9.2, FLOOR - 0.1, -19.2), 10, 0.7, Kit.WHITE)

	CollectionService:AddTag(pad, "TrainingPad")
	pad.Parent = parent
	return pad
end

return TrainingPadBuilder
