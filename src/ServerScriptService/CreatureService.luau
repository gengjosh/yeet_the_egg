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
	Remotes.Pets:FireClient(player, { Backpack = backpack, Held = data.Held, Slots = data.Slots })
end
CreatureService.sync = sync

-- HOLDING ----------------------------------------------------------------------
local function letGo(player: Player)
	local data, session = DataManager.get(player), context.getSession(player)
	if data and session and data.Held then
		destroyModel(session, data.Held)
		data.Held = false
	end
	player:SetAttribute("Carrying", false)
end

-- Puts a creature from the backpack into the player's hands.
local function hold(player: Player, uid: string): boolean
	local data, session, root = DataManager.get(player), context.getSession(player), context.getRoot(player)
	local pet = data and find(data, uid)
	if not session or not pet or not root or not session.Pen then
		return false
	end
	letGo(player)
	local model = PetFactory.createPet(pet)
	PetFactory.addLabel(model, pet, false)
	local primary = model.PrimaryPart :: BasePart
	PetFactory.placeOnGround(model, root.CFrame * CFrame.new(0, 3.2, 0))
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, primary
	weld.Parent = primary
	primary.Anchored = false
	model.Parent = petFolder
	session.Models[uid] = model
	data.Held = uid
	player:SetAttribute("Carrying", true)
	return true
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
	local prompt = slot:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt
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
		prompt.ActionText = "Sell for $" .. GameConfig.format(GameConfig.getSellValue(pet))
		prompt.ObjectText = pet.Name
		prompt.HoldDuration = 1.2
	else
		prompt.ActionText = "Place pet"
		prompt.ObjectText = "Slot " .. slotIndex
		prompt.HoldDuration = 0.15
	end
	prompt:SetAttribute("Kind", if pet then "Sell" else "Place")
end

local function sellPet(player: Player, pet: any)
	local data = DataManager.get(player)
	local value = GameConfig.getSellValue(pet)
	data.Cash += value
	context.publish(player)
	context.notify(player, `Sold {pet.Name} for ${GameConfig.format(value)}`, true)
end

local function fillSlot(player: Player, slotIndex: number, pet: any)
	local data, session = DataManager.get(player), context.getSession(player) :: Session
	data.Slots[slotIndex] = pet
	session.PlacedAt = os.clock()
	showSlot(player, slotIndex, true)
	layoutGiants(player)
	context.publish(player)
	context.notify(player, `{pet.Name} is earning ${GameConfig.format(GameConfig.getPetIncome(pet))}/sec!`, true)
end

local function emptySlot(player: Player, slotIndex: number): any
	local data, session = DataManager.get(player), context.getSession(player) :: Session
	local pet = data.Slots[slotIndex]
	data.Slots[slotIndex] = false
	destroyModel(session, pet.Uid)
	showSlot(player, slotIndex)
	layoutGiants(player)
	return pet
end

-- ACTIONS ------------------------------------------------------------------------
-- What the client may ask for, through Remotes.Creature. Each returns ok, message.
local actions: { [string]: (Player, any, Session, any) -> (boolean, string) } = {}

local function isSlot(value: any): boolean
	return type(value) == "number" and value % 1 == 0 and value >= 1 and value <= Hub.SlotsPerPen
end

-- Puts the held creature into a slot. A full slot swaps: the old one comes out.
function actions.Place(player, data, session, slotIndex)
	if not isSlot(slotIndex) then
		return false, "Pick a slot"
	elseif not session.Pen then
		return false, "You don't have a pen yet"
	end
	local pet, index = find(data, data.Held)
	if not pet then
		return false, "You aren't holding a creature"
	end
	local old = data.Slots[slotIndex]
	table.remove(data.Backpack, index)
	letGo(player)
	if old then
		table.insert(data.Backpack, emptySlot(player, slotIndex))
	end
	fillSlot(player, slotIndex, pet)
	return true, if old then `{old.Name} is in your backpack` else ""
end

function actions.Stow(player)
	letGo(player)
	return true, "Saved in your backpack"
end

function actions.Take(player, data, session, uid)
	local flight = session.InFlight
	if session.Busy or type(uid) ~= "string" or (flight and flight.Uid == uid) or not find(data, uid) then
		return false, "You can't take that right now"
	end
	return hold(player, uid), ""
end

-- Sells a creature from the backpack, or the held one.
function actions.Sell(player, data, session, uid)
	local flight = session.InFlight
	local pet, index = find(data, uid)
	if type(uid) ~= "string" or not pet or (flight and flight.Uid == uid) then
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

-- PROMPTS on the slots: the keyboard and gamepad way to place and sell.
local function useSlot(player: Player, penIndex: number, slotIndex: number)
	local data, session, root = DataManager.get(player), context.getSession(player), context.getRoot(player)
	local slot = context.getPenModel(penIndex):FindFirstChild("Slot" .. slotIndex) :: BasePart
	if not data or not session or not root or session.Pen ~= penIndex or (root.Position - slot.Position).Magnitude > 24 then
		return
	end
	if not data.Slots[slotIndex] then
		actions.Place(player, data, session, slotIndex)
	elseif os.clock() - session.PlacedAt >= 1 then -- a laggy double tap must not sell what it just placed
		sellPet(player, emptySlot(player, slotIndex))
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
	sync(player)
end

-- A new character: whatever was in the player's hands when they left, died or
-- fell goes back into them.
function CreatureService.onCharacter(player: Player)
	local data, session = DataManager.get(player), context.getSession(player)
	if data and session and data.Held and not session.Models[data.Held] then
		hold(player, data.Held)
	end
	sync(player)
end

-- The character is going away. Held stays named in the save.
function CreatureService.onCharacterGone(player: Player)
	local data, session = DataManager.get(player), context.getSession(player)
	if data and session and data.Held then
		destroyModel(session, data.Held)
	end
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
	hold(player, uid)
	sync(player)
end

-- Takes every model of this player out of the world.
function CreatureService.clear(player: Player)
	local session = context.getSession(player)
	if session then
		for uid in table.clone(session.Models) do
			destroyModel(session, uid)
		end
	end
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
			fillSlot(player, slotIndex, {
				Uid = HttpService:GenerateGUID(false), Name = name, Tier = tier, Mutation = mutation or "Normal", Size = size, OneIn = 1,
			})
			sync(player)
			return true, `{size} {name} is in slot {slotIndex}`
		end
	end
	return false, "Your pen is full - sell a creature first"
end

return CreatureService
