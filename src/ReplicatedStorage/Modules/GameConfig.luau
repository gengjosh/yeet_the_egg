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
	SlotsPerPen = 8,
	GiantRowX = -136, -- giants stand in a row behind their pen, from here toward -X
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
GameConfig.TierOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }

GameConfig.Tiers = {
	Common = { Rank = 1, Color = rgb(225, 228, 235), Income = 1 },
	Uncommon = { Rank = 2, Color = rgb(88, 224, 96), Income = 3 },
	Rare = { Rank = 3, Color = rgb(64, 156, 255), Income = 10 },
	Epic = { Rank = 4, Color = rgb(178, 84, 255), Income = 35 },
	Legendary = { Rank = 5, Color = rgb(255, 200, 40), Income = 150 },
	Mythic = { Rank = 6, Color = rgb(255, 40, 120), Income = 800 },
	Secret = { Rank = 7, Color = rgb(80, 255, 230), Income = 5000 },
} :: { [string]: any }

GameConfig.AnnounceRank = 5 -- Legendary and up gets the server-wide banner

-- Step = how strongly Luck pushes this outcome (0 = not affected).
GameConfig.Mutations = {
	{ Name = "Normal", Weight = 880, Multiplier = 1, Step = 0, Color = rgb(255, 255, 255) },
	{ Name = "Golden", Weight = 90, Multiplier = 2, Step = 1, Color = rgb(255, 205, 50) },
	{ Name = "Diamond", Weight = 24, Multiplier = 5, Step = 2, Color = rgb(130, 235, 255) },
	{ Name = "Void", Weight = 5.5, Multiplier = 15, Step = 3, Color = rgb(98, 40, 180) },
	{ Name = "Glitch", Weight = 0.5, Multiplier = 50, Step = 4, Color = rgb(255, 0, 200) },
}

GameConfig.Sizes = {
	-- Reach = where in the tier's height range (below) this size lands, 0 to 1.
	{ Name = "Tiny", Weight = 250, Multiplier = 0.8, Step = 0, Reach = 0 },
	{ Name = "Normal", Weight = 650, Multiplier = 1, Step = 0, Reach = 0.4 },
	{ Name = "Huge", Weight = 95, Multiplier = 2.5, Step = 1, Reach = 0.75 },
	{ Name = "Titanic", Weight = 5, Multiplier = 10, Step = 2, Reach = 1 },
}

-- HOW TALL PETS ARE, in studs (a player is about 5). Tune sizes here.
GameConfig.Heights = {
	Common = { Min = 3, Max = 6 },
	Uncommon = { Min = 5, Max = 9 },
	Rare = { Min = 8, Max = 15 },
	Epic = { Min = 18, Max = 30 },
	Legendary = { Min = 35, Max = 50 },
	Mythic = { Min = 60, Max = 100 },
	Secret = { Min = 100, Max = 120 },
} :: { [string]: { Min: number, Max: number } }
GameConfig.CarryHeight = 5 -- height of the "Small" form, for icons and previews
GameConfig.GiantRank = 4 -- Epic and up stand behind the pen instead of on their slot

GameConfig.TierLuckExponent = 0.5
GameConfig.LayerLuckExponent = 0.35

GameConfig.Pets = {
	Common = { "Yolk Chick", "Egg Bunny", "Puddle Pup" },
	Uncommon = { "Scramble Cat", "Clover Fox", "Moss Frog" },
	Rare = { "Neon Panda", "Turbo Turtle", "Circuit Owl" },
	Epic = { "Hologram Hydra", "Laser Lynx", "Synth Serpent" },
	Legendary = { "Magma Dragon", "Golden Gryphon", "Inferno Ram" },
	Mythic = { 
		"Omega Yolk Dragon", "Cryo Leviathan", "Eggsistential Dread",
		"Cosmic Stag", "Frostquake Mammoth", "Hellwing Dragon", "Stormfeather Phoenix",
	},
	Secret = { "ERR_EGG_NOT_FOUND", "The Zeroth Hatchling" },
} :: { [string]: { string } }

-- BIOMES (Start/End in metres) -----------------------------------------------
GameConfig.Biomes = {
	{
		Name = "Meadow", Start = 0, End = 500,
		EggAsset = "EggBackyard", -- its egg model was made under an older name
		Floor = rgb(120, 220, 92), Side = rgb(86, 186, 74), Glow = rgb(170, 255, 90),
		FloorMaterial = Enum.Material.Grass, Tint = rgb(255, 255, 255), Egg = rgb(255, 237, 208),
		Loot = { Common = 75, Uncommon = 25 },
	},
	{
		Name = "Forest", Start = 500, End = 2000,
		EggAsset = "EggBackyard",
		Floor = rgb(64, 158, 62), Side = rgb(44, 112, 50), Glow = rgb(90, 255, 140),
		FloorMaterial = Enum.Material.Grass, Tint = rgb(236, 255, 236), Egg = rgb(150, 214, 110),
		Loot = { Uncommon = 40, Rare = 45, Epic = 15 },
	},
	{
		Name = "Savanna", Start = 2000, End = 5000,
		EggAsset = "EggLavaCanyon",
		Floor = rgb(226, 176, 84), Side = rgb(176, 116, 60), Glow = rgb(255, 186, 50),
		FloorMaterial = Enum.Material.Sand, Tint = rgb(255, 244, 222), Egg = rgb(255, 170, 70),
		Loot = { Rare = 60, Epic = 30, Legendary = 10 },
	},
	{
		Name = "Snow", Start = 5000, End = 9000,
		EggAsset = "EggCyberTundra",
		Floor = rgb(214, 236, 252), Side = rgb(146, 190, 238), Glow = rgb(120, 200, 255),
		FloorMaterial = Enum.Material.Ice, Tint = rgb(224, 242, 255), Egg = rgb(170, 220, 255),
		Loot = { Epic = 70, Legendary = 28, Mythic = 2 },
	},
	{
		Name = "Rainbow", Start = 9000, End = 14000,
		EggAsset = "EggNeonCity",
		Floor = rgb(255, 176, 214), Side = rgb(196, 140, 240), Glow = rgb(255, 120, 210),
		FloorMaterial = Enum.Material.SmoothPlastic, Tint = rgb(255, 236, 250), Egg = rgb(255, 140, 215),
		Loot = { Epic = 30, Legendary = 62, Mythic = 8 },
	},
	{
		Name = "Cosmic", Start = 14000, End = 20000,
		EggAsset = "EggGlitchVoid",
		Floor = rgb(64, 46, 134), Side = rgb(40, 28, 92), Glow = rgb(170, 110, 255),
		FloorMaterial = Enum.Material.SmoothPlastic, Tint = rgb(232, 218, 255), Egg = rgb(206, 186, 255),
		Loot = { Legendary = 80, Mythic = 19.5, Secret = 0.5 },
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

-- Returns { {Name, Chance} } summing to 1, lowest tier first.
function GameConfig.getTierOdds(biomeIndex: number, luck: number): { any }
	local loot = GameConfig.Biomes[biomeIndex].Loot
	local entries, total, baseRank = {}, 0, nil
	for _, name in GameConfig.TierOrder do
		local weight = loot[name]
		if weight then
			local rank = GameConfig.Tiers[name].Rank
			baseRank = baseRank or rank
			local adjusted = weight * luck ^ (GameConfig.TierLuckExponent * (rank - (baseRank :: number)))
			total += adjusted
			table.insert(entries, { Name = name, Chance = adjusted })
		end
	end
	for _, entry in entries do
		entry.Chance /= total
	end
	return entries
end

-- Same shape for the Mutations and Sizes layers.
function GameConfig.getLayerOdds(layer: { any }, luck: number): { any }
	local entries, total = {}, 0
	for _, item in layer do
		local adjusted = item.Weight * luck ^ (GameConfig.LayerLuckExponent * item.Step)
		total += adjusted
		table.insert(entries, { Name = item.Name, Chance = adjusted })
	end
	for _, entry in entries do
		entry.Chance /= total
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

-- LUCK DIE AND EGG REVEAL -----------------------------------------------------
-- Rolled by the server on every launch. It multiplies the luck of that egg.
GameConfig.LuckDie = {
	{ Multiplier = 1, Weight = 45 },
	{ Multiplier = 2, Weight = 30 },
	{ Multiplier = 3, Weight = 14 },
	{ Multiplier = 5, Weight = 8 },
	{ Multiplier = 10, Weight = 2.6 },
	{ Multiplier = 25, Weight = 0.4 },
}

-- Returns { {Name, Chance} } summing to 1, like the other odds.
function GameConfig.getDieOdds(): { any }
	local entries, total = {}, 0
	for _, face in GameConfig.LuckDie do
		total += face.Weight
	end
	for _, face in GameConfig.LuckDie do
		table.insert(entries, { Name = "x" .. face.Multiplier, Chance = face.Weight / total })
	end
	return entries
end

-- What the egg goes through before it hatches. OneIn is the true chance of
-- everything shown so far, so it can only climb. Labels are display only: the
-- saved size names stay Tiny, Normal, Huge and Titanic.
export type Stage = { Label: string, OneIn: number, Scale: number }
function GameConfig.getRevealStages(sizeName: string, chances: { Tier: number, Mutation: number, Sizes: { any } }): { Stage }
	local function atLeast(from: number): number
		local total = 0
		for index = from, #chances.Sizes do
			total += chances.Sizes[index].Chance
		end
		return total
	end
	local base = 1 / chances.Tier
	local stages: { Stage } = { { Label = if sizeName == "Tiny" then "TINY" else "", OneIn = base, Scale = if sizeName == "Tiny" then 0.7 else 1 } }
	if sizeName == "Tiny" then
		return stages
	end
	table.insert(stages, { Label = "BIG", OneIn = base / atLeast(2), Scale = 1.7 })
	if sizeName ~= "Normal" then
		table.insert(stages, { Label = "LARGE", OneIn = base / atLeast(3), Scale = 2.6 })
		table.insert(stages, { Label = "HUGE", OneIn = base / atLeast(3) / chances.Mutation, Scale = 3.8 })
	end
	if sizeName == "Titanic" then
		table.insert(stages, { Label = "TITANIC", OneIn = base / atLeast(4) / chances.Mutation, Scale = 5.4 })
	end
	return stages
end

GameConfig.Reveal = {
	MinSeconds = 2.5, -- the server ignores a "done" sent sooner than this after launch
	MaxSeconds = 45, -- then it finishes the reveal by itself
	FastSpeed = 2.5, -- playback speed of the fast mode setting
	ClickSpeed = 3, -- and while the player clicks to hurry
	-- Seconds each part of the show takes at normal speed. Camera and words both
	-- read these, so they always agree. The flight itself adds 1.5 to 7.
	Timing = {
		Die = 2.2, -- light burst, tumbling die, the multiplier
		Settle = 0.5, -- after the landing, before the egg grows
		Stage = 0.85, -- each size stage
		Crack = 1.1, -- cracks spread and the rarity slams on
		RankCrack = 0.18, -- more of that per rarity rank, Common = 1
		Creature = 2.6, -- name, rarity, odds, size and $/s
		RankCreature = 0.2,
	},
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
	PerfectLuck = 1.1,
	FramePerfectLuck = 1.25,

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

	-- LANDING
	LandHold = 0.1, -- frozen beat on impact
	LandShake = 3.4,
	CraterSize = 6,
}

-- charge is 0..1. Returns a result table; Exploded means zero distance.
function GameConfig.gradeCharge(charge: number): any
	local L = GameConfig.Launch
	if charge > 1 then
		return { Grade = "SCRAMBLED!", Multiplier = 0, Luck = 1, Exploded = true }
	elseif charge >= L.FramePerfectStart then
		return { Grade = "FRAME PERFECT!", Multiplier = L.OverchargeBoost, Luck = L.FramePerfectLuck }
	elseif charge >= L.OverchargeStart then
		return { Grade = "OVERCHARGED!", Multiplier = L.OverchargeBoost, Luck = 1 }
	elseif charge >= L.GreenStart then
		if math.abs(charge - L.PerfectCenter) <= L.PerfectWindow then
			return { Grade = "PERFECT!", Multiplier = 1, Luck = L.PerfectLuck }
		end
		return { Grade = "CLEAN!", Multiplier = 1, Luck = 1 }
	end
	return { Grade = "WEAK...", Multiplier = L.WeakMin + L.WeakRange * (charge / L.GreenStart), Luck = 1 }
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
	{ Id = "Neon", Name = "Neon Trail", Cost = 60000, XP = 4, Colors = { rgb(0, 255, 240), rgb(60, 90, 255) }, Width = 3 },
	{ Id = "Plasma", Name = "Plasma Trail", Cost = 500000, XP = 8, Colors = { rgb(255, 80, 255), rgb(120, 40, 255) }, Width = 3.6 },
	{ Id = "Glitch", Name = "Glitch Trail", Cost = 5000000, XP = 20, Colors = { rgb(255, 0, 140), rgb(0, 255, 220) }, Width = 4.4 },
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
-- in SlingshotView. Power multiplies distance, Luck multiplies luck.
-- Never rename an Id: saves store it.
GameConfig.Slingshots = {
	{ Id = "Wooden", Name = "Wooden", Cost = 0, Power = 1, Luck = 1, Color = rgb(186, 118, 62) },
	{ Id = "Reinforced", Name = "Reinforced", Cost = 400, Power = 1.15, Luck = 1, Color = rgb(222, 132, 58) },
	{ Id = "Iron", Name = "Iron", Cost = 3500, Power = 1.3, Luck = 1, Color = rgb(168, 184, 212) },
	{ Id = "Gold", Name = "Gold", Cost = 25000, Power = 1.5, Luck = 1.05, Color = rgb(255, 204, 40) },
	{ Id = "Crystal", Name = "Crystal", Cost = 150000, Power = 1.7, Luck = 1.1, Color = rgb(90, 232, 255) },
	{ Id = "Inferno", Name = "Inferno", Cost = 900000, Power = 1.95, Luck = 1.15, Color = rgb(255, 96, 30) },
	{ Id = "Storm", Name = "Storm", Cost = 6000000, Power = 2.25, Luck = 1.2, Color = rgb(96, 120, 255) },
	{ Id = "Cosmic", Name = "Cosmic", Cost = 40000000, Power = 2.6, Luck = 1.3, Color = rgb(196, 70, 255) },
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
	return 350000 * 4 ^ rebirths
end
function GameConfig.getRebirthStrength(rebirths: number): number
	return 180 + 25 * rebirths
end
function GameConfig.getRebirthLuck(rebirths: number): number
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

function GameConfig.commas(value: number): string
	local text = tostring(math.floor(value + 0.5))
	local out = string.gsub(string.reverse(text), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(out), "^,", ""))
end

return GameConfig
