--!strict
-- Balance: every number that decides how fast the game goes. Nothing else to tune
-- anywhere: GameConfig reads this file. After a change, run the simulator:
--   python tools/sim/run.py            minutes and throws to leave each biome
--   python tools/sim/run.py --what gaps      how often something new comes
local Balance = {}

-- BIOMES, in order. Start and End in metres. Income multiplies what its creatures earn.
-- Loot: what lands here is at least `First`. Each number after it is "this rarity or
-- better: 1 in N", with luck x1. Luck (the dice) divides N: with x10, 1 in 500 is 1 in 50.
-- Every column gets smaller from biome to biome: later is always better.
Balance.Biomes = {
	Meadow = { Start = 0, End = 500, Income = 1,
		Loot = { First = "Common", Uncommon = 26, Rare = 170, Epic = 4000, Legendary = 60e3, Mythic = 6e6, Secret = 1.5e9, Celestial = 1e11, Eternal = 1e13 } },
	Forest = { Start = 500, End = 2000, Income = 10,
		Loot = { First = "Common", Uncommon = 18, Rare = 130, Epic = 2600, Legendary = 50e3, Mythic = 4e6, Secret = 2e8, Celestial = 1.5e10, Eternal = 1.5e12 } },
	Savanna = { Start = 2000, End = 5000, Income = 100,
		Loot = { First = "Common", Uncommon = 15, Rare = 110, Epic = 1900, Legendary = 40e3, Mythic = 2.5e6, Secret = 5e7, Celestial = 3e9, Eternal = 3e11 } },
	Snow = { Start = 5000, End = 9000, Income = 1e3,
		Loot = { First = "Common", Uncommon = 11, Rare = 95, Epic = 1500, Legendary = 34e3, Mythic = 1.8e6, Secret = 3e7, Celestial = 1.5e9, Eternal = 1.5e11 } },
	Rainbow = { Start = 9000, End = 14000, Income = 1e4,
		Loot = { First = "Common", Uncommon = 7, Rare = 85, Epic = 1300, Legendary = 30e3, Mythic = 1.4e6, Secret = 2e7, Celestial = 8e8, Eternal = 8e10 } },
	Cosmic = { Start = 14000, End = 20000, Income = 1e5,
		Loot = { First = "Uncommon", Rare = 75, Epic = 1150, Legendary = 27e3, Mythic = 1.2e6, Secret = 1.6e7, Celestial = 6e8, Eternal = 6e10 } },
	Volcano = { Start = 20000, End = 26000, Income = 1e6,
		Loot = { First = "Rare", Epic = 1050, Legendary = 24e3, Mythic = 1.05e6, Secret = 1.4e7, Celestial = 5e8, Eternal = 5e10 } },
	["Sunken Kingdom"] = { Start = 26000, End = 32000, Income = 1e7,
		Loot = { First = "Rare", Epic = 950, Legendary = 21e3, Mythic = 9e5, Secret = 1.2e7, Celestial = 4e8, Eternal = 4e10 } },
	["Sky Temple"] = { Start = 32000, End = 48000, Income = 1e8,
		Loot = { First = "Rare", Epic = 850, Legendary = 18e3, Mythic = 8e5, Secret = 1e7, Celestial = 3e8, Eternal = 3e10 } },
} :: { [string]: any }

-- Dollars a second, before size, skin and biome.
Balance.TierIncome = {
	Common = 1, Uncommon = 3, Rare = 10, Epic = 35, Legendary = 150, Mythic = 800, Secret = 5000, Celestial = 30000, Eternal = 200000,
} :: { [string]: number }
Balance.SellSeconds = 30 -- a creature sells for this many seconds of what it earns
Balance.Offline = { Rate = 0.25, MaxSeconds = 8 * 3600 }

-- SLINGSHOTS, by Id. Power multiplies distance, Dice is how many are rolled for luck.
-- Every one throws at least 30% further than the one before.
Balance.Slingshots = {
	Wooden = { Cost = 0, Power = 1, Dice = 2 },
	Reinforced = { Cost = 642, Power = 1.35, Dice = 2 },
	Iron = { Cost = 12600, Power = 2.1, Dice = 3 },
	Gold = { Cost = 500000, Power = 3.5, Dice = 3 },
	Crystal = { Cost = 17900000, Power = 5, Dice = 4 },
	Inferno = { Cost = 4280000000, Power = 6.8, Dice = 5 },
	Storm = { Cost = 650000000000, Power = 8.9, Dice = 6 },
	Cosmic = { Cost = 30800000000000, Power = 11.6, Dice = 7 },
	Magma = { Cost = 158000000000000, Power = 15.1, Dice = 7 },
} :: { [string]: any }

-- TRAILS, by Id. XP multiplies training.
Balance.Trails = {
	Basic = { Cost = 0, XP = 1 },
	Spark = { Cost = 2460, XP = 1.5 },
	Ember = { Cost = 33300, XP = 2.5 },
	Neon = { Cost = 450000000, XP = 4 },
	Plasma = { Cost = 7710000000000, XP = 8 },
	Glitch = { Cost = 63100000000000, XP = 20 },
} :: { [string]: any }

-- STRENGTH: 5 per training level. Upgrades bought at the pen: { after this many, each gives }.
-- Later ones are smaller and there are more of them, so something new is always close.
Balance.StrengthUpgrades = { { 0, 5 }, { 20, 2 }, { 43, 1 } }
Balance.StartStrength = 10
Balance.StrengthPerLevel = 5
Balance.Training = { Interval = 0.8, BaseXP = 5 }
function Balance.xpNeeded(level: number): number
	-- Steeper from level 14, where bought upgrades take over as the main source of strength.
	return 65 * 1.25 ^ (level - 1) * 1.25 ^ math.max(level - 14, 0)
end
-- { upgrades bought, what the next one costs }. Prices between two rows grow evenly.
Balance.StrengthCosts = {
	{ 0, 20 }, { 5, 2520 }, { 15, 58700 }, { 20, 599000 }, { 25, 1300000 }, { 37, 38900000 }, { 45, 401000000000 }, { 60, 17600000000000 }, { 75, 47500000000000 }, { 90, 71200000000000 }, { 105, 107000000000000 }, { 120, 160000000000000 },
}
function Balance.strengthCost(bought: number): number
	local rows = Balance.StrengthCosts
	local index = 1
	while index < #rows - 1 and bought >= rows[index + 1][1] do
		index += 1
	end
	local from, to = rows[index], rows[index + 1]
	return from[2] * (to[2] / from[2]) ^ ((bought - from[1]) / (to[1] - from[1]))
end

-- DISTANCE in metres: DistanceBase * Strength ^ DistancePower, times the slingshot.
Balance.Launch = {
	DistanceBase = 3,
	DistancePower = 1.2,
	-- New players throw (1 + EarlyBoost) times as far; it fades as they get stronger.
	EarlyBoost = 1.5,
	MinThrow = 10,
	Spread = 0.03, -- each throw varies by up to 3% either way
	-- A brand new player's very first throw always lands in this range.
	FirstThrowMin = 435,
	FirstThrowMax = 465,
	-- What the timing is worth
	WeakMin = 0.25, WeakRange = 0.65, -- a weak throw is worth 0.25x to 0.9x
	PerfectBoost = 1.1,
	OverchargeBoost = 1.5,
	FramePerfectBoost = 1.75,
}

-- BOUNCES. Chance is of all throws: 65% bounce at least once, 40% at least twice, 20%
-- three times, and 5% end in a MEGA BOUNCE. Each adds Min to Max times the first landing.
Balance.Bounces = {
	{ Chance = 0.65, Min = 0.05, Max = 0.1 },
	{ Chance = 0.4, Min = 0.04, Max = 0.08 },
	{ Chance = 0.2, Min = 0.03, Max = 0.06 },
	{ Chance = 0.05, Min = 0.25, Max = 0.4, Mega = true },
} :: { any }

-- METEOR SHOWER, in seconds. Boost multiplies luck, Distance the throw.
Balance.Meteor = { Every = 15 * 60, Length = 2 * 60, Boost = 3, Distance = 1.5 }

-- LUCKY METER: this many throws without this rarity or better guarantee one. Getting one
-- on the way starts that count again. Over the last quarter the chance climbs from 0 to
-- Climb extra, and the last throw is certain.
Balance.Meters = {
	{ Tier = "Rare", Throws = 10 },
	{ Tier = "Epic", Throws = 40 },
	{ Tier = "Legendary", Throws = 120 },
	{ Tier = "Mythic", Throws = 400 },
}
Balance.MeterQuarter = 0.25
Balance.MeterClimb = 0.3

-- THE LUCKY THROW: once per player, on a random throw from From to To, at least this
-- rarity and at least this size; and bigger, up to MaxSize, until it earns Worth times
-- what the whole pen earns.
Balance.LuckyThrow = { From = 8, To = 15, Tier = "Epic", Size = "Big", MaxSize = "Giant", Worth = 0.75 }
-- The first hatch in every biome after the first.
Balance.FirstHatchTier = "Rare"

-- REBIRTH: strength and money start again, for more money and distance forever.
Balance.Rebirth = { Cost = 500e3, CostGrow = 9, Strength = 180, StrengthGrow = 25, Money = 0.5, Distance = 0.25 }

return Balance
