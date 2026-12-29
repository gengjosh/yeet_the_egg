--!strict
-- CreatureService: every creature in the world outside the reveal. Decides what
-- a player holds, what is in the backpack and what stands in the pen.
-- All creatures that aren't in a slot are in data.Backpack, the held one too:
-- data.Held only names it. So leaving at any moment can't lose one.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local PetFactory = require(ReplicatedStorage.Modules.PetFactory)
local DataManager = require(ServerScriptService.DataManager)

local Remotes = ReplicatedStorage.Remotes
local Hub = GameConfig.Hub

local CreatureService = {}

-- Given by GameService. Session fields used here: Pen, InFlight, PlacedAt,
-- Models and Markers.
type Session = any
export type Context = {
	getSession: (Player) -> Session?,
	getRoot: (Player) -> BasePart?,
	getPenModel: (number) -> Model,
	publish: (Player) -> (),
	notify: (Player, string, boolean?) -> (),
}
local context: Context = nil :: any
local petFolder = Instance.new("Folder")
petFolder.Name = "Pets"
petFolder.Parent = workspace

local function destroyModel(session: Session, uid: string)
	local model = session.Models[uid]
	if model then
		model:Destroy()
		session.Models[uid] = nil
	end
	local marker = session.Markers[uid]
	if marker then
		marker:Destroy()
		session.Markers[uid] = nil
	end
end

local function find(data: any, uid: any): (any, number?)
	for index, pet in data.Backpack do
		if pet.Uid == uid then
			return pet, index
		end
	end
	return nil, nil
end

-- Tells the player's own client what they have. An egg still in the air stays secret.
local function sync(player: Player)
	local data, session = DataManager.get(player), context.getSession(player)
	if not data or not session then
		return
	end
	local flight = session.InFlight
	local backpack = {}
	for _, pet in data.Backpack do
		if not (flight and flight.Uid == pet.Uid) then
			table.insert(backpack, pet)
		end
	end
	local held = if flight and flight.Uid == data.Held then false else data.Held
	Remotes.Pets:FireClient(player, { Backpack = backpack, Held = held, Slots = data.Slots })
end
CreatureService.sync = sync

-- HOLDING ----------------------------------------------------------------------
-- Creatures up to ARMS_HEIGHT studs are hugged; taller ones go overhead.
local ARMS_HEIGHT = 5
local TAKE_WAIT = 0.25 -- seconds between two takes: each one builds a model
local lastTake: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local poses: { [Player]: () -> () } = {} -- puts the arms back

-- What E does on a slot. With full hands it never sells: it places or swaps.
local function writePrompt(player: Player, slotIndex: number)
	local data, session = DataManager.get(player), context.getSession(player)
	if not data or not session or not session.Pen then
		return
	end
	local slot = context.getPenModel(session.Pen :: number):FindFirstChild("Slot" .. slotIndex) :: BasePart
	local prompt = slot:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt
	local pet = data.Slots[slotIndex]
	local kind = if not pet then "Place" elseif data.Held then "Swap" else "Sell"
	prompt.ActionText = if kind == "Place" then "Place pet" elseif kind == "Swap" then "Swap" else "Sell for $" .. GameConfig.format(GameConfig.getSellValue(pet))
	prompt.ObjectText = if pet then pet.Name else "Slot " .. slotIndex
	prompt.HoldDuration = if kind == "Place" then 0.15 elseif kind == "Swap" then 0.4 elseif GameConfig.Tiers[pet.Tier].Rank >= 5 then 2.5 else 1.2 -- hard to sell a Legendary by accident
	prompt:SetAttribute("Kind", kind)
end

local function writePrompts(player: Player)
	for slotIndex = 1, Hub.SlotsPerPen do
		writePrompt(player, slotIndex)
	end
end

local function relax(player: Player)
	local undo = poses[player]
	if undo then
		poses[player] = nil
		undo()
	end
end

-- Raises the arms for everyone. `hands` is where the right hand goes, seen from
-- the root. R15 arms reach with IK, which works on any kind of joint. R6 arms
-- have no hands, so a still weld takes the place of the animated shoulder.
local function pose(player: Player, root: BasePart, hands: Vector3, overhead: boolean)
	local character = root.Parent :: Instance
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local torso = character:FindFirstChild("Torso")
	local made: { Instance } = {}
	local stilled: { Motor6D } = {}
	for side, sign in { Left = -1, Right = 1 } do
		local arm, hand = character:FindFirstChild(side .. "UpperArm"), character:FindFirstChild(side .. "Hand")
		local shoulder = torso and torso:FindFirstChild(side .. " Shoulder")
		if humanoid and arm and hand then
			local target = Instance.new("Attachment")
			target.Name = "HoldTarget"
			target.Position = hands * Vector3.new(sign, 1, 1)
			target.Parent = root
			local ik = Instance.new("IKControl")
			ik.Type = Enum.IKControlType.Position
			ik.ChainRoot, ik.EndEffector, ik.Target = arm, hand, target
			ik.Parent = humanoid
			table.insert(made, target)
			table.insert(made, ik)
		elseif shoulder and shoulder:IsA("Motor6D") then
			local weld = Instance.new("Weld")
			weld.Name = "HoldArm"
			weld.Part0, weld.Part1 = shoulder.Part0, shoulder.Part1
			weld.C0 = shoulder.C0 * CFrame.Angles(0, 0, math.rad(if overhead then 175 else 70) * sign)
			weld.C1 = shoulder.C1
			weld.Parent = torso
			shoulder.Enabled = false
			table.insert(made, weld)
			table.insert(stilled, shoulder)
		end
	end
	poses[player] = function()
		for _, shoulder in stilled do
			shoulder.Enabled = true
		end
		for _, item in made do
			item:Destroy()
		end
	end
end

local function letGo(player: Player)
	local data, session = DataManager.get(player), context.getSession(player)
	if data and session and data.Held then
		destroyModel(session, data.Held)
		data.Held = false
	end
	relax(player)
	player:SetAttribute("Carrying", false)
	writePrompts(player)
end

-- Where the creature's feet go and where the right hand goes, from the root.
local function getGrip(pet: any, root: BasePart): (CFrame, Vector3, boolean)
	local width, depth, height, front = PetFactory.getFootprint(pet)
	local k = root.Size.Y / 2 -- how big this avatar is
	local handX = math.clamp(width * 0.3, 0.6, 1.1) * k
	if height <= ARMS_HEIGHT then
		-- A long tail may poke past the player, or the body would be out of reach.
		local back = math.min(depth - front, height * 0.45)
		local y = -0.4 * k - math.max(height - 3, 0) * 0.4
		return CFrame.new(0, y, -0.5 * k - 0.1 - back), Vector3.new(handX, -0.3 * k, -1.5 * k), false
	end
	local isR15 = (root.Parent :: Instance):FindFirstChild("UpperTorso") ~= nil
	local top = if isR15 then 3 * k else 2.1
	-- Its middle, not its root, goes over the head, so it looks balanced.
	return CFrame.new(0, top, front - depth / 2), Vector3.new(handX, top - 0.25 * k, -0.1), true
end

-- Puts a creature from the backpack into the player's hands.
local function hold(player: Player, uid: string): boolean
	local data, session, root = DataManager.get(player), context.getSession(player), context.getRoot(player)
	local pet = data and find(data, uid)
	if not session or not pet or not root or not session.Pen then
		return false
	end
	local flight = session.InFlight
	if flight and flight.Uid == uid then
		return false -- its egg is still in the air
	end
	-- Built first: if this ever fails, nothing has changed yet.
	local model = PetFactory.createPet(pet)
	PetFactory.addLabel(model, pet, false)
	-- Others see the name and rarity. The holder has the bar on screen instead.
	local label = (model.PrimaryPart :: BasePart):FindFirstChild("PetLabel") :: BillboardGui
	label.PlayerToHideFrom = player
	for _, line in label:GetChildren() do
		if line:IsA("TextLabel") and line.Position.Y.Scale > 0.5 then
			line:Destroy() -- the third line: "$0/sec - carry to pen!"
		end
	end
	local feet, hands, overhead = getGrip(pet, root)
	letGo(player)

	model:SetAttribute("HeldBy", player.UserId)
	model:SetAttribute("Overhead", overhead)
	-- Animator gives giants a calm idle with their feet planted. In someone's
	-- hands that suits every size: the small ones would hop and flip out of them.
	model:SetAttribute("Giant", true)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- it comes and goes with the character
	CollectionService:AddTag(model, "HeldPet")
	local primary = model.PrimaryPart :: BasePart
	PetFactory.placeOnGround(model, root.CFrame * feet)
	-- Every part is already massless, without collisions and out of raycasts.
	primary.Anchored = false
	local weld = Instance.new("Weld")
	weld.Name = "Hold"
	weld.Part0, weld.Part1 = root, primary
	weld.C0 = root.CFrame:ToObjectSpace(primary.CFrame)
	weld.Parent = primary
	model.Parent = petFolder
	session.Models[uid] = model
	data.Held = uid
	pose(player, root, hands, overhead)
	player:SetAttribute("Carrying", true)
	writePrompts(player)
	return true
end

-- Puts the creature the save names back into the hands, if they are empty.
local function resume(player: Player)
	local data, session = DataManager.get(player), context.getSession(player)
	if data and session and data.Held and not session.Models[data.Held] then
		hold(player, data.Held)
	end
end

-- Back into the backpack. Also runs when the player starts another launch.
function CreatureService.stow(player: Player)
	letGo(player)
	sync(player)
end

-- PEN --------------------------------------------------------------------------
local FACE_RUNWAY = CFrame.Angles(0, math.rad(-90), 0)

-- Lines the giants up behind the pen, smallest in front, facing the runway.
local function layoutGiants(player: Player)
	local data, session = DataManager.get(player), context.getSession(player)
	if not data or not session or not session.Pen then
		return
	end
	local penIndex = session.Pen :: number
	local row: { any } = {}
	for slotIndex, pet in data.Slots do
		if pet and GameConfig.isGiant(pet) and session.Models[pet.Uid] then
			local _, depth, height, front = PetFactory.getFootprint(pet)
			table.insert(row, { Model = session.Models[pet.Uid], Slot = slotIndex, Depth = depth, Height = height, Front = front, Start = 0 })
		end
	end
	if #row == 0 then
		return
	end
	table.sort(row, function(a, b)
		if a.Height ~= b.Height then
			return a.Height < b.Height
		end
		return a.Slot < b.Slot
	end)
	local length = 0
	for _, giant in row do
		giant.Start = length -- how far back its front edge is
		length += giant.Depth + Hub.GiantGap
	end
	local rowX = Hub.GiantRowX - (if penIndex % 2 == 0 then Hub.GiantStagger else 0)
	local last = row[#row]
	-- A row too long for the lawn is squeezed; giants may overlap a little.
	local room = math.max(rowX - Hub.GiantLawnEndX - last.Depth, 0)
	local squeeze = if last.Start > room then room / last.Start else 1
	for _, giant in row do
		local x = rowX - giant.Start * squeeze - giant.Front
		PetFactory.placeOnGround(giant.Model, CFrame.new(x, 1, GameConfig.getLaneZ(penIndex)) * FACE_RUNWAY)
		if not giant.Model.Parent then
			giant.Model.Parent = petFolder
		end
	end
end

-- Shows which slot belongs to which giant.
local function createMarker(pet: any, top: Vector3): Model
	local color = GameConfig.Tiers[pet.Tier].Color
	local marker = Instance.new("Model")
	marker.Name = "GiantMarker"
	local function add(name: string, size: Vector3, at: CFrame, material: Enum.Material): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = at
		part.Color = color
		part.Material = material
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
		part.Parent = marker
		return part
	end
	local upright = CFrame.Angles(0, 0, math.rad(90))
	add("Base", Vector3.new(0.4, 4, 4), CFrame.new(top + Vector3.new(0, 0.2, 0)) * upright, Enum.Material.SmoothPlastic).Shape = Enum.PartType.Cylinder
	add("Stand", Vector3.new(0.8, 2, 2), CFrame.new(top + Vector3.new(0, 0.8, 0)) * upright, Enum.Material.SmoothPlastic).Shape = Enum.PartType.Cylinder
	local egg = add("Egg", Vector3.new(1.5, 2, 1.5), CFrame.new(top + Vector3.new(0, 2.3, 0)), Enum.Material.Neon)
	if pet.Mutation ~= "Normal" then
		egg.Color = GameConfig.findByName(GameConfig.Mutations, pet.Mutation).Color
	end
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = egg
	return marker
end

-- `isNew` plays the landing on every client. Call layoutGiants afterwards: it
-- is what puts a giant into the world.
local function showSlot(player: Player, slotIndex: number, isNew: boolean?)
	local data, session = DataManager.get(player), context.getSession(player)
	if not session or not session.Pen then
		return
	end
	local slot = context.getPenModel(session.Pen :: number):FindFirstChild("Slot" .. slotIndex) :: BasePart
	local pet = data and data.Slots[slotIndex]
	if pet then
		destroyModel(session, pet.Uid)
		local top = slot.Position + Vector3.new(0, slot.Size.Y / 2, 0)
		local model = PetFactory.createPet(pet)
		PetFactory.addLabel(model, pet, true)
		if isNew then
			model:SetAttribute("PlacedAt", workspace:GetServerTimeNow())
		end
		if GameConfig.isGiant(pet) then
			local marker = createMarker(pet, top)
			marker.Parent = petFolder
			session.Markers[pet.Uid] = marker
		else
			PetFactory.placeOnGround(model, CFrame.new(top) * FACE_RUNWAY)
			model.Parent = petFolder
		end
		session.Models[pet.Uid] = model
	end
	writePrompt(player, slotIndex)
end

local function sellPet(player: Player, pet: any)
	local data = DataManager.get(player)
	local value = GameConfig.getSellValue(pet)
	data.Cash += value
	context.publish(player)
	context.notify(player, `Sold {pet.Name} for ${GameConfig.format(value)}`, true)
end

-- Shows a creature that was just put into data.Slots.
local function startEarning(player: Player, slotIndex: number, pet: any, old: any)
	local session = context.getSession(player) :: Session
	session.PlacedAt = os.clock()
	showSlot(player, slotIndex, true)
	layoutGiants(player)
	context.publish(player)
	local extra = if old then ` {old.Name} is in your backpack` else ""
	context.notify(player, `{pet.Name} is earning ${GameConfig.format(GameConfig.getPetIncome(pet))}/sec!{extra}`, true)
end

-- ACTIONS ------------------------------------------------------------------------
-- What the client may ask for, through Remotes.Creature. Each returns ok, message.
local actions: { [string]: (Player, any, Session, any) -> (boolean, string) } = {}

local PLACE_RANGE = 80 -- studs. The preview works from a little outside the pen

local function isSlot(value: any): boolean
	return type(value) == "number" and value % 1 == 0 and value >= 1 and value <= Hub.SlotsPerPen
end

local function isInFlight(session: any, uid: string): boolean
	return session.InFlight ~= nil and session.InFlight.Uid == uid
end

-- Puts the held creature into a slot. A full slot swaps: the old one comes out.
function actions.Place(player, data, session, slotIndex)
	if not isSlot(slotIndex) then
		return false, "Pick a slot"
	elseif not session.Pen then
		return false, "You don't have a pen yet"
	end
	local pet, index = find(data, data.Held)
	local root = context.getRoot(player)
	if not pet or not index or not root or not session.Models[pet.Uid] then
		return false, "You aren't holding a creature"
	end
	local slot = context.getPenModel(session.Pen):FindFirstChild("Slot" .. slotIndex) :: BasePart
	if (root.Position - slot.Position).Magnitude > PLACE_RANGE then
		return false, "Go to your pen first"
	end
	letGo(player)
	-- The save changes in one go, before anything is drawn: a creature is never
	-- in two places, and never in none.
	local old = data.Slots[slotIndex]
	table.remove(data.Backpack, index)
	data.Slots[slotIndex] = pet
	if old then
		table.insert(data.Backpack, old)
		destroyModel(session, old.Uid)
	end
	startEarning(player, slotIndex, pet, old)
	return true, ""
end

function actions.Stow(player, data)
	if not data.Held then
		return false, "You aren't holding a creature"
	end
	letGo(player)
	return true, "Saved in your backpack"
end

function actions.Take(player, data, session, uid)
	if type(uid) ~= "string" or session.Busy or session.ChargeStart or not find(data, uid) or isInFlight(session, uid) then
		return false, "You can't take that right now"
	elseif not session.Pen then
		return false, "You don't have a pen yet"
	elseif data.Held == uid and session.Models[uid] then
		return true, ""
	end
	local now = os.clock()
	if now - (lastTake[player] or 0) < TAKE_WAIT then
		return false, "Not so fast!"
	end
	lastTake[player] = now
	if not hold(player, uid) then
		return false, "You can't take that right now"
	end
	return true, ""
end

-- Sells a creature from the backpack, or the held one.
function actions.Sell(player, data, session, uid)
	if type(uid) ~= "string" or isInFlight(session, uid) then
		return false, "You can't sell that"
	end
	local pet, index = find(data, uid)
	if not pet or not index then
		return false, "You can't sell that"
	end
	if data.Held == uid then
		letGo(player)
	end
	table.remove(data.Backpack, index)
	sellPet(player, pet)
	return true, ""
end

Remotes.Creature.OnServerInvoke = function(player: Player, action: unknown, value: unknown): (boolean, string)
	local data = DataManager.get(player)
	local session = if context then context.getSession(player) else nil
	local run = if type(action) == "string" then actions[action] else nil
	if not data or not session or not run then
		return false, "Not ready yet"
	end
	local ok, message = run(player, data, session, value)
	sync(player)
	return ok, message
end

-- PROMPTS on the slots: the keyboard and gamepad way to place, swap and sell.
-- True when hands were full as the button went down. Emptying them before it
-- triggers must not turn that press into a sale.
local pressedFull: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function useSlot(player: Player, penIndex: number, slotIndex: number)
	local data, session, root = DataManager.get(player), context.getSession(player), context.getRoot(player)
	local slot = context.getPenModel(penIndex):FindFirstChild("Slot" .. slotIndex) :: BasePart
	if not data or not session or not root or session.Pen ~= penIndex or (root.Position - slot.Position).Magnitude > 24 then
		return
	end
	if data.Held or not data.Slots[slotIndex] then
		actions.Place(player, data, session, slotIndex)
	elseif not pressedFull[player] and os.clock() - session.PlacedAt >= 1 then -- a laggy double tap must not sell what it just placed
		local pet = data.Slots[slotIndex]
		data.Slots[slotIndex] = false
		destroyModel(session, pet.Uid)
		sellPet(player, pet)
		showSlot(player, slotIndex)
		layoutGiants(player)
	end
	sync(player)
end

-- FOR GAMESERVICE ------------------------------------------------------------------
function CreatureService.start(given: Context)
	context = given
	for index = 1, GameConfig.MaxPlayers do
		for slotIndex = 1, Hub.SlotsPerPen do
			local slot = given.getPenModel(index):FindFirstChild("Slot" .. slotIndex) :: BasePart
			local prompt = slot:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt
			prompt:SetAttribute("OwnerUserId", 0)
			prompt.PromptButtonHoldBegan:Connect(function(who)
				local data = DataManager.get(who)
				pressedFull[who] = data ~= nil and data.Held ~= false
			end)
			prompt.Triggered:Connect(function(who)
				useSlot(who, index, slotIndex)
			end)
		end
	end
end

-- Whose prompts these are. Runs when a pen gets or loses its owner.
function CreatureService.setPenOwner(index: number, player: Player?)
	for slotIndex = 1, Hub.SlotsPerPen do
		local slot = context.getPenModel(index):FindFirstChild("Slot" .. slotIndex) :: BasePart
		local prompt = slot:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt
		prompt:SetAttribute("OwnerUserId", if player then player.UserId else 0)
		prompt:SetAttribute("Kind", "Place")
	end
end

-- Draws the whole pen again: after getting one, or after a data reset.
function CreatureService.showPen(player: Player)
	for slotIndex = 1, Hub.SlotsPerPen do
		showSlot(player, slotIndex)
	end
	layoutGiants(player)
	resume(player)
	sync(player)
end

-- A new character: whatever was in the player's hands when they left, died or
-- fell goes back into them.
function CreatureService.onCharacter(player: Player)
	resume(player)
	sync(player)
end

-- The character is going away. Held stays named in the save.
function CreatureService.onCharacterGone(player: Player)
	local data, session = DataManager.get(player), context.getSession(player)
	if data and session and data.Held then
		destroyModel(session, data.Held)
	end
	relax(player)
	player:SetAttribute("Carrying", false)
end

function CreatureService.isFull(player: Player): boolean
	local data = DataManager.get(player)
	return data ~= nil and #data.Backpack >= GameConfig.MaxBackpack
end

-- The reveal is over: back to base, with the new creature in hand.
function CreatureService.finishReveal(player: Player, uid: string)
	local session, root = context.getSession(player), context.getRoot(player)
	if session and session.Pen and root then
		local at = Vector3.new(Hub.ReturnX, GameConfig.getGroundY(Hub.ReturnX) + 3, GameConfig.getLaneZ(session.Pen))
		local character = player.Character :: Model
		character:PivotTo(CFrame.lookAlong(at, -Vector3.xAxis))
	end
	if not hold(player, uid) then
		-- Dead or without a character right now: it is handed over with the next one.
		letGo(player)
		local data = DataManager.get(player)
		if data and find(data, uid) then
			data.Held = uid
		end
	end
	sync(player)
end

-- Takes every model of this player out of the world.
function CreatureService.clear(player: Player)
	local session = context.getSession(player)
	if session then
		-- Leaving mid-reveal: the new creature is in their hands when they return.
		local data, flight = DataManager.get(player), session.InFlight
		if data and flight and find(data, flight.Uid) then
			data.Held = flight.Uid
		end
		for uid in table.clone(session.Models) do
			destroyModel(session, uid)
		end
	end
	relax(player)
	player:SetAttribute("Carrying", false)
end

-- Dev panel and tests: a new creature in the first open slot.
function CreatureService.spawn(player: Player, name: string, tier: string, size: string, mutation: string?): (boolean, string)
	local data, session = DataManager.get(player), context.getSession(player)
	if not data or not session or not session.Pen then
		return false, "No pen yet"
	end
	for slotIndex = 1, Hub.SlotsPerPen do
		if not data.Slots[slotIndex] then
			local pet = {
				Uid = HttpService:GenerateGUID(false), Name = name, Tier = tier, Mutation = mutation or "Normal", Size = size, OneIn = 1,
			}
			data.Slots[slotIndex] = pet
			startEarning(player, slotIndex, pet, nil)
			sync(player)
			return true, `{size} {name} is in slot {slotIndex}`
		end
	end
	return false, "Your pen is full - sell a creature first"
end

return CreatureService
