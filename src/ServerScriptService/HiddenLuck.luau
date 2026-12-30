--!strict
-- HiddenLuck: the guarantees behind the hatches. Players don't know they exist, so this file is
-- on the server only: never send its numbers, a counter or a target to a client, and never
-- mention them in a client script. What players see are the base odds in GameConfig; the
-- chance of a rarity or anything better is never below those.
-- The simulator reads this file too (tools/sim).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig: any = require(ReplicatedStorage.Modules.GameConfig)

local HiddenLuck = {}

-- METERS: each has a hidden target, From to To throws, picked again whenever it starts
-- again. So many throws without this rarity or better, and the last of them is certain.
-- Over the last quarter the chance already climbs, by up to Climb. Getting the rarity on
-- the way starts the meter again.
HiddenLuck.Meters = {
	{ Tier = "Rare", From = 7, To = 10 },
	{ Tier = "Epic", From = 30, To = 40 },
	{ Tier = "Legendary", From = 90, To = 120 },
	{ Tier = "Mythic", From = 300, To = 400 },
}
local QUARTER, CLIMB = 0.25, 0.3

-- THE LUCKY THROW: once per player, on a random throw from From to To, at least this
-- rarity and at least this size; and bigger, up to MaxSize, until it earns Worth times
-- what the whole pen earns.
HiddenLuck.LuckyThrow = { From = 8, To = 15, Tier = "Epic", Size = "Big", MaxSize = "Giant", Worth = 0.75 }
-- The first hatch in every biome after the first.
local FIRST_HATCH = "Rare"

local function rankOf(tier: string): number
	return GameConfig.Tiers[tier].Rank
end
-- `random` gives a number from 0 to 1.
local function between(from: number, to: number, random: () -> number): number
	return math.min(from + math.floor(random() * (to - from + 1)), to)
end

-- Saved as data.Luck.
--   Throws    hatches so far          LuckyAt  the throw that is a sure big hatch
--   Meters    { [tier] = throws since the last one that good }
--   Targets   { [tier] = the throw that is certain }
--   Hatched   { [biome's name] = true } once something hatched there
export type Luck = { Throws: number, LuckyAt: number, LuckyDone: boolean, Meters: { [string]: number }, Targets: { [string]: number }, Hatched: { [string]: boolean } }
function HiddenLuck.newLuck(random: () -> number): Luck
	local throw = HiddenLuck.LuckyThrow
	local luck: Luck = { Throws = 0, LuckyAt = between(throw.From, throw.To, random), LuckyDone = false, Meters = {}, Targets = {}, Hatched = {} }
	for _, meter in HiddenLuck.Meters do
		luck.Meters[meter.Tier], luck.Targets[meter.Tier] = 0, between(meter.From, meter.To, random)
	end
	return luck
end

-- From a save. One without it gets a new one, with its lucky throw still to come. Damaged
-- numbers start again; what is fine stays. A count from before the hidden targets carries
-- over and gets a target it has not passed yet.
function HiddenLuck.readLuck(saved: any, random: () -> number): Luck
	local luck = HiddenLuck.newLuck(random)
	if type(saved) ~= "table" then
		return luck
	end
	local function count(value: any, default: number): number
		return if type(value) == "number" and value >= 0 and value < math.huge then math.floor(value) else default
	end
	local function numbers(value: any): any
		return if type(value) == "table" then value else {}
	end
	luck.Throws = count(saved.Throws, 0)
	if type(saved.LuckyAt) == "number" and saved.LuckyAt <= HiddenLuck.LuckyThrow.To then
		luck.LuckyAt = count(saved.LuckyAt, luck.LuckyAt)
	end
	luck.LuckyDone = saved.LuckyDone == true
	for _, meter in HiddenLuck.Meters do
		local tier = meter.Tier
		luck.Meters[tier] = count(numbers(saved.Meters)[tier], 0)
		local target = count(numbers(saved.Targets)[tier], 0)
		luck.Targets[tier] = if target >= meter.From and target <= meter.To then target
			else between(math.clamp(luck.Meters[tier] + 1, meter.From, meter.To), meter.To, random)
	end
	for _, biome in GameConfig.Biomes do
		if numbers(saved.Hatched)[biome.Name] == true then
			luck.Hatched[biome.Name] = true
		end
	end
	return luck
end

-- Is the next throw the sure big hatch?
function HiddenLuck.isLuckyThrow(luck: Luck): boolean
	return not luck.LuckyDone and luck.Throws + 1 >= luck.LuckyAt
end

-- This player's real odds for the next hatch, as GameConfig.getTierOdds.
function HiddenLuck.getOdds(luck: Luck, biomeIndex: number, total: number, lucky: boolean?): { any }
	local biome = GameConfig.Biomes[biomeIndex]
	local least = 1
	if biome.Start > 0 and not luck.Hatched[biome.Name] then
		least = rankOf(FIRST_HATCH)
	end
	if lucky then
		least = math.max(least, rankOf(HiddenLuck.LuckyThrow.Tier))
	end
	return GameConfig.getTierOdds(biomeIndex, total, least, function(chance: number, rank: number): number
		for _, meter in HiddenLuck.Meters do
			if rankOf(meter.Tier) >= rank then
				local throw = luck.Meters[meter.Tier] + 1
				local late = (throw / luck.Targets[meter.Tier] - 1) / QUARTER + 1 -- 0 to 1 over the last quarter
				if late >= 1 then
					return 1
				elseif late > 0 then
					chance += (1 - chance) * CLIMB * late * late
				end
			end
		end
		return chance
	end)
end

local function pick(entries: { any }, random: () -> number): any
	local at = random()
	for _, entry in entries do
		at -= entry.Chance
		if at <= 0 then
			return entry
		end
	end
	return entries[#entries] -- rounding left a sliver over
end

-- Rolls one hatch: the creature, its size and its skin. `income` is what the pen earns
-- now. Only reads `luck`: call countHatch afterwards.
export type Forced = { Tier: string?, Size: string?, Skin: string? }
function HiddenLuck.rollHatch(luck: Luck, biomeIndex: number, total: number, income: number, random: () -> number, forced: Forced?): any
	local want: Forced = forced or {}
	local lucky = HiddenLuck.isLuckyThrow(luck) and not want.Tier
	local tier = want.Tier or pick(HiddenLuck.getOdds(luck, biomeIndex, total, lucky), random).Name
	local names = GameConfig.getCreatures(biomeIndex, tier)
	local pet: any = {
		Name = names[math.min(math.floor(random() * #names) + 1, #names)],
		Tier = tier, Biome = biomeIndex, Size = "Normal", Mutation = "Normal",
	}
	local least: string? = nil
	if lucky then
		-- The smallest size that is worth it.
		local rule = HiddenLuck.LuckyThrow
		local started = false
		for _, size in GameConfig.Sizes do
			started = started or size.Name == rule.Size
			if started then
				pet.Size, least = size.Name, size.Name
				if size.Name == rule.MaxSize or GameConfig.getPetIncome(pet) >= income * rule.Worth then
					break
				end
			end
		end
	end
	pet.Size = want.Size or pick(GameConfig.getLayerOdds(GameConfig.Sizes, least), random).Name
	pet.Mutation = want.Skin or pick(GameConfig.getLayerOdds(GameConfig.Mutations), random).Name
	return pet
end

-- Counts a hatch: every meter goes up by one, and the ones it filled start again.
function HiddenLuck.countHatch(luck: Luck, biomeIndex: number, tier: string, random: () -> number)
	local rank = rankOf(tier)
	if HiddenLuck.isLuckyThrow(luck) and rank >= rankOf(HiddenLuck.LuckyThrow.Tier) then
		luck.LuckyDone = true
	end
	luck.Throws += 1
	luck.Hatched[GameConfig.Biomes[biomeIndex].Name] = true
	for _, meter in HiddenLuck.Meters do
		if rank >= rankOf(meter.Tier) then
			luck.Meters[meter.Tier], luck.Targets[meter.Tier] = 0, between(meter.From, meter.To, random)
		else
			luck.Meters[meter.Tier] += 1
		end
	end
end

return HiddenLuck
