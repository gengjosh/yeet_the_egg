--!strict
-- GameService: every roll, currency change and distance is decided here.
-- Clients only ask ("I pressed", "I released", "buy this") and draw results.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local TextChatService = game:GetService("TextChatService")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local PetFactory = require(ReplicatedStorage.Modules.PetFactory)
local DataManager = require(ServerScriptService.DataManager)
local DevService = require(ServerScriptService.DevService)
local MapBuilder = require(ServerScriptService.MapBuilder)

local Remotes = ReplicatedStorage.Remotes
local Hub = GameConfig.Hub
local Launch = GameConfig.Launch

local map = MapBuilder.ensure()
local petFolder = Instance.new("Folder")
petFolder.Name = "Pets"
petFolder.Parent = workspace

local rng = Random.new()

type Session = {
	Pen: number?,
	Busy: boolean,
	ChargeStart: number?,
	Carrying: string?, -- Uid of the carried pet
	InFlight: any?, -- { Uid, Distance } of an egg that has not been revealed yet
	PlacedAt: number,
	Models: { [string]: Model },
	Markers: { [string]: Model }, -- on the slots of giants, which stand behind the pen
	Barbell: Model?,
	NextRep: number,
	-- Dev panel only. Never saved.
	InfiniteMoney: boolean,
	Slingshot: number,
	ForceLuck: number?, -- both apply to the next launch, then clear
	ForceTier: string?,
}
local sessions: { [Player]: Session } = {}
local penOwners: { [number]: Player } = {}

-- HELPERS --------------------------------------------------------------------
local function getRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function notify(player: Player, message: string, good: boolean?)
	Remotes.Notify:FireClient(player, message, good == true)
end

local function getIncome(data: any): number
	local total = 0
	for _, pet in data.Slots do
		if pet then
			total += GameConfig.getPetIncome(pet)
		end
	end
	return total
end

local function publish(player: Player)
	local data = DataManager.get(player)
	if not data then
		return
	end
	local strength = GameConfig.getStrength(data.Level, data.StrengthBought)
	player:SetAttribute("Cash", data.Cash)
	player:SetAttribute("Income", getIncome(data))
	player:SetAttribute("Strength", strength)
	player:SetAttribute("Level", data.Level)
	player:SetAttribute("XP", data.XP)
	player:SetAttribute("StrengthBought", data.StrengthBought)
	player:SetAttribute("Rebirths", data.Rebirths)
	player:SetAttribute("Trail", data.Trail)
	player:SetAttribute("OwnedTrails", table.concat(data.OwnedTrails, ","))
	player:SetAttribute("BestDistance", data.BestDistance)

	local stats = player:FindFirstChild("leaderstats")
	if stats then
		(stats:FindFirstChild("Cash") :: IntValue).Value = math.floor(data.Cash);
		(stats:FindFirstChild("Strength") :: IntValue).Value = strength;
		(stats:FindFirstChild("Rebirths") :: IntValue).Value = data.Rebirths
	end
end

-- Prompts are triggered by the client, so check the distance here too.
local function isNear(player: Player, target: BasePart?): boolean
	local root = getRoot(player)
	return root ~= nil and target ~= nil and (root.Position - target.Position).Magnitude <= 22
end

local function getPenModel(index: number): Model
	return map.Pens:FindFirstChild("Pen" .. index) :: Model
end

-- PETS IN THE WORLD ----------------------------------------------------------
local function getPending(data: any, uid: string): (any, number?)
	for index, pet in data.Pending do
		if pet.Uid == uid then
			return pet, index
		end
	end
	return nil, nil
end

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

local pickUpPet: (Player, string) -> ()
local sellPending: (Player, string) -> ()

local function spawnPending(player: Player, pet: any, order: number)
	local session = sessions[player]
	if not session or not session.Pen then
		return
	end
	destroyModel(session, pet.Uid)
	local model = PetFactory.createPet(pet, "Small")
	local z = GameConfig.getLaneZ(session.Pen :: number) + (order - 2) * 7
	PetFactory.placeOnGround(model, CFrame.new(Hub.HatchDropX, GameConfig.getGroundY(Hub.HatchDropX), z) * CFrame.Angles(0, math.rad(90), 0))
	PetFactory.addLabel(model, pet, false)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Pick up"
	prompt.ObjectText = pet.Name
	prompt.HoldDuration = 0.15
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("OwnerUserId", player.UserId)
	prompt:SetAttribute("Kind", "PickUp")
	prompt.Parent = model.PrimaryPart
	CollectionService:AddTag(prompt, "OwnerPrompt")
	prompt.Triggered:Connect(function(who)
		if who == player and isNear(who, model.PrimaryPart) then
			pickUpPet(player, pet.Uid)
		end
	end)

	-- Unwanted pets can be sold on the spot, so a full pen never blocks launching.
	local sell = Instance.new("ProximityPrompt")
	sell.ActionText = "Sell for $" .. GameConfig.format(GameConfig.getSellValue(pet))
	sell.ObjectText = pet.Name
	sell.KeyboardKeyCode = Enum.KeyCode.Q
	sell.GamepadKeyCode = Enum.KeyCode.ButtonY
	sell.HoldDuration = 1.2
	sell.MaxActivationDistance = 11
	sell.RequiresLineOfSight = false
	sell.UIOffset = Vector2.new(0, 84) -- sits under "Pick up"
	sell:SetAttribute("OwnerUserId", player.UserId)
	sell:SetAttribute("Kind", "SellPending")
	sell.Parent = model.PrimaryPart
	CollectionService:AddTag(sell, "OwnerPrompt")
	sell.Triggered:Connect(function(who)
		if who == player and isNear(who, model.PrimaryPart) then
			sellPending(player, pet.Uid)
		end
	end)
	model.Parent = petFolder
	session.Models[pet.Uid] = model
end

local function refreshPending(player: Player)
	local data, session = DataManager.get(player), sessions[player]
	if not data or not session then
		return
	end
	for order, pet in data.Pending do
		local flight = session.InFlight
		if pet.Uid ~= session.Carrying and not (flight and flight.Uid == pet.Uid) then
			spawnPending(player, pet, order)
		end
	end
end

function pickUpPet(player: Player, uid: string)
	local data, session, root = DataManager.get(player), sessions[player], getRoot(player)
	if not data or not session or not root then
		return
	end
	if session.Carrying then
		notify(player, "Your hands are full!")
		return
	end
	local pet = getPending(data, uid)
	if not pet then
		return
	end
	destroyModel(session, uid)
	local model = PetFactory.createPet(pet, "Small")
	PetFactory.addLabel(model, pet, false)
	local primary = model.PrimaryPart :: BasePart
	PetFactory.placeOnGround(model, root.CFrame * CFrame.new(0, 3.2, 0))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = primary
	weld.Parent = primary
	primary.Anchored = false
	model.Parent = petFolder
	session.Models[uid] = model
	session.Carrying = uid
	player:SetAttribute("Carrying", true)
	notify(player, "Carry it to an open slot in your pen!", true)
end

function sellPending(player: Player, uid: string)
	local data, session = DataManager.get(player), sessions[player]
	if not data or not session then
		return
	end
	local flight = session.InFlight
	if session.Carrying == uid or (flight and flight.Uid == uid) then
		return
	end
	local pet, index = getPending(data, uid)
	if not pet then
		return
	end
	table.remove(data.Pending, index)
	local value = GameConfig.getSellValue(pet)
	data.Cash += value
	destroyModel(session, uid)
	refreshPending(player) -- the others shuffle up, leaving room for the next one
	publish(player)
	notify(player, `Sold {pet.Name} for ${GameConfig.format(value)}`, true)
end

local function dropCarried(player: Player)
	local session = sessions[player]
	if session and session.Carrying then
		destroyModel(session, session.Carrying)
		session.Carrying = nil
		player:SetAttribute("Carrying", false)
		refreshPending(player)
	end
end

local FACE_RUNWAY = CFrame.Angles(0, math.rad(-90), 0)

-- Lines the giants up behind the pen, smallest in front, facing the runway.
local function layoutGiants(player: Player)
	local data, session = DataManager.get(player), sessions[player]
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
	local data, session = DataManager.get(player), sessions[player]
	if not session or not session.Pen then
		return
	end
	local slot = getPenModel(session.Pen :: number):FindFirstChild("Slot" .. slotIndex) :: BasePart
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

local function fillSlot(player: Player, data: any, session: Session, slotIndex: number, pet: any)
	data.Slots[slotIndex] = pet
	session.PlacedAt = os.clock()
	showSlot(player, slotIndex, true)
	layoutGiants(player)
	publish(player)
	notify(player, `{pet.Name} is earning ${GameConfig.format(GameConfig.getPetIncome(pet))}/sec!`, true)
end

local function useSlot(player: Player, penIndex: number, slotIndex: number)
	local data, session = DataManager.get(player), sessions[player]
	if not data or not session or session.Pen ~= penIndex then
		return
	end
	if not isNear(player, getPenModel(penIndex):FindFirstChild("Slot" .. slotIndex) :: BasePart?) then
		return
	end
	local placed = data.Slots[slotIndex]
	if placed then
		-- A laggy double tap on "Place" must not sell the pet just placed.
		-- Real sells need a 1.2 second hold, so they always arrive later.
		if os.clock() - session.PlacedAt < 1 then
			return
		end
		data.Slots[slotIndex] = false
		local value = GameConfig.getSellValue(placed)
		data.Cash += value
		destroyModel(session, placed.Uid)
		showSlot(player, slotIndex)
		layoutGiants(player)
		publish(player)
		notify(player, `Sold {placed.Name} for ${GameConfig.format(value)}`, true)
	elseif session.Carrying then
		local pet, index = getPending(data, session.Carrying :: string)
		if not pet then
			return
		end
		table.remove(data.Pending, index)
		destroyModel(session, pet.Uid)
		session.Carrying = nil
		player:SetAttribute("Carrying", false)
		fillSlot(player, data, session, slotIndex, pet)
	end
end

-- PENS -----------------------------------------------------------------------
local function setPenOwner(index: number, player: Player?)
	local pen = getPenModel(index)
	local label = pen:FindFirstChild("OwnerLabel", true) :: TextLabel
	label.Text = if player then player.DisplayName .. "'s Pen" else "Empty Pen"
	for slotIndex = 1, Hub.SlotsPerPen do
		local slot = pen:FindFirstChild("Slot" .. slotIndex) :: BasePart
		local prompt = slot:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt
		prompt:SetAttribute("OwnerUserId", if player then player.UserId else 0)
		prompt:SetAttribute("Kind", "Place")
	end
end

for index = 1, GameConfig.MaxPlayers do
	setPenOwner(index, nil)
	for slotIndex = 1, Hub.SlotsPerPen do
		local slot = getPenModel(index):FindFirstChild("Slot" .. slotIndex) :: BasePart
		local prompt = slot:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt
		prompt.Triggered:Connect(function(who)
			useSlot(who, index, slotIndex)
		end)
	end
end

-- 3-LAYER RNG ----------------------------------------------------------------
local function roll(entries: { any }): any
	local pick = rng:NextNumber()
	for _, entry in entries do
		pick -= entry.Chance
		if pick <= 0 then
			return entry
		end
	end
	return entries[#entries]
end

-- A tier picked in the dev panel. Its odds come from this biome, or from the
-- first biome that has the tier.
local function getForcedTier(name: string, biomeIndex: number, luck: number): any
	for offset = 0, #GameConfig.Biomes do
		for _, entry in GameConfig.getTierOdds(if offset == 0 then biomeIndex else offset, luck) do
			if entry.Name == name then
				return entry
			end
		end
	end
	return nil
end

local function rollPet(biomeIndex: number, luck: number, forcedTier: string?): any
	local tier = (if forcedTier then getForcedTier(forcedTier, biomeIndex, luck) else nil)
		or roll(GameConfig.getTierOdds(biomeIndex, luck))
	local mutation = roll(GameConfig.getLayerOdds(GameConfig.Mutations, luck))
	local size = roll(GameConfig.getLayerOdds(GameConfig.Sizes, luck))
	local names = GameConfig.Pets[tier.Name]
	return {
		Uid = HttpService:GenerateGUID(false),
		Name = names[rng:NextInteger(1, #names)],
		Tier = tier.Name,
		Mutation = mutation.Name,
		Size = size.Name,
		-- True odds of this exact pet, with this player's luck, in this biome.
		OneIn = math.max(1, #names / (tier.Chance * mutation.Chance * size.Chance)),
	}
end

-- LAUNCH ---------------------------------------------------------------------
-- The character stays at the pad while the camera follows the egg, so the lane
-- has to be streamed in ahead of it. Landing first: the hatch happens there.
local function streamFlight(player: Player, total: number, z: number)
	for _, part in { 1, 0.35, 0.7 } do
		local x = total / GameConfig.MetersPerStud * part
		task.spawn(function()
			local ok, problem = pcall(function()
				player:RequestStreamAroundAsync(Vector3.new(x, GameConfig.getGroundY(x), z), 8)
			end)
			if not ok then
				warn("[GameService] Streaming ahead failed: " .. tostring(problem))
			end
		end)
	end
end

Remotes.ChargeStart.OnServerEvent:Connect(function(player: Player)
	local data, session, root = DataManager.get(player), sessions[player], getRoot(player)
	if not data or not session or not root or session.Busy then
		return
	end
	if not session.Pen or session.Carrying or #data.Pending >= GameConfig.MaxPending then
		return -- the client explains why
	end
	if not GameConfig.isOnPad(Hub.LaunchPad, root.Position) then
		return
	end
	-- A new press replaces an old charge the client dropped without a release.
	local startedAt = os.clock()
	if session.ChargeStart and startedAt - session.ChargeStart < 0.1 then
		return
	end
	session.ChargeStart = startedAt
	-- Forget charges whose release never arrives.
	task.delay(Launch.ChargeTime + 2, function()
		if session.ChargeStart == startedAt then
			session.ChargeStart = nil
		end
	end)
end)

Remotes.ChargeRelease.OnServerEvent:Connect(function(player: Player, claimed: unknown)
	local data, session, root = DataManager.get(player), sessions[player], getRoot(player)
	if not data or not session or not session.ChargeStart then
		return
	end
	local measured = (os.clock() - session.ChargeStart) / Launch.ChargeTime
	session.ChargeStart = nil
	if not root or not GameConfig.isOnPad(Hub.LaunchPad, root.Position) then
		return
	end
	-- The client's timing is used only while it agrees with the server clock,
	-- so ping doesn't ruin good throws but the value can't be invented.
	local charge = measured
	if type(claimed) == "number" and claimed == claimed and math.abs(claimed - measured) * Launch.ChargeTime <= Launch.ClockTolerance then
		charge = math.max(claimed, 0)
	end

	local grade = GameConfig.gradeCharge(charge)
	local origin = Vector3.new(0, 4, GameConfig.getNearestLaneZ(root.Position.Z)) -- from the nearest slingshot
	if grade.Exploded then
		session.Busy = true
		Remotes.Explode:FireAllClients(player.UserId, root.Position)
		task.delay(1.5, function()
			session.Busy = false
		end)
		return
	end

	local maxDistance = GameConfig.getMaxDistance(GameConfig.getStrength(data.Level, data.StrengthBought), data.Rebirths)
	local first = math.clamp(maxDistance * grade.Multiplier * rng:NextNumber(1 - Launch.Spread, 1 + Launch.Spread), Launch.MinThrow, GameConfig.MaxDistance)
	-- The very first throw is a gift. The best distance records what the player
	-- would have thrown without it, so real throws can still set a new best.
	local isFirst = data.BestDistance == 0 and first < Launch.FirstThrowMin
	local unaided = first
	if isFirst then
		first = rng:NextNumber(Launch.FirstThrowMin, Launch.FirstThrowMax)
	end
	local total = first
	if not isFirst and rng:NextNumber() < Launch.BounceChance then
		total = math.min(first * (1 + rng:NextNumber(Launch.BounceMin, Launch.BounceMax)), GameConfig.MaxDistance)
	end
	local bounced = total > first
	local score = math.floor(if isFirst then unaided else total)
	local flightTime = GameConfig.getFlightTime(first)
	local landTime = flightTime + (if bounced then Launch.BounceTime else 0)

	-- The pet is stored now, so leaving mid-flight can't lose it. Clients learn
	-- nothing about it until landing.
	local luck = GameConfig.getRebirthLuck(data.Rebirths) * grade.Luck * (session.ForceLuck or 1)
	local biomeIndex = GameConfig.getBiomeIndex(total)
	local pet = rollPet(biomeIndex, luck, session.ForceTier)
	session.ForceLuck, session.ForceTier = nil, nil
	table.insert(data.Pending, pet)
	session.InFlight = { Uid = pet.Uid, Distance = score }
	session.Busy = true

	Remotes.Launch:FireAllClients({
		UserId = player.UserId, Origin = origin, Trail = data.Trail,
		Grade = grade.Grade, First = first, Total = total, Bounced = bounced,
		FlightTime = flightTime, Charge = math.min(charge, 1), FirstThrow = isFirst, NewBest = data.BestDistance > 0 and score > data.BestDistance,
	})
	streamFlight(player, total, origin.Z)

	task.delay(landTime, function()
		if sessions[player] ~= session then
			return
		end
		data.BestDistance = math.max(data.BestDistance, score)
		Remotes.Hatch:FireAllClients(player.UserId, pet, biomeIndex)

		if GameConfig.Tiers[pet.Tier].Rank >= GameConfig.AnnounceRank then
			task.delay(1.7, function()
				Remotes.Announce:FireAllClients(player.DisplayName, pet)
			end)
		end
		task.wait(Launch.RevealTime)
		if sessions[player] == session then
			session.Busy = false
			session.InFlight = nil
			refreshPending(player)
			publish(player)
		end
	end)
end)

-- SHOP -----------------------------------------------------------------------
Remotes.Purchase.OnServerInvoke = function(player: Player, kind: unknown, id: unknown): (boolean, string)
	local data, session = DataManager.get(player), sessions[player]
	if not data or not session then
		return false, "Still loading..."
	end
	local free = session.InfiniteMoney -- a dev switch: prices are skipped, not paid
	if kind == "Strength" then
		local cost = GameConfig.getStrengthCost(data.StrengthBought)
		if not free then
			if data.Cash < cost then
				return false, "Not enough cash!"
			end
			data.Cash -= cost
		end
		data.StrengthBought += 1
		publish(player)
		return true, `+{GameConfig.StrengthPerLevel} Strength!`
	elseif kind == "Trail" and type(id) == "string" then
		local trail = GameConfig.getTrail(id)
		if trail.Id ~= id then
			return false, "Unknown trail"
		end
		if not table.find(data.OwnedTrails, id) then
			if not free then
				if data.Cash < trail.Cost then
					return false, "Not enough cash!"
				end
				data.Cash -= trail.Cost
			end
			table.insert(data.OwnedTrails, id)
		end
		data.Trail = id
		publish(player)
		return true, trail.Name .. " equipped!"
	elseif kind == "Rebirth" then
		local cost = GameConfig.getRebirthCost(data.Rebirths)
		local needed = GameConfig.getRebirthStrength(data.Rebirths)
		if GameConfig.getStrength(data.Level, data.StrengthBought) < needed then
			return false, `You need {needed} Strength!`
		elseif not free and data.Cash < cost then
			return false, "Not enough cash!"
		end
		data.Rebirths += 1
		data.Cash = if free then data.Cash else 0
		data.Level, data.XP, data.StrengthBought = 1, 0, 0
		publish(player)
		return true, "REBORN! Luck and Distance up forever!"
	end
	return false, "Unknown purchase"
end

-- TRAINING -------------------------------------------------------------------
-- The middle of the giant dumbbell and the way it leans, from tools/models/training_pad.py.
local DUMBBELL = CFrame.fromMatrix(Vector3.new(0, 9.254, 17.109), Vector3.new(0, math.cos(math.rad(16)), math.sin(math.rad(16))), Vector3.xAxis)
local CURL_SCALE = 0.42
local function setTraining(player: Player, session: Session, root: BasePart?)
	if root and not session.Barbell then
		local barbell = Instance.new("Model")
		barbell.Name = "CurlBar"
		local bar = Instance.new("Part")
		bar.Name = "Bar"
		bar.Size = Vector3.new(6, 0.35, 0.35)
		bar.Color = Color3.fromRGB(210, 215, 230)
		bar.Material = Enum.Material.Metal
		bar.CanCollide, bar.Massless = false, true
		bar.CFrame = root.CFrame
		bar.Parent = barbell
		barbell.PrimaryPart = bar
		-- A small copy of the training pad's giant dumbbell, laid on its side. It
		-- hides the plain bar; without it, build two plates.
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local pads = assets and assets:FindFirstChild("Pads")
		local template = pads and pads:FindFirstChild("TrainingPad")
		local light = template and template:FindFirstChild("FeatureWeightLight")
		if template then
			bar.Transparency = 1
			for _, name in { "FeatureWeightLow", "FeatureWeight", "FeatureWeightLight", "FeatureBar", "FeatureGrip" } do
				local item = template:FindFirstChild(name)
				if item and item:IsA("BasePart") then
					local copy = item:Clone()
					copy.Size = item.Size * CURL_SCALE
					copy.Anchored, copy.CanCollide, copy.Massless = false, false, true
					if name == "FeatureWeightLow" and light and light:IsA("BasePart") then
						copy.Color = light.Color -- the same tone at both ends
					end
					local offset = DUMBBELL:ToObjectSpace(item.CFrame)
					local weld = Instance.new("Weld")
					weld.Part0, weld.Part1 = bar, copy
					weld.C0 = offset.Rotation + offset.Position * CURL_SCALE
					copy.CFrame = bar.CFrame * weld.C0
					weld.Parent = copy
					copy.Parent = barbell
				end
			end
		end
		for _, side in if template then {} else { -1, 1 } do
			local plate = Instance.new("Part")
			plate.Size = Vector3.new(0.8, 2.2, 2.2)
			plate.Color = Color3.fromRGB(255, 70, 110)
			plate.CanCollide, plate.Massless = false, true
			plate.CFrame = bar.CFrame * CFrame.new(2.7 * side, 0, 0)
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = bar, plate
			weld.Parent = plate
			plate.Parent = barbell
		end
		local grip = Instance.new("Weld")
		grip.Name = "Grip"
		grip.Part0, grip.Part1 = root, bar
		grip.C0 = CFrame.new(0, 0, -1.6)
		grip.Parent = bar
		CollectionService:AddTag(grip, "CurlGrip") -- clients animate the lift
		barbell.Parent = player.Character
		session.Barbell = barbell

		-- Hands follow the bar (R15 avatars).
		local character = player.Character :: Model
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		for side, x in { Left = -0.8, Right = 0.8 } do
			local hand, arm = character:FindFirstChild(side .. "Hand"), character:FindFirstChild(side .. "UpperArm")
			if humanoid and hand and arm then
				local target = Instance.new("Attachment")
				target.Position = Vector3.new(x, 0, 0)
				target.Parent = bar
				local ik = Instance.new("IKControl")
				ik.Type = Enum.IKControlType.Position
				ik.ChainRoot, ik.EndEffector, ik.Target = arm, hand, target
				ik.Parent = humanoid
				barbell.Destroying:Once(function()
					ik:Destroy()
				end)
			end
		end
	elseif not root and session.Barbell then
		(session.Barbell :: Model):Destroy()
		session.Barbell = nil
	end
	player:SetAttribute("Training", root ~= nil)
end

local function trainStep(player: Player, session: Session, now: number)
	local data, root = DataManager.get(player), getRoot(player)
	if not data then
		return
	end
	local training = root ~= nil and not session.Carrying and GameConfig.isOnPad(Hub.TrainingPad, (root :: BasePart).Position)
	if not training then
		if session.Barbell then
			setTraining(player, session, nil)
		end
		return
	end
	if not session.Barbell then
		setTraining(player, session, root)
		session.NextRep = now + GameConfig.Training.Interval
		return
	end
	if now < session.NextRep then
		return
	end
	session.NextRep = now + GameConfig.Training.Interval
	local gained = GameConfig.Training.BaseXP * GameConfig.getTrail(data.Trail).XP
	data.XP += gained
	local levels = 0
	while data.XP >= GameConfig.getXPNeeded(data.Level) do
		data.XP -= GameConfig.getXPNeeded(data.Level)
		data.Level += 1
		levels += 1
	end
	publish(player)
	Remotes.Rep:FireClient(player, gained, levels)
end

local function payIncome(player: Player)
	local data = DataManager.get(player)
	local income = if data then getIncome(data) else 0
	if income > 0 then
		data.Cash += income
		publish(player)
	end
end

-- Each step runs in its own thread, so one player's error can't stop the loop.
task.spawn(function()
	local nextPay = os.clock() + 1
	while true do
		task.wait(0.1)
		local now = os.clock()
		for player, session in sessions do
			task.spawn(trainStep, player, session, now)
		end
		if now >= nextPay then
			nextPay += 1
			for player in sessions do
				task.spawn(payIncome, player)
			end
		end
	end
end)

-- PLAYERS --------------------------------------------------------------------
local function resetCharacter(player: Player)
	local session = sessions[player]
	if session then
		session.ChargeStart = nil
		setTraining(player, session, nil)
		dropCarried(player)
	end
end

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	humanoid.Died:Connect(function()
		resetCharacter(player)
	end)
end

-- Gives the player the first free pen, if there is one.
local function claimPen(player: Player): boolean
	local session = sessions[player]
	for index = 1, GameConfig.MaxPlayers do
		if session and not session.Pen and not penOwners[index] then
			penOwners[index] = player
			session.Pen = index
			player:SetAttribute("Pen", index)
			setPenOwner(index, player)
			for slotIndex = 1, Hub.SlotsPerPen do
				showSlot(player, slotIndex)
			end
			layoutGiants(player)
			refreshPending(player)
			return true
		end
	end
	return false
end

local function onPlayer(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Cash", "Strength", "Rebirths" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player

	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	-- Covers characters removed without dying (LoadCharacter, falling out).
	player.CharacterRemoving:Connect(function()
		resetCharacter(player)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end

	local data = DataManager.load(player)
	if not data then
		return
	end
	local session: Session = { Pen = nil, Busy = false, ChargeStart = nil, Carrying = nil, InFlight = nil, PlacedAt = 0, Models = {}, Markers = {}, Barbell = nil, NextRep = 0, InfiniteMoney = false, Slingshot = 1, ForceLuck = nil, ForceTier = nil }
	sessions[player] = session
	player:SetAttribute("Pen", 0)
	player:SetAttribute("Carrying", false)
	if not claimPen(player) then
		notify(player, "All 5 pens are taken - you'll get the next free one!")
	end

	if data.LastSeen > 0 then
		local away = math.clamp(os.time() - data.LastSeen, 0, GameConfig.Offline.MaxSeconds)
		local earned = math.floor(getIncome(data) * away * GameConfig.Offline.Rate)
		if earned > 0 then
			data.Cash += earned
			notify(player, `Welcome back! Your pets earned ${GameConfig.format(earned)} while you were away`, true)
		end
	end
	publish(player)
	player:SetAttribute("Loaded", true)
	if DataManager.loadFailed(player) then
		notify(player, "Your save could not be loaded. Progress now won't be kept - please rejoin!")
	end
end

local function onLeave(player: Player)
	local session = sessions[player]
	sessions[player] = nil
	if session then
		local data, flight = DataManager.get(player), session.InFlight
		if data and flight then
			data.BestDistance = math.max(data.BestDistance, flight.Distance)
		end
		for uid in table.clone(session.Models) do
			destroyModel(session, uid)
		end
		if session.Pen then
			penOwners[session.Pen :: number] = nil
			setPenOwner(session.Pen :: number, nil)
			-- Someone may be waiting for a pen.
			for waiting, other in sessions do
				if not other.Pen and claimPen(waiting) then
					publish(waiting)
					notify(waiting, "A pen opened up - it's yours!", true)
					break
				end
			end
		end
	end
	DataManager.release(player)
end

-- DEV PANEL ------------------------------------------------------------------
-- Puts a new pet straight into the first open slot.
local function spawnPet(player: Player, name: string, tier: string, size: string, mutation: string?): (boolean, string)
	local data, session = DataManager.get(player), sessions[player]
	if not data or not session or not session.Pen then
		return false, "No pen yet"
	end
	for slotIndex = 1, Hub.SlotsPerPen do
		if not data.Slots[slotIndex] then
			fillSlot(player, data, session, slotIndex, {
				Uid = HttpService:GenerateGUID(false), Name = name, Tier = tier, Mutation = mutation or "Normal", Size = size, OneIn = 1,
			})
			return true, `{size} {name} is in slot {slotIndex}`
		end
	end
	return false, "Your pen is full - sell a creature first"
end

local function resetPlayer(player: Player): (boolean, string)
	local data, session = DataManager.get(player), sessions[player]
	if not data or not session then
		return false, "Still loading..."
	elseif session.Busy then
		return false, "Wait for your egg to hatch first"
	end
	setTraining(player, session, nil)
	session.ChargeStart, session.Carrying = nil, nil
	session.InfiniteMoney, session.Slingshot, session.ForceLuck, session.ForceTier = false, 1, nil, nil
	player:SetAttribute("Carrying", false)
	player:SetAttribute("InfiniteMoney", false)
	player:SetAttribute("Slingshot", 1)
	for uid in table.clone(session.Models) do
		destroyModel(session, uid)
	end
	DataManager.reset(player)
	if session.Pen then
		for slotIndex = 1, Hub.SlotsPerPen do
			showSlot(player, slotIndex)
		end
	end
	publish(player)
	return true, "Your data was reset. You're a new player!"
end

DevService.start({
	getSession = function(player: Player): any
		return sessions[player]
	end,
	publish = publish, spawnPet = spawnPet, reset = resetPlayer,
})

-- STUDIO TESTING -------------------------------------------------------------
-- /pet <name or part of it> [size] [mutation]    e.g. /pet hellwing titanic void
-- /pet clear                                     empties your slots
-- Scripts can use ServerStorage.SpawnTestPet:Invoke(player, name, size, mutation).
if RunService:IsStudio() then
	-- The layer's own spelling of a name typed in any case.
	local function matchLayer(layer: { any }, text: string): string?
		for _, item in layer do
			if string.lower(item.Name) == string.lower(text) then
				return item.Name
			end
		end
		return nil
	end

	local function matchPet(text: string): (string?, string?)
		local wanted = string.lower(text)
		local foundName: string?, foundTier: string? = nil, nil
		for _, tier in GameConfig.TierOrder do
			for _, name in GameConfig.Pets[tier] do
				local lower = string.lower(name)
				if lower == wanted then
					return name, tier
				elseif not foundName and string.find(lower, wanted, 1, true) then
					foundName, foundTier = name, tier
				end
			end
		end
		return foundName, foundTier
	end

	local function spawnTestPet(player: Player, text: string, sizeText: string?, mutationText: string?): (boolean, string)
		local data, session = DataManager.get(player), sessions[player]
		if not data or not session or not session.Pen then
			return false, "No pen yet"
		end
		if string.lower(text) == "clear" then
			for slotIndex, pet in data.Slots do
				if pet then
					data.Slots[slotIndex] = false
					destroyModel(session, pet.Uid)
					showSlot(player, slotIndex)
				end
			end
			publish(player)
			return true, "Slots emptied"
		end
		local name, tier = matchPet(text)
		local size = matchLayer(GameConfig.Sizes, sizeText or "Normal")
		local mutation = matchLayer(GameConfig.Mutations, mutationText or "Normal")
		if text == "" or not name then
			return false, `No pet called "{text}"`
		elseif not size then
			return false, `No size called "{sizeText}"`
		elseif not mutation then
			return false, `No mutation called "{mutationText}"`
		end
		return spawnPet(player, name, tier :: string, size, mutation)
	end

	local hook = Instance.new("BindableFunction")
	hook.Name = "SpawnTestPet"
	hook.OnInvoke = spawnTestPet
	hook.Parent = ServerStorage

	local command = Instance.new("TextChatCommand")
	command.Name = "PetTestCommand"
	command.PrimaryAlias = "/pet"
	command.Triggered:Connect(function(source: TextSource, message: string)
		local player = Players:GetPlayerByUserId(source.UserId)
		if not player then
			return
		end
		local words = string.split((string.gsub(message, "^%s*/pet%s*", "")), " ")
		-- Size and mutation come last, in either order. The first word is always
		-- the name, so "golden gryphon" still means the pet.
		local size: string?, mutation: string? = nil, nil
		while #words > 1 do
			local word = words[#words]
			local isSize, isMutation = matchLayer(GameConfig.Sizes, word), matchLayer(GameConfig.Mutations, word)
			if word ~= "" and not isSize and not isMutation then
				break
			end
			size, mutation = size or isSize, mutation or isMutation
			table.remove(words)
		end
		local ok, result = spawnTestPet(player, table.concat(words, " "), size, mutation)
		notify(player, result, ok)
	end)
	command.Parent = TextChatService
end

Players.PlayerAdded:Connect(onPlayer)
Players.PlayerRemoving:Connect(onLeave)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
