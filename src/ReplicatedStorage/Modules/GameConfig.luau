--!strict
-- GameConfig: colours, layout, looks and the rules of the game. Every number that decides
-- how fast players get anywhere is in Balance.
local Balance = require(script.Parent:WaitForChild("Balance") :: ModuleScript) :: any
local GameConfig = {}

local rgb = Color3.fromRGB

GameConfig.Title = "YEET AN EGG FOR MYTHICS"
GameConfig.MaxPlayers = 5

-- WORLD LAYOUT ---------------------------------------------------------------
-- The runway runs along +X. x = 0 is the launch line.
GameConfig.MetersPerStud = 4 -- everywhere but in the last biome: always use toX and toMeters
GameConfig.LaneEnd = 9750 -- studs; the last biome fits its metres into what is left of the lane
GameConfig.MaxDistance = Balance.Biomes["Sky Temple"].End -- metres
GameConfig.RunwayHalfWidth = 72

-- Where a distance in metres is on the lane, and back.
local LAST = Balance.Biomes["Sky Temple"].Start
local LAST_X = LAST / GameConfig.MetersPerStud
local LAST_SCALE = (GameConfig.MaxDistance - LAST) / (GameConfig.LaneEnd - LAST_X)
function GameConfig.toX(meters: number): number
	return if meters <= LAST then meters / GameConfig.MetersPerStud else LAST_X + (meters - LAST) / LAST_SCALE
end
function GameConfig.toMeters(x: number): number
	return if x <= LAST_X then x * GameConfig.MetersPerStud else LAST + (x - LAST_X) * LAST_SCALE
end

GameConfig.Hub = {
	SpawnPosition = Vector3.new(-62, 1, 0),
	LaunchPad = { MinX = -18, MaxX = -2, HalfWidth = 68 },
	TrainingPad = { MinX = -52, MaxX = -30, HalfWidth = 20 },
	PenCenterX = -96,
	PenDepth = 36,
	PenWidth = 26,
	PenSpacing = 28,
	-- Where the hub keeps things. Builders stay inside their own box (studs).
	ShopStall = Vector3.new(-54, 1, 92), -- faces -Z; its box is X -70..-36, Z 76..106
	PenFrontX = -78,
	ReturnX = -66, -- where you stand after a reveal, in your own lane, facing your pen
	SlotsPerPen = 10, -- the most creatures a pen holds; the server enforces it
	GiantGap = 6, -- studs between one giant and the next
	GiantStagger = 16, -- every other pen's row starts this much further back
	GiantLawnEndX = -860,
}

-- The hub is a raised platform. Past its front edge the runway sits LaneDrop
-- studs lower. Only heights change here: distance is measured along X.
GameConfig.PlatformEdge = 6
GameConfig.LaneDrop = 6

-- Y of the walkable surface at this X.
function GameConfig.getGroundY(x: number): number
	return if x <= GameConfig.PlatformEdge then 1 else 1 - GameConfig.LaneDrop
end

function GameConfig.getLaneZ(penIndex: number): number
	return (penIndex - 3) * GameConfig.Hub.PenSpacing
end

function GameConfig.isOnPad(pad: any, position: Vector3): boolean
	return position.X >= pad.MinX and position.X <= pad.MaxX
		and math.abs(position.Z) <= pad.HalfWidth
		and position.Y < 16
end

-- RNG LAYERS -----------------------------------------------------------------
GameConfig.TierOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Celestial", "Eternal" }

GameConfig.Tiers = {
	Common = { Rank = 1, Color = rgb(225, 228, 235), Income = Balance.TierIncome.Common },
	Uncommon = { Rank = 2, Color = rgb(88, 224, 96), Income = Balance.TierIncome.Uncommon },
	Rare = { Rank = 3, Color = rgb(64, 156, 255), Income = Balance.TierIncome.Rare },
	Epic = { Rank = 4, Color = rgb(178, 84, 255), Income = Balance.TierIncome.Epic },
	Legendary = { Rank = 5, Color = rgb(255, 200, 40), Income = Balance.TierIncome.Legendary },
	Mythic = { Rank = 6, Color = rgb(255, 40, 120), Income = Balance.TierIncome.Mythic },
	Secret = { Rank = 7, Color = rgb(80, 255, 230), Income = Balance.TierIncome.Secret },
	Celestial = { Rank = 8, Color = rgb(255, 150, 60), Income = Balance.TierIncome.Celestial },
	Eternal = { Rank = 9, Color = rgb(235, 225, 255), Income = Balance.TierIncome.Eternal },
} :: { [string]: any }

-- Rarer than this, or AnnounceRank and up, and the whole server hears about it.
GameConfig.AnnounceOneIn = 10000
GameConfig.AnnounceRank = 6

-- SKINS. (The code and the saves call them mutations.) Weight is the chance in
-- percent. Luck never touches skins or sizes, so these are the odds of every egg.
-- Weight 0 = no longer hatches, but creatures that already have it keep it.
GameConfig.Mutations = {
	{ Name = "Normal", Weight = 88.9, Multiplier = 1, Color = rgb(255, 255, 255) },
	{ Name = "Golden", Weight = 8, Multiplier = 2, Color = rgb(255, 205, 50) },
	{ Name = "Frost", Weight = 2.5, Multiplier = 4, Color = rgb(130, 225, 255) },
	{ Name = "Rainbow", Weight = 0.5, Multiplier = 12, Color = rgb(255, 110, 200) },
	{ Name = "Cosmic", Weight = 0.1, Multiplier = 40, Color = rgb(150, 90, 255) },
	{ Name = "Diamond", Weight = 0, Multiplier = 5, Color = rgb(130, 235, 255) },
	{ Name = "Void", Weight = 0, Multiplier = 15, Color = rgb(98, 40, 180) },
	{ Name = "Glitch", Weight = 0, Multiplier = 50, Color = rgb(255, 0, 200) },
}

-- SIZES, smallest first. Weight is the chance in percent.
GameConfig.Sizes = {
	-- Reach = where in the tier's height range (below) this size lands, 0 to 1.
	{ Name = "Tiny", Weight = 15, Multiplier = 0.8, Reach = 0, Color = rgb(170, 200, 220) },
	{ Name = "Normal", Weight = 60, Multiplier = 1, Reach = 0.3, Color = rgb(255, 255, 255) },
	{ Name = "Big", Weight = 16, Multiplier = 1.5, Reach = 0.45, Color = rgb(120, 255, 130) },
	{ Name = "Huge", Weight = 7, Multiplier = 2.5, Reach = 0.65, Color = rgb(90, 200, 255) },
	{ Name = "Giant", Weight = 1.7, Multiplier = 5, Reach = 0.82, Color = rgb(190, 110, 255) },
	{ Name = "Titanic", Weight = 0.3, Multiplier = 10, Reach = 1, Color = rgb(255, 180, 40) },
}

-- HOW TALL PETS ARE, in studs (a player is about 5). Tune sizes here.
GameConfig.Heights = {
	Common = { Min = 3, Max = 6 },
	Uncommon = { Min = 5, Max = 9 },
	Rare = { Min = 6.5, Max = 9 }, -- ten of them must fit in one pen
	Epic = { Min = 18, Max = 30 },
	Legendary = { Min = 35, Max = 50 },
	Mythic = { Min = 60, Max = 100 },
	Secret = { Min = 100, Max = 120 },
	Celestial = { Min = 100, Max = 120 },
	Eternal = { Min = 100, Max = 120 },
} :: { [string]: { Min: number, Max: number } }
-- Showpieces that are taller than the rest of their rarity.
GameConfig.HeightsOf = {
	["Starveil Jellyfish"] = { Min = 80, Max = 120 },
	["Cinderplate Scorpion"] = { Min = 80, Max = 120 },
	["Reefmane Sea Dragon"] = { Min = 80, Max = 120 },
	["Tempest Serpent"] = { Min = 80, Max = 120 },
} :: { [string]: { Min: number, Max: number } }
GameConfig.CarryHeight = 5 -- height of the "Small" form, for icons and previews
GameConfig.GiantRank = 4 -- Epic and up stand behind the pen instead of on their slot

-- Every creature, by rarity. Which of them hatch where: Creatures in Biomes below.
GameConfig.Pets = {
	Common = { "Yolk Chick", "Egg Bunny", "Puddle Pup" },
	Uncommon = { "Scramble Cat", "Clover Fox", "Moss Frog" },
	Rare = { "Neon Panda", "Turbo Turtle", "Circuit Owl", "Ember Gecko", "Basalt Crab", "Coral Seahorse", "Bubble Puffer", "Cloud Lamb", "Breeze Finch" },
	Epic = { "Hologram Hydra", "Laser Lynx", "Synth Serpent", "Magma Toad", "Ash Vulture", "Reef Manta", "Lantern Angler", "Gale Pegasus", "Halo Tiger" },
	Legendary = { "Magma Dragon", "Golden Gryphon", "Inferno Ram", "Obsidian Rhino", "Abyss Shark", "Solar Roc",
		"Elderleaf Beetle", "Sunblade Lion", "Stainglass Swan", "Prism Peacock" },
	Mythic = { "Omega Yolk Dragon", "Cryo Leviathan", "Frostquake Mammoth", "Hellwing Dragon", "Caldera Colossus", "Tidecrown Kraken", "Aurora Qilin",
		"Starveil Jellyfish", "Cinderplate Scorpion", "Reefmane Sea Dragon", "Tempest Serpent" },
	Secret = { "ERR_EGG_NOT_FOUND", "Eggsistential Dread" },
	Celestial = { "Cosmic Stag", "Stormfeather Phoenix" },
	Eternal = { "The Zeroth Hatchling" },
} :: { [string]: { string } }

-- BIOMES. Start, End, Income and Loot come from Balance. Creatures: what hatches here, by
-- rarity; a rarity that isn't listed takes any creature of that rarity.
GameConfig.Biomes = {
	{
		Name = "Meadow",
		EggAsset = "EggBackyard",
		Floor = rgb(120, 220, 92), Side = rgb(86, 186, 74), Glow = rgb(170, 255, 90),
		FloorMaterial = Enum.Material.Grass, Tint = rgb(255, 255, 255), Egg = rgb(255, 237, 208),
		Creatures = {
			Common = { "Yolk Chick", "Egg Bunny" },
			Uncommon = { "Scramble Cat" },
			Rare = { "Neon Panda" },
			Epic = { "Laser Lynx" },
			Legendary = { "Golden Gryphon" },
			Mythic = { "Omega Yolk Dragon" },
			Secret = { "ERR_EGG_NOT_FOUND" },
		},
	},
	{
		Name = "Forest",
		EggAsset = "EggBackyard",
		Floor = rgb(64, 158, 62), Side = rgb(44, 112, 50), Glow = rgb(90, 255, 140),
		FloorMaterial = Enum.Material.Grass, Tint = rgb(236, 255, 236), Egg = rgb(150, 214, 110),
		Creatures = {
			Common = { "Puddle Pup" },
			Uncommon = { "Clover Fox", "Moss Frog" },
			Rare = { "Circuit Owl" },
			Epic = { "Synth Serpent" },
			Legendary = { "Elderleaf Beetle", "Inferno Ram" },
			Mythic = { "Frostquake Mammoth" },
			Secret = { "Eggsistential Dread" },
		},
	},
	{
		Name = "Savanna",
		EggAsset = "EggLavaCanyon",
		Floor = rgb(226, 176, 84), Side = rgb(176, 116, 60), Glow = rgb(255, 186, 50),
		FloorMaterial = Enum.Material.Sand, Tint = rgb(255, 244, 222), Egg = rgb(255, 170, 70),
		Creatures = {
			Common = { "Egg Bunny", "Puddle Pup" },
			Uncommon = { "Scramble Cat" },
			Rare = { "Turbo Turtle" },
			Epic = { "Laser Lynx", "Synth Serpent" },
			Legendary = { "Sunblade Lion", "Magma Dragon" },
			Mythic = { "Hellwing Dragon" },
			Secret = { "ERR_EGG_NOT_FOUND" },
		},
	},
	{
		Name = "Snow",
		EggAsset = "EggCyberTundra",
		Floor = rgb(214, 236, 252), Side = rgb(146, 190, 238), Glow = rgb(120, 200, 255),
		FloorMaterial = Enum.Material.Ice, Tint = rgb(224, 242, 255), Egg = rgb(170, 220, 255),
		Creatures = {
			Common = { "Egg Bunny" },
			Uncommon = { "Clover Fox" },
			Rare = { "Circuit Owl", "Neon Panda" },
			Epic = { "Laser Lynx" },
			Legendary = { "Stainglass Swan", "Inferno Ram" },
			Mythic = { "Cryo Leviathan", "Frostquake Mammoth" },
			Secret = { "Eggsistential Dread" },
		},
	},
	{
		Name = "Rainbow",
		EggAsset = "EggNeonCity",
		Floor = rgb(255, 176, 214), Side = rgb(196, 140, 240), Glow = rgb(255, 120, 210),
		FloorMaterial = Enum.Material.SmoothPlastic, Tint = rgb(255, 236, 250), Egg = rgb(255, 140, 215),
		Creatures = {
			Common = { "Yolk Chick" },
			Uncommon = { "Moss Frog" },
			Rare = { "Turbo Turtle", "Neon Panda" },
			Epic = { "Hologram Hydra" },
			Legendary = { "Prism Peacock", "Golden Gryphon" },
			Mythic = { "Omega Yolk Dragon" },
			Secret = { "ERR_EGG_NOT_FOUND" },
		},
	},
	{
		Name = "Cosmic",
		EggAsset = "EggGlitchVoid",
		Floor = rgb(64, 46, 134), Side = rgb(40, 28, 92), Glow = rgb(170, 110, 255),
		FloorMaterial = Enum.Material.SmoothPlastic, Tint = rgb(232, 218, 255), Egg = rgb(255, 226, 140),
		Creatures = {
			Uncommon = { "Scramble Cat" },
			Rare = { "Circuit Owl", "Turbo Turtle" },
			Epic = { "Hologram Hydra", "Synth Serpent" },
			Legendary = { "Magma Dragon" },
			Mythic = { "Starveil Jellyfish", "Hellwing Dragon", "Cryo Leviathan" },
			Secret = { "ERR_EGG_NOT_FOUND", "Eggsistential Dread" },
		},
	},
	{
		Name = "Volcano",
		EggAsset = "EggLavaCanyon",
		Floor = rgb(62, 54, 66), Side = rgb(38, 32, 44), Glow = rgb(255, 110, 30),
		FloorMaterial = Enum.Material.Basalt, Tint = rgb(255, 226, 210), Egg = rgb(255, 96, 40),
		Creatures = {
			Rare = { "Ember Gecko", "Basalt Crab" },
			Epic = { "Magma Toad", "Ash Vulture" },
			Legendary = { "Obsidian Rhino" },
			Mythic = { "Cinderplate Scorpion", "Caldera Colossus" },
		},
	},
	{
		Name = "Sunken Kingdom",
		EggAsset = "EggCyberTundra",
		Floor = rgb(60, 170, 190), Side = rgb(30, 104, 150), Glow = rgb(70, 240, 225),
		FloorMaterial = Enum.Material.Sand, Tint = rgb(206, 240, 255), Egg = rgb(90, 214, 220),
		Creatures = {
			Rare = { "Coral Seahorse", "Bubble Puffer" },
			Epic = { "Reef Manta", "Lantern Angler" },
			Legendary = { "Abyss Shark" },
			Mythic = { "Reefmane Sea Dragon", "Tidecrown Kraken" },
		},
	},
	{
		Name = "Sky Temple",
		EggAsset = "EggBackyard",
		Floor = rgb(250, 244, 226), Side = rgb(226, 190, 110), Glow = rgb(255, 224, 120),
		FloorMaterial = Enum.Material.SmoothPlastic, Tint = rgb(255, 250, 236), Egg = rgb(255, 246, 214),
		Creatures = {
			Rare = { "Cloud Lamb", "Breeze Finch" },
			Epic = { "Gale Pegasus", "Halo Tiger" },
			Legendary = { "Solar Roc" },
			Mythic = { "Tempest Serpent", "Aurora Qilin" },
		},
	},
} :: { any }
for _, biome in GameConfig.Biomes do
	for key, value in Balance.Biomes[biome.Name] do
		biome[key] = value
	end
	-- "SunkenKingdom": how its scripts, map folder and tags are called.
	biome.Key = string.gsub(biome.Name, " ", "")
end

function GameConfig.getBiomeIndex(meters: number): number
	for index = #GameConfig.Biomes, 1, -1 do
		if meters >= GameConfig.Biomes[index].Start then
			return index
		end
	end
	return 1
end

-- A PLAYER'S LUCK: what is guaranteed to them and when. Saved as data.Luck.
--   Throws    hatches so far          LuckyAt  the throw that is a sure big hatch
--   Meters    { [tier] = throws since the last one that good }
--   Hatched   { [biome's name] = true } once something hatched there
export type Luck = { Throws: number, LuckyAt: number, LuckyDone: boolean, Meters: { [string]: number }, Hatched: { [string]: boolean } }
-- `random` gives a number from 0 to 1.
function GameConfig.newLuck(random: () -> number): Luck
	local throw = Balance.LuckyThrow
	local meters = {}
	for _, meter in Balance.Meters do
		meters[meter.Tier] = 0
	end
	return { Throws = 0, LuckyAt = throw.From + math.floor(random() * (throw.To - throw.From + 1)), LuckyDone = false, Meters = meters, Hatched = {} }
end

-- Is the next throw the sure big hatch? The server keeps this to itself.
function GameConfig.isLuckyThrow(luck: Luck): boolean
	return not luck.LuckyDone and luck.Throws + 1 >= luck.LuckyAt
end

-- The least rank the next hatch can have in this biome.
local function getFloor(biome: any, luck: Luck?, lucky: boolean?): number
	local floor = GameConfig.Tiers[biome.Loot.First].Rank
	if luck then
		if biome.Start > 0 and not luck.Hatched[biome.Name] then
			floor = math.max(floor, GameConfig.Tiers[Balance.FirstHatchTier].Rank)
		end
		if lucky then
			floor = math.max(floor, GameConfig.Tiers[Balance.LuckyThrow.Tier].Rank)
		end
	end
	return floor
end

-- What the meters add to the chance of this rarity or better on the next throw.
local function withMeters(chance: number, rank: number, luck: Luck?): number
	if luck then
		for _, meter in Balance.Meters do
			if GameConfig.Tiers[meter.Tier].Rank >= rank then
				local throw = (luck.Meters[meter.Tier] or 0) + 1
				local late = (throw / meter.Throws - 1) / Balance.MeterQuarter + 1 -- 0 to 1 over the last quarter
				if late >= 1 then
					return 1
				elseif late > 0 then
					chance += (1 - chance) * Balance.MeterClimb * late * late
				end
			end
		end
	end
	return chance
end

-- Returns { {Name, Chance, AtLeast} }, Chance summing to 1, lowest tier first.
-- AtLeast is the chance of this one or better. `total` is the dice total, times the
-- meteor shower's boost. With a player's Luck these are their own odds right now.
function GameConfig.getTierOdds(biomeIndex: number, total: number, luck: Luck?, lucky: boolean?): { any }
	local biome = GameConfig.Biomes[biomeIndex]
	local floor = getFloor(biome, luck, lucky)
	local entries: { any } = {}
	local above = 0
	for index = #GameConfig.TierOrder, floor, -1 do
		local name = GameConfig.TierOrder[index]
		local reached = 1
		if index > floor then
			local oneIn = biome.Loot[name]
			reached = math.max(withMeters(if oneIn then math.min(total / oneIn, 1) else 0, index, luck), above)
		end
		if reached > 0 then
			table.insert(entries, 1, { Name = name, Chance = reached - above, AtLeast = reached })
		end
		above = reached
	end
	return entries
end

-- Every total this many dice can make, smallest first: { {Total, Chance, AtLeast} }.
-- Each die is a fair 1 to 6. AtLeast is the chance of this total or better.
local diceOdds: { [number]: { any } } = {}
function GameConfig.getDiceOdds(dice: number): { any }
	if diceOdds[dice] then
		return diceOdds[dice]
	end
	local chances: { [number]: number } = { [1] = 1 }
	for _ = 1, dice do
		local after = {}
		for total, chance in chances do
			for pips = 1, 6 do
				after[total * pips] = (after[total * pips] or 0) + chance / 6
			end
		end
		chances = after
	end
	local entries: { any } = {}
	for total, chance in chances do
		table.insert(entries, { Total = total, Chance = chance, AtLeast = 0 })
	end
	table.sort(entries, function(one, two)
		return one.Total < two.Total
	end)
	local above = 0
	for index = #entries, 1, -1 do
		above += entries[index].Chance
		entries[index].AtLeast = above
	end
	diceOdds[dice] = entries
	return entries
end

-- The rarity odds of a whole launch, before the dice are known: every total the dice
-- can make, counted by how often it comes up. These are the odds we show with a
-- hatch, so a lucky roll never makes a rare creature look common. `boost` is the
-- meteor shower's extra on the total (1 without one).
function GameConfig.getLaunchOdds(biomeIndex: number, dice: number, boost: number, luck: Luck?, lucky: boolean?): { any }
	local sums: { [string]: any } = {}
	for _, roll in GameConfig.getDiceOdds(dice) do
		for _, entry in GameConfig.getTierOdds(biomeIndex, roll.Total * boost, luck, lucky) do
			local sum = sums[entry.Name] or { Name = entry.Name, Chance = 0, AtLeast = 0 }
			sum.Chance += entry.Chance * roll.Chance
			sum.AtLeast += entry.AtLeast * roll.Chance
			sums[entry.Name] = sum
		end
	end
	local entries = {}
	for _, name in GameConfig.TierOrder do
		if sums[name] then
			table.insert(entries, sums[name])
		end
	end
	return entries
end

-- Sizes or Mutations as { {Name, Chance, AtLeast} }, without the retired ones. With `least`
-- everything below that one counts as that one: the lucky throw's size.
function GameConfig.getLayerOdds(layer: { any }, least: string?): { any }
	local entries: { any }, total, above = {}, 0, 0
	for _, item in layer do
		total += item.Weight
	end
	for index = #layer, 1, -1 do
		local item = layer[index]
		if item.Weight > 0 then
			above += item.Weight / total
			table.insert(entries, 1, { Name = item.Name, Chance = item.Weight / total, AtLeast = above })
		end
		if item.Name == least then
			entries[1].Chance, entries[1].AtLeast = 1 - (above - item.Weight / total), 1
			break
		end
	end
	return entries
end

function GameConfig.findByName(layer: { any }, name: string): any
	for _, item in layer do
		if item.Name == name then
			return item
		end
	end
	return layer[1]
end

-- Full height of this pet in studs.
function GameConfig.getPetHeight(pet: any): number
	local range = GameConfig.HeightsOf[pet.Name] or GameConfig.Heights[pet.Tier]
	return range.Min + (range.Max - range.Min) * GameConfig.findByName(GameConfig.Sizes, pet.Size).Reach
end

function GameConfig.isGiant(pet: any): boolean
	return GameConfig.Tiers[pet.Tier].Rank >= GameConfig.GiantRank
end

-- The creatures of this rarity that hatch in this biome.
function GameConfig.getCreatures(biomeIndex: number, tier: string): { string }
	return GameConfig.Biomes[biomeIndex].Creatures[tier] or GameConfig.Pets[tier]
end

-- Biome is where it hatched. Creatures from before that was kept earn what they always did.
function GameConfig.getPetIncome(pet: any): number
	local biome = if pet.Biome then GameConfig.Biomes[pet.Biome] else nil
	return GameConfig.Tiers[pet.Tier].Income
		* (if biome then biome.Income else 1)
		* GameConfig.findByName(GameConfig.Mutations, pet.Mutation).Multiplier
		* GameConfig.findByName(GameConfig.Sizes, pet.Size).Multiplier
end

function GameConfig.getSellValue(pet: any): number
	return math.floor(GameConfig.getPetIncome(pet) * Balance.SellSeconds)
end

-- DICE AND REVEAL --------------------------------------------------------------
-- LUCK is the dice multiplied together and nothing else. The slingshot decides how
-- many there are (Slingshots.Dice). The server rolls them at every launch.
GameConfig.MaxDice = 7
GameConfig.MaxLuck = 6 ^ GameConfig.MaxDice -- 279,936

-- METEOR SHOWER: every launch let go during it has its dice total multiplied by Boost
-- and goes Distance times as far.
-- The server writes when the next one starts and ends on the workspace, in server time.
GameConfig.Meteor = Balance.Meteor

-- Is it on, and how many seconds until that changes? 0 seconds: not known yet.
function GameConfig.getMeteor(): (boolean, number)
	local now = workspace:GetServerTimeNow()
	local from, to = workspace:GetAttribute("MeteorStart") or 0, workspace:GetAttribute("MeteorEnd") or 0
	if now < from then
		return false, from - now
	end
	return now < to, math.max(to - now, 0)
end

-- What the reveal shows, step by step. Every number is the normal chance, for one
-- launch with this many dice into this biome, of getting this far or further. So it
-- only climbs, and it ends at Pet.OneIn: this creature, this size, this skin. The Lucky
-- Meter isn't in it: a sure Epic is still worth "1 in 2,600", not "1 in 1". What a player's
-- own chances are right now is on the odds screen.
export type Step = { Name: string, OneIn: number }
export type Reveal = { Tiers: { Step }, Creature: number, Sizes: { Step }, Skin: number }
function GameConfig.getReveal(pet: any, biomeIndex: number, dice: number, boost: number): Reveal
	local tiers: { Step } = {}
	local chance = 0
	for _, entry in GameConfig.getLaunchOdds(biomeIndex, dice, boost) do
		table.insert(tiers, { Name = entry.Name, OneIn = 1 / entry.AtLeast })
		if entry.Name == pet.Tier then
			chance = entry.Chance
			break
		end
	end
	local creature = #GameConfig.getCreatures(biomeIndex, pet.Tier) / chance
	local sizes: { Step } = {}
	local withSize = creature
	for _, entry in GameConfig.getLayerOdds(GameConfig.Sizes) do
		local reached = entry.Name == pet.Size
		if reached then
			withSize = creature / entry.Chance
		end
		-- Tiny ones never grow, so the others start at Normal.
		if reached or entry.Name ~= "Tiny" then
			table.insert(sizes, { Name = entry.Name, OneIn = if reached then withSize else creature / entry.AtLeast })
		end
		if reached then
			break
		end
	end
	local skin = withSize
	for _, entry in GameConfig.getLayerOdds(GameConfig.Mutations) do
		if entry.Name == pet.Mutation then
			skin = withSize / entry.Chance
		end
	end
	return { Tiers = tiers, Creature = creature, Sizes = sizes, Skin = skin }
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
function GameConfig.rollHatch(luck: Luck, biomeIndex: number, total: number, income: number, random: () -> number, forced: Forced?): any
	local want: Forced = forced or {}
	local lucky = GameConfig.isLuckyThrow(luck) and not want.Tier
	local tier = want.Tier or pick(GameConfig.getTierOdds(biomeIndex, total, luck, lucky), random).Name
	local names = GameConfig.getCreatures(biomeIndex, tier)
	local pet: any = {
		Name = names[math.min(math.floor(random() * #names) + 1, #names)],
		Tier = tier, Biome = biomeIndex, Size = "Normal", Mutation = "Normal",
	}
	local least: string? = nil
	if lucky then
		-- The smallest size that is worth it.
		local rule = Balance.LuckyThrow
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
function GameConfig.countHatch(luck: Luck, biomeIndex: number, tier: string)
	if GameConfig.isLuckyThrow(luck) and GameConfig.Tiers[tier].Rank >= GameConfig.Tiers[Balance.LuckyThrow.Tier].Rank then
		luck.LuckyDone = true
	end
	luck.Throws += 1
	luck.Hatched[GameConfig.Biomes[biomeIndex].Name] = true
	for _, meter in Balance.Meters do
		local reached = GameConfig.Tiers[tier].Rank >= GameConfig.Tiers[meter.Tier].Rank
		luck.Meters[meter.Tier] = if reached then 0 else (luck.Meters[meter.Tier] or 0) + 1
	end
end

-- LUCKY METER for the screen: { { Tier, Throws, Count } }, Count = throws so far.
-- Reads the player's attributes (Meter_Rare and so on), so it works on the client.
GameConfig.Meters = Balance.Meters
GameConfig.LuckyThrow = Balance.LuckyThrow
function GameConfig.readLuck(player: Player): Luck
	local luck: Luck = { Throws = 0, LuckyAt = math.huge, LuckyDone = true, Meters = {}, Hatched = {} }
	for _, meter in Balance.Meters do
		luck.Meters[meter.Tier] = player:GetAttribute("Meter_" .. meter.Tier) or 0
	end
	for name in string.gmatch(player:GetAttribute("HatchedIn") or "", "[^,]+") do
		luck.Hatched[name] = true
	end
	return luck
end

GameConfig.Reveal = {
	MinSeconds = 2.5, -- the server ignores a "done" sent sooner than this after launch
	MaxSeconds = 75, -- then it finishes the reveal by itself
	FastSpeed = 2.5, -- playback speed of the fast mode setting
	ClickSpeed = 3, -- and while the player clicks to hurry
}

-- LAUNCH ---------------------------------------------------------------------
-- Every launch number lives in this table: distance, timing and feel.
GameConfig.Launch = {
	-- CHARGING
	ChargeTime = 1.5, -- seconds from empty to full; past full the egg explodes
	GreenStart = 0.6,
	OverchargeStart = 0.86,
	FramePerfectStart = 0.965,
	PerfectCenter = 0.73, -- middle of the green zone
	PerfectWindow = 0.025,
	ClockTolerance = 0.25, -- seconds of network jitter forgiven

	-- WHAT A THROW IS WORTH, DISTANCE and how far bounces go: in Balance.
	BounceTime = 1.1, -- how long a bounce takes
	MegaBounceTime = 1.8,

	-- FLIGHT TIME in seconds: long throws use FlightSpeed, short ones hang longer
	FlightSpeed = 620, -- studs per second
	FlightExtra = 1.3,
	ShortBase = 1,
	ShortGrow = 0.42,
	FlightMin = 1.5,
	FlightMax = 7,

	-- FLIGHT PATH
	ArcBase = 10, ArcGrow = 0.18, ArcMax = 66, -- height in studs
	FlightEase = 1.4, -- higher = faster off the slingshot, slower at the end

	-- STRETCH AND RELEASE (studs)
	LoadedAt = Vector3.new(-0.6, 5.4, 0), -- the egg in the slingshot, from the lane's middle
	PullBack = Vector3.new(-7.4, -0.9, 0), -- how far a full charge drags it
	ReleaseHold = 0.09, -- frozen beat before the egg flies
	ReleaseTime = 0.14, -- how long the egg takes to whip back through the slingshot
	Power = { -- size of the launch effects
		["WEAK..."] = 0.6, ["CLEAN!"] = 1, ["PERFECT!"] = 1.15, ["OVERCHARGED!"] = 1.35, ["FRAME PERFECT!"] = 1.55,
	} :: { [string]: number },

	-- CAMERA
	ChargeFov = 12, -- how much the view tightens while charging
	FlightFov = 86, -- normal view is 70
	FastFov = 106, -- at full speed
	CalmFov = 78, -- for players with Reduced Motion on
	FullSpeed = 700, -- studs per second that count as full speed
	CameraBack = 24, CameraBackFast = 14,
	CameraUp = 9, CameraSide = 13,
	KickTime = 0.8, -- seconds of speed rush after every release, even short throws
	CameraWhip = 0.3, -- seconds to swing in behind the egg

	-- WIND
	WindVolume = 0.9,
	WindIdle = 0.35, -- share of the wind heard even on slow throws
	WindPitchMin = 0.7, WindPitchMax = 1.5,
}

for key, value in Balance.Launch do
	(GameConfig.Launch :: any)[key] = value
end

-- Where the egg bounces to after its first landing at `first`: { { To, Mega } }.
export type Bounce = { To: number, Mega: boolean }
function GameConfig.rollBounces(first: number, random: () -> number): { Bounce }
	local bounces: { Bounce } = {}
	local at = first
	-- One roll for all of them, so 65% and 40% are shares of all throws.
	local roll = random()
	for _, bounce in Balance.Bounces do
		if roll >= bounce.Chance then
			break
		end
		at = math.min(at + first * (bounce.Min + (bounce.Max - bounce.Min) * random()), GameConfig.MaxDistance)
		table.insert(bounces, { To = at, Mega = bounce.Mega == true })
	end
	return bounces
end

-- charge is 0..1. Returns a result table; Exploded means zero distance.
function GameConfig.gradeCharge(charge: number): any
	local L = GameConfig.Launch :: any
	if charge > 1 then
		return { Grade = "SCRAMBLED!", Multiplier = 0, Exploded = true }
	elseif charge >= L.FramePerfectStart then
		return { Grade = "FRAME PERFECT!", Multiplier = L.FramePerfectBoost }
	elseif charge >= L.OverchargeStart then
		return { Grade = "OVERCHARGED!", Multiplier = L.OverchargeBoost }
	elseif charge >= L.GreenStart then
		if math.abs(charge - L.PerfectCenter) <= L.PerfectWindow then
			return { Grade = "PERFECT!", Multiplier = L.PerfectBoost }
		end
		return { Grade = "CLEAN!", Multiplier = 1 }
	end
	return { Grade = "WEAK...", Multiplier = L.WeakMin + L.WeakRange * (charge / L.GreenStart) }
end

function GameConfig.getMaxDistance(strength: number, rebirths: number): number
	local L = GameConfig.Launch :: any
	local early = 1 + L.EarlyBoost * GameConfig.StartStrength / math.max(strength, GameConfig.StartStrength)
	return L.DistanceBase * strength ^ L.DistancePower * early * GameConfig.getRebirthDistance(rebirths)
end

function GameConfig.getFlightTime(meters: number): number
	local L = GameConfig.Launch :: any
	local studs = math.max(GameConfig.toX(meters), 1)
	return math.clamp(math.max(L.FlightExtra + studs / L.FlightSpeed, L.ShortBase + L.ShortGrow * math.log(studs)), L.FlightMin, L.FlightMax)
end

-- PROGRESSION ----------------------------------------------------------------
GameConfig.Training = Balance.Training
GameConfig.StrengthPerLevel = Balance.StrengthPerLevel
GameConfig.StartStrength = Balance.StartStrength

function GameConfig.getXPNeeded(level: number): number
	return math.floor(Balance.xpNeeded(level))
end

-- What the next upgrade at the pen adds.
function GameConfig.getStrengthGain(bought: number): number
	local gain = 0
	for _, step in Balance.StrengthUpgrades do
		if bought >= step[1] then
			gain = step[2]
		end
	end
	return gain
end

local function strengthOf(bought: number): number
	local steps, total = Balance.StrengthUpgrades, 0
	for index, step in steps do
		local last = if steps[index + 1] then steps[index + 1][1] else math.huge
		total += math.max(math.min(bought, last) - step[1], 0) * step[2]
	end
	return total
end

function GameConfig.getStrength(level: number, bought: number): number
	return GameConfig.StartStrength + GameConfig.StrengthPerLevel * (level - 1) + strengthOf(bought)
end

-- Every upgrade used to give 5. How many of today's give at least as much.
function GameConfig.convertStrength(bought: number): number
	local now = bought
	while strengthOf(now) < bought * Balance.StrengthUpgrades[1][2] do
		now += 1
	end
	return now
end

function GameConfig.getStrengthCost(bought: number): number
	return math.floor(Balance.strengthCost(bought))
end

GameConfig.Trails = {
	{ Id = "Basic", Name = "Basic Trail", Colors = { rgb(255, 255, 255), rgb(200, 230, 255) }, Width = 1.6 },
	{ Id = "Spark", Name = "Spark Trail", Colors = { rgb(255, 240, 90), rgb(255, 170, 40) }, Width = 2 },
	{ Id = "Ember", Name = "Ember Trail", Colors = { rgb(255, 150, 40), rgb(255, 40, 40) }, Width = 2.5 },
	{ Id = "Neon", Name = "Neon Trail", Colors = { rgb(0, 255, 240), rgb(60, 90, 255) }, Width = 3 },
	{ Id = "Plasma", Name = "Plasma Trail", Colors = { rgb(255, 80, 255), rgb(120, 40, 255) }, Width = 3.6 },
	{ Id = "Glitch", Name = "Glitch Trail", Colors = { rgb(255, 0, 140), rgb(0, 255, 220) }, Width = 4.4 },
} :: { any }

function GameConfig.getTrail(id: string): any
	for _, trail in GameConfig.Trails do
		if trail.Id == id then
			return trail
		end
	end
	return GameConfig.Trails[1]
end

-- SLINGSHOTS -----------------------------------------------------------------
-- Prices, power and dice are in Balance, looks in SlingshotModels, their sounds and trails
-- in SlingshotView. Power multiplies distance, Dice is how many dice
-- are rolled for luck at every launch.
-- Never rename an Id: saves store it.
GameConfig.Slingshots = {
	{ Id = "Wooden", Name = "Wooden", Color = rgb(186, 118, 62) },
	{ Id = "Reinforced", Name = "Reinforced", Color = rgb(222, 132, 58) },
	{ Id = "Iron", Name = "Iron", Color = rgb(168, 184, 212) },
	{ Id = "Gold", Name = "Gold", Color = rgb(255, 204, 40) },
	{ Id = "Crystal", Name = "Crystal", Color = rgb(90, 232, 255) },
	{ Id = "Inferno", Name = "Inferno", Color = rgb(255, 96, 30) },
	{ Id = "Storm", Name = "Storm", Color = rgb(96, 120, 255) },
	{ Id = "Cosmic", Name = "Cosmic", Color = rgb(196, 70, 255) },
	{ Id = "Magma", Name = "Magma", Color = rgb(255, 70, 40) },
} :: { any }
for list, numbers in { [GameConfig.Slingshots] = Balance.Slingshots, [GameConfig.Trails] = Balance.Trails } :: any do
	for _, item in list do
		for key, value in numbers[item.Id] do
			item[key] = value
		end
	end
end

-- The slingshot and its place in the list. Unknown ids give the wooden one.
function GameConfig.getSlingshot(id: string): (any, number)
	for index, slingshot in GameConfig.Slingshots do
		if slingshot.Id == id then
			return slingshot, index
		end
	end
	return GameConfig.Slingshots[1], 1
end

function GameConfig.getRebirthCost(rebirths: number): number
	return Balance.Rebirth.Cost * Balance.Rebirth.CostGrow ^ rebirths
end
function GameConfig.getRebirthStrength(rebirths: number): number
	return Balance.Rebirth.Strength + Balance.Rebirth.StrengthGrow * rebirths
end
-- Multiplies everything the pen earns.
function GameConfig.getRebirthMoney(rebirths: number): number
	return 1 + Balance.Rebirth.Money * rebirths
end
function GameConfig.getRebirthDistance(rebirths: number): number
	return 1 + Balance.Rebirth.Distance * rebirths
end

GameConfig.Offline = Balance.Offline
GameConfig.MaxBackpack = 24 -- creatures kept outside the pen, the held one included

-- THE NEXT GOAL: the next biome this player hasn't landed in, and how far they are, 0 to 1.
-- Nil once they have reached the last one.
function GameConfig.getNextGoal(bestDistance: number): (any, number)
	for _, biome in GameConfig.Biomes do
		if bestDistance < biome.Start then
			return biome, bestDistance / biome.Start
		end
	end
	return nil, 1
end

-- FORMATTING -----------------------------------------------------------------
local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi" }
function GameConfig.format(value: number): string
	if value < 1000 then
		local text = string.format("%.1f", value)
		return (string.gsub(text, "%.0$", ""))
	end
	local index = 1
	while value >= 1000 and index < #SUFFIXES do
		value /= 1000
		index += 1
	end
	return string.format(value >= 100 and "%.0f%s" or "%.2f%s", value, SUFFIXES[index])
end

-- "1 in 6,167", "1 in 12.3 million"
function GameConfig.oneIn(value: number): string
	if value < 10 then
		return "1 in " .. (string.gsub(string.format("%.1f", math.max(value, 1)), "%.0$", ""))
	elseif value < 1e6 then
		return "1 in " .. GameConfig.commas(math.max(value, 1))
	end
	for index, word in { " trillion", " billion", " million" } do
		local size = 10 ^ (15 - index * 3)
		if value >= size then
			local short = value / size
			return "1 in " .. (if short >= 1000 then GameConfig.commas(short) else (string.gsub(string.format("%.1f", short), "%.0$", ""))) .. word
		end
	end
	return ""
end

-- False for what always happens: that would read "1 in 1".
function GameConfig.isChance(value: number): boolean
	return GameConfig.oneIn(value) ~= "1 in 1"
end

function GameConfig.commas(value: number): string
	local text = tostring(math.floor(value + 0.5))
	local out = string.gsub(string.reverse(text), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(out), "^,", ""))
end

return GameConfig
