--!strict
-- HoldController: what you do with creatures. Holding one, the preview of where
-- it goes, swapping, picking up and selling the ones in your pen, and the
-- backpack's data. It only asks; CreatureService on the server decides.
-- See docs/AGENTS.md.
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
local PenLife = require(script.Parent:WaitForChild("PenLife"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local Hub = GameConfig.Hub
local rgb = Color3.fromRGB
local FREE, SWAP = rgb(80, 255, 120), rgb(255, 150, 30) -- preview colours
local SELL, SURE, STOW, PICK, GO = rgb(255, 140, 30), rgb(255, 50, 60), rgb(40, 150, 255), rgb(170, 90, 255), rgb(70, 205, 60) -- button colours
local FACE_RUNWAY = CFrame.Angles(0, math.rad(-90), 0)
local PREVIEW_RANGE = 45 -- studs from the middle of the pen
local GRACE = 0.6 -- the click that ended the reveal must not place the creature too
local SURE_TIME = 2.5 -- seconds to press Sell again
local TAP_TIME, TAP_MOVE = 0.35, 14 -- a longer or wider touch turns the camera
local FADE, FADE_GROW = 0.84, Vector3.one * 0.4
local GHOST = 0.93 -- a tall one seen from too close: any more solid and it tints the whole screen
local SHOW_FROM = 80 -- studs. The furthest the camera backs off to show a tall one
local TOUCH_RANGE = 9 -- studs from a creature's edge at which its prompts show
local PEN_RANGE = 58 -- studs from the middle of the pen from which clicking one works. The server allows 60
local TALL = 9 -- studs. Anything taller hides the pen, so all of it fades

local HoldController = {}

local player = Players.LocalPlayer
-- What the server last told us: { Backpack = { pet }, Held = uid | false, Slots = { pet | false } }
HoldController.pets = { Backpack = {}, Held = false, Slots = {} } :: any

local ui: any = nil
local bar: any = nil -- the bar's instances, made in start
local heldPet: any = nil
local heldSince = 0 -- when our hands last changed
local penFull = false
local swapping = false -- "Swap" was pressed: now pick one from the pen
local swapUid: string? = nil -- the one picked: what the bar's buttons act on
local hoverUid: string? = nil -- the one under the mouse, which a click or E takes instead
local overBar = false -- the mouse is on the bar, not on what is behind it
local chosenUid: string? = nil -- hands empty: the creature in the pen that was clicked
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

-- THE PEN ------------------------------------------------------------------------
local function getRoot(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function getPenned(uid: string?): any
	for _, pet in HoldController.pets.Slots do
		if pet and pet.Uid == uid then
			return pet
		end
	end
	return nil
end

-- What the bar is about: the creature in our hands, or the one we clicked.
local function getShown(): any
	return heldPet or getPenned(chosenUid)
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

-- Nothing else needs the screen, the clicks or our hands right now.
local function isFree(): boolean
	return not asking and ui.OpenPanel == nil and not ui.YeetButton.Visible and isOurView()
end

local function canPlace(root: BasePart): boolean
	return heldPet ~= nil and not penFull and isFree() and os.clock() - heldSince > GRACE and isNearPen(root)
end

-- Width, depth, and how far the root is in front of the middle of the footprint.
local function getSize(pet: any): (number, number, number)
	if GameConfig.isGiant(pet) then
		return 5, 5, 0 -- only a small one shows here; the real one goes to the field
	end
	local width, depth, _, front = PetFactory.getFootprint(pet)
	return width, depth, front - depth / 2
end

-- The place on the pen floor closest to `at` where the held creature fits. The
-- server works it out in the same way.
local function fit(at: Vector3): Vector3?
	local low, high = PenLife.room(player:GetAttribute("Pen") or 0)
	if not low or not high then
		return nil
	end
	local width, depth = getSize(heldPet)
	local function keep(value: number, from: number, to: number, half: number): number
		return if to - from <= half * 2 then (from + to) / 2 else math.clamp(value, from + half, to - half)
	end
	return Vector3.new(keep(at.X, low.X, high.X, depth / 2), low.Y, keep(at.Z, low.Z, high.Z, width / 2))
end

-- Where a ray from the camera meets the pen floor; nil when it points elsewhere.
local function pick(ray: Ray): Vector3?
	local low, high = PenLife.room(player:GetAttribute("Pen") or 0)
	if not low or not high or ray.Direction.Y > -0.001 then
		return nil
	end
	local at = ray.Origin + ray.Direction * ((low.Y - ray.Origin.Y) / ray.Direction.Y)
	if at.X < low.X - 2 or at.X > high.X + 2 or at.Z < low.Z - 2 or at.Z > high.Z + 2 then
		return nil
	end
	return fit(at)
end

-- Touch and gamepad have no pointer: just in front of us.
local function ahead(root: BasePart): Vector3?
	local _, depth = getSize(heldPet)
	return fit(root.Position + root.CFrame.LookVector * (3 + depth / 2))
end

local function hasMouse(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
end

local function mouseRay(): Ray
	local mouse = UserInputService:GetMouseLocation()
	return (workspace.CurrentCamera :: Camera):ViewportPointToRay(mouse.X, mouse.Y)
end

local function pointed(root: BasePart): Vector3?
	return (if hasMouse() then pick(mouseRay()) else nil) or ahead(root)
end

-- GHOST: a see-through copy where it will stand.
type Ghost = { Model: Model, Plate: Part, Shift: number, At: Vector3? }
local ghost: Ghost? = nil
local folder = Instance.new("Folder")
folder.Name = "HoldPreview"
folder.Parent = workspace

local function makeGhost(pet: any): Ghost
	-- A giant ends up on the field behind the pens, so a small one stands in for it.
	local model = PetFactory.createPet(pet, if GameConfig.isGiant(pet) then "Small" else "Full")
	model:RemoveTag("Pet") -- Animator leaves it alone
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CastShadow = false
			if item.Transparency < 1 then
				item.Material, item.MaterialVariant, item.Reflectance = Enum.Material.SmoothPlastic, "", 0
				item.Transparency = 0.45
				item.Color = item.Color:Lerp(FREE, 0.65)
			end
		elseif item:IsA("ParticleEmitter") or item:IsA("Light") then
			item:Destroy()
		end
	end
	local width, depth, shift = getSize(pet)
	local plate = Instance.new("Part")
	plate.Name = "Plate"
	plate.Size = Vector3.new(math.max(depth, 4), 0.2, math.max(width, 4)) -- it faces along X
	plate.Material = Enum.Material.Neon
	plate.Color = FREE
	plate.Transparency = 0.4
	plate.Anchored = true
	plate.CanCollide, plate.CanTouch, plate.CanQuery, plate.CastShadow = false, false, false, false
	return { Model = model, Plate = plate, Shift = shift, At = nil }
end

local function dropGhost()
	local old = ghost
	if old then
		old.Model:Destroy()
		old.Plate:Destroy()
		ghost = nil
	end
end

local function showGhost(at: Vector3?)
	if not at then
		local shown = ghost
		if shown and shown.At then
			shown.At = nil
			shown.Model.Parent, shown.Plate.Parent = nil, nil
		end
		return
	end
	local shown: Ghost = ghost or makeGhost(heldPet)
	ghost = shown
	local old = shown.At
	if old and (old - at).Magnitude < 0.05 then
		return
	end
	shown.At = at
	shown.Plate.Position = at + Vector3.new(0, 0.1, 0)
	PetFactory.placeOnGround(shown.Model, CFrame.new(at - Vector3.new(shown.Shift, 0, 0)) * FACE_RUNWAY)
	if not old then
		shown.Model.Parent, shown.Plate.Parent = folder, folder
	end
end

-- SWAPPING AND CHOOSING ------------------------------------------------------------
-- The glow around the creature in the pen that a button would act on.
local glow = Instance.new("Highlight")
glow.Name = "Chosen"
glow.FillTransparency = 0.8
glow.Enabled = false
glow.Parent = folder

local refreshBar: () -> ()

local function setSwapping(on: boolean)
	swapping = on and heldPet ~= nil and penFull
	hoverUid = nil
	if swapping and not getPenned(swapUid) then
		-- Offers the one that earns the least.
		local least = math.huge
		for _, pet in HoldController.pets.Slots do
			if pet and GameConfig.getPetIncome(pet) < least then
				swapUid, least = pet.Uid, GameConfig.getPetIncome(pet)
			end
		end
	end
	refreshBar()
end

-- The next one in the pen, from the smallest earner up.
local function nextSwap()
	local list: { any } = {}
	for _, pet in HoldController.pets.Slots do
		if pet then
			table.insert(list, pet)
		end
	end
	table.sort(list, function(a, b)
		local first, second = GameConfig.getPetIncome(a), GameConfig.getPetIncome(b)
		if first ~= second then
			return first < second
		end
		return a.Uid < b.Uid
	end)
	for index, pet in list do
		if pet.Uid == swapUid then
			swapUid = list[index % #list + 1].Uid
			break
		end
	end
	refreshBar()
end

local function place(at: Vector3?)
	if at then
		Audio.play("Land", 1.2, 0.6)
		HoldController.ask("Place", at)
	end
end

local function confirmSwap(uid: string?)
	if not swapping or not uid or asking then
		return
	end
	local creature = PenLife.find(uid)
	Audio.play("Land", 1.2, 0.6)
	-- The new one starts where the old one stood.
	HoldController.ask("Swap", { Uid = uid, At = if creature and not creature.Giant then Vector3.new(creature.X, 1, creature.Z) else nil })
end

local function choose(uid: string?)
	if chosenUid ~= uid then
		chosenUid = uid
		refreshBar()
	end
end

-- BAR: what is in your hands or what you clicked, and what you can do with it. ------
local BAR_HEIGHT = 96

function refreshBar()
	local pet = getShown()
	if not bar or not pet then
		return
	end
	bar.Name.Text = pet.Name
	Kit.paintRarity(bar.Rarity, pet.Tier)
	bar.Income.Text = `+${GameConfig.format(GameConfig.getPetIncome(pet))}/s`
	bar.showSell()

	local input = UserInputService.PreferredInput
	local gamepad, touch = input == Enum.PreferredInput.Gamepad, input == Enum.PreferredInput.Touch
	-- From the right. A narrower bar on touch screens stays clear of the
	-- thumbstick and the jump button; its buttons are still 47 px high on a phone.
	local row: { TextButton } = if not heldPet then { bar.Sell, bar.PickUp, bar.Close }
		elseif swapping then { bar.Confirm, bar.Next, bar.Swap }
		elseif penFull then { bar.Sell, bar.Stow, bar.Swap }
		else { bar.Sell, bar.Stow }
	local wide, text = if touch then 120 else 142, if touch then 176 else 228
	for _, item in bar.Buttons do
		item.Visible = false
	end
	for spot, item in row do
		item.Visible = true
		item.Size = UDim2.fromOffset(wide, 76)
		item.Position = UDim2.new(1, -12 - (wide + 10) * (spot - 1), 0.5, 0)
	end
	bar.Name.Size, bar.Income.Size = UDim2.fromOffset(text, 32), UDim2.fromOffset(text, 32)
	bar.Frame.Size = UDim2.fromOffset(36 + text + (wide + 10) * #row, BAR_HEIGHT)
	bar.SwapCaption.Text = if swapping then "Cancel" else "Swap"

	local target = if swapping then getPenned(hoverUid or swapUid) else nil
	local verb = if gamepad then "Press R2" elseif touch then "Tap" else "Click"
	bar.Hint.Text = if not heldPet then ""
		elseif target then `Swap with {target.Name} (+${GameConfig.format(GameConfig.getPetIncome(target))}/s)?{if gamepad then " R2: yes  R1: next" else ""}`
		elseif penFull then `Your pen is full! {Hub.SlotsPerPen}/{Hub.SlotsPerPen}`
		elseif GameConfig.isGiant(pet) then `{verb}{if gamepad then " at" else ""} your pen! Giants live on the big field behind it`
		else `{verb}{if gamepad then " at" else ""} your pen to put it down`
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
	local buttons: { TextButton } = {}
	local function add(caption: string, color: Color3, action: (() -> ())?): (TextButton, TextLabel)
		local item, label = Kit.button(holder, { Name = caption, Visible = false, AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(142, 76), ZIndex = 3 }, caption, color)
		table.insert(buttons, item)
		if action then
			item.Activated:Connect(action)
		end
		return item, label
	end
	local sell, sellCaption = add("Sell", SELL)
	local stow = add("Backpack", STOW, function()
		HoldController.ask("Stow")
	end)
	local swap, swapCaption = add("Swap", PICK, function()
		setSwapping(not swapping)
	end)
	local another = add("Next", STOW, nextSwap)
	local confirm = add("Swap!", GO, function()
		confirmSwap(swapUid)
	end)
	local pickUp = add("Pick up", GO, function()
		if chosenUid and not heldPet then
			HoldController.ask("PickUp", chosenUid)
		end
	end)
	local close = add("Close", STOW, function()
		choose(nil)
	end)
	holder.MouseEnter:Connect(function()
		overBar = true
	end)
	holder.MouseLeave:Connect(function()
		overBar = false
	end)
	bar = {
		Frame = holder, Name = name, Rarity = Kit.make("UIGradient", {}, name), Income = income, Hint = hint, SwapCaption = swapCaption, Buttons = buttons,
		Sell = sell, Stow = stow, Swap = swap, Next = another, Confirm = confirm, PickUp = pickUp, Close = close,
		showSell = HoldController.sellButton(sell, sellCaption, getShown),
	}
end

-- PROMPTS: E puts down what you hold, or picks up the creature you stand next to;
-- F sells that one. Made here, because only this client knows where it walks.
local actSpot, petSpot = Instance.new("Part"), Instance.new("Part")
for _, spot in { actSpot, petSpot } do
	spot.Name = "PromptSpot"
	spot.Size = Vector3.one
	spot.Transparency = 1
	spot.Anchored = true
	spot.CanCollide, spot.CanTouch, spot.CanQuery, spot.CastShadow = false, false, false, false
	spot.Parent = folder
end
local function newPrompt(spot: Part, key: Enum.KeyCode, button: Enum.KeyCode, hold: number): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode, prompt.GamepadKeyCode = key, button
	prompt.HoldDuration = hold
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = spot
	return prompt
end
local actPrompt = newPrompt(actSpot, Enum.KeyCode.E, Enum.KeyCode.ButtonX, 0)
actPrompt.MaxActivationDistance = 45
local pickPrompt = newPrompt(petSpot, Enum.KeyCode.E, Enum.KeyCode.ButtonX, 0.15)
local sellPrompt = newPrompt(petSpot, Enum.KeyCode.F, Enum.KeyCode.ButtonY, 1.2)
pickPrompt.MaxActivationDistance, sellPrompt.MaxActivationDistance = 24, 24
sellPrompt.UIOffset = Vector2.new(0, 82) -- one above the other

local nearUid: string? = nil -- whose prompts these are
local selling: string? = nil -- the sell button is down for this one, so it stays this one
local nextLook = 0

actPrompt.Triggered:Connect(function()
	local root = getRoot()
	if not heldPet or not root or not isFree() then
		return
	elseif swapping then
		confirmSwap(hoverUid or swapUid)
	elseif penFull then
		setSwapping(true)
	elseif canPlace(root) then
		place(pointed(root))
	end
end)
pickPrompt.Triggered:Connect(function()
	if nearUid and not heldPet then
		HoldController.ask("PickUp", nearUid)
	end
end)
sellPrompt.PromptButtonHoldBegan:Connect(function()
	selling = nearUid
end)
sellPrompt.PromptButtonHoldEnded:Connect(function()
	-- Later than Triggered, whichever of the two comes first
	task.defer(function()
		selling = nil
	end)
end)
sellPrompt.Triggered:Connect(function()
	if selling and not heldPet then
		HoldController.ask("Sell", selling)
	end
end)

local function stepPrompts(root: BasePart, now: number)
	-- What E does with full hands
	local free = isFree()
	local act = heldPet ~= nil and free and now - heldSince > GRACE and isNearPen(root)
	if act then
		if penFull then
			actSpot.Position = root.Position + root.CFrame.LookVector * 4 + Vector3.new(0, 1, 0)
		else
			local shown = ghost
			local at = shown and shown.At
			if at then
				actSpot.Position = at + Vector3.new(0, 2.5, 0)
			else
				act = false
			end
		end
		local text = if swapping then "Swap!" elseif penFull then "Swap" else "Put down"
		if actPrompt.ActionText ~= text then
			actPrompt.ActionText = text
		end
		local about = if swapping then (getPenned(hoverUid or swapUid) or heldPet).Name elseif penFull then "Your pen is full" else heldPet.Name
		if actPrompt.ObjectText ~= about then
			actPrompt.ObjectText = about
		end
	end
	if actPrompt.Enabled ~= act then
		actPrompt.Enabled = act
	end

	-- With empty hands: the creature next to us
	if not selling and now >= nextLook then
		nextLook = now + 0.15
		local found = nil
		if heldPet == nil and free and now - heldSince > 1 then
			local gap
			found, gap = PenLife.nearest(root.Position, TOUCH_RANGE)
			local old = PenLife.find(nearUid)
			if found and old and found ~= old then
				-- Not from one to the other and back while two walk past.
				local x, z = root.Position.X - old.X, root.Position.Z - old.Z
				if math.sqrt(x * x + z * z) - old.Reach < math.min(gap + 2, TOUCH_RANGE) then
					found = old
				end
			end
		end
		local pet = if found then getPenned(found.Uid) else nil
		local uid = if pet then pet.Uid else nil
		if uid ~= nearUid then
			nearUid = uid
			if pet then
				pickPrompt.ObjectText, sellPrompt.ObjectText = pet.Name, pet.Name
				pickPrompt.ActionText = "Pick up"
				sellPrompt.ActionText = "Sell for $" .. GameConfig.format(GameConfig.getSellValue(pet))
				-- Hard to sell a Legendary by accident
				sellPrompt.HoldDuration = if GameConfig.Tiers[pet.Tier].Rank >= 5 then 2.5 else 1.2
			end
		end
		pickPrompt.Enabled, sellPrompt.Enabled = uid ~= nil, uid ~= nil
	end
	local creature = PenLife.find(nearUid)
	if creature then
		-- On the side of it that we stand on: the middle of a giant is far away.
		local x, z = root.Position.X - creature.X, root.Position.Z - creature.Z
		local gap = math.max(math.sqrt(x * x + z * z), 0.1)
		local out = math.min(math.max(creature.Reach * 0.6, creature.Reach - 6), gap) / gap
		petSpot.Position = Vector3.new(creature.X + x * out, PenLife.ground(creature) + math.min(creature.Height * 0.5, 4), creature.Z + z * out)
		if selling then
			PenLife.attend(creature)
		end
	end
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
local zoomLow, zoomHigh = player.CameraMinZoomDistance, player.CameraMaxZoomDistance -- the player's own limits
local zoomTurn = 0 -- only the newest zoom gives the limits back
local function zoomTo(distance: number)
	if distance > zoomHigh then
		return
	end
	zoomed = not zoomed
	zoomTurn += 1
	local turn = zoomTurn
	player.CameraMinZoomDistance = if zoomed then distance else zoomLow
	player.CameraMaxZoomDistance = if zoomed then zoomHigh else math.max(distance, zoomLow)
	task.delay(0.4, function()
		if turn == zoomTurn then
			player.CameraMinZoomDistance, player.CameraMaxZoomDistance = zoomLow, zoomHigh
		end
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
	for _, item in pets.Slots do
		if not item then
			penFull = false
		end
	end
	if (pet and pet.Uid) ~= (heldPet and heldPet.Uid) then
		heldSince = os.clock()
		swapping = false
		heldModel, nextScan = nil, 0
		dropGhost()
	end
	heldPet = pet
	if pet or not getPenned(chosenUid) then
		chosenUid = nil
	end
	setSwapping(swapping)
end

local arrowPen = 0 -- the pen the arrow points to now
local function setArrow(pen: number)
	if pen ~= arrowPen then
		arrowPen = pen
		GuideArrow.set("Pen", if pen > 0 then Vector3.new(Hub.PenFrontX, 1, GameConfig.getLaneZ(pen)) else nil, 2)
	end
end

local holding = false
local function stepHeld(root: BasePart?, dt: number)
	if not heldPet or not root then
		if holding then
			holding = false
			if zoomed then
				zoomTo(14)
			end
			showGhost(nil)
			setArrow(0)
		end
		return
	end
	holding = true
	local ours = isOurView()
	local pen = player:GetAttribute("Pen") or 0
	local away = root.Position - Vector3.new(Hub.PenCenterX, 0, GameConfig.getLaneZ(pen))
	local inside = math.abs(away.X) < Hub.PenDepth / 2 + 4 and math.abs(away.Z) < Hub.PenWidth / 2
	setArrow(if inside then 0 else pen)
	showGhost(if canPlace(root) then pointed(root) else nil)
	if ours then
		clearView(root, dt)
	end
end

-- The server's own rule, so the bar never offers what it would refuse.
local function inReach(root: BasePart, creature: any): boolean
	local x, z = root.Position.X - Hub.PenCenterX, root.Position.Z - GameConfig.getLaneZ(player:GetAttribute("Pen") or 0)
	return x * x + z * z <= PEN_RANGE * PEN_RANGE or (creature.Giant and x < 0 and math.abs(root.Position.Z) < 128)
end

local function step(dt: number)
	local root = getRoot()
	stepHeld(root, dt)
	local target: string? = nil
	if swapping then
		-- The mouse picks by pointing.
		local over = if hasMouse() and isFree() and not overBar then PenLife.pick(mouseRay()) else nil
		local uid = if over and getPenned(over.Uid) then over.Uid else nil
		if uid ~= hoverUid then
			hoverUid = uid
			refreshBar()
		end
		target = hoverUid or swapUid
	elseif chosenUid then
		local creature = PenLife.find(chosenUid)
		if creature and root and inReach(root, creature) then
			PenLife.attend(creature)
			target = chosenUid
		else
			choose(nil)
		end
	end
	local creature = if isOurView() then PenLife.find(target) else nil
	local model = if creature then creature.Model else nil
	if glow.Adornee ~= model then
		glow.Adornee = model
		glow.Enabled = model ~= nil
		glow.FillColor = if swapping then SWAP else FREE
		glow.OutlineColor = glow.FillColor
	end
	-- The YEET button uses the same spot on the launch pad.
	bar.Frame.Visible = root ~= nil and getShown() ~= nil and isOurView() and ui.OpenPanel == nil and not ui.YeetButton.Visible
	if root then
		stepPrompts(root, os.clock())
	else
		actPrompt.Enabled, pickPrompt.Enabled, sellPrompt.Enabled = false, false, false
		nearUid, selling = nil, nil
	end
end

-- INPUT --------------------------------------------------------------------------
-- `processed` is true for anything a button took, the prompts included.
local touches: { [InputObject]: { At: number, From: Vector3 } } = {}

-- A click or a tap on the world.
local function press(position: Vector3, tapped: boolean)
	local root = getRoot()
	if not root or not isFree() then
		return
	end
	local ray = (workspace.CurrentCamera :: Camera):ScreenPointToRay(position.X, position.Y)
	if heldPet and not swapping then
		if canPlace(root) then
			-- Tapping the preview itself means its place, not the floor behind it.
			local shown = ghost
			local at = if tapped and shown then shown.At else nil
			local size = Vector3.new(3, 0, 3)
			if at and hitBox(ray.Origin, ray.Direction, at - size, at + size + Vector3.new(0, 6, 0)) then
				place(at)
			else
				place(pick(ray))
			end
		end
		return
	end
	local creature = PenLife.pick(ray)
	local near = creature ~= nil and inReach(root, creature)
	local uid = if creature and near and getPenned(creature.Uid) then creature.Uid else nil
	if not swapping then
		choose(uid)
	elseif uid then
		-- A finger covers several creatures, so a tap only picks. Tap again to swap.
		local again = swapUid == uid
		swapUid = uid
		refreshBar()
		if again or not tapped then
			confirmSwap(uid)
		end
	end
end

local function onInput(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.Touch then
		touches[input] = { At = os.clock(), From = input.Position }
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		press(input.Position, false)
	elseif GuiService.SelectedObject or not heldPet or not isFree() then
		return
	elseif input.KeyCode == Enum.KeyCode.ButtonR1 and swapping then
		nextSwap()
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		local root = getRoot()
		if swapping then
			confirmSwap(swapUid)
		elseif root and canPlace(root) then
			place(ahead(root))
		elseif root and penFull and isNearPen(root) then
			setSwapping(true)
		end
	end
end

local function onInputEnded(input: InputObject)
	local touch = touches[input]
	touches[input] = nil
	if touch and os.clock() - touch.At <= TAP_TIME and (input.Position - touch.From).Magnitude <= TAP_MOVE then
		press(input.Position, true)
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
