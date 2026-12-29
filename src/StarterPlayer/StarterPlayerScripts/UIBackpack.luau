--!strict
-- UIBackpack: the Backpack panel. See docs/AGENTS.md.
-- Cards are reused, never destroyed (UIKit keeps every button it makes), and
-- only the cards in view have a live 3D picture.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))
local HoldController = require(script.Parent:WaitForChild("HoldController"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local make, text, plain, button = Kit.make, Kit.text, Kit.plain, Kit.button
local rgb = Color3.fromRGB
local LEFT = Enum.TextXAlignment.Left
local CARD, GAP, TOP = 122, 14, 12 -- card height; gap and top padding are the panel's own
local TILE = 98
local FOV = 25
local TAKE, AWAY = rgb(80, 220, 40), rgb(40, 150, 255)

type Row = {
	Frame: Frame, Tile: Frame, Colors: UIGradient, TileColors: UIGradient, Name: TextLabel, Rarity: UIGradient, Kind: TextLabel, Income: TextLabel,
	Hold: TextButton, HoldCaption: TextLabel, showSell: () -> (), Icon: ViewportFrame?, Pet: any, Order: number, Held: boolean?,
}

-- A picture of the creature, seen from the front and a little to the side.
local function makeIcon(pet: any, parent: Instance): ViewportFrame
	local view = make("ViewportFrame", { Name = "Creature", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Ambient = rgb(170, 170, 180), LightColor = Kit.WHITE, LightDirection = Vector3.new(0.4, -1, 0.9), ZIndex = 2 }, nil)
	local model = PetFactory.createPet(pet, "Small")
	model:RemoveTag("Pet")
	for _, item in model:GetDescendants() do
		if item:IsA("ParticleEmitter") or item:IsA("Light") then
			item:Destroy()
		end
	end
	PetFactory.placeOnGround(model, CFrame.identity)
	model.Parent = view
	local width, depth, height, front = PetFactory.getFootprint(pet)
	local shrink = (model:GetAttribute("Height") or height) / height
	local middle = Vector3.new(0, height / 2, depth / 2 - front) * shrink
	-- Wide wings may touch the edge; the body matters more.
	local size = math.max(height, width * 0.8) * shrink
	local distance = size * 0.56 / math.tan(math.rad(FOV / 2)) + depth * shrink * 0.3
	local camera = make("Camera", { FieldOfView = FOV, CFrame = CFrame.lookAt(middle + Vector3.new(-0.5, 0.25, -1).Unit * distance, middle) }, view)
	view.CurrentCamera = camera
	view.Parent = parent
	return view
end

return function(ui: any, screen: ScreenGui)
	local list: ScrollingFrame = ui.makePanel("Backpack", "Backpack", rgb(255, 120, 60))
	local panel = list.Parent :: Frame
	local header = panel:FindFirstChild("Header") :: Frame
	local count = plain(header, 38, { Text = `0/{GameConfig.MaxBackpack}`, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -92, 0, 0), Size = UDim2.new(0, 170, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 }, 5)
	local empty = plain(list, 28, { Text = "Nothing in here yet!\nYeet an egg! Creatures you don't put in your pen wait here.", TextWrapped = true, Size = UDim2.new(1, 0, 0, 220), LayoutOrder = 0 }, 4)

	local latest: any = HoldController.pets
	local drawn = "" -- what the cards show now
	local rows: { [string]: Row } = {} -- by the creature's Uid
	local spare: { Row } = {}

	local function clearIcon(row: Row)
		if row.Icon then
			row.Icon:Destroy()
			row.Icon = nil
		end
	end

	-- Gives cards in view their picture, one per frame, and takes it from the rest.
	local iconToken = 0
	local function refreshIcons()
		iconToken += 1
		if not panel.Visible then
			return
		end
		local token = iconToken
		-- CanvasPosition is in screen pixels, so the layout scale applies.
		local layout = screen:FindFirstChildOfClass("UIScale")
		local from = list.CanvasPosition.Y / (if layout then layout.Scale else 1)
		local to = from + panel.Size.Y.Offset
		local missing: { Row } = {}
		for _, row in rows do
			local top = TOP + (row.Order - 1) * (CARD + GAP)
			if top + CARD < from or top > to then
				clearIcon(row)
			elseif not row.Icon then
				table.insert(missing, row)
			end
		end
		if #missing == 0 then
			return
		end
		table.sort(missing, function(a, b)
			return a.Order < b.Order
		end)
		task.spawn(function()
			for _, row in missing do
				if token ~= iconToken then
					return
				end
				row.Icon = makeIcon(row.Pet, row.Tile)
				task.wait()
			end
		end)
	end

	local function newRow(): Row
		local frame = make("Frame", { Name = "Creature", Size = UDim2.new(1, 0, 0, CARD), BackgroundColor3 = Kit.WHITE, BorderSizePixel = 0 }, list)
		Kit.round(frame, 14)
		Kit.outline(frame, 4)
		Kit.rim(frame, 14, Kit.WHITE, 0.5)
		local tile = make("Frame", { Name = "Tile", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(TILE, TILE), BackgroundColor3 = Kit.WHITE, BorderSizePixel = 0, ZIndex = 2 }, frame)
		Kit.round(tile, 12)
		Kit.outline(tile, 4)
		local width = UDim.new(1, -124 - 332)
		local name = text(frame, { Position = UDim2.fromOffset(124, 12), Size = UDim2.new(width, UDim.new(0, 32)), TextXAlignment = LEFT, ZIndex = 2 }, 4)
		local kind = plain(frame, 19, { Position = UDim2.fromOffset(124, 46), Size = UDim2.new(width, UDim.new(0, 24)), TextXAlignment = LEFT, TextColor3 = Kit.SOFT, ZIndex = 2 }, 3)
		local income = plain(frame, 28, { Position = UDim2.fromOffset(124, 74), Size = UDim2.new(width, UDim.new(0, 32)), TextXAlignment = LEFT, TextColor3 = rgb(110, 255, 120), ZIndex = 2 }, 4)
		local sell, sellCaption = button(frame, { Name = "Sell", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(150, 78), ZIndex = 3 }, "Sell", TAKE)
		local hold, holdCaption = button(frame, { Name = "Hold", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -176, 0.5, 0), Size = UDim2.fromOffset(144, 78), ZIndex = 3 }, "Hold", TAKE)
		local row: Row
		row = {
			Frame = frame, Tile = tile, Name = name, Kind = kind, Income = income, Hold = hold, HoldCaption = holdCaption,
			Colors = make("UIGradient", { Rotation = 12 }, frame), TileColors = make("UIGradient", { Rotation = 90 }, tile), Rarity = make("UIGradient", {}, name),
			showSell = HoldController.sellButton(sell, sellCaption, function()
				return row.Pet
			end),
			Icon = nil, Pet = nil, Order = 0, Held = nil,
		}
		hold.Activated:Connect(function()
			local pet = row.Pet
			if not pet then
				return
			elseif row.Held then
				HoldController.ask("Stow")
			elseif HoldController.ask("Take", pet.Uid) and ui.OpenPanel == "Backpack" then
				ui.togglePanel(nil) -- so they see it in their hands
			end
		end)
		return row
	end

	local function fill(row: Row, pet: any)
		row.Pet = pet
		local color = GameConfig.Tiers[pet.Tier].Color
		row.Colors.Color = ColorSequence.new(color:Lerp(Kit.INK, 0.5), color:Lerp(Kit.INK, 0.72))
		row.TileColors.Color = ColorSequence.new(color:Lerp(Kit.WHITE, 0.35), color:Lerp(Kit.INK, 0.35))
		row.Name.Text = pet.Name
		Kit.paintRarity(row.Rarity, pet.Tier)
		row.Kind.Text = (if pet.Size ~= "Normal" then pet.Size .. " " else "") .. (if pet.Mutation ~= "Normal" then pet.Mutation .. " " else "") .. pet.Tier
		row.Income.Text = `+${GameConfig.format(GameConfig.getPetIncome(pet))}/s`
		row.showSell()
	end

	local function draw()
		local pets = latest
		local held = pets.Held
		local ids = { tostring(held) }
		for _, pet in pets.Backpack do
			table.insert(ids, pet.Uid)
		end
		local key = table.concat(ids, " ")
		if key == drawn then
			return
		end
		drawn = key
		local total = #pets.Backpack
		count.Text = `{total}/{GameConfig.MaxBackpack}`
		count.TextColor3 = if total >= GameConfig.MaxBackpack then rgb(255, 90, 90) else Kit.WHITE
		empty.Visible = total == 0

		-- The one in hand first, then the best earners.
		local sorted: { any } = table.clone(pets.Backpack)
		table.sort(sorted, function(a, b)
			if (a.Uid == held) ~= (b.Uid == held) then
				return a.Uid == held
			end
			local first, second = GameConfig.getPetIncome(a), GameConfig.getPetIncome(b)
			if first ~= second then
				return first > second
			end
			return a.Uid < b.Uid
		end)
		local kept: { [string]: boolean } = {}
		for _, pet in sorted do
			kept[pet.Uid] = true
		end
		for uid, row in rows do
			if not kept[uid] then
				rows[uid] = nil
				clearIcon(row)
				row.Pet = nil
				row.Frame.Visible = false
				table.insert(spare, row)
			end
		end
		for order, pet in sorted do
			local row = rows[pet.Uid]
			if not row then
				row = table.remove(spare) or newRow()
				rows[pet.Uid] = row
				fill(row, pet)
				row.Frame.Visible = true
			end
			row.Order = order
			row.Frame.LayoutOrder = order
			local isHeld = pet.Uid == held
			if row.Held ~= isHeld then
				row.Held = isHeld
				row.HoldCaption.Text = if isHeld then "Put away" else "Hold"
				Kit.tint(row.Hold, if isHeld then AWAY else TAKE)
			end
		end
	end

	-- pets is HoldController.pets. A closed panel waits until it is opened.
	function ui.refreshBackpack(pets: any)
		latest = pets
		if panel.Visible then
			draw()
			refreshIcons()
		end
	end
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible then
			draw()
			refreshIcons()
		end
	end)
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(refreshIcons)
end
