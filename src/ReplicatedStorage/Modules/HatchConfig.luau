--!strict
-- HatchConfig: every number of the golden die and the egg hatch that you may
-- want to tune. Change a number, press Play, and use the dev panel's "NEXT
-- LAUNCH" buttons to see it. Times are in seconds at normal speed; clicking and
-- fast mode shorten all of them. Nothing in here changes the odds: the server has
-- already decided.
--
-- The server ends a launch by itself after GameConfig.Reveal.MaxSeconds (75), so
-- the whole show has to stay under 70 seconds, even when nobody clicks.
--
-- HOW LONG IT TAKES, from the Meadow, where an egg climbs the most rarities (from
-- other biomes it is shorter):
--               landing to burst    landing to "continue"
--   Common          3.3                 5.8
--   Uncommon        4.6                 7.3
--   Rare            5.7                 8.6
--   Epic            7.4                10.9
--   Legendary       9.2                13.8
--   Mythic         12.9                18.1
--   Secret         14.9                20.4
--   Celestial      16.4                22.2
--   Eternal        18.6                24.7
-- The die takes 3.8 (x100 and up: +0.9, meteor shower: +1.8). The longest whole
-- show, with the longest flight and no clicks at all, is about 55 seconds.
local HatchConfig = {}

local rgb = Color3.fromRGB

-- THE GOLDEN DIE -------------------------------------------------------------------
HatchConfig.Die = {
	Before = 0.6, -- the egg creeping forward in the slingshot, before the die
	After = 0.35, -- and after it, just before the release

	Size = 5, -- studs along one side
	Ring = 13, -- how far the glowing ring is from the middle
	-- It drops in from the left and touches the floor once after the drop and once
	-- after every hop. Time and height (studs) of each hop.
	Drop = 0.42, DropHeight = 16,
	Hops = { { Time = 0.44, Height = 5 }, { Time = 0.36, Height = 3 }, { Time = 0.28, Height = 1.4 } },
	Turns = 2.25, -- full turns it rolls while hopping
	Rise = 0.3, -- rolls up onto an edge
	Teeter = 0.75, Wobble = 6, -- balances there, wobbling this many degrees
	Fall = 0.2, -- tips over onto the result
	Freeze = 0.12, -- frozen beat before the multiplier slams in
	Show = 0.95, -- the multiplier stays up
	BigFrom = 100, -- this multiplier and up gets lightning and the gold burst
	BigExtra = 0.9, -- and stays up this much longer
	Bolts = 4,
	Shake = { Bounce = 0.7, Land = 1.6, Big = 2.6, Meteor = 3 },

	-- Meteor shower: a meteor hits the multiplier
	MeteorFly = 0.65, MeteorFreeze = 0.08, MeteorShow = 1.1,
	Fov = 45,
}

-- THE HATCH ------------------------------------------------------------------------
HatchConfig.Timing = {
	LandHold = 0.1, -- frozen beat when the egg hits the ground
	Settle = 0.4, -- it wobbles back up
	-- The egg climbs one rarity per step. Every step is a little longer than the
	-- last, the same for every egg, so the rhythm never gives the answer away.
	Climb = 0.85, ClimbGrow = 0.05,
	ClimbChange = 0.42, -- how far into a step the egg changes, 0 to 1
	ClimbHit = 0.72, -- and how far in it slams back down
	ClimbEnd = 0.45, -- the last rarity stays up this much longer
	CrackGaps = { 0.4, 0.36, 0.38, 0.42, 0.5, 0.6, 0.65 }, -- the wait after crack 1, 2, 3...
	WhiteOut = 0.2, -- the shell turns white this long before it bursts
	Hush = 0.4, -- everything silent and still, right before the burst
	SignatureDelay = 0.35, -- from the creature's landing to its pose
	Signature = 1.2, -- length of that pose
	AutoContinue = 14, -- "Click to continue" clicks itself after this
	-- Other players' hatches are a short version.
	OthersGrow = 0.6, OthersShake = 0.8, OthersCreature = 2.4,
}

-- SHAKE of the camera, in short kicks. 0 = none, 1 = you feel it, 3 = strong.
HatchConfig.Shake = {
	Land = 2.6, -- the egg comes down
	Climb = 0.7, ClimbGrow = 0.18, -- each rarity it reaches, and more every step
	Crack = 1, CrackGrow = 0.2, -- each crack; every next one is this much stronger
	Final = 1.2, -- the kicks of the last shake
	FinalEvery = 0.24, -- seconds between those
	Burst = 2.4,
	Creature = 1.6, -- the creature lands; giants up to twice this
	-- Each rarity multiplies all of these with its own Shake, further down.
	Settle = 9, -- how quickly a kick dies away
	Calm = 0.1, -- what is left of it with "Reduce shake and flashes"
}

-- THE EGG'S OWN MOVEMENT
HatchConfig.Egg = {
	RockMin = 0.05, RockMax = 0.2, -- how far it rocks, calm to wild (0.1 is about 6 degrees)
	SpeedMin = 9, SpeedMax = 56, -- how fast it rocks
	Hop = 0.38, -- how high it hops when it climbs a rarity, in egg heights
	Squash = 0.3, -- how flat a slam squashes it
	Swell = 0.12, -- how much it bulges just before it bursts
	CraterSize = 6,
}

HatchConfig.Camera = {
	Fov = 45, -- close-ups of the egg and small creatures
	GiantFov = 60, -- the tallest giants
	Egg = 0.36, -- share of the screen's height the egg fills
	Push = 0.13, -- how much more of it by the end of the buildup
	ClimbPunch = 3, -- the view tightens this many degrees on every rarity
	CrackPunch = 2.6, -- and on every crack
	BurstPunch = 7, -- the burst throws it wider
}

-- Screen flashes fade in and out softly and never come closer together than Gap
-- (real seconds). Strikes of lightning keep StrikeGap.
HatchConfig.Flash = { Rise = 0.07, Fall = 0.4, Gap = 0.6, StrikeGap = 0.36 }

-- PARTICLES per effect. A rarity's own amounts are further down.
HatchConfig.Amounts = {
	LandDust = 24, LandChunks = 20,
	SlamDust = 8, SlamChunks = 5,
	ClimbSparks = 16, ClimbStreaks = 8, -- when the egg changes, plus a few per step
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

-- WHAT THE EGG LOOKS LIKE at each rarity it climbs through. Sizes are shares of
-- the egg's own height. Leave a line out and the egg doesn't have it.
--   Shell, Spots  colours of the egg and its pattern (none: the biome's own)
--   Collar        spikes around the foot       Crown   spikes around the top
--   Band          studs around the belly       Spikes  studs all over
--   Rings         rings of bricks circling it  Halo    a ring above it
--   Orbit         bits flying around it
--   Sparkles      particles a second
--   Sky           the colour behind it, how strong (Tint) and how dark (Dark)
HatchConfig.Eggs = {
	Common = {
		Orbit = { Count = 0, Size = 0.07, Colors = { rgb(255, 255, 255) } }, Sparkles = 0,
	},
	Uncommon = {
		Shell = rgb(118, 226, 104), Spots = rgb(34, 140, 60),
		Collar = { Count = 7, Tall = 0.2, Wide = 0.2, Color = rgb(40, 160, 62) },
		Orbit = { Count = 4, Size = 0.07, Colors = { rgb(150, 255, 120), rgb(255, 240, 110) } }, Sparkles = 6,
		Sky = { Color = rgb(70, 215, 100), Tint = 0.35, Dark = 0.05 },
	},
	Rare = {
		Shell = rgb(70, 150, 255), Spots = rgb(24, 74, 200),
		Collar = { Count = 7, Tall = 0.36, Wide = 0.18, Color = rgb(150, 220, 255) },
		Orbit = { Count = 5, Size = 0.08, Colors = { rgb(170, 230, 255), rgb(70, 140, 255) } }, Sparkles = 9,
		Sky = { Color = rgb(40, 120, 255), Tint = 0.5, Dark = 0.12 },
	},
	Epic = {
		Shell = rgb(166, 82, 250), Spots = rgb(92, 30, 180),
		Collar = { Count = 8, Tall = 0.32, Wide = 0.19, Color = rgb(108, 44, 204) },
		Band = { Count = 9, Size = 0.13, Color = rgb(255, 120, 240) },
		Orbit = { Count = 6, Size = 0.08, Colors = { rgb(255, 130, 240), rgb(150, 90, 255) } }, Sparkles = 12,
		Sky = { Color = rgb(150, 50, 255), Tint = 0.62, Dark = 0.2 },
	},
	Legendary = {
		Shell = rgb(255, 200, 44), Spots = rgb(230, 120, 16),
		Crown = { Count = 7, Tall = 0.3, Wide = 0.17, Color = rgb(255, 232, 120) },
		Collar = { Count = 9, Tall = 0.24, Wide = 0.18, Color = rgb(236, 128, 20) },
		Band = { Count = 9, Size = 0.14, Color = rgb(255, 250, 190) },
		Orbit = { Count = 7, Size = 0.09, Colors = { rgb(255, 240, 130), rgb(255, 170, 30) } }, Sparkles = 16,
		Sky = { Color = rgb(255, 150, 20), Tint = 0.72, Dark = 0.24 },
	},
	Mythic = {
		Shell = rgb(226, 26, 84), Spots = rgb(110, 8, 50),
		Spikes = { Count = 20, Size = 0.17, Color = rgb(255, 120, 60) },
		Collar = { Count = 9, Tall = 0.42, Wide = 0.2, Color = rgb(96, 10, 46) },
		Rings = { { Radius = 0.92, Count = 14, Tilt = 0.4, Speed = 1.1, Color = rgb(255, 60, 130) } },
		Orbit = { Count = 7, Size = 0.1, Colors = { rgb(255, 80, 120), rgb(255, 170, 70) } }, Sparkles = 20,
		Sky = { Color = rgb(255, 20, 100), Tint = 0.8, Dark = 0.36 },
	},
	Secret = {
		Shell = rgb(20, 44, 62), Spots = rgb(80, 255, 230),
		Spikes = { Count = 14, Size = 0.14, Color = rgb(80, 255, 230) },
		Band = { Count = 9, Size = 0.17, Color = rgb(80, 255, 230) },
		Crown = { Count = 6, Tall = 0.34, Wide = 0.18, Color = rgb(18, 120, 130) },
		Rings = { { Radius = 0.95, Count = 14, Tilt = 1.25, Speed = -1.4, Color = rgb(120, 255, 240) } },
		Orbit = { Count = 10, Size = 0.1, Colors = { rgb(80, 255, 230), rgb(12, 30, 44) } }, Sparkles = 24,
		Sky = { Color = rgb(0, 190, 190), Tint = 0.82, Dark = 0.5 },
	},
	Celestial = {
		Shell = rgb(255, 146, 60), Spots = rgb(255, 236, 170),
		Crown = { Count = 8, Tall = 0.36, Wide = 0.17, Color = rgb(255, 246, 214) },
		Collar = { Count = 9, Tall = 0.3, Wide = 0.19, Color = rgb(210, 60, 90) },
		Rings = {
			{ Radius = 0.94, Count = 16, Tilt = 0.32, Speed = 0.9, Color = rgb(255, 226, 130) },
			{ Radius = 1.16, Count = 18, Tilt = 0.32, Speed = 0.6, Color = rgb(255, 120, 150) },
		},
		Orbit = { Count = 6, Size = 0.17, Balls = true, Colors = { rgb(90, 200, 255), rgb(255, 214, 110), rgb(200, 120, 255) } }, Sparkles = 28,
		Sky = { Color = rgb(255, 96, 40), Tint = 0.86, Dark = 0.42 },
	},
	Eternal = {
		Shell = rgb(240, 232, 255), Spots = rgb(255, 210, 90),
		Crown = { Count = 8, Tall = 0.42, Wide = 0.18, Color = rgb(255, 214, 90) },
		Collar = { Count = 10, Tall = 0.38, Wide = 0.19, Color = rgb(186, 160, 255) },
		Halo = { Radius = 0.42, Count = 12, High = 0.86, Color = rgb(255, 240, 160) },
		Rings = {
			{ Radius = 0.98, Count = 16, Tilt = 0.6, Speed = 1.1, Color = rgb(255, 224, 120) },
			{ Radius = 1.12, Count = 16, Tilt = -0.6, Speed = -1.1, Color = rgb(190, 160, 255) },
		},
		Orbit = { Count = 8, Size = 0.13, Balls = true, Colors = { rgb(255, 110, 150), rgb(255, 226, 90), rgb(110, 255, 160), rgb(100, 190, 255) } }, Sparkles = 32,
		Sky = { Color = rgb(150, 110, 255), Tint = 0.9, Dark = 0.34 },
	},
} :: { [string]: any }

-- WHAT EACH RARITY GETS once it has stopped climbing
--   Cracks      how many cracks before it bursts
--   Final       length of the last, biggest shake
--   SlowMotion  the shell hangs in the air this long (0 = none)
--   Leap        the creature's jump out of the egg
--   Payoff      name, odds and $/s; then you can continue
--   Shake       multiplies every camera shake
--   Flash       brightness of the burst, 0 to 1
--   Shells, Sparks, Streaks, Dust      amounts at the burst
--   Rings       shock waves at the burst
--   Confetti, Cash                     amounts at the payoff
--   Bolts       lightning strikes in the last shake
--   Pillar      width of the pillar of light, times the creature's height (0 = none)
--   Omen        length of the big scene: dark sky, cracking ground, floating stones
--   GroundCracks  how many arms the cracks in the ground have
--   Glow        how long the light for other players stands (0 = none)
--   Glitch      torn picture and a jumping egg
HatchConfig.Rarities = {
	Common = {
		Cracks = 2, Final = 0.35, SlowMotion = 0, Leap = 0.5, Payoff = 2,
		Shake = 0.8, Flash = 0.12, Shells = 18, Sparks = 35, Streaks = 14, Dust = 8, Rings = 1, Confetti = 12, Cash = 6,
		Bolts = 0, Pillar = 0, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Uncommon = {
		Cracks = 3, Final = 0.4, SlowMotion = 0, Leap = 0.5, Payoff = 2.2,
		Shake = 0.9, Flash = 0.16, Shells = 22, Sparks = 45, Streaks = 18, Dust = 10, Rings = 2, Confetti = 16, Cash = 7,
		Bolts = 0, Pillar = 0, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Rare = {
		Cracks = 3, Final = 0.5, SlowMotion = 0, Leap = 0.55, Payoff = 2.4,
		Shake = 1, Flash = 0.2, Shells = 26, Sparks = 60, Streaks = 24, Dust = 12, Rings = 2, Confetti = 22, Cash = 9,
		Bolts = 0, Pillar = 0, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Epic = {
		Cracks = 4, Final = 0.8, SlowMotion = 0, Leap = 0.8, Payoff = 2.7,
		Shake = 1.1, Flash = 0.25, Shells = 32, Sparks = 75, Streaks = 32, Dust = 16, Rings = 3, Confetti = 30, Cash = 11,
		Bolts = 1, Pillar = 0, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Legendary = {
		Cracks = 5, Final = 1, SlowMotion = 0.7, Leap = 0.9, Payoff = 3,
		Shake = 1.2, Flash = 0.32, Shells = 38, Sparks = 90, Streaks = 40, Dust = 20, Rings = 3, Confetti = 38, Cash = 13,
		Bolts = 3, Pillar = 0.45, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Mythic = {
		Cracks = 5, Final = 1.2, SlowMotion = 0.9, Leap = 1, Payoff = 3.3,
		Shake = 1.3, Flash = 0.4, Shells = 42, Sparks = 105, Streaks = 48, Dust = 24, Rings = 4, Confetti = 44, Cash = 15,
		Bolts = 3, Pillar = 0.5, Omen = 2.4, GroundCracks = 6, Glow = 12, Glitch = false,
	},
	Secret = {
		Cracks = 6, Final = 1.3, SlowMotion = 1, Leap = 1, Payoff = 3.5,
		Shake = 1.4, Flash = 0.4, Shells = 44, Sparks = 115, Streaks = 52, Dust = 26, Rings = 5, Confetti = 46, Cash = 16,
		Bolts = 4, Pillar = 0.5, Omen = 2.6, GroundCracks = 6, Glow = 15, Glitch = true,
	},
	Celestial = {
		Cracks = 6, Final = 1.4, SlowMotion = 1, Leap = 1, Payoff = 3.8,
		Shake = 1.45, Flash = 0.42, Shells = 46, Sparks = 125, Streaks = 56, Dust = 26, Rings = 5, Confetti = 50, Cash = 17,
		Bolts = 4, Pillar = 0.5, Omen = 2.8, GroundCracks = 7, Glow = 18, Glitch = false,
	},
	Eternal = {
		Cracks = 7, Final = 1.5, SlowMotion = 1.1, Leap = 1, Payoff = 4,
		Shake = 1.5, Flash = 0.45, Shells = 48, Sparks = 135, Streaks = 60, Dust = 26, Rings = 6, Confetti = 54, Cash = 18,
		Bolts = 5, Pillar = 0.55, Omen = 3, GroundCracks = 8, Glow = 22, Glitch = false,
	},
} :: { [string]: any }

-- WHEN THE WORDS COME, as shares of a rarity's Payoff.
HatchConfig.Words = {
	Slam = 0.1, -- how long one slam takes
	Name = 0, Rarity = 0.15, Odds = 0.26, Size = 0.38, Skin = 0.44,
	Count = 0.5, CountFor = 0.3, -- $/s counts up; cash and confetti fly at its end
	NewBest = 0.9, -- the NEW BEST! badge
}

return HatchConfig
