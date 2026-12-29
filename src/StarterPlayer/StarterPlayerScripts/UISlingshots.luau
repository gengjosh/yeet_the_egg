--!strict
-- UISlingshots: the slingshot shop panel. A big turning preview with the numbers
-- and one button, above a row with all the slingshots. See docs/AGENTS.md.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local SlingshotModels = require(Modules:WaitForChild("SlingshotModels"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UIIcons = require(script.Parent:WaitForChild("UIIcons"))

local INK, WHITE = Kit.INK, Kit.WHITE
local make, calm, plain, round, outline = Kit.make, Kit.calm, Kit.plain, Kit.round, Kit.outline
local rgb = Color3.fromRGB
local LEFT = Enum.TextXAlignment.Left
local YELLOW, GREEN, WORSE = rgb(255, 232, 70), rgb(120, 255, 110), rgb(255, 150, 160)
-- Green = affordable, grey = not yet or waiting, blue = already yours.
local BUY, POOR, OWNED = rgb(80, 220, 40), rgb(128, 122, 158), rgb(40, 150, 255)

-- Design pixels.
local NAME = "Slingshots"
local STAGE_HEIGHT, ROW_HEIGHT = 336, 104
local VIEW = Vector2.new(326, STAGE_HEIGHT - 24)
local SIDE_X, SIDE_WIDTH = 352, 360
local TILE, ICON = Vector2.new(76, 98), Vector2.new(70, 62)

local FOV, PITCH = 20, math.rad(14)
local FRONT = math.rad(55) -- slingshots face +X; this looks at the front, from one side
local TURN_SPEED = 0.5 -- radians a second

type Tile = { Slingshot: any, Button: TextButton, Face: Frame, Caption: TextLabel, Glow: Frame, Pick: Frame, Tick: Frame, Lock: Frame, State: string }

-- "$25K" rather than "$25.00K".
local function price(amount: number): string
	local text = GameConfig.format(amount)
	if string.find(text, ".", 1, true) then -- never "150K" to "15K"
		text = string.gsub(text, "%.?0+(%a)$", "%1")
	end
	return "$" .. text
end

local function viewport(parent: Instance, props: any): (ViewportFrame, Camera)
	local view = make("ViewportFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Active = false, ZIndex = 2,
		Ambient = rgb(170, 170, 180), LightColor = WHITE,
	}, nil)
	for key, value in props do
		view[key] = value
	end
	local camera = make("Camera", { FieldOfView = FOV }, view)
	view.CurrentCamera = camera
	view.Parent = parent
	return view, camera
end

-- Where to look and from how far, so the model fits whatever its shape. Without
-- a yaw it fits from every side.
local function fit(model: Model, aspect: number, yaw: number?): (Vector3, number)
	local box, size = model:GetBoundingBox()
	size = size:Max(Vector3.one)
	local radius = math.sqrt(size.X * size.X + size.Z * size.Z) / 2
	local wide = if yaw then (math.abs(math.cos(yaw)) * size.X + math.abs(math.sin(yaw)) * size.Z) / 2 else radius
	local tall = size.Y / 2 * math.cos(PITCH) + radius * math.sin(PITCH)
	local near = radius * math.cos(PITCH) + size.Y / 2 * math.sin(PITCH)
	return box.Position, math.max(tall, wide / aspect) * 1.04 / math.tan(math.rad(FOV / 2)) + near
end

-- Moving the camera (and the light with it) is much cheaper than turning the parts.
local function look(view: ViewportFrame, camera: Camera, center: Vector3, distance: number, yaw: number)
	local turn = CFrame.Angles(0, yaw, 0)
	camera.CFrame = CFrame.new(center) * turn * CFrame.Angles(-PITCH, 0, 0) * CFrame.new(0, 0, distance)
	view.LightDirection = turn:VectorToWorldSpace(Vector3.new(0.6, -1.2, -1))
end

-- A small round badge on a tile's top right corner.
local function badge(parent: Instance, name: string, color: Color3): Frame
	local dot = make("Frame", { Name = name, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -5, 0, 5), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = color, BorderSizePixel = 0, Active = false, ZIndex = 5 }, parent)
	round(dot, 14)
	outline(dot, 3)
	return dot
end
local function bar(parent: Instance, x: number, y: number, width: number, height: number, turn: number, color: Color3, zIndex: number)
	local item = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, height), Rotation = turn, BackgroundColor3 = color, BorderSizePixel = 0, Active = false, ZIndex = zIndex }, parent)
	round(item, 3)
end

return function(ui: any, _screen: ScreenGui)
	local list: ScrollingFrame = ui.makePanel(NAME, "Slingshots", rgb(150, 90, 255), "Slingshot")
	list.Selectable = false -- gamepads go straight to the buttons
	local panel = list.Parent :: Frame

	-- STAGE: the preview on the left, the numbers and the button on the right.
	local stage = make("Frame", { Name = "Stage", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, STAGE_HEIGHT), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, list)
	round(stage, 14)
	outline(stage, 4)
	local stageColor = make("UIGradient", { Rotation = 25 }, stage)
	Kit.stripes(stage, INK, 0.09, 14)
	Kit.rim(stage, 14, WHITE, 0.5)

	local window = make("Frame", { Name = "Window", Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(VIEW.X, VIEW.Y), BackgroundColor3 = INK, BackgroundTransparency = 0.68, BorderSizePixel = 0, ZIndex = 2 }, stage)
	round(window, 10)
	local view, camera = viewport(window, { Name = "Preview", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) })
	local viewSpring = Kit.spring(view)
	local stand = make("Part", { Name = "Stand", Shape = Enum.PartType.Cylinder, Anchored = true, Material = Enum.Material.SmoothPlastic }, view)

	local nameLabel = plain(stage, 38, { Position = UDim2.fromOffset(SIDE_X, 12), Size = UDim2.fromOffset(SIDE_WIDTH, 44), TextXAlignment = LEFT, ZIndex = 2 }, 5)
	local priceLabel = plain(stage, 28, { Position = UDim2.fromOffset(SIDE_X, 56), Size = UDim2.fromOffset(SIDE_WIDTH, 34), TextXAlignment = LEFT, TextColor3 = GREEN, ZIndex = 2 }, 4)

	-- "x1.00 > x1.30", or just "x1.30" when nothing would change.
	local function compareRow(y: number, icon: string, caption: string, pattern: string): (number, number) -> ()
		local row = make("Frame", { Name = caption, BackgroundTransparency = 1, Position = UDim2.fromOffset(SIDE_X, y), Size = UDim2.fromOffset(SIDE_WIDTH, 48), ZIndex = 2 }, stage)
		UIIcons.make(icon, 46, { Position = UDim2.new(0, 23, 0.5, 0) }, row)
		plain(row, 19, { Text = caption, Position = UDim2.fromOffset(52, 0), Size = UDim2.new(0, 74, 1, 0), TextXAlignment = LEFT }, 3)
		local values = make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(128, 0), Size = UDim2.new(1, -128, 1, 0) }, row)
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, values)
		local before = plain(values, 26, { LayoutOrder = 1, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X }, 4)
		local arrow = make("Frame", { LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.fromOffset(32, 30) }, values)
		-- Drawn twice: a fat black arrow, then a white one on top.
		for pass, grow in { 6, 0 } do
			local color = if pass == 1 then INK else WHITE
			bar(arrow, 14, 15, 26 + grow, 6 + grow, 0, color, pass)
			bar(arrow, 23, 10, 17 + grow, 6 + grow, 45, color, pass)
			bar(arrow, 23, 20, 17 + grow, 6 + grow, -45, color, pass)
		end
		local after = plain(values, 32, { LayoutOrder = 3, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X }, 5)
		return function(now: number, new: number)
			before.Visible, arrow.Visible = now ~= new, now ~= new
			before.Text, after.Text = string.format(pattern, now), string.format(pattern, new)
			after.TextColor3 = if new > now then YELLOW elseif new < now then WORSE else WHITE
		end
	end
	local setPower = compareRow(96, "Distance", "POWER", "x%.2f")
	local setDice = compareRow(146, "Odds", "DICE", "%d")
	local throwLabel = plain(stage, 18, { RichText = true, Position = UDim2.fromOffset(SIDE_X, 200), Size = UDim2.fromOffset(SIDE_WIDTH, 28), TextXAlignment = LEFT, ZIndex = 2 }, 3)

	local main, mainCaption = Kit.button(stage, { Name = "Buy", Position = UDim2.fromOffset(SIDE_X, STAGE_HEIGHT - 92), Size = UDim2.new(1, -SIDE_X - 14, 0, 78), ZIndex = 3 }, "", BUY)
	mainCaption.TextScaled, mainCaption.TextSize = false, 36
	local mainNote = plain(main:FindFirstChild("Face") :: Frame, 20, { Visible = false, Position = UDim2.fromOffset(10, 41), Size = UDim2.new(1, -20, 0, 24), TextColor3 = YELLOW, ZIndex = 3 }, 3)

	-- ROW: one tile per slingshot.
	local row = make("Frame", { Name = "Row", LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, ROW_HEIGHT) }, list)
	-- On a short screen the card and the row shrink together, so every slingshot shows.
	local stageScale, rowScale = make("UIScale", {}, stage), make("UIScale", {}, row)
	local function squeeze()
		local scale = math.min((panel.Size.Y.Offset - 136) / (STAGE_HEIGHT + ROW_HEIGHT), 1)
		stageScale.Scale, rowScale.Scale = scale, scale
		stage.Size = UDim2.new(1 / scale, 0, 0, STAGE_HEIGHT)
		row.Size = UDim2.new(1 / scale, 0, 0, ROW_HEIGHT)
	end
	panel:GetPropertyChangedSignal("Size"):Connect(squeeze)
	squeeze()
	local tiles: { Tile } = {}
	local count = #GameConfig.Slingshots
	for index, slingshot in GameConfig.Slingshots do
		-- The cell keeps its size, so a bouncing tile doesn't shove its neighbours.
		local cell = make("Frame", { Name = slingshot.Id, BackgroundTransparency = 1, Position = UDim2.fromScale((index - 1) / count, 0), Size = UDim2.fromScale(1 / count, 1) }, row)
		local glow = make("Frame", { Name = "Glow", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(TILE.X + 14, TILE.Y + 14), BackgroundColor3 = YELLOW, BackgroundTransparency = 0.2, BorderSizePixel = 0, Active = false }, cell)
		round(glow, 17)
		local item, caption = Kit.button(cell, { Name = "Tile", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(TILE.X, TILE.Y), ZIndex = 2 }, "", slingshot.Color)
		caption.AnchorPoint, caption.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -3)
		caption.Size, caption.TextScaled = UDim2.new(1, 0, 0, 22), false
		local face = item:FindFirstChild("Face") :: Frame
		local pick = make("Frame", { Name = "Pick", Visible = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), Active = false, ZIndex = 4 }, face)
		round(pick, 9)
		outline(pick, 4, WHITE)
		local tick = badge(face, "Tick", rgb(60, 205, 60))
		bar(tick, 9, 16, 12, 5, 45, WHITE, 1)
		bar(tick, 17, 13, 20, 5, -45, WHITE, 1)
		local lock = badge(face, "Lock", rgb(92, 86, 124))
		local shackle = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(14, 11), Size = UDim2.fromOffset(8, 10), Active = false }, lock)
		round(shackle, 4)
		outline(shackle, 3, WHITE)
		bar(lock, 14, 18, 17, 11, 0, YELLOW, 2)
		tiles[index] = { Slingshot = slingshot, Button = item, Face = face, Caption = caption, Glow = glow, Pick = pick, Tick = tick, Lock = lock, State = "" }
	end

	-- STATE
	local latest: any = nil -- the newest stats, also while the panel is closed
	local chosen: any = nil -- the slingshot in the preview
	local shown: Model? = nil
	local equippedTile: Tile? = nil
	local center, distance, yaw = Vector3.zero, 10, FRONT
	local owned: { [string]: boolean }, ownedText = {}, ""
	local mainState = ""
	local busy = false -- a purchase is on its way to the server

	-- "Equipped", "Owned", "Buy" (affordable) or "Locked".
	local function stateOf(slingshot: any): string
		if latest.Slingshot == slingshot.Id then
			return "Equipped"
		elseif owned[slingshot.Id] then
			return "Owned"
		end
		return if latest.Infinite or latest.Cash >= slingshot.Cost then "Buy" else "Locked"
	end

	local function paintTile(tile: Tile)
		tile.Pick.Visible = tile.Slingshot == chosen
		local state = stateOf(tile.Slingshot)
		if state == "Equipped" then
			equippedTile = tile
		end
		if state == tile.State then
			return
		end
		tile.State = state
		local mine = state == "Equipped" or state == "Owned"
		tile.Glow.Visible = state == "Equipped"
		tile.Tick.Visible = mine
		tile.Lock.Visible = state == "Locked"
		tile.Caption.Text = if state == "Equipped" then "IN USE" elseif mine then "OWNED" else price(tile.Slingshot.Cost)
		tile.Caption.TextSize = if mine then 21 else 22
		tile.Caption.TextColor3 = if state == "Equipped" then YELLOW elseif state == "Buy" then GREEN else WHITE
		Kit.tint(tile.Button, if state == "Locked" then tile.Slingshot.Color:Lerp(rgb(92, 86, 124), 0.6) else tile.Slingshot.Color)
	end

	local function paintMain()
		local state = if busy then "Busy" else stateOf(chosen)
		if state == "Locked" then
			mainNote.Text = `{price(math.ceil(chosen.Cost - latest.Cash))} more to go`
		elseif state == "Buy" then
			mainCaption.Text = "BUY " .. price(chosen.Cost)
		end
		if state == mainState then
			return
		end
		mainState = state
		local locked = state == "Locked"
		mainNote.Visible = locked
		mainCaption.Position = UDim2.fromOffset(10, if locked then 5 else 9)
		mainCaption.Size = UDim2.new(1, -20, if locked then 0 else 1, if locked then 38 else -18)
		mainCaption.TextSize = if locked then 31 else 36
		if state ~= "Buy" then
			mainCaption.Text = if locked then "LOCKED" elseif state == "Owned" then "EQUIP" elseif state == "Equipped" then "EQUIPPED" else "..."
		end
		Kit.tint(main, if state == "Buy" then BUY elseif state == "Owned" or state == "Equipped" then OWNED else POOR)
	end

	-- Only touches what changed, so it can run while cash ticks up.
	local function paint()
		if not latest or not chosen then
			return
		end
		if latest.OwnedSlingshots ~= ownedText then
			ownedText = latest.OwnedSlingshots
			owned = {}
			for _, id in string.split(ownedText, ",") do
				owned[id] = true
			end
		end
		for _, tile in tiles do
			paintTile(tile)
		end
		paintMain()
		local current = GameConfig.getSlingshot(latest.Slingshot)
		setPower(current.Power, chosen.Power)
		setDice(current.Dice, chosen.Dice)
		-- The same sum the server does for a clean throw, before its 3% spread.
		local base = GameConfig.getMaxDistance(latest.Strength, latest.Rebirths)
		local now = GameConfig.commas(math.min(base * current.Power, GameConfig.MaxDistance)) .. "m"
		local new = GameConfig.commas(math.min(base * chosen.Power, GameConfig.MaxDistance)) .. "m"
		local color = if chosen.Power > current.Power then YELLOW else WORSE
		throwLabel.Text = "Clean throw: " .. (if now == new then now else `{now} &gt; <font color="#{color:ToHex()}">{new}</font>`)
	end

	local function choose(slingshot: any)
		if slingshot ~= chosen then
			chosen = slingshot
			local _, saturation = slingshot.Color:ToHSV()
			-- Pale colours would swallow the white lettering, so tone them down.
			local color = if saturation < 0.3 then slingshot.Color:Lerp(rgb(84, 112, 190), 0.5) else slingshot.Color
			stageColor.Color = ColorSequence.new(color, color:Lerp(INK, 0.45))
			nameLabel.Text = string.upper(slingshot.Name)
			priceLabel.Text = if slingshot.Cost > 0 then price(slingshot.Cost) else "FREE"

			if shown then
				shown:Destroy()
			end
			local model = SlingshotModels.create(slingshot.Id)
			local box, size = model:GetBoundingBox()
			local across = math.max(math.sqrt(size.X * size.X + size.Z * size.Z), 1)
			stand.Size = Vector3.new(0.5, across * 0.9, across * 0.9)
			stand.CFrame = CFrame.new(box.Position - Vector3.new(0, size.Y / 2 + 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90))
			stand.Color = color:Lerp(INK, 0.4)
			center, distance = fit(model, VIEW.X / VIEW.Y)
			model.Parent = view
			shown = model
			look(view, camera, center, distance, yaw)
			Kit.punch(viewSpring, 0.08)
		end
		paint()
	end

	for _, tile in tiles do
		tile.Button.Activated:Connect(function()
			if latest and tile.Slingshot ~= chosen then
				Audio.play("Tick", 1.2, 0.5)
				choose(tile.Slingshot)
			end
		end)
	end

	local function purchase(id: string)
		busy = true
		paint()
		task.spawn(function()
			local reached, ok, message = pcall(function(): (any, any)
				return (ReplicatedStorage:WaitForChild("Remotes") :: any).Purchase:InvokeServer("Slingshot", id)
			end)
			if not reached then
				ok, message = false, "That didn't work. Try again!"
			end
			ui.toast(tostring(message), ok == true)
			if ok == true then
				Audio.play("Tick", 1.5, 1)
				Kit.punch(viewSpring, 0.15)
				task.wait(0.1) -- lets the new stats arrive, so the button never flicks back to BUY
			end
			busy = false
			paint()
		end)
	end
	main.Activated:Connect(function()
		if busy or not latest or not chosen then
			return
		end
		local state = stateOf(chosen)
		if state == "Locked" then
			ui.toast(`You need {price(math.ceil(chosen.Cost - latest.Cash))} more!`, false)
		elseif state ~= "Equipped" then
			purchase(chosen.Id)
		end
	end)

	-- The tiles' still pictures: built on the first visit, one a frame, and only
	-- drawn once since nothing in them moves.
	local pictured = false
	local function drawPictures()
		for _, tile in tiles do
			local model = SlingshotModels.create(tile.Slingshot.Id)
			local picture, lens = viewport(tile.Face, { Name = "Picture", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 5), Size = UDim2.fromOffset(ICON.X, ICON.Y) })
			local middle, far = fit(model, ICON.X / ICON.Y, FRONT)
			look(picture, lens, middle, far, FRONT)
			model.Parent = picture
			task.wait()
		end
	end

	local function opened()
		if not pictured then
			pictured = true
			task.spawn(drawPictures)
		end
		yaw = FRONT
		local offer = ui.nextSlingshot(latest)
		local canBuy = offer ~= nil and (latest.Infinite or latest.Cash >= offer.Cost)
		choose(if canBuy then offer else (GameConfig.getSlingshot(latest.Slingshot)))
		look(view, camera, center, distance, yaw)
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = main
		end
	end
	local function closed()
		-- A leftover selection would stop a gamepad from charging a throw.
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(panel) then
			GuiService.SelectedObject = nil
		end
	end

	local isOpen = false
	table.insert(Kit.steps, function(dt: number, now: number)
		local open = ui.OpenPanel == NAME and latest ~= nil
		if open ~= isOpen then
			isOpen = open
			if open then
				opened()
			else
				closed()
			end
		end
		if not open or calm() then
			return
		end
		yaw = (yaw + dt * TURN_SPEED) % (math.pi * 2)
		look(view, camera, center, distance, yaw)
		if equippedTile then
			equippedTile.Glow.BackgroundTransparency = 0.25 + 0.2 * math.sin(now * 4)
		end
	end)

	-- The cheapest slingshot the player doesn't own yet that beats the best one
	-- they do own, or nil when they have them all.
	function ui.nextSlingshot(stats: any): any
		local have = string.split(stats.OwnedSlingshots, ",")
		local best = 1
		for index, slingshot in GameConfig.Slingshots do
			if table.find(have, slingshot.Id) then
				best = index
			end
		end
		return GameConfig.Slingshots[best + 1]
	end

	-- stats is what ClientController.readStats returns. Runs very often.
	function ui.refreshSlingshots(stats: any)
		local old = latest
		latest = stats
		if not isOpen or not old then
			return -- opening the panel paints it
		end
		if old.Cash ~= stats.Cash or old.Slingshot ~= stats.Slingshot or old.OwnedSlingshots ~= stats.OwnedSlingshots
			or old.Infinite ~= stats.Infinite or old.Strength ~= stats.Strength or old.Rebirths ~= stats.Rebirths then
			paint()
		end
	end
end
