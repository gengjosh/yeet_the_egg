--!strict
-- HoldController: holding a creature, the placement preview and the backpack's
-- data. It only asks; CreatureService on the server decides. See docs/AGENTS.md.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local GuideArrow = require(script.Parent:WaitForChild("GuideArrow"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local Hub = GameConfig.Hub
local rgb = Color3.fromRGB
local FREE, SWAP = rgb(80, 255, 120), rgb(255, 150, 30) -- preview colours
local SELL, SURE, STOW, PICK = rgb(255, 140, 30), rgb(255, 50, 60), rgb(40, 150, 255), rgb(170, 90, 255) -- button colours
local FACE_RUNWAY = CFrame.Angles(0, math.rad(-90), 0)
local PREVIEW_RANGE = 45 -- studs from the middle of the pen
local GRACE = 0.6 -- the click that ended the reveal must not place the creature too
local SURE_TIME = 2.5 -- seconds to press Sell again
local TAP_TIME, TAP_MOVE = 0.35, 14 -- a longer or wider touch turns the camera
local FADE, FADE_GROW = 0.84, Vector3.one * 0.4
local GHOST = 0.93 -- a tall one seen from too close: any more solid and it tints the whole screen
local SHOW_FROM = 80 -- studs. The furthest the camera backs off to show a tall one
local TALL = 9 -- studs. Anything taller hides the pen, so all of it fades

local HoldController = {}

local player = Players.LocalPlayer
-- What the server last told us: { Backpack = { pet }, Held = uid | false, Slots = { pet | false } }
HoldController.pets = { Backpack = {}, Held = false, Slots = {} } :: any

local ui: any = nil
local bar: any = nil -- the bar's instances, made in start
local heldPet: any = nil
local heldSince = 0
local penFull = false
local swapping = false -- "Swap" was pressed: full slots may be picked
local asking = false -- one request at a time, so spamming can't pile them up

function HoldController.isBackpackFull(): boolean
	return #HoldController.pets.Backpack >= GameConfig.MaxBackpack
end

-- Asks the server and shows its answer. Yields.
function HoldController.ask(action: string, value: any?): boolean
	if asking then
		return false
	end
	asking = true
	local sent, good, message = pcall(function(): (any, any)
		return Remotes.Creature:InvokeServer(action, value)
	end)
	asking = false
	if not sent then
		good, message = false, "Something went wrong. Try again!"
	end
	if ui and type(message) == "string" and message ~= "" then
		ui.toast(message, good == true)
	end
	return good == true
end

-- Makes a button sell the creature getPet returns, on the second press. The
-- returned function draws the button again; call it when the creature changes.
function HoldController.sellButton(item: TextButton, caption: TextLabel, getPet: () -> any): () -> ()
	local sure: string? = nil -- Uid that was pressed once
	local sureAt = 0
	local wasSure: boolean? = nil
	local function show()
		local pet = getPet()
		if not pet then
			return
		end
		local isSure = sure == pet.Uid
		caption.Text = if isSure then "Sure?" else "Sell $" .. GameConfig.format(GameConfig.getSellValue(pet))
		if isSure ~= wasSure then
			wasSure = isSure
			Kit.tint(item, if isSure then SURE else SELL)
		end
	end
	item.Activated:Connect(function()
		local pet = getPet()
		if not pet then
			return
		end
		local now = os.clock()
		if sure == pet.Uid then
			if now - sureAt < 0.3 then
				return -- a double click is not a confirmation
			end
			sure = nil
			show()
			HoldController.ask("Sell", pet.Uid)
			return
		end
		sure, sureAt = pet.Uid, now
		show()
		task.delay(SURE_TIME, function()
			if sureAt == now then
				sure = nil
				show()
			end
		end)
	end)
	return show
end

-- Where a ray enters a box, as a share of `way`; nil when it misses.
local function hitBox(from: Vector3, way: Vector3, low: Vector3, high: Vector3): number?
	local a, b = (low - from) / way, (high - from) / way
	local near, far = a:Min(b), a:Max(b)
	local enter = math.max(near.X, near.Y, near.Z)
	local leave = math.min(far.X, far.Y, far.Z)
	return if leave >= math.max(enter, 0) then enter else nil
end

-- SLOTS --------------------------------------------------------------------------
local slotParts: { BasePart } = {}
local slotsOf = 0
local tall: { number } = {} -- how high above each slot a click still counts

-- The slots of our own pen, or nil while the map is still arriving.
local function getSlots(): { BasePart }?
	local pen = player:GetAttribute("Pen") or 0
	if slotsOf == pen and slotParts[1] and slotParts[1]:IsDescendantOf(workspace) then
		return slotParts
	end
	local map = workspace:FindFirstChild("YeetMap")
	local pens = map and map:FindFirstChild("Pens")
	local model = pens and pens:FindFirstChild("Pen" .. pen)
	if not model then
		return nil
	end
	local found: { BasePart } = {}
	for index = 1, Hub.SlotsPerPen do
		local part = model:FindFirstChild("Slot" .. index)
		if not part or not part:IsA("BasePart") then
			return nil
		end
		found[index] = part
	end
	slotParts, slotsOf = found, pen
	return found
end

local function topOf(slot: BasePart): Vector3
	return slot.Position + Vector3.new(0, slot.Size.Y / 2, 0)
end

-- The slot a ray from the camera points at. Each counts a little past its edge,
-- so there are no dead spots between them.
local function pick(ray: Ray): number?
	local slots = getSlots()
	local best: number?, bestAt = nil, math.huge
	for index, slot in slots or {} do
		local top = topOf(slot)
		local reach = Vector3.new(slot.Size.X / 2 + 0.6, 0, slot.Size.Z / 2 + 0.6)
		local at = hitBox(ray.Origin, ray.Direction, top - reach - Vector3.new(0, 0.5, 0), top + reach + Vector3.new(0, tall[index] or 1, 0))
		if at and at < bestAt then
			best, bestAt = index, at
		end
	end
	return best
end

-- Touch and gamepad have no pointer: the nearest slot ahead, a free one if there is one.
local function nearest(root: BasePart): number?
	local slots = getSlots()
	local ahead = root.Position + root.CFrame.LookVector * 6
	local best: number?, bestAt = nil, math.huge
	for index, slot in slots or {} do
		local at = ((slot.Position - ahead) * Vector3.new(1, 0, 1)).Magnitude
		if HoldController.pets.Slots[index] and not penFull then
			at += 6
		end
		if at < bestAt then
			best, bestAt = index, at
		end
	end
	return best
end

local function pointed(root: BasePart): number?
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local mouse = UserInputService:GetMouseLocation()
		return pick((workspace.CurrentCamera :: Camera):ViewportPointToRay(mouse.X, mouse.Y))
	end
	return nearest(root)
end

-- GHOST: a see-through copy on the slot, standing on top of whoever is there now.
type Ghost = { Model: Model, Plate: Part, Parts: { { Part: BasePart, Color: Color3 } }, Slot: number, Swap: boolean?, Feet: Vector3 }
local ghost: Ghost? = nil
local folder = Instance.new("Folder")
folder.Name = "HoldPreview"
folder.Parent = workspace

local function makeGhost(pet: any): Ghost
	-- A giant ends up behind the pen, so a small version marks its slot.
	local model = PetFactory.createPet(pet, if GameConfig.isGiant(pet) then "Small" else "Full")
	model:RemoveTag("Pet") -- Animator leaves it alone
	local parts = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CastShadow = false
			if item.Transparency < 1 then
				item.Material, item.MaterialVariant, item.Reflectance = Enum.Material.SmoothPlastic, "", 0
				item.Transparency = 0.45
				table.insert(parts, { Part = item, Color = item.Color })
			end
		elseif item:IsA("ParticleEmitter") or item:IsA("Light") then
			item:Destroy()
		end
	end
	local plate = Instance.new("Part")
	plate.Name = "Plate"
	plate.Size = Vector3.new(6.2, 0.2, 6.2)
	plate.Material = Enum.Material.Neon
	plate.Transparency = 0.4
	plate.Anchored = true
	plate.CanCollide, plate.CanTouch, plate.CanQuery, plate.CastShadow = false, false, false, false
	return { Model = model, Plate = plate, Parts = parts, Slot = 0, Swap = nil, Feet = Vector3.zero }
end

local function dropGhost()
	local old = ghost
	if old then
		old.Model:Destroy()
		old.Plate:Destroy()
		ghost = nil
	end
end

local function showGhost(slotIndex: number?)
	local slots = if slotIndex then getSlots() else nil
	if not slotIndex or not slots then
		local shown = ghost
		if shown and shown.Slot ~= 0 then
			shown.Slot = 0
			shown.Model.Parent, shown.Plate.Parent = nil, nil
		end
		return
	end
	local shown: Ghost = ghost or makeGhost(heldPet)
	ghost = shown
	if shown.Slot == slotIndex then
		return
	end
	local old = HoldController.pets.Slots[slotIndex]
	local swap = if old then true else false
	if shown.Swap ~= swap then
		shown.Swap = swap
		local color = if swap then SWAP else FREE
		shown.Plate.Color = color
		for _, item in shown.Parts do
			item.Part.Color = item.Color:Lerp(color, 0.65)
		end
	end
	local top = topOf(slots[slotIndex])
	-- On a full slot it floats above the one it would replace.
	local lift = if not old then 0 elseif GameConfig.isGiant(old) then 3.6 else GameConfig.getPetHeight(old) + 0.3
	shown.Slot = slotIndex
	shown.Feet = top + Vector3.new(0, lift, 0)
	shown.Plate.Position = top + Vector3.new(0, 0.12, 0)
	PetFactory.placeOnGround(shown.Model, CFrame.new(shown.Feet) * FACE_RUNWAY)
	shown.Model.Parent, shown.Plate.Parent = folder, folder
end

-- PLACING ------------------------------------------------------------------------
local function getRoot(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- False during a flight and its reveal, which own the camera.
local function isOurView(): boolean
	return (workspace.CurrentCamera :: Camera).CameraType == Enum.CameraType.Custom
end

local function isNearPen(root: BasePart): boolean
	local pen = player:GetAttribute("Pen") or 0
	local away = root.Position - Vector3.new(Hub.PenCenterX, root.Position.Y, GameConfig.getLaneZ(pen))
	return pen > 0 and away.Magnitude < PREVIEW_RANGE
end

local function canPlace(root: BasePart): boolean
	return heldPet ~= nil and not asking and ui.OpenPanel == nil and (swapping or not penFull)
		and os.clock() - heldSince > GRACE and isNearPen(root) and isOurView()
end

local function place(slotIndex: number?)
	if slotIndex then
		Audio.play("Land", 1.2, 0.6)
		HoldController.ask("Place", slotIndex)
	end
end

-- BAR: what is in your hands, and what you can do with it. ------------------------
local BAR_HEIGHT, BUTTON = 96, 142

local function refreshBar()
	local pet = heldPet
	if not bar or not pet then
		return
	end
	bar.Name.Text = pet.Name
	Kit.paintRarity(bar.Rarity, pet.Tier)
	bar.Income.Text = `+${GameConfig.format(GameConfig.getPetIncome(pet))}/s`
	bar.showSell()
	bar.Swap.Visible = penFull
	bar.SwapCaption.Text = if swapping then "Cancel" else "Swap"
	bar.Frame.Size = UDim2.fromOffset(264 + (BUTTON + 10) * (if penFull then 3 else 2), BAR_HEIGHT)

	local input = UserInputService.PreferredInput
	local gamepad = input == Enum.PreferredInput.Gamepad
	local verb = if gamepad then "Press R2 at" elseif input == Enum.PreferredInput.Touch then "Tap" else "Click"
	bar.Hint.Text = if swapping then `{verb} the slot to swap with`
		elseif penFull then (if gamepad then "Your pen is full! R2 to swap" else "Your pen is full!")
		else `{verb} a slot in your pen`
end

local function toggleSwap()
	swapping = penFull and not swapping
	refreshBar()
end

local function buildBar()
	local holder = Kit.make("Frame", { Name = "HoldBar", Visible = false, BackgroundColor3 = Kit.BASE, BorderSizePixel = 0, Active = true, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 24, 1, -72), Size = UDim2.fromOffset(568, BAR_HEIGHT), ZIndex = 8 }, ui.Screen)
	Kit.round(holder, 14)
	Kit.outline(holder, 5)
	Kit.rim(holder, 14, rgb(130, 122, 190), 0.35)
	local left = Enum.TextXAlignment.Left
	local name = Kit.text(holder, { Position = UDim2.fromOffset(18, 14), Size = UDim2.fromOffset(228, 32), TextXAlignment = left, ZIndex = 2 }, 4)
	local income = Kit.plain(holder, 26, { Position = UDim2.fromOffset(18, 50), Size = UDim2.fromOffset(228, 32), TextXAlignment = left, TextColor3 = rgb(110, 255, 120), ZIndex = 2 }, 4)
	local hint = Kit.plain(holder, 23, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -8), Size = UDim2.new(1, 0, 0, 30), TextColor3 = rgb(255, 232, 70) }, 4)
	-- spot counts from the right.
	local function add(spot: number, caption: string, color: Color3): (TextButton, TextLabel)
		return Kit.button(holder, { Name = caption, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12 - (BUTTON + 10) * spot, 0.5, 0), Size = UDim2.fromOffset(BUTTON, 76), ZIndex = 3 }, caption, color)
	end
	local sell, sellCaption = add(0, "Sell", SELL)
	local stow = add(1, "Backpack", STOW)
	local swap, swapCaption = add(2, "Swap", PICK)
	stow.Activated:Connect(function()
		HoldController.ask("Stow")
	end)
	swap.Activated:Connect(toggleSwap)
	bar = {
		Frame = holder, Name = name, Rarity = Kit.make("UIGradient", {}, name), Income = income, Hint = hint, Swap = swap, SwapCaption = swapCaption,
		showSell = HoldController.sellButton(sell, sellCaption, function()
			return heldPet
		end),
	}
end

-- OUR OWN VIEW, on this screen only: a tall creature in our hands turns
-- see-through until we zoom out. Of a smaller one only the parts between the
-- camera and us do.
local heldModel: Model? = nil
local heldParts: { BasePart } = {}
local nextScan = 0

local function findHeldModel()
	local found: Model? = nil
	for _, item in CollectionService:GetTagged("HeldPet") do
		if item:GetAttribute("HeldBy") == player.UserId then
			found = item :: Model
		end
	end
	if found and found ~= heldModel and GameConfig.isGiant(heldPet) then
		-- Its sparkles and smoke would fill the whole screen from down here.
		for _, item in found:GetDescendants() do
			if item:IsA("ParticleEmitter") then
				item.Enabled = false
			end
		end
	end
	heldModel = found
	table.clear(heldParts)
	for _, item in if found then found:GetChildren() else {} do
		if item:IsA("BasePart") and item.Transparency < 1 then
			table.insert(heldParts, item)
		end
	end
end

-- Backs the camera off once, so you see the giant you are carrying. Raising the
-- nearest zoom moves the camera; afterwards the player can zoom in again freely.
local zoomed = false
local function zoomTo(distance: number)
	local low, high = player.CameraMinZoomDistance, player.CameraMaxZoomDistance
	if distance > high then
		return
	end
	zoomed = not zoomed
	if zoomed then
		player.CameraMinZoomDistance = distance
	else
		player.CameraMaxZoomDistance = math.max(distance, low)
	end
	task.delay(0.4, function()
		player.CameraMinZoomDistance, player.CameraMaxZoomDistance = low, high
	end)
end

local function clearView(root: BasePart, dt: number)
	local now = os.clock()
	if now >= nextScan then
		nextScan = now + 0.5 -- its parts may stream in late
		findHeldModel()
	end
	local model = heldModel
	if not model then
		return
	end
	local view = (workspace.CurrentCamera :: Camera).CFrame
	local way = root.Position + Vector3.new(0, 0.5, 0) - view.Position
	local firstPerson = way.Magnitude < 2.5
	if firstPerson then
		way = view.LookVector * 12
	end
	local height = model:GetAttribute("Height") or 0
	local isTall = height > TALL
	-- One in the arms only gets in the way in first person.
	local check = not isTall and (firstPerson or model:GetAttribute("Overhead") == true)
	-- Bigger ones need more distance before they fit on the screen again.
	local near = 15 + height * 0.6
	if isTall and not zoomed then
		zoomTo(math.min(near * 1.5 + 2, SHOW_FROM))
	end
	local whole = if isTall then GHOST * math.clamp((near * 1.5 - way.Magnitude) / (near * 0.5), 0, 1) else 0
	local amount = math.min(dt * 10, 1)
	for _, part in heldParts do
		local goal = whole
		if check then
			local at, half = part.CFrame, part.Size / 2 + FADE_GROW
			local enter = hitBox(at:PointToObjectSpace(view.Position), at:VectorToObjectSpace(way), -half, half)
			goal = if enter and enter <= 1 then FADE else 0
		end
		local current = part.LocalTransparencyModifier
		if current ~= goal then
			part.LocalTransparencyModifier = if math.abs(goal - current) < 0.02 then goal else current + (goal - current) * amount
		end
	end
end

-- STATE --------------------------------------------------------------------------
-- Runs when the server says something new about our creatures or our hands.
local function refreshHeld()
	local pets = HoldController.pets
	local pet: any = nil
	if pets.Held and player:GetAttribute("Carrying") == true then
		for _, item in pets.Backpack do
			if item.Uid == pets.Held then
				pet = item
			end
		end
	end
	penFull = #pets.Slots > 0
	for index, item in pets.Slots do
		if not item then
			penFull = false
		end
		tall[index] = if not item then 1 elseif GameConfig.isGiant(item) then 4 else math.min(GameConfig.getPetHeight(item), 8)
	end
	if (pet and pet.Uid) ~= (heldPet and heldPet.Uid) then
		heldSince = os.clock()
		swapping = false
		heldModel, nextScan = nil, 0
		dropGhost()
	end
	heldPet = pet
	swapping = swapping and penFull
	showGhost(nil) -- the slots may have changed; the next frame draws it again
	refreshBar()
end

local arrowPen = 0 -- the pen the arrow points to now
local function setArrow(pen: number)
	if pen ~= arrowPen then
		arrowPen = pen
		GuideArrow.set("Pen", if pen > 0 then Vector3.new(Hub.PenFrontX, 1, GameConfig.getLaneZ(pen)) else nil, 2)
	end
end

local holding = false
local function step(dt: number)
	local root = getRoot()
	if not heldPet or not root then
		if holding then
			holding = false
			if zoomed then
				zoomTo(14)
			end
			bar.Frame.Visible = false
			showGhost(nil)
			setArrow(0)
		end
		return
	end
	holding = true
	local ours = isOurView()
	-- The YEET button uses the same spot on the launch pad.
	bar.Frame.Visible = ours and ui.OpenPanel == nil and not ui.YeetButton.Visible
	local pen = player:GetAttribute("Pen") or 0
	local away = root.Position - Vector3.new(Hub.PenCenterX, 0, GameConfig.getLaneZ(pen))
	local inside = math.abs(away.X) < Hub.PenDepth / 2 + 4 and math.abs(away.Z) < Hub.PenWidth / 2
	setArrow(if inside then 0 else pen)
	showGhost(if canPlace(root) then pointed(root) else nil)
	if ours then
		clearView(root, dt)
	end
end

-- INPUT --------------------------------------------------------------------------
-- `processed` is true for anything a button took, the slots' own prompts included.
local touches: { [InputObject]: { At: number, From: Vector3 } } = {}

local function onInput(input: InputObject, processed: boolean)
	local root = getRoot()
	if processed or not heldPet or not root then
		return
	end
	if input.UserInputType == Enum.UserInputType.Touch then
		touches[input] = { At = os.clock(), From = input.Position }
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		if canPlace(root) then
			place(pick((workspace.CurrentCamera :: Camera):ScreenPointToRay(input.Position.X, input.Position.Y)))
		end
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 and not GuiService.SelectedObject then
		if canPlace(root) then
			place(nearest(root))
		elseif penFull and not swapping and not asking and ui.OpenPanel == nil and isNearPen(root) and isOurView() then
			toggleSwap()
		end
	end
end

local function onInputEnded(input: InputObject)
	local touch = touches[input]
	touches[input] = nil
	local root = getRoot()
	if not touch or not root or not canPlace(root) or os.clock() - touch.At > TAP_TIME or (input.Position - touch.From).Magnitude > TAP_MOVE then
		return
	end
	local ray = (workspace.CurrentCamera :: Camera):ScreenPointToRay(input.Position.X, input.Position.Y)
	-- Tapping the preview itself means its slot, not the one behind it.
	local shown = ghost
	if shown and shown.Slot ~= 0 and hitBox(ray.Origin, ray.Direction, shown.Feet - Vector3.new(3, 0, 3), shown.Feet + Vector3.new(3, 6, 3)) then
		place(shown.Slot)
	else
		place(pick(ray))
	end
end

function HoldController.start(givenUi: any)
	ui = givenUi
	buildBar()
	Remotes.Pets.OnClientEvent:Connect(function(pets: any)
		HoldController.pets = pets
		ui.refreshBackpack(pets)
		refreshHeld()
	end)
	player:GetAttributeChangedSignal("Carrying"):Connect(refreshHeld)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshBar)
	UserInputService.InputBegan:Connect(onInput)
	UserInputService.InputEnded:Connect(onInputEnded)
	RunService.RenderStepped:Connect(step)
end

return HoldController
