--!strict
-- ShopBuilder: the slingshot shop stall.
-- Map folder: YeetMap.Shop. See docs/AGENTS.md.
-- Everything here is measured from Hub.ShopStall, on the ground. The stall faces
-- -Z. One invisible box does all the colliding, so nobody can get stuck inside.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)
local SlingshotModels = require(ReplicatedStorage.Modules.SlingshotModels)
local BiomeBuilder = require(script.Parent.BiomeBuilder)
local Kit = require(script.Parent.MapKit)

local INK, WHITE = Kit.INK, Kit.WHITE
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local WEDGE = Enum.PartType.Wedge
local rgb = Color3.fromRGB
local HOME = GameConfig.Hub.ShopStall

local WOOD_LIGHT, WOOD, WOOD_DEEP, WOOD_DARK = rgb(232, 170, 100), rgb(196, 124, 66), rgb(170, 100, 54), rgb(116, 66, 44)
local STONE, STONE_DEEP = rgb(232, 214, 176), rgb(196, 170, 132)
local TEAL, TEAL_DEEP = rgb(30, 190, 200), rgb(18, 146, 166)
local CREAM, CREAM_DEEP = rgb(255, 246, 222), rgb(240, 214, 168)
local SHELL, SHELL_DEEP, ORANGE = rgb(255, 232, 196), rgb(244, 206, 156), rgb(255, 138, 44)
local LAMP = rgb(255, 220, 120)

-- The dashed outline you stand in
local SPOT_CENTER, SPOT_SIZE, SPOT_CORNER = Vector3.new(0, 0, -11.4), Vector3.new(19, 0, 7.4), 2.2
local PROMPT_AT = Vector3.new(0, 4.5, -6)
local PROMPT_RANGE = 15 -- the far corners of the outline are 13.4 away

local ShopBuilder = {}

-- A studded block (or wedge) that never collides.
local function add(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3, shape: Enum.PartType?, shadow: boolean?): Part
	local p = Kit.deco(parent, name, size, at + HOME, color, nil, shape, shadow)
	p.MaterialVariant = Config.StudVariant
	return p
end

-- The same, given by its lowest and highest corners.
local function box(parent: Instance, name: string, low: Vector3, high: Vector3, color: Color3, shadow: boolean?): Part
	return add(parent, name, high - low, CFrame.new((low + high) / 2), color, nil, shadow)
end

-- A row of upright planks in turning tones, each standing out a little differently.
local function planks(parent: Instance, count: number, low: Vector3, high: Vector3, colors: { Color3 })
	local width = (high.X - low.X) / count
	for index = 1, count do
		local x = low.X + (index - 1) * width
		box(parent, "Plank", Vector3.new(x, low.Y, low.Z - index % 2 * 0.15), Vector3.new(x + width, high.Y, high.Z), colors[index % #colors + 1])
	end
end

local function buildStand(shop: Instance)
	Kit.part(shop, "Floor", Vector3.new(23, 0.5, 13), HOME + Vector3.new(0, 0.25, -0.5), STONE)
	box(shop, "FloorSkirt", Vector3.new(-12, 0, -7.4), Vector3.new(12, 0.28, 6.4), STONE_DEEP)

	-- Counter: planks between a dark foot and a thick light top
	planks(shop, 8, Vector3.new(-9.4, 0.5, -5.8), Vector3.new(9.4, 3.3, -3.6), { WOOD, WOOD_DEEP })
	box(shop, "CounterFoot", Vector3.new(-9.6, 0.5, -6.3), Vector3.new(9.6, 1.2, -3.6), WOOD_DARK)
	box(shop, "CounterTop", Vector3.new(-10.2, 3.2, -6.6), Vector3.new(10.2, 4, -3.1), WOOD_LIGHT, true)

	planks(shop, 8, Vector3.new(-9.4, 0.5, 4.6), Vector3.new(9.4, 11.7, 5.4), { WOOD_DEEP, WOOD_DARK })
	for _, side in { -1, 1 } do
		-- Side wall up to the counter
		add(shop, "SideWall", Vector3.new(0.9, 2.8, 8.6), CFrame.new(side * 9.9, 1.9, 0), WOOD_DEEP)
		add(shop, "SideRail", Vector3.new(1.4, 0.7, 8.6), CFrame.new(side * 9.9, 3.6, 0), WOOD_LIGHT)
		for _, z in { -5, 4.8 } do
			-- Posts get thinner toward the top
			add(shop, "PostFoot", Vector3.new(2.6, 1.4, 2.6), CFrame.new(side * 10, 1.2, z), WOOD_DARK)
			add(shop, "Post", Vector3.new(2, 5, 2), CFrame.new(side * 10, 4.4, z), WOOD_DEEP, nil, true)
			add(shop, "Post", Vector3.new(1.6, 5, 1.6), CFrame.new(side * 10, 9.3, z), WOOD, nil, true)
		end
		add(shop, "Beam", Vector3.new(1.5, 1, 11.4), CFrame.new(side * 10, 12.1, -0.1), WOOD_DARK)
		-- Gables close the sides under the awning. A wedge is tall at its +Z end.
		add(shop, "Gable", Vector3.new(1, 2.9, 7.3), CFrame.new(side * 10, 13.95, -2.15), WOOD, WEDGE)
		add(shop, "Gable", Vector3.new(1, 2.9, 4.4), CFrame.new(side * 10, 13.95, 3.7) * CFrame.Angles(0, math.pi, 0), WOOD, WEDGE)

		-- Lanterns under the awning's front corners
		add(shop, "LanternHook", Vector3.new(0.6, 2.4, 0.6), CFrame.new(side * 10, 10.9, -7), WOOD_DARK)
		add(shop, "LanternCap", Vector3.new(1.6, 0.5, 1.6), CFrame.new(side * 10, 9.5, -7), WOOD_DARK)
		Kit.deco(shop, "Lantern", Vector3.new(1.1, 1.3, 1.1), CFrame.new(HOME + Vector3.new(side * 10, 8.6, -7)), LAMP, NEON)
		add(shop, "LanternFoot", Vector3.new(1.4, 0.35, 1.4), CFrame.new(side * 10, 7.8, -7), WOOD_DARK)

		-- Shelf on the back wall, on two sloped brackets
		add(shop, "Shelf", Vector3.new(6, 0.7, 4.4), CFrame.new(side * 6.3, 6.65, 2.4), WOOD_LIGHT)
		for _, x in { 4.3, 8.3 } do
			-- Upside down: flat against the shelf, tapering to the front
			add(shop, "Bracket", Vector3.new(0.8, 1.8, 3.4), CFrame.new(side * x, 5.4, 2.9) * CFrame.Angles(0, 0, math.pi), WOOD, WEDGE)
		end
	end
	box(shop, "BeamFront", Vector3.new(-10.6, 11.6, -5.6), Vector3.new(10.6, 12.5, -4.4), WOOD_DARK)
	box(shop, "BeamBack", Vector3.new(-10.6, 11.6, 4.3), Vector3.new(10.6, 13, 5.5), WOOD_DARK)
end

-- Eight thick stripes sloping down to a scalloped front edge.
local function buildAwning(shop: Instance)
	local width, count = 3, 8
	local front, top, back = Vector3.new(0, 12, -8.5), Vector3.new(0, 16, 1.5), Vector3.new(0, 12.8, 6.5)
	for index = 1, count do
		local teal = index % 2 == 1
		local color, deep = if teal then TEAL else CREAM, if teal then TEAL_DEEP else CREAM_DEEP
		local x = Vector3.new((index - (count + 1) / 2) * width, 0, 0)
		local thick = if teal then 1.15 else 0.85 -- the teal stripes stand proud
		add(shop, "Awning", Vector3.new(width, thick, (top - front).Magnitude), CFrame.lookAt((front + top) / 2 + x, top + x), color, nil, true)
		add(shop, "AwningBack", Vector3.new(width, thick, (top - back).Magnitude), CFrame.lookAt((back + top) / 2 + x, top + x), deep, nil, true)
		add(shop, "Valance", Vector3.new(width, 1.3, thick), CFrame.new(front + x - Vector3.new(0, 0.4, 0)), color)
		add(shop, "Scallop", Vector3.new(width - 1, 0.7, thick - 0.2), CFrame.new(front + x - Vector3.new(0, 1.4, 0)), deep)
	end
	add(shop, "Ridge", Vector3.new(24.8, 1.1, 1.8), CFrame.new(top + Vector3.new(0, 0.5, 0)), WOOD_DARK)
	for _, side in { -1, 1 } do
		add(shop, "RidgeEnd", Vector3.new(1.4, 1.8, 2.4), CFrame.new(top + Vector3.new(side * 11.6, 0.6, 0)), WOOD_LIGHT)
	end
end

-- The shopkeeper: a cheerful blocky egg with a moustache and a cap, spinning an
-- egg on one hand. The counter hides where the body ends.
local function buildKeeper(shop: Instance)
	local keeper = Instance.new("Model")
	keeper.Name = "Shopkeeper"
	local z = -0.6
	local function piece(name: string, size: Vector3, x: number, y: number, front: number, color: Color3, turn: number?): Part
		return add(keeper, name, size, CFrame.new(x, y, z - front) * CFrame.Angles(0, 0, math.rad(turn or 0)), color)
	end
	-- Smooth, not studded: parts of the face
	local function mark(name: string, size: Vector3, x: number, y: number, front: number, color: Color3)
		Kit.deco(keeper, name, size, CFrame.new(HOME + Vector3.new(x, y, z - front)), color, SMOOTH)
	end
	piece("Body", Vector3.new(4, 2, 3.2), 0, 3, 0, SHELL_DEEP)
	piece("Body", Vector3.new(4.6, 2, 3.6), 0, 5, 0, SHELL).CastShadow = true
	piece("Body", Vector3.new(4, 1.6, 3.2), 0, 6.8, 0, SHELL)
	piece("Body", Vector3.new(3, 1.1, 2.4), 0, 8.15, 0, SHELL)
	piece("Apron", Vector3.new(3.4, 1.5, 0.4), 0, 4, 1.9, ORANGE)

	for _, side in { -1, 1 } do
		mark("Eye", Vector3.new(0.75, 1.05, 0.3), side * 0.9, 7, 1.65, INK)
		mark("Glint", Vector3.new(0.3, 0.35, 0.2), side * 0.9 + 0.15, 7.25, 1.78, WHITE)
		mark("Cheek", Vector3.new(0.7, 0.45, 0.2), side * 1.75, 5.65, 1.82, rgb(255, 150, 140))
		piece("Moustache", Vector3.new(1.3, 0.6, 0.5), side * 0.6, 5.85, 1.95, WOOD_DARK, side * -14)
		piece("Strap", Vector3.new(0.5, 0.5, 0.3), side * 1.4, 4.95, 1.85, ORANGE)
	end
	mark("Mouth", Vector3.new(0.9, 0.35, 0.2), 0, 5.2, 1.85, rgb(170, 50, 60))

	piece("CapBand", Vector3.new(3.4, 0.6, 2.8), 0, 8.85, 0, TEAL_DEEP)
	piece("Cap", Vector3.new(2.8, 0.8, 2.3), 0, 9.5, 0, TEAL)
	piece("CapPeak", Vector3.new(2.6, 0.35, 1.2), 0, 8.8, 1.8, TEAL)

	-- One arm rests on the counter, the other is up.
	local function arm(from: Vector3, hand: Vector3)
		add(keeper, "Arm", Vector3.new(1, 1, (hand - from).Magnitude), CFrame.lookAt((from + hand) / 2, hand), SHELL_DEEP)
		add(keeper, "Glove", Vector3.new(1.3, 1, 1.3), CFrame.new(hand), ORANGE)
	end
	arm(Vector3.new(-2.3, 5.2, z), Vector3.new(-2.9, 4.5, -3.8))
	arm(Vector3.new(2.3, 5.2, z), Vector3.new(3.5, 6.8, -2.2))

	-- A blocky egg, so you can see it turn. It leans, which makes it wobble.
	local tip = Vector3.new(3.5, 7.35, -2.2)
	for _, layer in {
		{ Level = 0.25, Width = 0.8, Height = 0.5, Color = TEAL_DEEP },
		{ Level = 0.85, Width = 1.25, Height = 0.7, Color = TEAL },
		{ Level = 1.45, Width = 0.85, Height = 0.5, Color = CREAM },
	} do
		local p = add(keeper, "SpinningEgg", Vector3.new(layer.Width, layer.Height, layer.Width), CFrame.new(tip + Vector3.new(0, layer.Level, 0)), layer.Color)
		BiomeBuilder.animate(p, "Spin", 0, HOME + tip, Vector3.new(0.12, 1, 0).Unit * 3)
	end
	keeper.Parent = shop
end

-- A slingshot on a block of its own colour, facing the customers.
local function display(shop: Instance, id: string, at: Vector3, scale: number, turn: number)
	local info = GameConfig.getSlingshot(id)
	local face = CFrame.new(at) * CFrame.Angles(0, math.rad(90 + turn), 0)
	add(shop, "Stand", Vector3.new(7 * scale, 0.35, 10 * scale), face * CFrame.new(-1 * scale, 0.175, 0), info.Color:Lerp(INK, 0.35))
	local model = SlingshotModels.create(id)
	for _, item in model:GetDescendants() do
		if item:IsA("ParticleEmitter") or item:IsA("Light") then
			item:Destroy() -- four of them would glow all day long
		end
	end
	model.Name = "Display" .. id
	model:ScaleTo(scale)
	model:PivotTo(face + HOME + Vector3.new(0, 0.35, 0))
	model.Parent = shop
end

local function buildSpot(shop: Instance)
	local function dash(x: number, z: number, length: number, turn: number)
		local at = HOME + SPOT_CENTER + Vector3.new(x, 0.04, z)
		Kit.deco(shop, "Dash", Vector3.new(length, 0.16, 0.5), CFrame.new(at) * CFrame.Angles(0, math.rad(turn), 0), WHITE, SMOOTH)
	end
	local halfX, halfZ = SPOT_SIZE.X / 2, SPOT_SIZE.Z / 2
	local step = (halfX - SPOT_CORNER) * 2 / 5
	local corner = SPOT_CORNER * (1 - math.sqrt(0.5))
	for _, side in { -1, 1 } do
		for index = -2, 2 do
			dash(index * step, side * halfZ, 1.7, 0)
		end
		dash(side * halfX, 0, 1.7, 90)
		for _, way in { -1, 1 } do
			dash(side * (halfX - corner), way * (halfZ - corner), 1.8, side * way * 45)
		end
	end
end

function ShopBuilder.build(map: Instance)
	local shop = Kit.persistentModel("Shop")
	buildStand(shop)
	buildAwning(shop)
	buildKeeper(shop)
	display(shop, "Reinforced", Vector3.new(7, 4, -5), 0.36, 12)
	display(shop, "Gold", Vector3.new(-7, 4, -5), 0.36, -12)
	display(shop, "Crystal", Vector3.new(6.3, 7, 1.7), 0.42, 8)
	display(shop, "Cosmic", Vector3.new(-6.3, 7, 1.7), 0.42, -8)
	buildSpot(shop)
	Kit.billboard(shop, HOME + Vector3.new(0, 20.5, 0), UDim2.fromScale(26, 5), "SLINGSHOTS", rgb(255, 206, 40), 320)

	Kit.part(shop, "Collider", Vector3.new(22.4, 17, 12.4), HOME + Vector3.new(0, 8.5, -0.3), WHITE, SMOOTH, { Transparency = 1, CastShadow = false })
	local anchor = Kit.deco(shop, "Prompt", Vector3.one, CFrame.new(HOME + PROMPT_AT), WHITE, SMOOTH)
	anchor.Transparency = 1
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Browse", "Slingshots"
	prompt.MaxActivationDistance = PROMPT_RANGE
	prompt.RequiresLineOfSight = false
	CollectionService:AddTag(prompt, "ShopPrompt") -- the client opens the shop
	prompt.Parent = anchor
	shop.Parent = map
end

return ShopBuilder
