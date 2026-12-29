--!strict
-- HatchConfig: every number of the egg hatch that you may want to tune.
-- Change a number, press Play, and use the dev panel's "NEXT LAUNCH: RARITY" to
-- see it. Times are in seconds at normal speed; clicking and fast mode shorten
-- all of them. Nothing in here changes the odds: the server has already decided.
--
-- HOW LONG IT TAKES
--               landing to burst        landing to     landing to   longest whole show, from
--               for a normal egg        creature       "continue"   letting go of the sling
--               (titanic: +1.8)         lands          appears      to the automatic continue
--   Common          3.0                    3.5            5.5            32
--   Uncommon        3.6                    4.1            6.3            33
--   Rare            4.3                    4.8            7.2            34
--   Epic            5.2                    6.0            8.7            36
--   Legendary       6.1                    7.7           10.7            38
--   Mythic          8.9                   10.8           14.1            41
--   Secret         10.1                   12.1           15.6            43
--   A fake-out adds 0.5. The last column takes the longest flight (7 s and a
--   re-bounce), five growth steps, a fake-out and a player who never clicks.
-- The server ends a launch by itself after 45 seconds, so "whole show" has to
-- stay under about 44.
local HatchConfig = {}

HatchConfig.Timing = {
	LandHold = 0.1, -- frozen beat when the egg hits the ground
	Settle = 0.4, -- it wobbles back up
	Stage = 0.6, -- each growth step (BIG, LARGE, HUGE, TITANIC)
	StageHit = 0.55, -- how far into that step it slams down, 0 to 1
	-- The wait after crack 1, 2, 3... The same for every rarity, so the rhythm
	-- never gives the answer away.
	CrackGaps = { 0.5, 0.42, 0.45, 0.5, 0.6, 0.75, 0.8 },
	FakeOut = 0.5, -- how long the egg plays dead
	WhiteOut = 0.2, -- the shell turns white this long before it bursts
	SignatureDelay = 0.35, -- from the creature's landing to its pose
	Signature = 1.2, -- length of that pose
	AutoContinue = 14, -- "Click to continue" clicks itself after this
	-- Other players' hatches are a short version.
	OthersGrow = 0.5, OthersShake = 0.7, OthersFakeOut = 0.3, OthersCreature = 2.4,
}

-- The egg sometimes goes dead still and silent before the last, biggest shake.
-- One chance for every rarity from Uncommon up, so it never tells you anything.
HatchConfig.FakeOutChance = 0.35

-- SHAKE of the camera. 0 = none, 1 = you feel it, 3 = strong, 5 = violent.
HatchConfig.Shake = {
	Land = 3.2, -- the egg comes down
	Stage = 0.9, -- each growth step, times its number
	Crack = 1, CrackGrow = 0.22, -- each crack; every next one is this much stronger
	Final = 1.3, -- builds up to this in the last shake
	Burst = 2.4,
	Creature = 1.8, -- the creature lands; giants up to twice this
	-- Each rarity multiplies all of these with its own Shake, further down.
	Calm = 0.1, -- what is left of it with "Reduce shake and flashes"
}

-- THE EGG'S OWN MOVEMENT
HatchConfig.Egg = {
	RockMin = 0.05, RockMax = 0.2, -- how far it rocks, calm to wild (0.1 is about 6 degrees)
	SpeedMin = 9, SpeedMax = 56, -- how fast it rocks
	Hop = 0.42, -- how high it hops, in egg heights
	Squash = 0.3, -- how flat a slam squashes it
	Swell = 0.12, -- how much it bulges just before it bursts
	CraterSize = 6,
}

HatchConfig.Camera = {
	Fov = 45, -- close-ups of the egg and small creatures
	GiantFov = 60, -- the tallest giants
	Push = 0.13, -- how far it pushes in during the buildup, as a share of the screen
	BeatPunch = 0.7, -- the view tightens this many degrees on every heartbeat
	CrackPunch = 2.6, -- and on every crack
	BurstPunch = 7, -- the burst throws it wider
}

HatchConfig.Sound = {
	HeartSlow = 0.95, HeartFast = 0.3, -- seconds between heartbeats, calm to wild
	HeartGap = 0.14, -- between the two thuds of one beat
	HeartVolume = 0.9,
	Volume = 1, -- all of the hatch's own sounds
}

-- Screen flashes fade in and out softly and never come closer together than Gap.
HatchConfig.Flash = { Rise = 0.07, Fall = 0.4, Gap = 0.6 }

-- PARTICLES per effect. A rarity's own amounts are further down.
HatchConfig.Amounts = {
	LandDust = 24, LandChunks = 20,
	StageDust = 8, StageChunks = 5,
	CrackSparks = 7, CrackChunks = 4, -- shell pieces that fly off each crack
	CreatureDust = 22,
	Rocks = 8, -- stones that float up around a mythic egg
	-- Share of everything that is left on weak devices and in calm mode.
	LowQuality = 0.5, MediumQuality = 0.75, Calm = 0.35,
}

-- THE LIGHT other players see from anywhere on the server.
HatchConfig.Glow = {
	Width = 20, -- studs
	Reach = 550, -- further away than this it is drawn at this distance, so fog can't hide it
	MinWidth = 11, -- and never thinner than this there
	Tint = 0.35, -- how much their sky takes on its colour, 0 to 1
}

-- WHAT EACH RARITY GETS
--   Cracks      how many cracks before it bursts. Crack 1 shines white, crack 2
--               green, 3 blue, 4 purple... up to the real rarity and never past it
--   Final       length of the last, biggest shake
--   Freeze      frozen beat right before the burst
--   SlowMotion  the shell hangs in the air this long (0 = none)
--   Leap        the creature's jump out of the egg
--   Payoff      name, odds and $/s; then you can continue
--   Shake       multiplies every camera shake
--   Flash       brightness of the burst, 0 to 1
--   Shells, Sparks, Streaks, Dust      amounts at the burst
--   Rings       shock waves at the burst
--   Confetti, Cash                     amounts at the payoff
--   Sky         once this colour shows: Tint = how much of it the sky takes,
--               Dark = how dark it gets (both 0 to 1)
--   Bolts       lightning strikes in the last shake
--   Pillar      width of the pillar of light, times the creature's height (0 = none)
--   Omen        length of the big scene: dark sky, cracking ground, floating stones
--   GroundCracks  how many arms the cracks in the ground have
--   Glow        how long the light for other players stands (0 = none)
--   Glitch      torn picture and a jumping egg
HatchConfig.Rarities = {
	Common = {
		Cracks = 2, Final = 0.35, Freeze = 0.06, SlowMotion = 0, Leap = 0.5, Payoff = 2,
		Shake = 0.8, Flash = 0.12, Shells = 18, Sparks = 35, Streaks = 14, Dust = 8, Rings = 1, Confetti = 12, Cash = 6,
		Sky = { Tint = 0, Dark = 0 }, Bolts = 0, Pillar = 0, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Uncommon = {
		Cracks = 3, Final = 0.45, Freeze = 0.08, SlowMotion = 0, Leap = 0.5, Payoff = 2.2,
		Shake = 0.9, Flash = 0.16, Shells = 22, Sparks = 45, Streaks = 18, Dust = 10, Rings = 2, Confetti = 16, Cash = 7,
		Sky = { Tint = 0, Dark = 0 }, Bolts = 0, Pillar = 0, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Rare = {
		Cracks = 4, Final = 0.6, Freeze = 0.1, SlowMotion = 0, Leap = 0.55, Payoff = 2.4,
		Shake = 1, Flash = 0.2, Shells = 26, Sparks = 60, Streaks = 24, Dust = 12, Rings = 2, Confetti = 22, Cash = 9,
		Sky = { Tint = 0, Dark = 0 }, Bolts = 0, Pillar = 0, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Epic = {
		Cracks = 5, Final = 0.9, Freeze = 0.12, SlowMotion = 0, Leap = 0.8, Payoff = 2.7,
		Shake = 1.1, Flash = 0.25, Shells = 32, Sparks = 75, Streaks = 32, Dust = 16, Rings = 3, Confetti = 30, Cash = 11,
		Sky = { Tint = 0.45, Dark = 0.25 }, Bolts = 3, Pillar = 0, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Legendary = {
		Cracks = 6, Final = 1.05, Freeze = 0.15, SlowMotion = 0.7, Leap = 0.9, Payoff = 3,
		Shake = 1.2, Flash = 0.32, Shells = 38, Sparks = 90, Streaks = 40, Dust = 20, Rings = 3, Confetti = 38, Cash = 13,
		Sky = { Tint = 0.5, Dark = 0.3 }, Bolts = 3, Pillar = 0.45, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Mythic = {
		Cracks = 6, Final = 1.2, Freeze = 0.2, SlowMotion = 0.9, Leap = 1, Payoff = 3.3,
		Shake = 1.35, Flash = 0.4, Shells = 42, Sparks = 105, Streaks = 48, Dust = 24, Rings = 4, Confetti = 44, Cash = 15,
		Sky = { Tint = 0.6, Dark = 0.75 }, Bolts = 3, Pillar = 0.5, Omen = 2.6, GroundCracks = 6, Glow = 12, Glitch = false,
	},
	Secret = {
		Cracks = 7, Final = 1.3, Freeze = 0.25, SlowMotion = 1, Leap = 1, Payoff = 3.5,
		Shake = 1.45, Flash = 0.4, Shells = 44, Sparks = 115, Streaks = 52, Dust = 26, Rings = 5, Confetti = 46, Cash = 16,
		Sky = { Tint = 0.7, Dark = 0.85 }, Bolts = 4, Pillar = 0.5, Omen = 2.8, GroundCracks = 6, Glow = 15, Glitch = true,
	},
} :: { [string]: any }

-- WHEN THE WORDS COME, as shares of a rarity's Payoff.
HatchConfig.Words = {
	Slam = 0.1, -- how long one slam takes
	Name = 0, Rarity = 0.15, Odds = 0.26, Size = 0.38, Mutation = 0.44,
	Count = 0.5, CountFor = 0.3, -- $/s counts up; cash and confetti fly at its end
}

return HatchConfig
