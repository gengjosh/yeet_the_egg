--!strict
-- DataManager: loads, caches and saves player data.
-- If a load fails, that player's data is never written back, so a DataStore
-- outage can't wipe a save. A small lock inside the save keeps two servers from
-- using it at once.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local GameConfig = require(game:GetService("ReplicatedStorage").Modules.GameConfig)

local DataManager = {}

-- Called right before the last save, so an egg still in the air counts. A closing
-- server may save before it says that the player left.
DataManager.beforeRelease = nil :: ((player: Player, data: any) -> ())?

local STORE_NAME = "PlayerData_v1"
local RETRIES = 4
local AUTOSAVE_SECONDS = 120
local LOCK_WAIT = 20 -- seconds to wait for another session before taking over
local LOCK_STALE = 300 -- a lock not refreshed for this long was left by a crash

local store: DataStore? = nil
local cache: { [Player]: any } = {}
local canSave: { [Player]: boolean } = {}
local lockIds: { [Player]: string } = {}
local writing: { [Player]: boolean } = {}

do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[DataManager] Saving is off (place not published yet): " .. tostring(result))
	end
end

local function newData(): any
	local slots = {}
	for index = 1, GameConfig.Hub.SlotsPerPen do
		slots[index] = false
	end
	return {
		Cash = 0, Level = 1, XP = 0, StrengthBought = 0, Rebirths = 0,
		Trail = "Basic", OwnedTrails = { "Basic" }, BestDistance = 0,
		RarestHatch = 0, -- the highest "1 in" ever hatched
		Slots = slots, -- pets earning in the pen (false = empty)
		Backpack = {}, -- creatures not in the pen. The held one stays in here too
		Held = false, -- Uid of the creature in the player's hands, or false
		Slingshot = "Wooden", OwnedSlingshots = { "Wooden" },
		Settings = { FastReveal = false, ReduceEffects = false, OthersEffects = "Full", MusicVolume = 1, EffectsVolume = 1 },
		LastSeen = 0,
		Luck = GameConfig.newLuck(math.random), -- the Lucky Meter, the lucky throw and first hatches
	}
end

-- A save from before the Lucky Meter gets a new one, with its lucky throw still to come.
-- Damaged numbers start again; what is fine stays.
local function readLuck(saved: any): any
	local luck = GameConfig.newLuck(math.random)
	if type(saved) ~= "table" then
		return luck
	end
	local function count(value: any, default: number): number
		return if type(value) == "number" and value >= 0 and value < math.huge then math.floor(value) else default
	end
	luck.Throws = count(saved.Throws, 0)
	if type(saved.LuckyAt) == "number" and saved.LuckyAt <= GameConfig.LuckyThrow.To then
		luck.LuckyAt = count(saved.LuckyAt, luck.LuckyAt)
	end
	luck.LuckyDone = saved.LuckyDone == true
	for tier in luck.Meters do
		luck.Meters[tier] = count(if type(saved.Meters) == "table" then saved.Meters[tier] else nil, 0)
	end
	for _, biome in GameConfig.Biomes do
		if type(saved.Hatched) == "table" and saved.Hatched[biome.Name] == true then
			luck.Hatched[biome.Name] = true
		end
	end
	return luck
end

-- A value of the wrong kind becomes that of a new save; what is fine stays.
local function repair(data: any)
	local fresh = newData()
	for key, default in fresh do
		local value = data[key]
		if type(default) == "number" then
			if type(value) ~= "number" or value ~= value or value < default or value == math.huge then
				data[key] = default
			end
		elseif type(default) == "string" and type(value) ~= "string" then
			data[key] = default
		end
	end
	for key, first in { OwnedTrails = "Basic", OwnedSlingshots = "Wooden" } do
		local owned = { first }
		for _, id in if type(data[key]) == "table" then data[key] else {} do
			if type(id) == "string" and not table.find(owned, id) then
				table.insert(owned, id)
			end
		end
		data[key] = owned
	end
	local settings = if type(data.Settings) == "table" then data.Settings else {}
	for name, default in fresh.Settings do
		if settings[name] ~= nil and type(settings[name]) ~= type(default) then
			settings[name] = default
		end
	end
	data.Settings = settings
end

-- Brings a save from an older version up to date. Runs on every load.
-- Version 1 kept hatched creatures in Pending, on the ground by the launch pad.
-- Damaged entries must never stop a player from loading.
local function migrate(data: any, saved: any)
	local known: { [string]: boolean } = {}
	-- A creature we can use, seen for the first time. Two copies share a Uid.
	local function check(pet: any): any
		if type(pet) ~= "table" or type(pet.Name) ~= "string" then
			return nil
		end
		if not GameConfig.Tiers[pet.Tier] then
			pet.Tier = "Common"
		end
		if type(pet.Size) ~= "string" then
			pet.Size = "Normal"
		end
		if type(pet.Mutation) ~= "string" then
			pet.Mutation = "Normal"
		end
		if type(pet.OneIn) ~= "number" then
			pet.OneIn = 1
		end
		if type(pet.Uid) ~= "string" then
			pet.Uid = HttpService:GenerateGUID(false)
		elseif known[pet.Uid] then
			return nil
		end
		known[pet.Uid] = true
		if pet.Biome ~= nil and not GameConfig.Biomes[pet.Biome] then
			pet.Biome = nil
		end
		return pet
	end
	repair(data)
	if saved.Luck == nil then
		data.StrengthBought = GameConfig.convertStrength(data.StrengthBought) -- a save from before the smaller upgrades
	end
	data.Luck = readLuck(saved.Luck)
	local slots, backpack = {}, {}
	local function keep(pet: any)
		local good = check(pet)
		if good then
			table.insert(backpack, good)
		end
	end
	local count = GameConfig.Hub.SlotsPerPen
	if type(data.Slots) ~= "table" then
		data.Slots = {}
	end
	-- A pen that holds too many keeps its best earners; the rest go to the
	-- backpack, even past its limit. Nothing is ever thrown away.
	local penned: { any } = {}
	for index, pet in data.Slots do
		local good = check(pet)
		if good then
			table.insert(penned, { Pet = good, Index = tonumber(index) or math.huge, Income = GameConfig.getPetIncome(good) })
		end
	end
	table.sort(penned, function(a, b)
		if a.Income ~= b.Income then
			return a.Income > b.Income
		end
		return a.Index < b.Index
	end)
	for index = 1, count do
		slots[index] = false
	end
	local homeless = {}
	for order, entry in penned do
		if order > count then
			table.insert(backpack, entry.Pet)
		elseif slots[entry.Index] == false then
			slots[entry.Index] = entry.Pet
		else
			table.insert(homeless, entry.Pet) -- its slot number no longer exists
		end
	end
	for _, pet in homeless do
		slots[table.find(slots, false) :: number] = pet
	end
	for _, list in { data.Backpack, saved.Pending } :: { any } do
		if type(list) == "table" then
			for _, pet in list do
				keep(pet)
			end
		end
	end
	data.Slots, data.Backpack = slots, backpack
	if data.Held then
		local found = false
		for _, pet in data.Backpack do
			found = found or pet.Uid == data.Held
		end
		data.Held = if found then data.Held else false
	end
end

local function keyFor(player: Player): string
	return "User_" .. player.UserId
end

local function withRetries(label: string, callback: () -> any): (boolean, any)
	local result
	for attempt = 1, RETRIES do
		local ok
		ok, result = pcall(callback)
		if ok then
			return true, result
		end
		if attempt < RETRIES then
			task.wait(2 ^ (attempt - 1) * 0.5)
		end
	end
	warn(`[DataManager] {label} failed: {result}`)
	return false, result
end

-- Claims the save for this session. Waits while another session still holds it,
-- so a quick server hop never reads a save that is about to change.
local function claim(player: Player, id: string): (boolean, any)
	local giveUpAt = os.clock() + LOCK_WAIT
	while true do
		local held = false
		local ok, saved = withRetries("Load " .. player.UserId, function()
			return (store :: DataStore):UpdateAsync(keyFor(player), function(old: any)
				held = false
				local current = if type(old) == "table" then old else {}
				local lock = current.Lock
				if lock and lock.Id ~= id and os.time() - lock.Time < LOCK_STALE and os.clock() < giveUpAt then
					held = true
					return nil, nil
				end
				current.Lock = { Id = id, Time = os.time() }
				return current, { player.UserId }
			end)
		end)
		if not ok then
			return false, nil
		elseif not held then
			return true, saved
		elseif player.Parent == nil then
			return false, nil
		end
		task.wait(3)
	end
end

-- Gives up a claim without touching the saved progress.
local function unclaim(player: Player, id: string)
	withRetries("Unlock " .. player.UserId, function()
		return (store :: DataStore):UpdateAsync(keyFor(player), function(old: any)
			if type(old) ~= "table" or not old.Lock or old.Lock.Id ~= id then
				return nil, nil
			end
			old.Lock = nil
			return old, { player.UserId }
		end)
	end)
end

function DataManager.load(player: Player): any
	local data = newData()
	local id = HttpService:GenerateGUID(false)
	local ok: boolean, saved: any = false, nil
	if store then
		ok, saved = claim(player, id)
		if ok and type(saved) == "table" then
			for key in data do
				if saved[key] ~= nil then
					data[key] = saved[key]
				end
			end
			migrate(data, saved)
		end
	end
	if player.Parent == nil then
		if ok then
			unclaim(player, id)
		end
		return nil
	end
	if store then
		canSave[player] = ok
	end
	lockIds[player] = id
	cache[player] = data
	return data
end

function DataManager.get(player: Player): any
	return cache[player]
end

-- Back to a brand new save. The same table is kept, because running code holds
-- on to it. Written straight away, under the lock this session already has.
function DataManager.reset(player: Player)
	local data = cache[player]
	if data then
		table.clear(data)
		for key, value in newData() do
			data[key] = value
		end
		task.spawn(DataManager.save, player)
	end
end

function DataManager.isSaving(player: Player): boolean
	return canSave[player] == true
end

-- True only when saving works in general but this player's load failed.
function DataManager.loadFailed(player: Player): boolean
	return canSave[player] == false
end

-- final also gives up the session lock.
function DataManager.save(player: Player, final: boolean?): boolean
	-- One write at a time per player, so an older one can't land last.
	while writing[player] do
		task.wait()
	end
	local data, id = cache[player], lockIds[player]
	if not data or not store or not canSave[player] then
		return false
	end
	writing[player] = true
	data.LastSeen = os.time()
	local lost = false
	local ok = withRetries("Save " .. player.UserId, function()
		return (store :: DataStore):UpdateAsync(keyFor(player), function(old: any)
			lost = false
			if type(old) == "table" then
				-- Another session owns the save, or has already written a newer one.
				local lock = old.Lock
				if lock then
					lost = lock.Id ~= id
				else
					lost = (old.LastSeen or 0) > data.LastSeen
				end
				if lost then
					return nil, nil
				end
			end
			local copy = table.clone(data)
			copy.Lock = if final then nil else { Id = id, Time = os.time() }
			return copy, { player.UserId }
		end)
	end)
	writing[player] = nil
	if ok and lost then
		canSave[player] = false
		warn(`[DataManager] {player.UserId} is loaded in a newer session; this one no longer saves`)
	end
	return ok and not lost
end

-- Safe to call twice: the second call waits, then finds nothing to save.
function DataManager.release(player: Player)
	if DataManager.beforeRelease and cache[player] then
		DataManager.beforeRelease(player, cache[player])
	end
	DataManager.save(player, true)
	cache[player] = nil
	canSave[player] = nil
	lockIds[player] = nil
end

task.spawn(function()
	while true do
		task.wait(AUTOSAVE_SECONDS)
		for _, player in Players:GetPlayers() do
			task.spawn(DataManager.save, player)
		end
	end
end)

game:BindToClose(function()
	local pending = 0
	for player in cache do
		pending += 1
		task.spawn(function()
			DataManager.release(player)
			pending -= 1
		end)
	end
	local deadline = os.clock() + (if RunService:IsStudio() then 3 else 25)
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)

-- For tests: what a save from an older version turns into.
function DataManager.upgrade(saved: any): any
	local data = newData()
	for key in data do
		if saved[key] ~= nil then
			data[key] = saved[key]
		end
	end
	migrate(data, saved)
	return data
end

return DataManager
