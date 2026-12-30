--!strict
-- CreatureService: every creature in the world outside the reveal. Decides what
-- a player holds, what is in the backpack and what lives in the pen.
-- All creatures that aren't in the pen are in data.Backpack, the held one too:
-- data.Held only names it. So leaving at any moment can't lose one.
-- A slot is only a place in the save (data.Slots, 10 long). Where a creature in
-- the pen walks is worked out by each client (PenLife); here it just has a home.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local PetFactory = require(ReplicatedStorage.Modules.PetFactory)
local DataManager = require(ServerScriptService.DataManager)
local PenBuilder = require(ServerScriptService.PenBuilder)

local Remotes = ReplicatedStorage.Remotes
local Hub = GameConfig.Hub

local CreatureService = {}

-- Given by GameService. Session fields used here: Pen, InFlight, Busy,
-- ChargeStart, PlacedAt and Models.
type Session = any
export type Context = {
	getSession: (Player) -> Session?,
	getRoot: (Player) -> BasePart?,
	publish: (Player) -> (),
	notify: (Player, string, boolean?) -> (),
}
local context: Context = nil :: any
local petFolder = Instance.new("Folder")
petFolder.Name = "Pets"
petFolder.Parent = workspace

-- The giants on the field behind the pens, everybody's, by Uid. X and Z are the
-- middle of the ground they cover. Row is the place they are drawn to.
type Giant = { Model: Model, Pen: number, Height: number, Reach: number, Half: number, X: number?, Z: number?, RowX: number, RowZ: number }
local field: { [string]: Giant } = {}

local function destroyModel(session: Session, uid: string)
	local model = session.Models[uid]
	if model then
		model:Destroy()
		session.Models[uid] = nil
		field[uid] = nil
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

-- The sign shows how many live here.
local function refreshCount(player: Player)
	local data, session = DataManager.get(player), context.getSession(player)
	if data and session and session.Pen then
		local count = 0
		for _, pet in data.Slots do
			if pet then
				count += 1
			end
		end
		PenBuilder.setCount(session.Pen, count)
	end
end

local function findFree(data: any): number?
	for slotIndex = 1, Hub.SlotsPerPen do
		if not data.Slots[slotIndex] then
			return slotIndex
		end
	end
	return nil
end

local function findPenned(data: any, uid: any): (any, number?)
	for slotIndex, pet in data.Slots do
		if pet and pet.Uid == uid then
			return pet, slotIndex
		end
	end
	return nil, nil
end

-- Keeps something this wide inside; one that is too big goes in the middle.
local function keep(at: number, from: number, to: number, half: number): number
	if to - from <= half * 2 then
		return (from + to) / 2
	end
	return math.clamp(at, from + half, to - half)
end

-- Gives every giant a place on the field: behind its own pen, small ones in
-- front and the biggest at the back, spread out so they stand clear of each
-- other as far as there is room. Those already there move as little as possible.
local function spreadGiants()
	local low, high = PenBuilder.getField()
	local list: { Giant } = {}
	for _, giant in field do
		table.insert(list, giant)
	end
	table.sort(list, function(a, b)
		if a.Height ~= b.Height then
			return a.Height < b.Height
		end
		return a.Pen < b.Pen
	end)
	for penIndex = 1, GameConfig.MaxPlayers do
		local length, last = 0, 0
		for _, giant in list do
			if giant.Pen == penIndex then
				giant.RowX = length + giant.Reach -- first how far back, then where
				length += giant.Reach * 2 + Hub.GiantGap
				last = giant.Reach
			end
		end
		local front = high.X - (if penIndex % 2 == 0 then Hub.GiantStagger else 0)
		local room = front - low.X
		local squeeze = if length > room then math.max(room - last, 0) / math.max(length - last, 1) else 1
		for _, giant in list do
			if giant.Pen == penIndex then
				giant.RowX = keep(front - giant.RowX * squeeze, low.X, high.X, giant.Half)
				giant.RowZ = keep(GameConfig.getLaneZ(penIndex), low.Z, high.Z, giant.Half)
				giant.X, giant.Z = giant.X or giant.RowX, giant.Z or giant.RowZ
			end
		end
	end
	for round = 1, 60 do
		local pull = if round <= 40 then 0.04 else 0 -- first towards their row, then only apart
		for index, a in list do
			for other = index + 1, #list do
				local b = list[other]
				local x, z = (b.X :: number) - (a.X :: number), (b.Z :: number) - (a.Z :: number)
				local need = a.Reach + b.Reach + 3
				local apart = math.sqrt(x * x + z * z)
				if apart < need then
					if apart < 0.1 then
						x, z, apart = -1, 0, 1
					end
					-- The small one gives way more.
					local push = (need - apart) / apart * 0.5
					local share = a.Height / (a.Height + b.Height)
					a.X = (a.X :: number) - x * push * (1 - share)
					a.Z = (a.Z :: number) - z * push * (1 - share)
					b.X = (b.X :: number) + x * push * share
					b.Z = (b.Z :: number) + z * push * share
				end
			end
		end
		for _, giant in list do
			local x, z = giant.X :: number, giant.Z :: number
			giant.X = keep(x + (giant.RowX - x) * pull, low.X, high.X, giant.Half)
			giant.Z = keep(z + (giant.RowZ - z) * pull, low.Z, high.Z, giant.Half)
		end
	end
	for _, giant in list do
		local home = Vector3.new(giant.X :: number, low.Y, giant.Z :: number)
		local model = giant.Model
		local old = model:GetAttribute("Home")
		if not old or (old - home).Magnitude > 2 then
			model:SetAttribute("Home", home) -- it walks there on every client
		end
		if not model.Parent then
			local shift = (model:GetAttribute("Front") :: number) - (model:GetAttribute("Depth") :: number) / 2
			PetFactory.placeOnGround(model, CFrame.new(home - Vector3.new(shift, 0, 0)) * FACE_RUNWAY)
			model.Parent = petFolder
		end
	end
end

-- Builds one creature of the pen. `at` is where it is put down; without it, it
-- gets a square of its own. isNew plays the landing on every client.
-- Call spreadGiants afterwards: it is what puts a giant into the world.
local function showPet(player: Player, slotIndex: number, at: Vector3?, isNew: boolean?)
	local data, session = DataManager.get(player), context.getSession(player)
	local pet = data and data.Slots[slotIndex]
	if not session or not session.Pen or not pet then
		return
	end
	local penIndex = session.Pen :: number
	destroyModel(session, pet.Uid)
	local model = PetFactory.createPet(pet)
	PetFactory.addLabel(model, pet, true)
	local width, depth, height, front = PetFactory.getFootprint(pet)
	-- PenLife reads all of these.
	model:SetAttribute("Uid", pet.Uid)
	model:SetAttribute("OwnerUserId", player.UserId)
	model:SetAttribute("Pen", penIndex)
	model:SetAttribute("Slot", slotIndex)
	model:SetAttribute("Width", width)
	model:SetAttribute("Depth", depth)
	model:SetAttribute("Front", front)
	if isNew then
		model:SetAttribute("PlacedAt", workspace:GetServerTimeNow())
	end
	session.Models[pet.Uid] = model
	if GameConfig.isGiant(pet) then
		local roam = math.clamp(height * 0.25, 7, 11)
		model:SetAttribute("Roam", roam)
		field[pet.Uid] = { Model = model, Pen = penIndex, Height = height, Reach = (width + depth) / 4 * 0.85, Half = math.max(width, depth) / 2, X = nil, Z = nil, RowX = 0, RowZ = 0 }
		return
	end
	local low, high = PenBuilder.getRoom(penIndex)
	local x, z
	if at then
		x, z = at.X, at.Z
	else
		x = low.X + ((slotIndex - 1) % 4 + 0.5) / 4 * (high.X - low.X)
		z = low.Z + (math.floor((slotIndex - 1) / 4) + 0.5) / 3 * (high.Z - low.Z)
	end
	-- It looks at the runway, so its depth lies along X. x and z are its middle.
	x, z = keep(x, low.X, high.X, depth / 2), keep(z, low.Z, high.Z, width / 2)
	PetFactory.placeOnGround(model, CFrame.new(x - (front - depth / 2), low.Y, z) * FACE_RUNWAY)
	model.Parent = petFolder
end

local function sellPet(player: Player, pet: any)
	local data = DataManager.get(player)
	local value = GameConfig.getSellValue(pet)
	data.Cash += value
	context.publish(player)
	context.notify(player, `Sold {pet.Name} for ${GameConfig.format(value)}`, true)
end

-- Shows a creature that was just put into data.Slots.
local function startEarning(player: Player, slotIndex: number, pet: any, old: any, at: Vector3?)
	local session = context.getSession(player) :: Session
	session.PlacedAt = os.clock()
	showPet(player, slotIndex, at, true)
	spreadGiants()
	refreshCount(player)
	context.publish(player)
	local extra = if old then ` {old.Name} is in your backpack` else ""
	context.notify(player, `{pet.Name} is earning ${GameConfig.format(GameConfig.getPetIncome(pet))}/sec!{extra}`, true)
end

-- ACTIONS ------------------------------------------------------------------------
-- What the client may ask for, through Remotes.Creature. Each returns ok, message.
local actions: { [string]: (Player, any, Session, any) -> (boolean, string) } = {}

local PEN_RANGE = 60 -- studs from the middle of the pen. The preview works from a little outside

local function isInFlight(session: any, uid: string): boolean
	return session.InFlight ~= nil and session.InFlight.Uid == uid
end

-- Close enough to touch what lives here. A giant may be far back on the field:
-- for those, being on that side of the pens is enough.
local function isNear(session: any, root: BasePart, pet: any): boolean
	local x, z = root.Position.X - Hub.PenCenterX, root.Position.Z - GameConfig.getLaneZ(session.Pen)
	if x * x + z * z <= PEN_RANGE * PEN_RANGE then
		return true
	end
	return pet ~= nil and GameConfig.isGiant(pet) and x < 0 and math.abs(root.Position.Z) < 130
end

-- A position a client may send. NaN isn't equal to itself.
local function readSpot(value: any): Vector3?
	if typeof(value) == "Vector3" and value == value and value.Magnitude < 1e5 then
		return value
	end
	return nil
end

-- What is in the player's hands, if they are at their pen.
local function getHeld(player: Player, data: any, session: any): (any, number?, string)
	if not session.Pen then
		return nil, nil, "You don't have a pen yet"
	end
	local pet, index = find(data, data.Held)
	local root = context.getRoot(player)
	if not pet or not index or not root or not session.Models[pet.Uid] then
		return nil, nil, "You aren't holding a creature"
	elseif not isNear(session, root, nil) then
		return nil, nil, "Go to your pen first"
	end
	return pet, index, ""
end

-- Puts the held creature into the pen. value: a slot, a position on the floor
-- (Vector3), or nil. A slot that is taken means the first free one.
function actions.Place(player, data, session, value)
	local pet, index, problem = getHeld(player, data, session)
	if not pet or not index then
		return false, problem
	end
	local slotIndex = findFree(data)
	if not slotIndex then
		return false, `Your pen is full ({Hub.SlotsPerPen}/{Hub.SlotsPerPen})! Swap it, sell it or put it in your backpack`
	end
	if type(value) == "number" and data.Slots[value] == false then
		slotIndex = value
	end
	letGo(player)
	-- The save changes in one go, before anything is drawn: a creature is never
	-- in two places, and never in none.
	table.remove(data.Backpack, index)
	data.Slots[slotIndex :: number] = pet
	startEarning(player, slotIndex :: number, pet, nil, readSpot(value))
	return true, ""
end

-- Trades the held creature for one in the pen, which goes to the backpack.
-- value: the Uid of that one, or { Uid, At } to say where the new one stands.
function actions.Swap(player, data, session, value)
	local pet, index, problem = getHeld(player, data, session)
	if not pet or not index then
		return false, problem
	end
	local uid, at = value, nil :: Vector3?
	if type(value) == "table" then
		uid, at = value.Uid, readSpot(value.At)
	end
	local old, slotIndex = findPenned(data, uid)
	if not old or not slotIndex then
		return false, "Pick a creature in your pen"
	end
	letGo(player)
	data.Backpack[index] = old
	data.Slots[slotIndex] = pet
	destroyModel(session, old.Uid)
	startEarning(player, slotIndex, pet, old, at)
	return true, ""
end

-- From the pen into the hands.
function actions.PickUp(player, data, session, uid)
	local pet, slotIndex = findPenned(data, uid)
	local root = context.getRoot(player)
	if not pet or not slotIndex or not root or not session.Pen or session.Busy or session.ChargeStart then
		return false, "You can't pick that up right now"
	elseif data.Held then
		return false, "Your hands are full!"
	elseif #data.Backpack >= GameConfig.MaxBackpack then
		return false, "Your backpack is full! Sell a creature first" -- the held one counts too
	elseif not isNear(session, root, pet) then
		return false, "Get closer first"
	end
	local now = os.clock()
	if now - (lastTake[player] or 0) < TAKE_WAIT then
		return false, "Not so fast!"
	end
	lastTake[player] = now
	data.Slots[slotIndex] = false
	table.insert(data.Backpack, pet)
	destroyModel(session, pet.Uid)
	refreshCount(player)
	context.publish(player)
	if not hold(player, pet.Uid) then
		return true, "It is in your backpack"
	end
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

-- Sells a creature: from the pen, the backpack or the hands.
function actions.Sell(player, data, session, uid)
	if type(uid) ~= "string" or isInFlight(session, uid) then
		return false, "You can't sell that"
	end
	local penned, slotIndex = findPenned(data, uid)
	if penned and slotIndex then
		local root = context.getRoot(player)
		if not root or not session.Pen or not isNear(session, root, penned) then
			return false, "Go to your pen first"
		elseif os.clock() - session.PlacedAt < 1 then
			return false, "Not so fast!" -- a laggy double tap must not sell what it just placed
		end
		data.Slots[slotIndex] = false
		destroyModel(session, uid)
		refreshCount(player)
		sellPet(player, penned)
		return true, ""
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

-- FOR GAMESERVICE ------------------------------------------------------------------
function CreatureService.start(given: Context)
	context = given
end

-- Runs when a pen gets or loses its owner. PenBuilder has cleared its sign.
function CreatureService.setPenOwner(index: number, player: Player?)
	if player then
		PenBuilder.setCount(index, 0)
	end
end

-- Draws the whole pen again: after getting one, or after a data reset.
function CreatureService.showPen(player: Player)
	for slotIndex = 1, Hub.SlotsPerPen do
		showPet(player, slotIndex)
	end
	spreadGiants()
	refreshCount(player)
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

-- Dev panel and tests: a new creature, small or giant, in the first free place.
function CreatureService.spawn(player: Player, name: string, tier: string, size: string, mutation: string?): (boolean, string)
	local data, session = DataManager.get(player), context.getSession(player)
	if not data or not session or not session.Pen then
		return false, "No pen yet"
	end
	local slotIndex = findFree(data)
	if not slotIndex then
		return false, "Your pen is full - sell a creature first"
	end
	local pet = {
		Uid = HttpService:GenerateGUID(false), Name = name, Tier = tier, Mutation = mutation or "Normal", Size = size, OneIn = 1,
	}
	data.Slots[slotIndex] = pet
	startEarning(player, slotIndex, pet, nil)
	sync(player)
	return true, `{size} {name} is in your pen`
end

return CreatureService
