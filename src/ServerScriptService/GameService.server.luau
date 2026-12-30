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
local DataManager = require(ServerScriptService.DataManager)
local DevService = require(ServerScriptService.DevService)
local CreatureService = require(ServerScriptService.CreatureService)
local MapBuilder = require(ServerScriptService.MapBuilder)
local MeteorService = require(ServerScriptService.MeteorService)
local PenBuilder = require(ServerScriptService.PenBuilder)
local StationBuilder = require(ServerScriptService.StationBuilder)
local TrainingPadBuilder = require(ServerScriptService.TrainingPadBuilder)

local Remotes = ReplicatedStorage.Remotes
local Hub = GameConfig.Hub
local Launch = GameConfig.Launch

local map = MapBuilder.ensure()
local rng = Random.new()

type Session = {
	Pen: number?,
	Busy: boolean,
	ChargeStart: number?,
	InFlight: any?, -- the egg that has not been revealed yet; see the Launch section
	PlacedAt: number,
	Models: { [string]: Model },
	Barbell: Model?,
	ToldHands: boolean?, -- told that full hands can't train
	NextRep: number,
	-- Dev panel only. Never saved.
	InfiniteMoney: boolean,
	DevSlingshot: string?, -- used instead of the equipped one
	ForceDice: { number }, -- 1 to 6 for each die, 0 rolls it. These four apply to the next launch, then clear
	ForceTier: string?,
	ForceSize: string?,
	ForceSkin: string?,
}
local sessions: { [Player]: Session } = {}
local penOwners: { [number]: Player } = {}
local OTHERS_EFFECTS: { [string]: boolean } = { Full = true, Low = true, Off = true } -- the choices of that setting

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
	return total * GameConfig.getRebirthMoney(data.Rebirths)
end

-- The slingshot in use: the equipped one, unless the dev panel picked another.
local function getSlingshot(player: Player): any
	local data, session = DataManager.get(player), sessions[player]
	return (GameConfig.getSlingshot(session and session.DevSlingshot or data.Slingshot))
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
	player:SetAttribute("OwnedSlingshots", table.concat(data.OwnedSlingshots, ","))
	player:SetAttribute("FastReveal", data.Settings.FastReveal == true)
	player:SetAttribute("ReduceEffects", data.Settings.ReduceEffects == true)
	player:SetAttribute("OthersEffects", if OTHERS_EFFECTS[data.Settings.OthersEffects] then data.Settings.OthersEffects else "Full")
	player:SetAttribute("MusicVolume", data.Settings.MusicVolume or 1) -- older saves have none
	player:SetAttribute("EffectsVolume", data.Settings.EffectsVolume or 1)
	local slingshot = getSlingshot(player)
	local session = sessions[player]
	if session and session.Pen then
		local pen = session.Pen :: number
		PenBuilder.setIncome(pen, getIncome(data))
		PenBuilder.setUpgrade(pen, strength, strength + GameConfig.getStrengthGain(data.StrengthBought), GameConfig.getStrengthCost(data.StrengthBought))
		if player:GetAttribute("Slingshot") ~= slingshot.Id or player:GetAttribute("SlingshotLane") ~= pen then
			StationBuilder.setSlingshot(pen, slingshot.Id)
			player:SetAttribute("SlingshotLane", pen)
		end
	end
	player:SetAttribute("Slingshot", slingshot.Id)
	-- Not while an egg is in the air: a meter that starts again would give its rarity away.
	if session and not session.InFlight then
		for tier, count in data.Luck.Meters do
			player:SetAttribute("Meter_" .. tier, count)
		end
		local names = {}
		for name in data.Luck.Hatched do
			table.insert(names, name)
		end
		table.sort(names)
		player:SetAttribute("HatchedIn", table.concat(names, ","))
	end

	local stats = player:FindFirstChild("leaderstats")
	if stats then
		-- 9e18: about the most an IntValue holds
		(stats:FindFirstChild("Cash") :: IntValue).Value = math.floor(math.min(data.Cash, 9e18));
		(stats:FindFirstChild("Strength") :: IntValue).Value = strength;
		(stats:FindFirstChild("Rebirths") :: IntValue).Value = data.Rebirths
	end
end

-- PENS -----------------------------------------------------------------------
local function setPenOwner(index: number, player: Player?)
	PenBuilder.setOwner(index, player)
	PenBuilder.setIncome(index, 0)
	StationBuilder.setOwner(index, player)
	StationBuilder.setSlingshot(index, GameConfig.Slingshots[1].Id)
	CreatureService.setPenOwner(index, player)
end

-- LUCK ------------------------------------------------------------------------
local function random(): number
	return rng:NextNumber()
end

local function multiply(dice: { number }): number
	local total = 1
	for _, pips in dice do
		total *= pips
	end
	return total
end

-- Rolls the creature, its size and its skin, and counts it on the player's meters. Returns
-- the pet and the odds the reveal shows on the way (GameConfig.getReveal).
-- `forced` is what the dev panel picked for this launch; what is nil gets rolled.
local function rollPet(player: Player, biomeIndex: number, dice: { number }, boost: number, forced: GameConfig.Forced): (any, any)
	if forced.Tier then
		-- Its odds have to come from a biome that has it.
		local rank = GameConfig.Tiers[forced.Tier].Rank
		while GameConfig.Tiers[GameConfig.Biomes[biomeIndex].Loot.First].Rank > rank do
			biomeIndex -= 1
		end
	end
	local data = DataManager.get(player)
	local pet = GameConfig.rollHatch(data.Luck, biomeIndex, multiply(dice) * boost, getIncome(data), random, forced)
	pet.Uid = HttpService:GenerateGUID(false)
	local reveal = GameConfig.getReveal(pet, biomeIndex, #dice, boost)
	pet.OneIn = reveal.Skin
	GameConfig.countHatch(data.Luck, biomeIndex, pet.Tier)
	return pet, reveal
end

-- LAUNCH ---------------------------------------------------------------------
-- The character stays at the pad while the camera follows the egg, so the lane
-- has to be streamed in ahead of it. Landing first: the hatch happens there.
local function streamFlight(player: Player, total: number, z: number)
	for _, part in { 1, 0.35, 0.7 } do
		local x = GameConfig.toX(total) * part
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
	if not session.Pen or CreatureService.isFull(player) then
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
	if data.Held then
		CreatureService.stow(player) -- hands free for the egg; it waits in the backpack
	end
	-- Forget charges whose release never arrives.
	task.delay(Launch.ChargeTime + 2, function()
		if session.ChargeStart == startedAt then
			session.ChargeStart = nil
		end
	end)
end)

-- Ends a launch once: the creature lands in its owner's hands.
local function finishFlight(player: Player, flight: any)
	local data, session = DataManager.get(player), sessions[player]
	if not data or not session or session.InFlight ~= flight then
		return
	end
	session.InFlight, session.Busy = nil, false
	data.BestDistance = math.max(data.BestDistance, flight.Distance)
	data.RarestHatch = math.max(data.RarestHatch, flight.Pet.OneIn)
	CreatureService.finishReveal(player, flight.Uid)
	publish(player)
	if flight.Pet.OneIn >= GameConfig.AnnounceOneIn or GameConfig.Tiers[flight.Pet.Tier].Rank >= GameConfig.AnnounceRank then
		Remotes.Announce:FireAllClients(player.DisplayName, flight.Pet, flight.LandedAt, player.UserId)
	end
end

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
	local origin = Vector3.new(0, 4, GameConfig.getLaneZ(session.Pen or 3)) -- from your own slingshot
	if grade.Exploded then
		session.Busy = true
		Remotes.Explode:FireAllClients(player.UserId, root.Position)
		task.delay(1.5, function()
			session.Busy = false
		end)
		return
	end

	local slingshot = getSlingshot(player)
	local meteor = MeteorService.isActive()
	local maxDistance = GameConfig.getMaxDistance(GameConfig.getStrength(data.Level, data.StrengthBought), data.Rebirths)
		* slingshot.Power * (if meteor then GameConfig.Meteor.Distance else 1)
	local first = math.clamp(maxDistance * grade.Multiplier * rng:NextNumber(1 - Launch.Spread, 1 + Launch.Spread), Launch.MinThrow, GameConfig.MaxDistance)
	-- The very first throw is a gift. The best distance records what the player
	-- would have thrown without it, so real throws can still set a new best.
	local isFirst = data.BestDistance == 0 and first < Launch.FirstThrowMin
	local unaided = first
	if isFirst then
		first = rng:NextNumber(Launch.FirstThrowMin, Launch.FirstThrowMax)
	end
	local bounces = if isFirst then {} else GameConfig.rollBounces(first, random)
	local total = if #bounces > 0 then bounces[#bounces].To else first
	local score = math.floor(if isFirst then unaided else total)
	-- Everything is decided here, before the first frame of the animation. The
	-- creature goes into the save now, so leaving mid-reveal can't lose it.
	local dice = {}
	for index = 1, slingshot.Dice do
		local forced = session.ForceDice[index]
		dice[index] = if forced > 0 then forced else rng:NextInteger(1, 6)
	end
	local boost = if meteor then GameConfig.Meteor.Boost else 1
	local biomeIndex = GameConfig.getBiomeIndex(total)
	local pet, reveal = rollPet(player, biomeIndex, dice, boost, { Tier = session.ForceTier, Size = session.ForceSize, Skin = session.ForceSkin })
	session.ForceDice = table.create(GameConfig.MaxDice, 0)
	session.ForceTier, session.ForceSize, session.ForceSkin = nil, nil, nil
	local isRarest = data.RarestHatch > 0 and pet.OneIn > data.RarestHatch
	table.insert(data.Backpack, pet)
	local flight = { Uid = pet.Uid, Pet = pet, Distance = score, At = os.clock(),
		LandedAt = Vector3.new(GameConfig.toX(total), GameConfig.getGroundY(GameConfig.toX(total)), origin.Z) }
	session.InFlight = flight
	session.Busy = true

	Remotes.Launch:FireAllClients({
		UserId = player.UserId, Origin = origin, Trail = data.Trail, Slingshot = slingshot.Id,
		Grade = grade.Grade, First = first, Total = total, Bounces = bounces, Meteor = meteor, FlightTime = GameConfig.getFlightTime(first),
		Charge = math.min(charge, 1), FirstThrow = isFirst, NewBest = data.BestDistance > 0 and score > data.BestDistance,
		NewRarest = isRarest, Biome = biomeIndex, Pet = pet, Reveal = reveal, Income = GameConfig.getPetIncome(pet),
		Luck = { Dice = dice, Boost = boost, Total = multiply(dice) * boost },
	})
	streamFlight(player, total, origin.Z)

	task.delay(GameConfig.Reveal.MaxSeconds, finishFlight, player, flight)
end)

-- The client has shown it all. Skipping ahead only skips the show.
Remotes.RevealDone.OnServerEvent:Connect(function(player: Player)
	local session = sessions[player]
	local flight = session and session.InFlight
	if flight then
		task.delay(math.max(GameConfig.Reveal.MinSeconds - (os.clock() - flight.At), 0), finishFlight, player, flight)
	end
end)

Remotes.SetSetting.OnServerEvent:Connect(function(player: Player, name: unknown, value: unknown)
	local data = DataManager.get(player)
	if not data or not sessions[player] then
		return
	elseif (name == "FastReveal" or name == "ReduceEffects") and type(value) == "boolean" then
		data.Settings[name] = value
		publish(player)
	elseif name == "OthersEffects" and type(value) == "string" and OTHERS_EFFECTS[value] then
		data.Settings[name] = value
		publish(player)
	elseif (name == "MusicVolume" or name == "EffectsVolume") and type(value) == "number" and value == value then
		data.Settings[name] = math.clamp(value, 0, 1)
		publish(player)
	end
end)

-- SHOP -----------------------------------------------------------------------
local function purchase(player: Player, kind: unknown, id: unknown): (boolean, string)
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
		local gain = GameConfig.getStrengthGain(data.StrengthBought)
		data.StrengthBought += 1
		publish(player)
		return true, `+{gain} Strength!`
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
	elseif kind == "Slingshot" and type(id) == "string" then
		local slingshot = GameConfig.getSlingshot(id)
		if slingshot.Id ~= id then
			return false, "Unknown slingshot"
		end
		if not table.find(data.OwnedSlingshots, id) then
			if not free then
				if data.Cash < slingshot.Cost then
					return false, "Not enough cash!"
				end
				data.Cash -= slingshot.Cost
			end
			table.insert(data.OwnedSlingshots, id)
		end
		data.Slingshot = id
		session.DevSlingshot = nil
		publish(player)
		return true, slingshot.Name .. " slingshot equipped!"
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
		return true, "REBORN! Money and Distance up forever!"
	end
	return false, "Unknown purchase"
end
Remotes.Purchase.OnServerInvoke = purchase

PenBuilder.onUpgrade = function(player: Player)
	local ok, message = purchase(player, "Strength", nil)
	notify(player, message, ok)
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
		if template then
			bar.Transparency = 1
			for _, name in { "FeatureWeightLow", "FeatureWeight", "FeatureWeightLight", "FeatureBar", "FeatureGrip" } do
				local item = template:FindFirstChild(name)
				if item and item:IsA("BasePart") then
					local copy = item:Clone()
					copy.Size = item.Size * CURL_SCALE
					-- Its ends share one tone
					copy.Color = TrainingPadBuilder.FeatureColors[if name == "FeatureWeightLow" then "FeatureWeightLight" else name]
					copy.Anchored, copy.CanCollide, copy.Massless = false, false, true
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
	local onPad = root ~= nil and GameConfig.isOnPad(Hub.TrainingPad, (root :: BasePart).Position)
	local training = onPad and not data.Held
	if onPad and data.Held and not session.ToldHands then
		notify(player, "Your hands are full! Place your creature or put it in your backpack to train.")
	end
	session.ToldHands = onPad and data.Held ~= false -- once per visit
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
		CreatureService.onCharacterGone(player)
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
	character:WaitForChild("HumanoidRootPart", 10)
	CreatureService.onCharacter(player)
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
			CreatureService.showPen(player)
			CreatureService.onCharacter(player)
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
	local session: Session = { Pen = nil, Busy = false, ChargeStart = nil, InFlight = nil, PlacedAt = 0, Models = {}, Barbell = nil, NextRep = 0, InfiniteMoney = false, DevSlingshot = nil, ForceDice = table.create(GameConfig.MaxDice, 0), ForceTier = nil, ForceSize = nil, ForceSkin = nil }
	sessions[player] = session
	player:SetAttribute("Pen", 0)
	player:SetAttribute("Carrying", false)
	if not claimPen(player) then
		notify(player, "All 5 pens are taken - you'll get the next free one!")
		CreatureService.sync(player) -- the backpack works without a pen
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

-- Leaving mid-hatch: what the egg already won still counts.
local function landFlight(player: Player, session: Session)
	local data, flight = DataManager.get(player), session.InFlight
	if data and flight then
		data.BestDistance = math.max(data.BestDistance, flight.Distance)
		data.RarestHatch = math.max(data.RarestHatch, flight.Pet.OneIn)
	end
end
DataManager.beforeRelease = function(player: Player)
	local session = sessions[player]
	if session then
		CreatureService.clear(player) -- puts the new creature in their hands
		landFlight(player, session)
	end
end

local function onLeave(player: Player)
	local session = sessions[player]
	if session then
		CreatureService.clear(player) -- models only: the save still names what was held
	end
	sessions[player] = nil
	if session then
		landFlight(player, session)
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
local function resetPlayer(player: Player): (boolean, string)
	local data, session = DataManager.get(player), sessions[player]
	if not data or not session then
		return false, "Still loading..."
	elseif session.Busy then
		return false, "Wait for your egg to hatch first"
	end
	setTraining(player, session, nil)
	session.ChargeStart = nil
	session.InfiniteMoney, session.DevSlingshot = false, nil
	session.ForceDice = table.create(GameConfig.MaxDice, 0)
	session.ForceTier, session.ForceSize, session.ForceSkin = nil, nil, nil
	player:SetAttribute("InfiniteMoney", false)
	CreatureService.clear(player)
	DataManager.reset(player)
	if session.Pen then
		CreatureService.showPen(player)
	else
		CreatureService.sync(player)
	end
	publish(player)
	return true, "Your data was reset. You're a new player!"
end

DevService.start({
	getSession = function(player: Player): any
		return sessions[player]
	end,
	publish = publish, spawnPet = CreatureService.spawn, reset = resetPlayer,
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
				end
			end
			CreatureService.clear(player)
			CreatureService.showPen(player)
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
		return CreatureService.spawn(player, name, tier :: string, size, mutation)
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

MeteorService.start()
CreatureService.start({
	getSession = function(player: Player): any
		return sessions[player]
	end,
	getRoot = getRoot, publish = publish, notify = notify,
})
for index = 1, GameConfig.MaxPlayers do
	setPenOwner(index, nil)
end

Players.PlayerAdded:Connect(onPlayer)
Players.PlayerRemoving:Connect(onLeave)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
