--!strict
-- PenBuilder: the five pens, and what is written on them.
-- Map folder: YeetMap.Pens. See docs/AGENTS.md for what the game expects here.
-- The fence front stands a few studs inside the pen's box, so the open gate
-- doors, the sign and the flag in front of it stay inside the box too.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Biomes = require(ReplicatedStorage.Modules.BiomeConfig)
local Kit = require(script.Parent.MapKit)
local Hub = GameConfig.Hub

local INK, WHITE = Kit.INK, Kit.WHITE
local rgb = Color3.fromRGB
local part, deco = Kit.part, Kit.deco

local WOOD = { rgb(204, 136, 72), rgb(184, 116, 58), rgb(166, 100, 50) }
local WOOD_DARK = rgb(122, 72, 42)
local YELLOW, GREEN = rgb(255, 226, 60), rgb(60, 190, 70)
local FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)

-- Studs from the middle of the pen
local FLOOR_Y = 1.3 -- top of the pen floor
local FRONT_X, BACK_X = 13.4, -17.05
local SIDE_Z = 12
local GATE_Z = 5.6
-- Where creatures walk and are put down: inside the fence, and clear of the gate.
local ROOM_LOW, ROOM_HIGH = Vector3.new(-16.2, FLOOR_Y + 0.06, -11.2), Vector3.new(11.6, FLOOR_Y + 0.06, 11.2)
local SIGN_SIDE = -1 -- on the right when you walk in; the flag is on the left

-- The giants' field: a fence around the lawn behind the pens
local FIELD_FRONT, FIELD_BACK, FIELD_Z = -133, Hub.GiantLawnEndX + 4, 103 -- the hills start at |z| 115 and behind the lawn
local FIELD_INSIDE = 2.5 -- studs giants keep away from its middle line

local PenBuilder = {}

-- The corners of the floor where creatures may be, in world studs. Y is what
-- their feet stand on.
function PenBuilder.getRoom(index: number): (Vector3, Vector3)
	local middle = Vector3.new(Hub.PenCenterX, 0, GameConfig.getLaneZ(index))
	return middle + ROOM_LOW, middle + ROOM_HIGH
end

-- The same for the giants' field.
function PenBuilder.getField(): (Vector3, Vector3)
	return Vector3.new(FIELD_BACK + FIELD_INSIDE, 1, -FIELD_Z + FIELD_INSIDE), Vector3.new(FIELD_FRONT - FIELD_INSIDE, 1, FIELD_Z - FIELD_INSIDE)
end

-- Set by GameService. Called when a player buys the upgrade on their pen's sign.
PenBuilder.onUpgrade = function(_player: Player) end

-- What changes on a pen after it is built.
type View = {
	Owner: Player?,
	Income: number,
	Strength: number,
	Next: number,
	Cost: number,
	Board: BillboardGui,
	Avatar: ImageLabel,
	OwnerName: TextLabel,
	Earning: TextLabel,
	Free: TextLabel,
	Title: TextLabel,
	Step: TextLabel,
	Price: TextLabel,
	Count: TextLabel,
	Prompt: ProximityPrompt,
}
local views: { [number]: View } = {}

local function text(parent: Instance, name: string, top: number, height: number, width: number, words: string, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, top)
	label.Size = UDim2.fromScale(width, height)
	label.BackgroundTransparency = 1
	label.FontFace = FONT
	label.TextScaled = true
	label.Text = words
	label.TextColor3 = color
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = INK
	stroke.Parent = label
	label.Parent = parent
	return label
end

local function round(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(radius, 0)
	corner.Parent = parent
end

-- FENCE --------------------------------------------------------------------------
-- Points here are on the ground (y = 0).
local function buildPost(pen: Model, at: Vector3, color: Color3, rng: Random)
	local frame = CFrame.new(at) * CFrame.Angles(0, math.rad(rng:NextNumber(-3, 3)), 0)
	local top = 4.5 + rng:NextNumber(-0.2, 0.2)
	deco(pen, "PostFoot", Vector3.new(1.8, 1.2, 1.8), frame * CFrame.new(0, 1.6, 0), WOOD_DARK)
	deco(pen, "Post", Vector3.new(1.35, top - 2.1, 1.35), frame * CFrame.new(0, (top + 2.1) / 2, 0), WOOD[rng:NextInteger(1, #WOOD)])
	deco(pen, "PostCap", Vector3.new(1.9, 0.5, 1.9), frame * CFrame.new(0, top + 0.25, 0), color)
	deco(pen, "PostTip", Vector3.new(1.1, 0.4, 1.1), frame * CFrame.new(0, top + 0.7, 0), color:Lerp(WHITE, 0.35))
end

local function buildRails(pen: Model, from: Vector3, to: Vector3, rng: Random)
	for _, y in { 2.5, 3.8 } do
		local a = from + Vector3.new(0, y + rng:NextNumber(-0.14, 0.14), 0)
		local b = to + Vector3.new(0, y + rng:NextNumber(-0.14, 0.14), 0)
		local size = Vector3.new(0.6, rng:NextNumber(0.78, 0.95), (b - a).Magnitude)
		deco(pen, "Rail", size, CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-4, 4))), WOOD[rng:NextInteger(1, #WOOD)])
	end
end

-- One straight side: the earth kerb under it, and one simple box to bump into.
local function buildSide(pen: Model, from: Vector3, to: Vector3)
	local frame, length = CFrame.lookAt((from + to) / 2, to), (to - from).Magnitude
	deco(pen, "Kerb", Vector3.new(1.2, 0.85, length), frame * CFrame.new(0, 1.42, 0), Biomes.getStyle(1).WallB)
	part(pen, "FenceCollider", Vector3.new(1.2, 3.6, length), Vector3.zero, WHITE, nil, {
		CFrame = frame * CFrame.new(0, 2.8, 0), Transparency = 1, CastShadow = false, CanTouch = false,
	})
end

local function buildFence(pen: Model, middle: Vector3, color: Color3, rng: Random)
	-- Once around, from one gate post to the other.
	local points: { Vector3 } = { middle + Vector3.new(FRONT_X, 0, -GATE_Z) }
	local function add(x: number, z: number)
		table.insert(points, middle + Vector3.new(x, 0, z))
	end
	local bays = 5
	for index = 0, bays do
		add(FRONT_X + (BACK_X - FRONT_X) * index / bays, -SIDE_Z)
	end
	for index = 1, 3 do
		add(BACK_X, (index - 2) * SIDE_Z / 2)
	end
	for index = 0, bays do
		add(BACK_X + (FRONT_X - BACK_X) * index / bays, SIDE_Z)
	end
	add(FRONT_X, GATE_Z)
	for index = 2, #points do
		buildRails(pen, points[index - 1], points[index], rng)
		if index < #points then
			buildPost(pen, points[index], color, rng)
		end
	end

	local corners = {
		Vector3.new(FRONT_X, 0, -GATE_Z), Vector3.new(FRONT_X, 0, -SIDE_Z), Vector3.new(BACK_X, 0, -SIDE_Z),
		Vector3.new(BACK_X, 0, SIDE_Z), Vector3.new(FRONT_X, 0, SIDE_Z), Vector3.new(FRONT_X, 0, GATE_Z),
	}
	for index = 2, #corners do
		buildSide(pen, middle + corners[index - 1], middle + corners[index])
	end
end

-- No beam over the gate: a player carrying a giant walks through.
local function buildGate(pen: Model, middle: Vector3, color: Color3)
	for _, side in { -1, 1 } do
		local at = middle + Vector3.new(FRONT_X, 0, GATE_Z * side)
		part(pen, "GateFoot", Vector3.new(2.1, 1.6, 2.1), at + Vector3.new(0, 1.8, 0), WOOD_DARK)
		part(pen, "GatePost", Vector3.new(1.7, 3.8, 1.7), at + Vector3.new(0, 4.5, 0), WOOD[2])
		deco(pen, "GateBand", Vector3.new(1.95, 0.6, 1.95), CFrame.new(at + Vector3.new(0, 5.5, 0)), color)
		deco(pen, "GateCap", Vector3.new(2.4, 0.6, 2.4), CFrame.new(at + Vector3.new(0, 6.7, 0)), WOOD_DARK)
		deco(pen, "GateTip", Vector3.new(1.5, 0.6, 1.5), CFrame.new(at + Vector3.new(0, 7.3, 0)), color)

		-- The door, swung out. In its frame -Z runs from the hinge to the free end.
		local open = math.rad(15) -- leaves room for the sign
		local hinge = CFrame.lookAlong(at + Vector3.new(0.8, 0, 0.5 * side), Vector3.new(math.cos(open), 0, math.sin(open) * side))
		for index, height in { 3.3, 2.9, 3.1, 2.7 } do
			deco(pen, "DoorPlank", Vector3.new(0.35, height, 0.9), hinge * CFrame.new(0, 1.5 + height / 2, -0.45 - (index - 1) * 0.98), WOOD[index % #WOOD + 1])
		end
		for _, y in { 2.1, 3.7 } do
			deco(pen, "DoorRail", Vector3.new(0.65, 0.5, 3.8), hinge * CFrame.new(0, y, -1.92), WOOD_DARK)
		end
		deco(pen, "DoorBrace", Vector3.new(0.55, 0.45, 3.4), hinge * CFrame.new(0, 2.9, -1.92) * CFrame.Angles(math.rad(23), 0, 0), WOOD_DARK)
	end
end

local function buildFlag(pen: Model, middle: Vector3, color: Color3)
	local at = middle + Vector3.new(16.4, 0, 11.9 * -SIGN_SIDE)
	deco(pen, "FlagFoot", Vector3.new(1.6, 0.9, 1.6), CFrame.new(at + Vector3.new(0, 1.7, 0)), WOOD_DARK)
	deco(pen, "FlagPole", Vector3.new(0.95, 4.6, 0.95), CFrame.new(at + Vector3.new(0, 4.2, 0)), WOOD[2])
	deco(pen, "FlagPole", Vector3.new(0.7, 4.6, 0.7), CFrame.new(at + Vector3.new(0, 8.6, 0)), WOOD[1])
	deco(pen, "FlagTip", Vector3.new(1.1, 0.7, 1.1), CFrame.new(at + Vector3.new(0, 11.2, 0)), YELLOW)
	-- Three steps, one behind the other, look like cloth in the wind.
	for index, height in { 2.6, 2.1, 1.5 } do
		local bend = if index == 2 then -0.15 else 0.15
		deco(pen, "Flag", Vector3.new(0.4, height, 1.1), CFrame.new(at + Vector3.new(bend, 9.3, (0.85 + (index - 1) * 1.05) * SIGN_SIDE)), if index == 2 then color:Lerp(INK, 0.18) else color)
	end
end

-- FLOOR ------------------------------------------------------------------
local function buildFloor(pen: Model, middle: Vector3)
	-- A brighter green than the hub around it.
	local style, lime = Biomes.getStyle(1), rgb(176, 240, 70)
	part(pen, "Floor", Vector3.new(Hub.PenDepth, 0.4, Hub.PenWidth), middle + Vector3.new(0, FLOOR_Y - 0.2, 0), style.GroundB:Lerp(lime, 0.35))
	-- Every other square is a thin tile on top; the floor shows in between.
	local columns, rows = 8, 6
	local size = Vector3.new(Hub.PenDepth / columns, 0.08, Hub.PenWidth / rows)
	for column = 1, columns do
		for row = 1, rows do
			if (column + row) % 2 == 0 then
				deco(pen, "Tile", size, CFrame.new(middle + Vector3.new((column - 0.5) * size.X - Hub.PenDepth / 2, FLOOR_Y + 0.04, (row - 0.5) * size.Z - Hub.PenWidth / 2)), style.GroundA:Lerp(lime, 0.45))
			end
		end
	end
end

-- GIANTS' FIELD -------------------------------------------------------------------
-- A big, simple fence around the lawn behind the pens. Players walk under its
-- rails, so it keeps nobody out and nothing gets stuck.
local function buildField(parent: Instance)
	local field = Kit.persistentModel("GiantFence")
	local rng = Random.new(900)
	local corners = {
		Vector3.new(FIELD_FRONT, 1, -FIELD_Z), Vector3.new(FIELD_BACK, 1, -FIELD_Z), Vector3.new(FIELD_BACK, 1, FIELD_Z), Vector3.new(FIELD_FRONT, 1, FIELD_Z),
	}
	for index, from in corners do
		local to = corners[index % #corners + 1]
		local bays = math.round((to - from).Magnitude / 36)
		for bay = 0, bays - 1 do
			local a, b = from:Lerp(to, bay / bays), from:Lerp(to, (bay + 1) / bays)
			local frame = CFrame.new(a) * CFrame.Angles(0, math.rad(rng:NextNumber(-5, 5)), math.rad(rng:NextNumber(-1.5, 1.5)))
			deco(field, "FieldFoot", Vector3.new(4.8, 3.4, 4.8), frame * CFrame.new(0, 1.4, 0), WOOD_DARK)
			deco(field, "FieldPost", Vector3.new(3.6, 13, 3.6), frame * CFrame.new(0, 9, 0), WOOD[rng:NextInteger(1, #WOOD)], nil, nil, true)
			deco(field, "FieldCap", Vector3.new(4.8, 1.4, 4.8), frame * CFrame.new(0, 16.2, 0), YELLOW)
			for _, y in { 8.6, 12.8 } do
				local left, right = a + Vector3.new(0, y + rng:NextNumber(-0.4, 0.4), 0), b + Vector3.new(0, y + rng:NextNumber(-0.4, 0.4), 0)
				deco(field, "FieldRail", Vector3.new(1.5, 2.1, (right - left).Magnitude), CFrame.lookAt((left + right) / 2, right), WOOD[rng:NextInteger(1, #WOOD)])
			end
		end
	end
	local low, high = PenBuilder.getField()
	field:SetAttribute("RoomLow", low)
	field:SetAttribute("RoomHigh", high)
	field.Parent = parent
end

-- SIGN AND BILLBOARD ---------------------------------------------------------------
local function buildView(pen: Model, middle: Vector3, color: Color3, index: number): View
	-- The sign leans back a little, toward the eyes of whoever stands in front.
	local at = middle + Vector3.new(17.25, 4.3, 10.2 * SIGN_SIDE)
	local frame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(8))
	for _, z in { -1.9, 1.9 } do
		deco(pen, "SignLeg", Vector3.new(0.9, 3.6, 0.9), CFrame.new(at + Vector3.new(-0.6, -1.5, z)), WOOD_DARK)
	end
	local sign = part(pen, "Sign", Vector3.new(0.45, 4.6, 5.5), at, WOOD[1], nil, { CFrame = frame })
	deco(pen, "SignTop", Vector3.new(0.9, 0.55, 5.5), frame * CFrame.new(0, 2.4, 0), color)
	local face = deco(pen, "SignFace", Vector3.new(0.3, 4.2, 5.1), frame * CFrame.new(0.2, 0, 0), WOOD_DARK)
	local surface = Instance.new("SurfaceGui")
	surface.Name = "UpgradeGui"
	surface.Face = Enum.NormalId.Right
	surface.LightInfluence = 0
	surface.MaxDistance = 160
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 50
	surface.Parent = face
	local price = text(surface, "Price", 0.66, 0.3, 0.8, "", WHITE)
	price.BackgroundTransparency = 0
	price.BackgroundColor3 = GREEN
	round(price, 0.25)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop, padding.PaddingBottom = UDim.new(0.08, 0), UDim.new(0.08, 0)
	padding.Parent = price

	-- HOW MANY LIVE HERE: a plate of its own on top of the sign, "7/10".
	local plate = deco(pen, "CountBoard", Vector3.new(0.5, 2.7, 5.1), frame * CFrame.new(0, 4.05, 0), color:Lerp(INK, 0.15))
	deco(pen, "CountTop", Vector3.new(0.8, 0.45, 5.5), frame * CFrame.new(0, 5.6, 0), WOOD_DARK)
	local countGui = Instance.new("SurfaceGui")
	countGui.Name = "CountGui"
	countGui.Face = Enum.NormalId.Right
	countGui.LightInfluence = 0
	countGui.MaxDistance = 200
	countGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	countGui.PixelsPerStud = 50
	countGui.Parent = plate

	-- Above both, so it doesn't cover the words.
	local spot = Instance.new("Attachment")
	spot.Name = "PromptSpot"
	spot.Position = Vector3.new(0.5, 7.2, 0)
	spot.Parent = sign
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Upgrade"
	prompt.ObjectText = "Strength"
	prompt.HoldDuration = 0.15
	prompt.MaxActivationDistance = 11 -- measured from up there
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("OwnerUserId", 0)
	prompt:SetAttribute("Kind", "Upgrade")
	CollectionService:AddTag(prompt, "OwnerPrompt")
	prompt.Parent = spot
	prompt.Triggered:Connect(function(player: Player)
		if player:GetAttribute("Pen") == index then
			PenBuilder.onUpgrade(player)
		end
	end)

	-- Over the front of the pen, low enough to clearly belong to it.
	local anchor = part(pen, "OwnerBoard", Vector3.one, middle + Vector3.new(6, 20.5, 0), WHITE, nil, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
	})
	local board = Instance.new("BillboardGui")
	board.Name = "OwnerGui"
	board.Size = UDim2.fromScale(25.6, 13.4) -- studs; pens are 28 apart
	board.LightInfluence = 0
	board.MaxDistance = 230
	board.DistanceLowerLimit = 75 -- stops growing on screen when you are close
	board.Enabled = false
	board.Parent = anchor
	local avatar = Instance.new("ImageLabel")
	avatar.Name = "Avatar"
	avatar.AnchorPoint = Vector2.new(0.5, 0)
	avatar.Position = UDim2.fromScale(0.5, 0.27)
	avatar.Size = UDim2.fromScale(0.45, 0.45)
	avatar.SizeConstraint = Enum.SizeConstraint.RelativeYY
	avatar.BackgroundColor3 = color:Lerp(INK, 0.25)
	avatar.BorderSizePixel = 0
	round(avatar, 0.5)
	local ring = Instance.new("UIStroke")
	ring.Thickness = 3
	ring.Color = color
	ring.Parent = avatar
	avatar.Parent = board

	return {
		Owner = nil, Income = 0, Strength = -1, Next = -1, Cost = -1,
		Board = board,
		Avatar = avatar,
		OwnerName = text(board, "OwnerName", 0, 0.24, 1, "", WHITE),
		Earning = text(board, "Earning", 0.75, 0.25, 1, "$0/s", YELLOW),
		Free = text(surface, "Free", 0.2, 0.6, 0.94, "FREE PEN", WHITE),
		Title = text(surface, "Title", 0.04, 0.2, 0.96, "STRENGTH", WHITE),
		Step = text(surface, "Step", 0.26, 0.37, 0.96, "", YELLOW),
		Price = price,
		Count = text(countGui, "Count", 0.05, 0.9, 0.96, "", WHITE),
		Prompt = prompt,
	}
end

-- WHAT GAMESERVICE CALLS ------------------------------------------------------------
-- Asking Roblox takes a moment, and by then the pen may belong to someone else.
local function loadAvatar(view: View, player: Player)
	for attempt = 1, 3 do
		local ok, image = pcall(function()
			return (Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150))
		end)
		if view.Owner ~= player then
			return
		elseif ok then
			view.Avatar.Image = image
			return
		end
		task.wait(attempt * 2)
		if view.Owner ~= player then
			return
		end
	end
end

-- player is nil when the pen is free.
function PenBuilder.setOwner(index: number, player: Player?)
	local view = views[index]
	view.Owner = player
	view.Prompt:SetAttribute("OwnerUserId", if player then player.UserId else 0)
	view.Board.Enabled = player ~= nil
	view.OwnerName.Text = if player then player.DisplayName else ""
	view.Avatar.Image = ""
	view.Free.Visible = player == nil
	view.Count.Text = "" -- setCount brings the new owner's
	view.Title.Visible = player ~= nil
	-- The last owner's numbers go; setUpgrade brings the new ones.
	view.Step.Visible, view.Price.Visible = false, false
	view.Strength, view.Next, view.Cost = -1, -1, -1
	if player then
		task.spawn(loadAvatar, view, player)
	end
end

-- Everything the pen earns, in $ per second.
function PenBuilder.setIncome(index: number, income: number)
	local view = views[index]
	if view.Income == income then
		return
	end
	view.Income = income
	view.Earning.Text = `${GameConfig.format(income)}/s`
end

-- The strength upgrade on the sign: "10 > 15", "$25".
function PenBuilder.setUpgrade(index: number, strength: number, nextStrength: number, cost: number)
	local view = views[index]
	if not view.Owner or (view.Strength == strength and view.Next == nextStrength and view.Cost == cost) then
		return
	end
	view.Strength, view.Next, view.Cost = strength, nextStrength, cost
	view.Title.Text = `+{nextStrength - strength} STRENGTH`
	view.Prompt.ObjectText = `+{nextStrength - strength} Strength`
	view.Step.Text = `{GameConfig.commas(strength)} > {GameConfig.commas(nextStrength)}`
	view.Price.Text = `${GameConfig.format(cost)}`
	view.Step.Visible, view.Price.Visible = true, true
end

-- "7/10" on the plate above the sign. Yellow when the pen is full.
function PenBuilder.setCount(index: number, count: number)
	local label = views[index].Count
	label.Text = `{count}/{Hub.SlotsPerPen}`
	label.TextColor3 = if count >= Hub.SlotsPerPen then YELLOW else WHITE
end

function PenBuilder.build(map: Instance)
	local pens = Instance.new("Folder")
	pens.Name = "Pens"
	for index = 1, GameConfig.MaxPlayers do
		local pen = Kit.persistentModel("Pen" .. index)
		local middle, color = Vector3.new(Hub.PenCenterX, 0, GameConfig.getLaneZ(index)), Kit.PEN_COLORS[index]
		buildFloor(pen, middle)
		buildFence(pen, middle, color, Random.new(400 + index))
		buildGate(pen, middle, color)
		buildFlag(pen, middle, color)
		-- PenLife and HoldController read these on the client.
		local low, high = PenBuilder.getRoom(index)
		pen:SetAttribute("RoomLow", low)
		pen:SetAttribute("RoomHigh", high)
		views[index] = buildView(pen, middle, color, index)
		PenBuilder.setOwner(index, nil)
		pen.Parent = pens
	end
	buildField(pens)
	pens.Parent = map
end

return PenBuilder
