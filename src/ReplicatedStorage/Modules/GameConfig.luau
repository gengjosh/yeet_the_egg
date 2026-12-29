--!strict
-- GameConfig: single source of truth for balance, colours, odds and layout.
local GameConfig = {}

local rgb = Color3.fromRGB

GameConfig.Title = "YEET AN EGG FOR MYTHICS"
GameConfig.MaxPlayers = 5

-- WORLD LAYOUT ---------------------------------------------------------------
-- The runway runs along +X. x = 0 is the launch line.
GameConfig.MetersPerStud = 4
GameConfig.MaxDistance = 20000 -- metres (end of the Cosmic biome)
GameConfig.RunwayHalfWidth = 72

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
	GiantLawnEndX = -480,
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
	Common = { Rank = 1, Color = rgb(225, 228, 235), Income = 1 },
	Uncommon = { Rank = 2, Color = rgb(88, 224, 96), Income = 3 },
	Rare = { Rank = 3, Color = rgb(64, 156, 255), Income = 10 },
	Epic = { Rank = 4, Color = rgb(178, 84, 255), Income = 35 },
	Legendary = { Rank = 5, Color = rgb(255, 200, 40), Income = 150 },
	Mythic = { Rank = 6, Color = rgb(255, 40, 120), Income = 800 },
	Secret = { Rank = 7, Color = rgb(80, 255, 230), Income = 5000 },
	Celestial = { Rank = 8, Color = rgb(255, 150, 60), Income = 30000 },
	Eternal = { Rank = 9, Color = rgb(235, 225, 255), Income = 200000 },
} :: { [string]: any }

-- Rarer than this and the whole server hears about it.
GameConfig.AnnounceOneIn = 10000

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
GameConfig.CarryHeight = 5 -- height of the "Small" form, for icons and previews
GameConfig.GiantRank = 4 -- Epic and up stand behind the pen instead of on their slot

GameConfig.Pets = {
	Common = { "Yolk Chick", "Egg Bunny", "Puddle Pup" },
	Uncommon = { "Scramble Cat", "Clover Fox", "Moss Frog" },
	Rare = { "Neon Panda", "Turbo Turtle", "Circuit Owl" },
	Epic = { "Hologram Hydra", "Laser Lynx", "Synth Serpent" },
	Legendary = { "Magma Dragon", "Golden Gryphon", "Inferno Ram" },
	Mythic = { "Omega Yolk Dragon", "Cryo Leviathan", "Frostquake Mammoth", "Hellwing Dragon" },
	Secret = { "ERR_EGG_NOT_FOUND", "Eggsistential Dread" },
	Celestial = { "Cosmic Stag", "Stormfeather Phoenix" },
	Eternal = { "The Zeroth Hatchling" },
} :: { [string]: { string } }

-- BIOMES (Start/End in metres) -----------------------------------------------
-- Loot: what lands here is at least `First`. Each number after it is "this rarity
-- or better: 1 in N", with luck x1. Luck divides N: with x10, 1 in 500 is 1 in 50.
GameConfig.Biomes = {
	{
		Name = "Meadow", Start = 0, End = 500,
		EggAsset = "EggBackyard", -- its egg model was made under an older name
		Floor = rgb(120, 220, 92), Side = rgb(86, 186, 74), Glow = rgb(170, 255, 90),
		FloorMaterial = Enum.Material.Grass, Tint = rgb(255, 255, 255), Egg = rgb(255, 237, 208),
		Loot = { First = "Common", Uncommon = 24, Rare = 250, Epic = 6e3, Legendary = 1.5e5, Mythic = 1.5e7, Secret = 1.5e9, Celestial = 1e11, Eternal = 1e13 },
	},
	{
		Name = "Forest", Start = 500, End = 2000,
		EggAsset = "EggBackyard",
		Floor = rgb(64, 158, 62), Side = rgb(44, 112, 50), Glow = rgb(90, 255, 140),
		FloorMaterial = Enum.Material.Grass, Tint = rgb(236, 255, 236), Egg = rgb(150, 214, 110),
		Loot = { First = "Uncommon", Rare = 18, Epic = 400, Legendary = 8e3, Mythic = 1.5e6, Secret = 2e8, Celestial = 1.5e10, Eternal = 1.5e12 },
	},
	{
		Name = "Savanna", Start = 2000, End = 5000,
		EggAsset = "EggLavaCanyon",
		Floor = rgb(226, 176, 84), Side = rgb(176, 116, 60), Glow = rgb(255, 186, 50),
		FloorMaterial = Enum.Material.Sand, Tint = rgb(255, 244, 222), Egg = rgb(255, 170, 70),
		Loot = { First = "Rare", Epic = 150, Legendary = 2.2e3, Mythic = 2.5e5, Secret = 5e7, Celestial = 3e9, Eternal = 3e11 },
	},
	{
		Name = "Snow", Start = 5000, End = 9000,
		EggAsset = "EggCyberTundra",
		Floor = rgb(214, 236, 252), Side = rgb(146, 190, 238), Glow = rgb(120, 200, 255),
		FloorMaterial = Enum.Material.Ice, Tint = rgb(224, 242, 255), Egg = rgb(170, 220, 255),
		Loot = { First = "Rare", Epic = 60, Legendary = 1400, Mythic = 9e4, Secret = 1.5e7, Celestial = 8e8, Eternal = 8e10 },
	},
	{
		Name = "Rainbow", Start = 9000, End = 14000,
		EggAsset = "EggNeonCity",
		Floor = rgb(255, 176, 214), Side = rgb(196, 140, 240), Glow = rgb(255, 120, 210),
		FloorMaterial = Enum.Material.SmoothPlastic, Tint = rgb(255, 236, 250), Egg = rgb(255, 140, 215),
		Loot = { First = "Epic", Legendary = 1e3, Mythic = 4.5e4, Secret = 4e6, Celestial = 1.8e8, Eternal = 2e10 },
	},
	{
		Name = "Cosmic", Start = 14000, End = 20000,
		EggAsset = "EggGlitchVoid",
		Floor = rgb(64, 46, 134), Side = rgb(40, 28, 92), Glow = rgb(170, 110, 255),
		FloorMaterial = Enum.Material.SmoothPlastic, Tint = rgb(232, 218, 255), Egg = rgb(255, 226, 140),
		Loot = { First = "Epic", Legendary = 800, Mythic = 3e4, Secret = 1.2e6, Celestial = 5e7, Eternal = 6e9 },
	},
} :: { any }

function GameConfig.getBiomeIndex(meters: number): number
	for index = #GameConfig.Biomes, 1, -1 do
		if meters >= GameConfig.Biomes[index].Start then
			return index
		end
	end
	return 1
end

-- The chance of this rarity or better. The rest of the odds follow from it.
local function atLeast(loot: any, tier: string, luck: number): number
	if GameConfig.Tiers[tier].Rank <= GameConfig.Tiers[loot.First].Rank then
		return 1
	end
	return if loot[tier] then math.min(luck / loot[tier], 1) else 0
end

-- Returns { {Name, Chance, AtLeast} }, Chance summing to 1, lowest tier first.
-- AtLeast is the chance of this one or better. `luck` is the dice total,
-- times the meteor shower's boost.
function GameConfig.getTierOdds(biomeIndex: number, luck: number): { any }
	local loot = GameConfig.Biomes[biomeIndex].Loot
	local entries: { any } = {}
	local above = 0
	for index = #GameConfig.TierOrder, GameConfig.Tiers[loot.First].Rank, -1 do
		local name = GameConfig.TierOrder[index]
		local reached = atLeast(loot, name, luck)
		if reached > 0 then
			table.insert(entries, 1, { Name = name, Chance = math.max(reached - above, 0), AtLeast = reached })
		end
		above = math.max(reached, above)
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
function GameConfig.getLaunchOdds(biomeIndex: number, dice: number, boost: number): { any }
	local sums: { [string]: any } = {}
	for _, roll in GameConfig.getDiceOdds(dice) do
		for _, entry in GameConfig.getTierOdds(biomeIndex, roll.Total * boost) do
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

-- Sizes or Mutations as { {Name, Chance, AtLeast} }, without the retired ones.
function GameConfig.getLayerOdds(layer: { any }): { any }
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
	local range = GameConfig.Heights[pet.Tier]
	return range.Min + (range.Max - range.Min) * GameConfig.findByName(GameConfig.Sizes, pet.Size).Reach
end

function GameConfig.isGiant(pet: any): boolean
	return GameConfig.Tiers[pet.Tier].Rank >= GameConfig.GiantRank
end

function GameConfig.getPetIncome(pet: any): number
	return GameConfig.Tiers[pet.Tier].Income
		* GameConfig.findByName(GameConfig.Mutations, pet.Mutation).Multiplier
		* GameConfig.findByName(GameConfig.Sizes, pet.Size).Multiplier
end

function GameConfig.getSellValue(pet: any): number
	return math.floor(GameConfig.getPetIncome(pet) * 30)
end

-- DICE AND REVEAL --------------------------------------------------------------
-- LUCK is the dice multiplied together and nothing else. The slingshot decides how
-- many there are (Slingshots.Dice). The server rolls them at every launch.
GameConfig.MaxDice = 7
GameConfig.MaxLuck = 6 ^ GameConfig.MaxDice -- 279,936

-- METEOR SHOWER: every launch let go during it has its dice total multiplied by Boost.
-- The server writes when the next one starts and ends on the workspace, in server time.
GameConfig.Meteor = { Every = 15 * 60, Length = 2 * 60, Boost = 3 }

-- Is it on, and how many seconds until that changes? 0 seconds: not known yet.
function GameConfig.getMeteor(): (boolean, number)
	local now = workspace:GetServerTimeNow()
	local from, to = workspace:GetAttribute("MeteorStart") or 0, workspace:GetAttribute("MeteorEnd") or 0
	if now < from then
		return false, from - now
	end
	return now < to, math.max(to - now, 0)
end

-- What the reveal shows, step by step. Every number is the true chance, for one
-- launch by this player into this biome, of getting this far or further. So it
-- only climbs, and it ends at Pet.OneIn: this creature, this size, this skin.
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
	local creature = #GameConfig.Pets[pet.Tier] / chance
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

	-- WHAT A THROW IS WORTH
	WeakMin = 0.25, WeakRange = 0.65, -- a weak throw is worth 0.25x to 0.9x
	OverchargeBoost = 1.5,
	PerfectBoost = 1.1,
	FramePerfectBoost = 1.75,

	-- DISTANCE in metres: DistanceBase * Strength ^ DistancePower
	DistanceBase = 3,
	DistancePower = 1.2,
	-- New players throw (1 + EarlyBoost) times as far. The extra fades as they
	-- get stronger: +30% at 50 Strength, +8% at 180, +5% at 300.
	EarlyBoost = 1.5,
	MinThrow = 10,
	Spread = 0.03, -- each throw varies by up to 3% either way
	-- A brand new player's very first throw always lands in this range.
	FirstThrowMin = 435,
	FirstThrowMax = 465,

	-- LUCKY RE-BOUNCE
	BounceChance = 0.25,
	BounceMin = 0.15,
	BounceMax = 0.35,
	BounceTime = 1.1,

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

-- charge is 0..1. Returns a result table; Exploded means zero distance.
function GameConfig.gradeCharge(charge: number): any
	local L = GameConfig.Launch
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
	local L = GameConfig.Launch
	local early = 1 + L.EarlyBoost * GameConfig.StartStrength / math.max(strength, GameConfig.StartStrength)
	return L.DistanceBase * strength ^ L.DistancePower * early * GameConfig.getRebirthDistance(rebirths)
end

function GameConfig.getFlightTime(meters: number): number
	local L = GameConfig.Launch
	local studs = math.max(meters / GameConfig.MetersPerStud, 1)
	return math.clamp(math.max(L.FlightExtra + studs / L.FlightSpeed, L.ShortBase + L.ShortGrow * math.log(studs)), L.FlightMin, L.FlightMax)
end

-- PROGRESSION ----------------------------------------------------------------
GameConfig.Training = { Interval = 0.8, BaseXP = 5 }
GameConfig.StrengthPerLevel = 5
GameConfig.StartStrength = 10

function GameConfig.getXPNeeded(level: number): number
	return math.floor(65 * 1.25 ^ (level - 1))
end

function GameConfig.getStrength(level: number, bought: number): number
	return GameConfig.StartStrength + GameConfig.StrengthPerLevel * (level - 1 + bought)
end

function GameConfig.getStrengthCost(bought: number): number
	-- Cheap to begin with, then the usual price from about the 20th upgrade on.
	return math.floor(math.min(25 * 1.45 ^ bought, 50 * 1.4 ^ bought))
end

GameConfig.Trails = {
	{ Id = "Basic", Name = "Basic Trail", Cost = 0, XP = 1, Colors = { rgb(255, 255, 255), rgb(200, 230, 255) }, Width = 1.6 },
	{ Id = "Spark", Name = "Spark Trail", Cost = 750, XP = 1.5, Colors = { rgb(255, 240, 90), rgb(255, 170, 40) }, Width = 2 },
	{ Id = "Ember", Name = "Ember Trail", Cost = 7500, XP = 2.5, Colors = { rgb(255, 150, 40), rgb(255, 40, 40) }, Width = 2.5 },
	{ Id = "Neon", Name = "Neon Trail", Cost = 150000, XP = 4, Colors = { rgb(0, 255, 240), rgb(60, 90, 255) }, Width = 3 },
	{ Id = "Plasma", Name = "Plasma Trail", Cost = 10000000, XP = 8, Colors = { rgb(255, 80, 255), rgb(120, 40, 255) }, Width = 3.6 },
	{ Id = "Glitch", Name = "Glitch Trail", Cost = 1000000000, XP = 20, Colors = { rgb(255, 0, 140), rgb(0, 255, 220) }, Width = 4.4 },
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
-- Prices and power. Their looks are in SlingshotModels, their sounds and trails
-- in SlingshotView. Power multiplies distance, Dice is how many dice
-- are rolled for luck at every launch.
-- Never rename an Id: saves store it.
GameConfig.Slingshots = {
	{ Id = "Wooden", Name = "Wooden", Cost = 0, Power = 1, Dice = 2, Color = rgb(186, 118, 62) },
	{ Id = "Reinforced", Name = "Reinforced", Cost = 400, Power = 1.15, Dice = 2, Color = rgb(222, 132, 58) },
	{ Id = "Iron", Name = "Iron", Cost = 4000, Power = 1.3, Dice = 3, Color = rgb(168, 184, 212) },
	{ Id = "Gold", Name = "Gold", Cost = 60000, Power = 1.5, Dice = 3, Color = rgb(255, 204, 40) },
	{ Id = "Crystal", Name = "Crystal", Cost = 1200000, Power = 1.7, Dice = 4, Color = rgb(90, 232, 255) },
	{ Id = "Inferno", Name = "Inferno", Cost = 50000000, Power = 1.95, Dice = 5, Color = rgb(255, 96, 30) },
	{ Id = "Storm", Name = "Storm", Cost = 2000000000, Power = 2.25, Dice = 6, Color = rgb(96, 120, 255) },
	{ Id = "Cosmic", Name = "Cosmic", Cost = 50000000000, Power = 2.6, Dice = 7, Color = rgb(196, 70, 255) },
} :: { any }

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
	return 500000 * 9 ^ rebirths
end
function GameConfig.getRebirthStrength(rebirths: number): number
	return 180 + 25 * rebirths
end
-- Multiplies everything the pen earns.
function GameConfig.getRebirthMoney(rebirths: number): number
	return 1 + 0.5 * rebirths
end
function GameConfig.getRebirthDistance(rebirths: number): number
	return 1 + 0.25 * rebirths
end

GameConfig.Offline = { Rate = 0.25, MaxSeconds = 8 * 3600 }
GameConfig.MaxBackpack = 24 -- creatures kept outside the pen, the held one included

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
