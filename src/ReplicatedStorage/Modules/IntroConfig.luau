--!strict
-- IntroConfig: everything to tune in the cinematic intro. Times are seconds from its start.
--   Shots      when each shot begins; "Jump to shot" in the dev panel uses them
--   Camera     the camera points. Between two of them the camera glides; Cut = true starts a new
--              shot. Eye and Look are studs from Frame: "World", "Pad" (the player's mark), "Home"
--              (where they stand afterwards), "Comet", "Egg", "Crater" or "Stage" (the player in the finale).
--              Everything looks down the lane along +X; Roll is in degrees.
--   Tour       the nine biomes the egg flies through, its path, and what it picks up in each
--   Clocks     sets the biomes' own moving scenery so that it is there when the egg is
--   Creatures  who breaks out of the ground, in this order
local v = Vector3.new

local IntroConfig = {
	Length = 34.8,
	SkipAfter = 2, -- seconds before the Skip button shows
	LoadLimit = 10, -- seconds of loading before the game starts without the intro
	LogoAtLoad = 1.8, -- seconds of the logo over the Meadow, at the end of the loading screen
	LogoEye = v(-46, 22, 0), LogoLook = v(120, 30, 0),
	LoadStops = { 150, 800, 1700, 3000, 4300, 5700, 7100, 8400, 9600 }, -- X, each looked at once behind the loading screen
	LoadStopSeconds = 0.35,
	ViewRange = 1500, ChunksPerFrame = 8, -- scenery around the camera, more than while playing

	Shots = {
		{ Name = "Arrival", At = 0 },
		{ Name = "Charge", At = 4 },
		{ Name = "Launch", At = 8 },
		{ Name = "Meadow", At = 9.6 },
		{ Name = "Forest", At = 10.9 },
		{ Name = "Savanna", At = 12.3 },
		{ Name = "Snow", At = 13.75 },
		{ Name = "Rainbow", At = 15.1 },
		{ Name = "Cosmic", At = 16.3 },
		{ Name = "Volcano", At = 17.7 },
		{ Name = "Sunken Kingdom", At = 18.85 },
		{ Name = "Sky Temple", At = 20.1 },
		{ Name = "Rumble", At = 21.3 },
		{ Name = "Eruption", At = 23.1 },
		{ Name = "Beasts", At = 23.9 },
		{ Name = "All four", At = 28.2 },
		{ Name = "Logo", At = 29.8 },
		{ Name = "Zero", At = 31.8 },
	},

	-- WHERE (studs)
	Pad = v(-13, 1, 0),
	HomeX = -25, -- in the player's own lane, a few steps from the launch pad
	Cleared = { { "Finish" }, { "Biome9_SkyTemple", "Backdrop" } }, -- in YeetMap: what is out of the way from Clear on
	Stage = v(9735, -5, 0), -- the tiny player in the wide shot
	SlingshotScale = 0.5, SmallScale = 0.34, -- in the player's hands: the best one, and the one that drops

	-- What happens when. Every part of the intro hears about these, and about Enter and Best with
	-- the number of the biome, and Rise with the number of the creature.
	Events = {
		Comet = 0, Slam = 3.2, Charge = 4, Silence = 7.72, Release = 8, Snap = 9.35,
		Skip = 11.85, Burst = 14.55, Plunge = 18.85, Surface = 20.05, Clear = 20.9,
		Impact = 21.3, Rumble = 22, Erupt = 23.1, Wide = 28.2, Logo = 29.8, LogoOut = 31.7,
		Home = 31.8, Beam = 32.1, Shatter = 33, Bonk = 33.55, Catch = 33.95, Curtain = 34.25,
	},
	-- When the player shows up in the dust, and when they pull back.
	Hands = { Appear = 3.2, DrawFrom = 4.3, DrawTo = 6.6 },

	Comet = {
		{ At = 0, X = 10300, Y = 760, Z = 60 }, { At = 0.75, X = 9500, Y = 520, Z = 0 },
		{ At = 1.6, X = 6300, Y = 300, Z = -20 }, { At = 2.5, X = 2200, Y = 260, Z = 20 },
		{ At = 2.95, X = 420, Y = 200, Z = 10 }, { At = 3.2, X = -10, Y = 3, Z = 0 },
	},

	-- Enter: the egg is in it and its name shows. Best: its best moment, where the egg is slow.
	-- Mark: from then on the egg wears what this biome gives it.
	Tour = {
		{ Biome = "Meadow", Enter = 9.6, Best = 10.6, Mark = 9.9 },
		{ Biome = "Forest", Enter = 10.9, Best = 11.85, Mark = 11.2 },
		{ Biome = "Savanna", Enter = 12.3, Best = 13.4, Mark = 12.9 },
		{ Biome = "Snow", Enter = 13.75, Best = 14.55, Mark = 14.55 },
		{ Biome = "Rainbow", Enter = 15.1, Best = 15.75, Mark = 15.35 },
		{ Biome = "Cosmic", Enter = 16.3, Best = 17.1, Mark = 16.9 },
		{ Biome = "Volcano", Enter = 17.7, Best = 18.3, Mark = 18.2 },
		{ Biome = "Sunken Kingdom", Enter = 18.85, Best = 19.55, Mark = 18.9 },
		{ Biome = "Sky Temple", Enter = 20.1, Best = 20.95, Mark = 20.75 },
	},
	-- At this second of the intro a biome's scenery is at second Is of its own round. Rate: how much
	-- faster it runs.
	Clocks = {
		MeadowMover = { At = 10.6, Is = 5.05, Rate = 1 }, -- the train is on the bridge
		SavannaMover = { At = 13.4, Is = 27, Rate = 6 }, -- the herd runs
		VolcanoMover = { At = 18.3, Is = 4, Rate = 1 }, -- the eruption
		SunkenKingdomMover = { At = 19.55, Is = 31, Rate = 1 }, -- the whale is over the lane
	} :: { [string]: { At: number, Is: number, Rate: number } },
	-- The spiral around the roller coaster: From and To are points of its real track.
	Coaster = { Start = 15.3, End = 16.1, From = 74, To = 150, Radius = 12, Turns = 2.5 },
	Snowbank = v(1752, -5, 0), Surface = 190, -- where the snowbank is, and how high the water stands
	Egg = {
		HeldSize = 2, Size = 4.6, EndSize = 9,
		Path = {
			{ At = 8, X = -11, Y = 5.2, Z = 0 }, { At = 8.12, X = -6, Y = 5.8, Z = 0 }, { At = 9.35, X = 15, Y = 9, Z = 0 },
			-- Meadow: over the grass, under the train
			{ At = 9.75, X = 40, Y = -1.6, Z = -10 }, { At = 10.35, X = 88, Y = -1.6, Z = -5 }, { At = 10.65, X = 112, Y = 4, Z = 0 }, { At = 10.9, X = 165, Y = 18, Z = 14 },
			-- Forest: left, right, and off the river
			{ At = 11.2, X = 225, Y = 26, Z = 44 }, { At = 11.55, X = 312, Y = 32, Z = -40 }, { At = 11.85, X = 360, Y = 14.6, Z = -76 }, { At = 11.95, X = 380, Y = 25, Z = -57 }, { At = 12.1, X = 445, Y = 34, Z = -34 },
			-- Savanna: beside the herd
			{ At = 12.35, X = 560, Y = 30, Z = 0 }, { At = 12.8, X = 860, Y = 30, Z = -40 }, { At = 13.2, X = 1095, Y = 34, Z = 56 }, { At = 13.5, X = 1160, Y = 36, Z = 58 },
			-- Snow: through the snowbank
			{ At = 13.8, X = 1310, Y = 24, Z = 10 }, { At = 14.4, X = 1705, Y = 5, Z = 0 }, { At = 14.7, X = 1785, Y = 8, Z = 0 }, { At = 15, X = 2250, Y = 40, Z = -40 },
			-- Cosmic: slow past the planet
			{ At = 16.4, X = 3650, Y = 190, Z = -60 }, { At = 16.85, X = 4360, Y = 316, Z = 6 }, { At = 17.35, X = 4440, Y = 326, Z = 16 }, { At = 17.6, X = 4800, Y = 300, Z = 40 },
			-- Volcano: through the fire over the crater
			{ At = 17.85, X = 5400, Y = 270, Z = 110 }, { At = 18.15, X = 5945, Y = 304, Z = 184 }, { At = 18.4, X = 6035, Y = 316, Z = 184 }, { At = 18.6, X = 6260, Y = 280, Z = 140 },
			-- Sunken Kingdom: in, past the whale, out
			{ At = 18.85, X = 6580, Y = 190, Z = 30 }, { At = 19.05, X = 6790, Y = 72, Z = -6 }, { At = 19.35, X = 7230, Y = 82, Z = -14 }, { At = 19.7, X = 7330, Y = 90, Z = -10 },
			{ At = 19.9, X = 7700, Y = 84, Z = 0 }, { At = 20.05, X = 7950, Y = 190, Z = 0 }, { At = 20.18, X = 8160, Y = 226, Z = 0 },
			-- Sky Temple: under the golden bridge, up into the sun, down
			{ At = 20.42, X = 8900, Y = 62, Z = 0 }, { At = 20.58, X = 9240, Y = 68, Z = 0 }, { At = 20.64, X = 9300, Y = 84, Z = 0 }, { At = 20.85, X = 9540, Y = 320, Z = 0 },
			{ At = 21, X = 9610, Y = 345, Z = 0 }, { At = 21.3, X = 9890, Y = -4, Z = 0 },
		},
	},

	-- Crater: the hole the creatures come out of. Creatures: Rise: when it breaks out, alone in its own
	-- shot (its camera points are in Camera). At: where it stands with the others. Turn: degrees to the
	-- side. SoloAt, SoloTurn: the same until then, if it is different. Scale: how much bigger than usual.
	Crater = { At = v(9890, -5, 0), Radius = 62 },
	Creatures = {
		{ Name = "Cinderplate Scorpion", Tier = "Mythic", Rise = 23.9, At = v(9908, 2, -77), SoloAt = v(9870, 4, -76), Turn = 20, SoloTurn = 14 }, -- claws its way out
		{ Name = "Reefmane Sea Dragon", Tier = "Mythic", Rise = 24.9, At = v(9908, 6, -206), Turn = 42, SoloTurn = 30 }, -- straight up through the lava
		{ Name = "Tempest Serpent", Tier = "Mythic", Rise = 25.9, At = v(9898, -2, 128), Turn = -30, SoloTurn = 36 }, -- up around the column of fire
		{ Name = "Starveil Jellyfish", Tier = "Mythic", Rise = 26.9, At = v(10015, -3, 28), Turn = -5, Scale = 2 }, -- the biggest, slowly, behind them all
	} :: { any },

	Camera = {
		-- 1 ARRIVAL: through the clouds, over the whole map, down onto the pad
		{ At = 0, Frame = "Comet", Eye = v(150, -22, 40), Look = v(-60, 20, 0), Fov = 62, Roll = -8, Cut = true },
		{ At = 0.75, Frame = "Comet", Eye = v(80, 26, 22), Look = v(-160, -50, 0), Fov = 78, Roll = 5 },
		{ At = 1.6, Frame = "Comet", Eye = v(92, 40, -26), Look = v(-240, -95, 0), Fov = 92, Roll = -6 },
		{ At = 2.55, Frame = "Comet", Eye = v(84, 34, 20), Look = v(-220, -80, 0), Fov = 96, Roll = 5 },
		{ At = 2.95, Frame = "Comet", Eye = v(60, 34, 6), Look = v(-120, -80, 0), Fov = 100, Roll = 0 },
		{ At = 3, Frame = "Pad", Eye = v(-10, 1.2, 5), Look = v(30, 13, 0), Fov = 80, Roll = -4, Cut = true },
		{ At = 3.2, Frame = "Pad", Eye = v(-9, 1.2, 5), Look = v(12, 5, 0), Fov = 90, Roll = 3 },
		{ At = 3.2, Frame = "Pad", Eye = v(10, 1.2, 8.6), Look = v(0, 4, 0), Fov = 84, Roll = 3, Cut = true },
		{ At = 4, Frame = "Pad", Eye = v(6.5, 1.3, 6.6), Look = v(0, 3.6, 0), Fov = 62, Roll = 0 },
		-- 2 CHARGE: low and slowly around the player
		{ At = 4, Frame = "Pad", Eye = v(8.5, 0.9, 3.8), Look = v(0.3, 3.9, 0), Fov = 62, Cut = true },
		{ At = 5.2, Frame = "Pad", Eye = v(6.8, 1, 7), Look = v(0.4, 4, 0), Fov = 58 },
		{ At = 6.4, Frame = "Pad", Eye = v(2.5, 1.2, 8.8), Look = v(0.6, 4, 0), Fov = 52 },
		{ At = 7.72, Frame = "Pad", Eye = v(-3.4, 1.7, 7.8), Look = v(1.6, 4.4, 0), Fov = 46, Roll = -3 },
		{ At = 8, Frame = "Pad", Eye = v(-3.6, 1.7, 7.6), Look = v(1.6, 4.4, 0), Fov = 40, Roll = -4 },
		-- 3 LAUNCH: the egg in slow motion, then gone
		{ At = 8, Frame = "Egg", Eye = v(8.5, -1.6, -8), Look = v(-1.5, 0.4, 0), Fov = 64, Roll = -6, Cut = true },
		{ At = 8.7, Frame = "Egg", Eye = v(3, -0.4, -9.5), Look = v(0, 0.2, 0), Fov = 50, Roll = 0 },
		{ At = 9.35, Frame = "Egg", Eye = v(-9, 2.2, -7), Look = v(6, 0, 0), Fov = 58, Roll = 5 },
		-- 4 THE TOUR. Meadow: low behind it, up to the train
		{ At = 9.75, Frame = "Egg", Eye = v(-15, 4.4, 5), Look = v(40, -3, 0), Fov = 92, Roll = 0 },
		{ At = 10.2, Frame = "Egg", Eye = v(-13, 3.4, -4), Look = v(40, 0, 0), Fov = 84, Roll = 5 },
		{ At = 10.2, Frame = "World", Eye = v(-2, 25, -30), Look = v(112, 48, 4), Fov = 78, Roll = -3, Cut = true },
		{ At = 10.75, Frame = "World", Eye = v(6, 25, -26), Look = v(112, 50, 4), Fov = 72, Roll = 2 },
		{ At = 10.75, Frame = "Egg", Eye = v(-22, 5, -6), Look = v(60, 6, 6), Fov = 100, Roll = -8, Cut = true },
		-- Forest: weaving behind it, then its skip off the river from the side
		{ At = 11.2, Frame = "Egg", Eye = v(-22, 5, -8), Look = v(60, 0, -30), Fov = 100, Roll = 12 },
		{ At = 11.55, Frame = "Egg", Eye = v(-20, 6, 12), Look = v(50, 0, -30), Fov = 96, Roll = -12 },
		{ At = 11.65, Frame = "Egg", Eye = v(-30, 16, 30), Look = v(6, -2, 0), Fov = 84, Roll = -4, Cut = true },
		{ At = 11.97, Frame = "Egg", Eye = v(-16, 11, 25), Look = v(4, 0, 0), Fov = 72, Roll = 3 },
		{ At = 12, Frame = "Egg", Eye = v(-24, 6, 8), Look = v(60, 4, 10), Fov = 96, Roll = 6, Cut = true },
		{ At = 12.25, Frame = "Egg", Eye = v(-26, 6, 8), Look = v(60, 4, 0), Fov = 102, Roll = 0 },
		-- Savanna: from the side, the herd behind it
		{ At = 12.75, Frame = "Egg", Eye = v(-20, 4, -14), Look = v(50, 6, 14), Fov = 100, Roll = -6 },
		{ At = 13.1, Frame = "Egg", Eye = v(14, 0, -36), Look = v(8, 3, 0), Fov = 80, Roll = 0, Cut = true },
		{ At = 13.5, Frame = "Egg", Eye = v(-4, 2, -30), Look = v(6, 3, 0), Fov = 72, Roll = 2 },
		{ At = 13.8, Frame = "Egg", Eye = v(-26, 6, -14), Look = v(60, 4, 0), Fov = 104, Roll = 0 },
		-- Snow: looking back at it
		{ At = 14.05, Frame = "Egg", Eye = v(62, 4, 12), Look = v(-20, 2, 0), Fov = 84, Roll = -4, Cut = true },
		{ At = 14.55, Frame = "Egg", Eye = v(34, 1, -7), Look = v(-10, 2, 0), Fov = 64, Roll = 3 },
		{ At = 14.95, Frame = "Egg", Eye = v(44, 8, -16), Look = v(-30, 0, 0), Fov = 98, Roll = 6 },
		-- Rainbow: from above
		{ At = 15.15, Frame = "Egg", Eye = v(-34, 40, 34), Look = v(40, -20, 0), Fov = 92, Roll = 0, Cut = true },
		{ At = 15.75, Frame = "Egg", Eye = v(-14, 44, 22), Look = v(22, -8, 0), Fov = 74, Roll = -8 },
		{ At = 16.15, Frame = "Egg", Eye = v(-34, 24, 10), Look = v(60, 10, 0), Fov = 100, Roll = 6 },
		-- Cosmic: wide from the side, the planet behind it
		{ At = 16.5, Frame = "Egg", Eye = v(-30, 6, 16), Look = v(80, 20, -20), Fov = 100, Roll = -8 },
		{ At = 16.8, Frame = "Egg", Eye = v(-10, -8, 38), Look = v(14, 2, -10), Fov = 78, Roll = -5, Cut = true },
		{ At = 17.35, Frame = "Egg", Eye = v(-22, -4, 30), Look = v(16, 2, -10), Fov = 66, Roll = 4 },
		{ At = 17.6, Frame = "Egg", Eye = v(-34, 6, 8), Look = v(80, 0, 10), Fov = 106, Roll = 0 },
		-- Volcano: from the side, out of the fire
		{ At = 17.95, Frame = "Egg", Eye = v(70, -14, -84), Look = v(0, 4, 10), Fov = 82, Roll = 6, Cut = true },
		{ At = 18.4, Frame = "Egg", Eye = v(14, -10, -50), Look = v(-6, 4, 10), Fov = 76, Roll = -3 },
		{ At = 18.6, Frame = "Egg", Eye = v(-36, 10, -20), Look = v(70, -20, -20), Fov = 104, Roll = -10 },
		-- Sunken Kingdom: down with it, then from below, the whale over it
		{ At = 19.05, Frame = "Egg", Eye = v(-34, 14, 6), Look = v(50, 0, 0), Fov = 102, Roll = 6 },
		{ At = 19.2, Frame = "Egg", Eye = v(-26, -34, -34), Look = v(20, 16, 14), Fov = 88, Roll = 5, Cut = true },
		{ At = 19.7, Frame = "Egg", Eye = v(-20, -26, -26), Look = v(10, 16, 14), Fov = 78, Roll = -3 },
		{ At = 19.95, Frame = "Egg", Eye = v(-36, -12, -4), Look = v(60, 40, 0), Fov = 104, Roll = 0 },
		{ At = 19.99, Frame = "Egg", Eye = v(64, 14, -44), Look = v(-14, -6, 0), Fov = 84, Roll = -6, Cut = true },
		{ At = 20.24, Frame = "Egg", Eye = v(36, 6, -34), Look = v(-8, -2, 0), Fov = 74, Roll = 4 },
		-- Sky Temple: low behind it, up into the sun, over the top and down
		{ At = 20.24, Frame = "Egg", Eye = v(-40, 8, 0), Look = v(80, -20, 0), Fov = 106, Roll = 6, Cut = true },
		{ At = 20.5, Frame = "Egg", Eye = v(-34, -4, 0), Look = v(80, 16, 0), Fov = 106, Roll = -4 },
		{ At = 20.8, Frame = "Egg", Eye = v(-22, -30, 3), Look = v(20, 60, 0), Fov = 96, Roll = 0 },
		{ At = 20.88, Frame = "Egg", Eye = v(40, 22, 14), Look = v(-20, -14, 0), Fov = 78, Roll = 8, Cut = true },
		{ At = 21.06, Frame = "Egg", Eye = v(32, 16, -6), Look = v(-20, -12, 0), Fov = 70, Roll = -4 },
		{ At = 21.06, Frame = "Egg", Eye = v(-16, 36, 5), Look = v(12, -40, 0), Fov = 88, Roll = 0, Cut = true },
		{ At = 21.3, Frame = "Egg", Eye = v(-22, 34, 5), Look = v(12, -40, 0), Fov = 104, Roll = 10 },
		-- 5 FINALE: silence, cracks, the ground swells and bursts
		{ At = 21.3, Frame = "Crater", Eye = v(-108, 14, 34), Look = v(0, 8, 0), Fov = 62, Roll = -3, Cut = true },
		{ At = 22, Frame = "Crater", Eye = v(-112, 28, 28), Look = v(0, 4, 0), Fov = 60, Roll = 0 },
		{ At = 23.1, Frame = "Crater", Eye = v(-142, 50, 10), Look = v(0, 14, 0), Fov = 62, Roll = 3 },
		{ At = 23.35, Frame = "Crater", Eye = v(-166, 54, 6), Look = v(0, 56, 0), Fov = 82, Roll = -2 },
		{ At = 23.9, Frame = "Crater", Eye = v(-196, 60, 0), Look = v(0, 50, 0), Fov = 78, Roll = 0 },
		-- the scorpion, over the edge of the crater
		{ At = 23.9, Frame = "Crater", Eye = v(-146, 12, -36), Look = v(-20, 32, -44), Fov = 66, Roll = 4, Cut = true },
		{ At = 24.5, Frame = "Crater", Eye = v(-142, 14, -44), Look = v(-20, 56, -74), Fov = 62, Roll = -2 },
		{ At = 24.9, Frame = "Crater", Eye = v(-134, 15, -52), Look = v(-20, 58, -76), Fov = 58, Roll = 0 },
		-- the sea dragon, up on the lava
		{ At = 24.9, Frame = "Crater", Eye = v(-112, 20, 56), Look = v(0, 44, 0), Fov = 74, Roll = -5, Cut = true },
		{ At = 25.25, Frame = "Crater", Eye = v(-110, 20, 60), Look = v(0, 92, 0), Fov = 68, Roll = 2 },
		{ At = 25.9, Frame = "Crater", Eye = v(-102, 22, 66), Look = v(0, 97, 0), Fov = 60, Roll = 0 },
		-- the serpent, around the fire
		{ At = 25.9, Frame = "Crater", Eye = v(-122, 22, 128), Look = v(-4, 40, 20), Fov = 72, Roll = 5, Cut = true },
		{ At = 26.45, Frame = "Crater", Eye = v(-112, 23, 138), Look = v(-16, 68, 52), Fov = 63, Roll = -2 },
		{ At = 26.9, Frame = "Crater", Eye = v(-106, 24, 140), Look = v(-20, 72, 60), Fov = 56, Roll = 0 },
		-- the jellyfish, until it fills the screen
		{ At = 26.9, Frame = "Crater", Eye = v(-108, 34, 40), Look = v(125, 40, 28), Fov = 70, Roll = -3, Cut = true },
		{ At = 27.6, Frame = "Crater", Eye = v(-78, 48, 36), Look = v(125, 84, 28), Fov = 68, Roll = 0 },
		{ At = 28.2, Frame = "Crater", Eye = v(-54, 60, 34), Look = v(125, 100, 28), Fov = 64, Roll = 0 },
		-- all four over the tiny player; the logo comes over the same shot
		{ At = 28.2, Frame = "Stage", Eye = v(-60, 21, 7), Look = v(120, 42, -22), Fov = 64, Roll = -2, Cut = true },
		{ At = 29.5, Frame = "Stage", Eye = v(-65, 21, 3), Look = v(120, 44, -26), Fov = 61, Roll = 0 },
		{ At = 29.85, Frame = "Stage", Eye = v(-67, 21, 3), Look = v(120, 61, -26), Fov = 70, Roll = 0 },
		{ At = 31.8, Frame = "Stage", Eye = v(-71, 21, 0), Look = v(120, 62, -27), Fov = 70, Roll = 0 },
		-- 6 BACK TO ZERO
		{ At = 31.8, Frame = "Home", Eye = v(11, 2.4, 6), Look = v(0, 4.6, 0), Fov = 62, Roll = 0, Cut = true },
		{ At = 33, Frame = "Home", Eye = v(11.5, 1.6, 1.5), Look = v(0, 6.6, 0), Fov = 70, Roll = 3 },
		{ At = 33.3, Frame = "Home", Eye = v(9.5, 3.5, -4), Look = v(0, 4.6, 0), Fov = 50, Roll = 0, Cut = true },
		{ At = 33.95, Frame = "Home", Eye = v(8.8, 3.6, -3), Look = v(0, 3.7, 0), Fov = 48, Roll = 0 },
		{ At = 34.05, Frame = "Home", Eye = v(-9, 5, 5), Look = v(3, 2.6, 0), Fov = 62, Roll = 0, Cut = true },
		{ At = 34.8, Frame = "Home", Eye = v(-11.6, 6.2, 0), Look = v(0, 3.5, 0), Fov = 70, Roll = 0 },
	} :: { any },

	-- Shake, 0 to 1. The calm setting keeps a tenth of it.
	Shakes = {
		Slam = 1, Release = 0.9, Snap = 0.5, Best = 0.3, BestGrows = 0.05, Skip = 0.3, Burst = 0.5, Plunge = 0.5, Surface = 0.5,
		Impact = 1, Rumble = 0.45, Erupt = 1, Rise = 0.4, Wide = 0.6, Logo = 0.6, Bonk = 0.25,
	} :: { [string]: number },
	-- White flashes, 0 to 1. Never closer together than Gap; the calm setting has none.
	Flashes = { Slam = 0.5, Release = 0.6, Impact = 0.6, Erupt = 1, Logo = 0.7, Gap = 0.45, Fade = 0.35 } :: { [string]: number },
}

return IntroConfig
