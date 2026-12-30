--!strict
-- HatchConfig: every number of the dice and the egg hatch that you may
-- want to tune. Change a number, press Play, and use the dev panel's "NEXT
-- LAUNCH" buttons to see it. Times are in seconds at normal speed; clicking and
-- fast mode shorten all of them. Nothing in here changes the odds: the server has
-- already decided.
--
-- The server ends a launch by itself after GameConfig.Reveal.MaxSeconds (75), so
-- the whole show has to stay under 70 seconds, even when nobody clicks.
--
-- HOW LONG IT TAKES from the landing, from the Meadow, where an egg climbs the most
-- rarities (from other biomes it is shorter). A bigger size and a rarer skin take
-- longer, because they have more steps:
--               to the burst    to "continue"    Titanic and Cosmic
--   Common           3.1              6.3                 8.2
--   Uncommon         4.5              8.7                11.4
--   Rare             5.5             10.3                13.4
--   Epic             7.2             13.0                16.8
--   Legendary        9.0             16.6                20.8
--   Mythic          14.1             26.3                30.9
--   Secret          16.1             28.8                33.6
--   Celestial       17.6             30.6                35.6
--   Eternal         19.8             33.2                38.4
-- The dice take 3.4 (two of them) to 4.5 (seven) before that, and 0.7 more in a
-- meteor shower. The longest whole show, with the longest flight (7), all four
-- bounces (5.1) and no clicks at all (12), is about 68 seconds.
local HatchConfig = {}

local rgb = Color3.fromRGB

-- THE DICE -------------------------------------------------------------------------
-- Seconds after the release, for any number of dice: fewer are just done sooner.
HatchConfig.Dice = {
	-- The release: a white burst, seen from the front, then the camera swings aside
	Near = 0.16, Swing = 0.18, Burst = 0.5, EggOut = 0.28,
	Fov = 45,
	Dim = 0.55, -- how dark everything behind the dice gets, 0 to 1

	-- They drop in one after another
	DropAt = 0.55, DropEvery = 0.06, DropTime = 0.2, DropBounce = 0.14,
	-- Each jumps, grows and spins onto its number, overlapping with the next
	SpinEvery = 0.16, SpinTime = 0.55,
	Turns = 2, -- whole turns only
	Jump = 1.5, Grow = 1.55, -- how high (in dice) and how much larger in mid-air
	-- Its number stays above it, then flies up into the counter
	NumberStay = 0.3, NumberFly = 0.2,
	-- The total slams in, stays, and shrinks back up; then time goes on
	TotalStay = 0.78, TotalShrink = 0.2, After = 0.16,
	Flash = 0.22, Shake = 1.2,
	-- Meteor shower: this long after the total a meteor sets off and hits it
	MeteorAfter = 0.3, MeteorFly = 0.38,

	-- Sizes, as shares of the screen's height; Widest: of its width, for the whole row
	Size = 0.18, Smaller = 0.009, -- a die, and less for every die in the row
	Gap = 1.28, -- from one die to the next, in dice
	Widest = 0.76,
	RowAt = 0.77, TotalAt = 0.4, -- from the top of the screen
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
	ClimbEnd = 0.35, -- the last rarity stays up this much longer
	CrackGaps = { 0.36, 0.34, 0.38, 0.42, 0.5, 0.6, 0.65 }, -- the wait after crack 1, 2, 3...
	WhiteOut = 0.2, -- the shell turns white this long before it bursts
	Hush = 0.4, -- everything silent and still, right before the burst
	BurstFreeze = 0.08, -- the picture stands still at the burst itself

	-- After the creature has landed. These are multiplied by a rarity's Pace, except
	-- SkinTick: any faster and the changing colours would flicker.
	Show = 0.45, -- its colours flood in and it stands there
	AskSize = 0.65, -- "HOW BIG IS IT?" with its first size
	Grow = 0.8, -- each size it grows into
	AskSkin = 0.4, -- "WHICH SKIN?" before they flick past
	SkinLock = 0.55, -- the skin it has stays up
	-- The skins always come in the same order, common to rare. First whole rounds with
	-- the same short time for every skin; then one last, slower round that stops at the
	-- real one. So it never slows down on a better skin than you got.
	SkinTick = 0.1, SkinSlow = 0.16, SkinSlower = 0.06, -- slow round: the first skin, and more for each next
	Flood = 0.4, -- how long the silhouette takes to become the creature

	Signature = 1.2, -- length of its pose when its name comes
	AutoContinue = 12, -- "Click to continue" clicks itself after this
	-- Other players' hatches are a short version.
	OthersGrow = 0.6, OthersShake = 0.8, OthersCreature = 2.4,
}

-- SHAKE of the camera, in short kicks. 0 = none, 1 = you feel it, 3 = strong.
HatchConfig.Shake = {
	Land = 2.6, -- the egg comes down
	Climb = 0.7, ClimbGrow = 0.18, -- each rarity it reaches, and more every step
	Crack = 1, CrackGrow = 0.2, -- each crack; every next one is this much stronger
	Final = 1.2, -- the kicks of the last shake
	FinalEvery = 0.34, FinalLast = 0.16, -- seconds between those, at first and at the end
	Grow = 1, -- it grows a size; a little more every step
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

-- THE LIGHT RAYS that turn behind the creature
HatchConfig.RayLength = 1.15 -- in creature heights

-- LIGHTNING. A rarity's Arcs, Bolts, Burst and Storm are further down. Every strike
-- counts as a flash and keeps Flash.StrikeGap from the last one.
HatchConfig.Lightning = {
	ArcWidth = 0.13, BoltWidth = 0.8,
	Branches = 3, -- side branches of a bolt
	Near = 7, Far = 15, -- how far from the side of the egg or the creature bolts hit, in studs
}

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
--   Sky           the colour behind it, how strong (Tint) and how dark (Dark), and the
--                 Stars (how many) and Planets (up to 3) in it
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
		Sky = { Color = rgb(40, 120, 255), Tint = 0.5, Dark = 0.12, Stars = 14, Planets = { { Color = rgb(255, 214, 150) } } },
	},
	Epic = {
		Shell = rgb(166, 82, 250), Spots = rgb(92, 30, 180),
		Collar = { Count = 8, Tall = 0.32, Wide = 0.19, Color = rgb(108, 44, 204) },
		Band = { Count = 9, Size = 0.13, Color = rgb(255, 120, 240) },
		Orbit = { Count = 6, Size = 0.08, Colors = { rgb(255, 130, 240), rgb(150, 90, 255) } }, Sparkles = 12,
		Sky = { Color = rgb(150, 50, 255), Tint = 0.62, Dark = 0.2, Stars = 18, Planets = { { Color = rgb(255, 120, 220), Ring = rgb(255, 214, 250) } } },
	},
	Legendary = {
		Shell = rgb(255, 200, 44), Spots = rgb(230, 120, 16),
		Crown = { Count = 7, Tall = 0.3, Wide = 0.17, Color = rgb(255, 232, 120) },
		Collar = { Count = 9, Tall = 0.24, Wide = 0.18, Color = rgb(236, 128, 20) },
		Band = { Count = 9, Size = 0.14, Color = rgb(255, 250, 190) },
		Orbit = { Count = 7, Size = 0.09, Colors = { rgb(255, 240, 130), rgb(255, 170, 30) } }, Sparkles = 16,
		Sky = { Color = rgb(255, 150, 20), Tint = 0.72, Dark = 0.24, Stars = 18, Planets = { { Color = rgb(255, 236, 150), Ring = rgb(255, 140, 60) }, { Color = rgb(255, 120, 70) } } },
	},
	Mythic = {
		Shell = rgb(226, 26, 84), Spots = rgb(110, 8, 50),
		Spikes = { Count = 20, Size = 0.17, Color = rgb(255, 120, 60) },
		Collar = { Count = 9, Tall = 0.42, Wide = 0.2, Color = rgb(96, 10, 46) },
		Rings = { { Radius = 0.92, Count = 14, Tilt = 0.4, Speed = 1.1, Color = rgb(255, 60, 130) } },
		Orbit = { Count = 7, Size = 0.1, Colors = { rgb(255, 80, 120), rgb(255, 170, 70) } }, Sparkles = 20,
		Sky = { Color = rgb(255, 20, 100), Tint = 0.8, Dark = 0.36, Stars = 24, Planets = { { Color = rgb(150, 20, 80), Ring = rgb(255, 130, 90) }, { Color = rgb(255, 90, 60) } } },
	},
	Secret = {
		Shell = rgb(20, 44, 62), Spots = rgb(80, 255, 230),
		Spikes = { Count = 14, Size = 0.14, Color = rgb(80, 255, 230) },
		Band = { Count = 9, Size = 0.17, Color = rgb(80, 255, 230) },
		Crown = { Count = 6, Tall = 0.34, Wide = 0.18, Color = rgb(18, 120, 130) },
		Rings = { { Radius = 0.95, Count = 14, Tilt = 1.25, Speed = -1.4, Color = rgb(120, 255, 240) } },
		Orbit = { Count = 10, Size = 0.1, Colors = { rgb(80, 255, 230), rgb(12, 30, 44) } }, Sparkles = 24,
		Sky = { Color = rgb(0, 190, 190), Tint = 0.82, Dark = 0.5, Stars = 30, Planets = { { Color = rgb(16, 90, 110), Ring = rgb(110, 255, 236) }, { Color = rgb(60, 220, 200) }, { Color = rgb(200, 255, 250) } } },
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
		Sky = { Color = rgb(255, 96, 40), Tint = 0.86, Dark = 0.42, Stars = 34, Planets = { { Color = rgb(255, 190, 90), Ring = rgb(255, 246, 200) }, { Color = rgb(150, 90, 230), Ring = rgb(230, 180, 255) }, { Color = rgb(90, 200, 255) } } },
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
		Sky = { Color = rgb(150, 110, 255), Tint = 0.9, Dark = 0.34, Stars = 40, Planets = { { Color = rgb(255, 214, 100), Ring = rgb(255, 255, 255) }, { Color = rgb(120, 220, 255), Ring = rgb(255, 190, 240) }, { Color = rgb(255, 130, 170) } } },
	},
} :: { [string]: any }

-- WHAT EACH RARITY GETS once it has stopped climbing
--   Cracks      how many cracks before it bursts
--   Final       length of the last, biggest shake
--   SlowMotion  the shell hangs in the air this long (0 = none)
--   Leap        the creature's jump out of the egg
--   Pace        length of the size and skin steps, times those in Timing
--   Rounds      whole quick rounds of all skins before the slow one
--   Payoff      name, odds and $/s; then you can continue
--   Shake       multiplies every camera shake
--   Flash       brightness of the burst, 0 to 1
--   Shells      crumbs that fly with the big pieces of the shell
--   Sparks, Streaks, Dust              amounts at the burst
--   Rings       shock waves at the burst
--   Confetti, Cash                     amounts at the payoff
--   Arcs        small arcs over the shell with every crack, and in the last shake
--   Bolts       lightning strikes in the last shake
--   Burst       bolts that strike around the egg at the burst, all at once
--   Storm       strikes after it, while the creature rises and grows
--   Rays        strength of the rays behind the creature, 0 to 1
--   Pillar      width of the pillar of light, times the creature's height (0 = none)
--   Omen        length of the big scene: dark sky, cracking ground, floating stones
--   GroundCracks  how many arms the cracks in the ground have
--   Glow        how long the light for other players stands (0 = none)
--   Glitch      torn picture and a jumping egg
HatchConfig.Rarities = {
	Common = {
		Cracks = 2, Final = 0.3, SlowMotion = 0, Leap = 0.45, Payoff = 1.25, Pace = 0.45, Rounds = 1,
		Shake = 0.8, Flash = 0.12, Shells = 8, Sparks = 35, Streaks = 14, Dust = 8, Rings = 1, Confetti = 12, Cash = 6,
		Arcs = 0, Bolts = 0, Burst = 0, Storm = 0, Rays = 0.35, Pillar = 0, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Uncommon = {
		Cracks = 3, Final = 0.4, SlowMotion = 0, Leap = 0.5, Payoff = 1.8, Pace = 0.65, Rounds = 1,
		Shake = 0.9, Flash = 0.16, Shells = 10, Sparks = 45, Streaks = 18, Dust = 10, Rings = 2, Confetti = 16, Cash = 7,
		Arcs = 0, Bolts = 0, Burst = 0, Storm = 0, Rays = 0.4, Pillar = 0, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Rare = {
		Cracks = 3, Final = 0.5, SlowMotion = 0, Leap = 0.55, Payoff = 2.1, Pace = 0.75, Rounds = 1,
		Shake = 1, Flash = 0.2, Shells = 12, Sparks = 60, Streaks = 24, Dust = 12, Rings = 2, Confetti = 22, Cash = 9,
		Arcs = 0, Bolts = 0, Burst = 0, Storm = 0, Rays = 0.5, Pillar = 0, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Epic = {
		Cracks = 4, Final = 0.8, SlowMotion = 0, Leap = 0.8, Payoff = 2.5, Pace = 0.9, Rounds = 1,
		Shake = 1.1, Flash = 0.25, Shells = 14, Sparks = 75, Streaks = 32, Dust = 16, Rings = 3, Confetti = 30, Cash = 11,
		Arcs = 1, Bolts = 0, Burst = 0, Storm = 0, Rays = 0.6, Pillar = 0, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Legendary = {
		Cracks = 5, Final = 1, SlowMotion = 0.7, Leap = 0.9, Payoff = 2.9, Pace = 1, Rounds = 2,
		Shake = 1.2, Flash = 0.32, Shells = 16, Sparks = 90, Streaks = 40, Dust = 20, Rings = 3, Confetti = 38, Cash = 13,
		Arcs = 2, Bolts = 3, Burst = 3, Storm = 0, Rays = 0.7, Pillar = 0.45, Omen = 0, GroundCracks = 0, Glow = 0, Glitch = false,
	},
	Mythic = {
		Cracks = 5, Final = 1.2, SlowMotion = 0.9, Leap = 1, Payoff = 3.2, Pace = 1.1, Rounds = 2,
		Shake = 1.3, Flash = 0.4, Shells = 18, Sparks = 105, Streaks = 48, Dust = 24, Rings = 4, Confetti = 44, Cash = 15,
		Arcs = 3, Bolts = 3, Burst = 4, Storm = 4, Rays = 0.8, Pillar = 0.5, Omen = 2.4, GroundCracks = 6, Glow = 12, Glitch = false,
	},
	Secret = {
		Cracks = 6, Final = 1.3, SlowMotion = 1, Leap = 1, Payoff = 3.4, Pace = 1.15, Rounds = 2,
		Shake = 1.4, Flash = 0.4, Shells = 20, Sparks = 115, Streaks = 52, Dust = 26, Rings = 5, Confetti = 46, Cash = 16,
		Arcs = 3, Bolts = 4, Burst = 5, Storm = 5, Rays = 0.85, Pillar = 0.5, Omen = 2.6, GroundCracks = 6, Glow = 15, Glitch = true,
	},
	Celestial = {
		Cracks = 6, Final = 1.4, SlowMotion = 1, Leap = 1, Payoff = 3.6, Pace = 1.2, Rounds = 2,
		Shake = 1.45, Flash = 0.42, Shells = 20, Sparks = 125, Streaks = 56, Dust = 26, Rings = 5, Confetti = 50, Cash = 17,
		Arcs = 3, Bolts = 4, Burst = 6, Storm = 6, Rays = 0.9, Pillar = 0.5, Omen = 2.8, GroundCracks = 7, Glow = 18, Glitch = false,
	},
	Eternal = {
		Cracks = 7, Final = 1.5, SlowMotion = 1.1, Leap = 1, Payoff = 3.8, Pace = 1.25, Rounds = 2,
		Shake = 1.5, Flash = 0.45, Shells = 22, Sparks = 135, Streaks = 60, Dust = 26, Rings = 6, Confetti = 54, Cash = 18,
		Arcs = 3, Bolts = 5, Burst = 6, Storm = 8, Rays = 1, Pillar = 0.55, Omen = 3, GroundCracks = 8, Glow = 22, Glitch = false,
	},
} :: { [string]: any }

-- MYTHICAL AND RARER (rank 6 to 9): what comes on top of their row above.
HatchConfig.Mythic = {
	-- THE EGG from the moment it lands: a dark shell, its pattern and runes glowing
	Egg = {
		Shell = rgb(16, 10, 26), Dark = 0.82, -- the shell is this much of that colour
		Dim = 0.6, -- how much darker the glow is between two heartbeats
		Runes = 6, RuneSize = 0.2, -- how many, and their size in egg heights
		Throb = 0.05, -- how much the egg swells with a beat
	},
	-- DARKNESS from the landing to the burst, and the half-light the creature is shown in.
	-- Hint: how much of the entrance's colour is left in the black sky; Dark: see
	-- BiomeView.setMood; Dim: how much darker the whole picture gets on top of that
	Night = { Hint = 0.2, Dark = 1, Dim = 0.16 },
	Dusk = { Hint = 0.32, Dark = 0.55, Dim = 0 },
	Light = 2, Outline = 0.3, -- in the dark the egg shines this much brighter; how see-through its rim is
	Lamp = 1.4, -- brightness of the light that goes along in front of the creature
	-- HEARTBEAT in beats a minute, at the landing and at the burst; Gap: never closer
	-- together than this in real seconds, also when the player hurries
	Heart = { Slow = 50, Fast = 115, Gap = 0.42 },

	-- TIME SLOWS after the last shake and the ground splits; then silence, then the burst
	Split = {
		Time = 1.3, Slow = 0.16, -- how fast things still move
		Grey = 0.45, -- how much colour the picture loses
		Reach = 46, Arms = 2, Sections = 5, -- the cracks: studs from the egg, arms on top of GroundCracks, bends
		Before = 0.55, -- share of them that is already open before
		Rocks = 12, Push = 1.4, -- earth thrown up; how far the camera moves in
	},
	Hush = 0.45,

	-- THE CIRCLE of the camera around the creature, once its size and skin are known
	Circle = {
		Time = 6.4, NameAt = 0.6, -- how far into it the name comes, 0 to 1
		Turn = 205, CalmTurn = 90, -- degrees; what the camera itself moves comes on top
		Widest = 34, -- degrees the camera goes to the side, if the lane has room
		Close = 0.65, -- how close it starts, as a share of the usual distance
		Low = 5, Top = 0.92, -- its height in studs at the start; at the top, in creature heights
	},
	-- THE NAME: size and place of the words, and what it does to the picture
	-- Every line keeps clear of the next one at its full height, outline included: a line
	-- is 100 times its size high, centred on At, and its outline and lip take 8 more.
	Name = { Size = 1.1, Width = 1100, At = 58, Rarity = 0.5, RarityAt = 146, Odds = 0.44, OddsAt = 206, Low = 0.05, Slam = 0.44, From = 2.6, Shake = 2.2, Flash = 0.22 },

	-- THE BEAM in the sky that everybody sees when the show is over
	Beam = { Seconds = 8, Rise = 1.6, Fall = 2.2, Width = 26, Reach = 550, MinWidth = 13, Most = 3 },
	-- ENTRANCES. Sizes are shares of the creature's height. Everything stands behind and
	-- beside it, open to the camera. MythicEntrance builds them from:
	--   Glow     the colour of the egg's veins and the lights
	--   Colors   of all pieces             Tune  its melody in SoundMythic
	--   Columns  rise from the ground to its left and right. Shape: "Flame", "Crystal",
	--            "Lava", "Water", "Light", "Twister", "Curtain" or "Cubes"; Tall, Wide;
	--            Lean outwards; Core: colour of the glowing inside; Sway and Rate: how far
	--            and how fast they bend; Wave up and down; Float above the ground; Jump:
	--            they skip sideways, this many seconds apart. Flames, crystals and
	--            water are made of 7 parts, curtains and light of 6, the rest of 4 or 5.
	--            An entrance stays below 60 parts, the ring's bricks included.
	--   Fall     pieces that fall: Speed in studs a second (below 0 they rise), Shape:
	--            "Star", "Shard", "Flat" or "Ball"
	--   Swirl    pieces that circle it: Speed in radians a second; Jump: they skip from
	--            place to place, this many seconds apart
	--   Motes    particles: Texture "Spark", "Smoke" or "Fire", Rate, Size in studs, Up, Side
	--   Quake    strength of the rumbling    Bolts  more lightning during the circle (silent)
	Columns = 0.45, -- how far they are up when it lands; the circle brings the rest
	RingTime = 1, RingBricks = 8,
	Default = { -- its colours come from the rarity
		Columns = { Count = 5, Shape = "Crystal", Tall = 0.6, Wide = 0.17, Lean = 0.16 },
		Swirl = { Count = 10, Shape = "Star", Size = 0.022, Speed = 0.7 },
		Motes = { Texture = "Spark", Rate = 14, Size = 1.6, Up = 9 },
	},
	Entrances = {
		["Omega Yolk Dragon"] = { -- a golden sun
			Tune = 1, Glow = rgb(255, 190, 40), Colors = { rgb(255, 196, 40), rgb(255, 236, 130), rgb(255, 140, 30) },
			Columns = { Count = 5, Shape = "Flame", Tall = 0.72, Wide = 0.2, Lean = 0.14, Core = rgb(255, 246, 190), Sway = 0.06, Rate = 2.2 },
			Fall = { Count = 8, Shape = "Star", Size = 0.022, Speed = 9 },
			Swirl = { Count = 8, Shape = "Star", Size = 0.028, Speed = 0.7 },
			Motes = { Texture = "Spark", Rate = 16, Size = 1.8, Up = 10 },
		},
		["Cryo Leviathan"] = { -- ice
			Tune = 2, Glow = rgb(90, 220, 255), Colors = { rgb(120, 214, 255), rgb(206, 244, 255), rgb(60, 140, 230) },
			Columns = { Count = 5, Shape = "Crystal", Tall = 0.8, Wide = 0.2, Lean = 0.16 },
			Fall = { Count = 14, Shape = "Shard", Size = 0.03, Speed = 30 },
			Motes = { Texture = "Smoke", Rate = 9, Size = 6, Up = 2 },
		},
		["Frostquake Mammoth"] = { -- a blizzard and an earthquake
			Tune = 3, Glow = rgb(120, 200, 255), Colors = { rgb(236, 246, 255), rgb(150, 196, 240), rgb(84, 120, 190) },
			Columns = { Count = 5, Shape = "Crystal", Tall = 0.55, Wide = 0.26, Lean = 0.26 },
			Fall = { Count = 8, Shape = "Flat", Size = 0.02, Speed = 24 },
			Swirl = { Count = 8, Shape = "Flat", Size = 0.02, Speed = 1.7 },
			Motes = { Texture = "Smoke", Rate = 12, Size = 5, Up = -3, Side = 24 },
			Quake = 1.3,
		},
		["Hellwing Dragon"] = { -- fire
			Tune = 4, Glow = rgb(255, 84, 20), Colors = { rgb(255, 92, 20), rgb(255, 176, 40), rgb(214, 30, 24) },
			Columns = { Count = 6, Shape = "Flame", Tall = 0.78, Wide = 0.21, Lean = 0.08, Core = rgb(255, 226, 80), Sway = 0.1, Rate = 5 },
			Swirl = { Count = 9, Shape = "Star", Size = 0.018, Speed = 1.2 },
			Motes = { Texture = "Fire", Rate = 24, Size = 5, Up = 26 },
		},
		["Caldera Colossus"] = { -- an eruption
			Tune = 5, Glow = rgb(255, 120, 20), Colors = { rgb(62, 50, 60), rgb(88, 66, 70), rgb(255, 120, 30) },
			Columns = { Count = 6, Shape = "Lava", Tall = 0.62, Wide = 0.2, Lean = 0.14, Core = rgb(255, 130, 30), Sway = 0.14, Rate = 5 },
			Fall = { Count = 14, Shape = "Star", Size = 0.03, Speed = 38 },
			Motes = { Texture = "Fire", Rate = 20, Size = 4, Up = 34 },
			Quake = 1,
		},
		["Tidecrown Kraken"] = { -- water and bubbles
			Tune = 6, Glow = rgb(60, 240, 225), Colors = { rgb(50, 170, 230), rgb(120, 236, 240), rgb(30, 100, 200) },
			Columns = { Count = 5, Shape = "Water", Tall = 0.72, Wide = 0.21, Lean = 0.1, Sway = 0.05, Rate = 2, Wave = 0.06 },
			Fall = { Count = 14, Shape = "Ball", Size = 0.032, Speed = -13, Clear = 0.35 },
			Motes = { Texture = "Spark", Rate = 12, Size = 1.4, Up = 14 },
		},
		["Aurora Qilin"] = { -- northern lights
			Tune = 7, Glow = rgb(110, 255, 190), Colors = { rgb(90, 255, 170), rgb(80, 210, 255), rgb(190, 120, 255) },
			Columns = { Count = 5, Shape = "Curtain", Tall = 0.85, Wide = 0.13, Lean = 0.04, Sway = 0.05, Rate = 1.4, Wave = 0.04, Float = 0.08 },
			Swirl = { Count = 12, Shape = "Star", Size = 0.02, Speed = 0.6 },
			Motes = { Texture = "Spark", Rate = 14, Size = 1.6, Up = 6 },
		},
		ERR_EGG_NOT_FOUND = { -- a glitch
			Tune = 8, Glow = rgb(255, 0, 200), Colors = { rgb(255, 0, 200), rgb(0, 255, 220), rgb(24, 20, 40) },
			Columns = { Count = 7, Shape = "Cubes", Tall = 0.66, Wide = 0.13, Lean = 0.03, Jump = 0.42 },
			Swirl = { Count = 18, Shape = "Block", Size = 0.035, Speed = 0.9, Jump = 0.42 },
		},
		["Eggsistential Dread"] = { -- the void
			Tune = 9, Glow = rgb(150, 70, 255), Colors = { rgb(22, 12, 40), rgb(60, 26, 110), rgb(140, 70, 230) },
			Columns = { Count = 5, Shape = "Flame", Tall = 0.9, Wide = 0.17, Lean = -0.1, Core = rgb(170, 90, 255), Sway = 0.05, Rate = 1.5 },
			Fall = { Count = 8, Shape = "Shard", Size = 0.03, Speed = -10 },
			Swirl = { Count = 8, Shape = "Ball", Size = 0.03, Speed = -0.8 },
			Motes = { Texture = "Smoke", Rate = 9, Size = 6, Up = 7 },
		},
		["Cosmic Stag"] = { -- stars and planets
			Tune = 10, Glow = rgb(110, 200, 255), Colors = { rgb(255, 236, 150), rgb(150, 110, 255), rgb(110, 220, 255) },
			Fall = { Count = 14, Shape = "Star", Size = 0.024, Speed = 26 },
			Swirl = { Count = 9, Shape = "Ball", Size = 0.06, Speed = 0.5 },
			Columns = { Count = 4, Shape = "Crystal", Tall = 0.5, Wide = 0.16, Lean = 0.2, Core = rgb(255, 244, 190) },
			Motes = { Texture = "Spark", Rate = 18, Size = 2, Up = 5 },
		},
		["Stormfeather Phoenix"] = { -- a storm
			Tune = 11, Glow = rgb(255, 220, 60), Colors = { rgb(60, 120, 240), rgb(150, 210, 255), rgb(255, 224, 60) },
			Columns = { Count = 6, Shape = "Twister", Tall = 0.72, Wide = 0.17, Lean = 0.1, Sway = 0.05, Rate = 5 },
			Swirl = { Count = 18, Shape = "Flat", Size = 0.032, Speed = 2 },
			Motes = { Texture = "Smoke", Rate = 10, Size = 6, Up = 4, Side = 18 },
			Bolts = 5,
		},
		["Starveil Jellyfish"] = { -- a night sky that sinks down
			Tune = 13, Glow = rgb(255, 232, 110), Colors = { rgb(92, 84, 226), rgb(255, 226, 90), rgb(160, 190, 250) },
			Columns = { Count = 5, Shape = "Curtain", Tall = 0.7, Wide = 0.12, Lean = 0.08, Sway = 0.07, Rate = 1.1, Wave = 0.05, Float = 0.12 },
			Fall = { Count = 14, Shape = "Star", Size = 0.024, Speed = 7 },
			Motes = { Texture = "Spark", Rate = 16, Size = 1.8, Up = 3 },
		},
		["Cinderplate Scorpion"] = { -- the ground breaks open
			Tune = 14, Glow = rgb(255, 170, 30), Colors = { rgb(44, 30, 36), rgb(206, 48, 32), rgb(255, 184, 40) },
			Columns = { Count = 6, Shape = "Crystal", Tall = 0.5, Wide = 0.2, Lean = -0.24 },
			Fall = { Count = 10, Shape = "Shard", Size = 0.026, Speed = -16 },
			Motes = { Texture = "Fire", Rate = 18, Size = 3.4, Up = 18 },
			Quake = 1.2,
		},
		["Reefmane Sea Dragon"] = { -- a swell full of coral light
			Tune = 15, Glow = rgb(255, 130, 120), Colors = { rgb(40, 190, 190), rgb(255, 120, 110), rgb(160, 246, 230) },
			Columns = { Count = 5, Shape = "Water", Tall = 0.5, Wide = 0.26, Lean = 0.2, Sway = 0.07, Rate = 1.5, Wave = 0.1 },
			Swirl = { Count = 12, Shape = "Ball", Size = 0.03, Speed = 0.9 },
			Motes = { Texture = "Spark", Rate = 12, Size = 1.6, Up = 11 },
		},
		["Tempest Serpent"] = { -- a thunderstorm with golden light
			Tune = 16, Glow = rgb(255, 210, 80), Colors = { rgb(74, 100, 160), rgb(176, 206, 240), rgb(255, 204, 70) },
			Columns = { Count = 5, Shape = "Twister", Tall = 0.85, Wide = 0.15, Lean = 0.16, Sway = 0.08, Rate = 6 },
			Fall = { Count = 10, Shape = "Flat", Size = 0.024, Speed = 32 },
			Motes = { Texture = "Smoke", Rate = 10, Size = 7, Up = 2, Side = 22 },
			Bolts = 6,
		},
		["The Zeroth Hatchling"] = { -- creation, in every colour
			Tune = 12, Glow = rgb(255, 236, 170), Colors = { rgb(255, 90, 130), rgb(255, 214, 70), rgb(110, 240, 130), rgb(80, 190, 255), rgb(190, 110, 255) },
			Columns = { Count = 5, Shape = "Light", Tall = 0.95, Wide = 0.24, Lean = 0.06, Sway = 0.02, Rate = 1.2 },
			Fall = { Count = 10, Shape = "Star", Size = 0.024, Speed = -12 },
			Swirl = { Count = 10, Shape = "Ball", Size = 0.045, Speed = 0.8 },
			Motes = { Texture = "Spark", Rate = 18, Size = 2, Up = 10 },
		},
	} :: { [string]: any },
}

-- WHEN THE WORDS COME, as shares of a rarity's Payoff.
HatchConfig.Words = {
	Slam = 0.1, -- how long one slam takes
	Name = 0, Rarity = 0.14, Odds = 0.26,
	Count = 0.42, CountFor = 0.34, -- $/s counts up; cash and confetti fly at its end
	NewBest = 0.86, -- the NEW BEST! badge
}

return HatchConfig
