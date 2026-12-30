--!strict
-- IntroConfig: everything to tune in the cinematic intro. Times are seconds from its start.
--   Shots      when each shot begins; "Jump to shot" in the dev panel uses them
--   Camera     the camera points. Between two of them the camera glides; Cut = true starts a new
--              shot. Eye and Look are studs from Frame: "World", "Pad" (the player's mark), "Home"
--              (where they stand afterwards), "Comet", "Egg" or "Stage" (the player in the finale).
--              Everything looks down the lane along +X; Roll is in degrees.
--   Portals    one ring each; the egg slows down around At. Between: other points of its path.
--   Creatures  who rises out of the explosion, in this order
local v = Vector3.new

local IntroConfig = {
	Length = 32,
	SkipAfter = 2, -- seconds before the Skip button shows
	LoadLimit = 10, -- seconds of loading before the game starts without the intro
	LogoAtLoad = 1.1, -- the logo over the Meadow, at the end of the loading screen

	Shots = {
		{ Name = "Arrival", At = 0 },
		{ Name = "Charge", At = 4 },
		{ Name = "Launch", At = 8 },
		{ Name = "Portals", At = 10 },
		{ Name = "Finale", At = 20 },
		{ Name = "Logo", At = 27 },
		{ Name = "Zero", At = 29 },
	},

	-- WHERE (studs)
	Pad = v(-10, 1, 0),
	HomeX = -25, -- in the player's own lane, a few steps from the launch pad
	Stage = v(9672, -5, 0), -- the tiny player in the wide shot
	SlingshotScale = 0.72, -- in the player's hands

	-- What happens when. Every part of the intro hears about these.
	Events = {
		{ At = 0, Name = "Comet" }, { At = 3.2, Name = "Slam" }, { At = 4, Name = "Charge" },
		{ At = 7.72, Name = "Silence" }, { At = 8, Name = "Release" }, { At = 9.35, Name = "Snap" },
		{ At = 20, Name = "Freeze" }, { At = 20.55, Name = "Explode" }, { At = 25.6, Name = "Wide" },
		{ At = 27, Name = "Logo" }, { At = 28.9, Name = "LogoOut" }, { At = 29, Name = "Home" },
		{ At = 29.3, Name = "Beam" }, { At = 30.2, Name = "Shatter" }, { At = 30.75, Name = "Bonk" },
		{ At = 31.15, Name = "Catch" }, { At = 31.45, Name = "Curtain" },
	},

	Comet = {
		{ At = 0, X = 10300, Y = 760, Z = 60 }, { At = 0.75, X = 9500, Y = 520, Z = 0 },
		{ At = 1.6, X = 6300, Y = 300, Z = -20 }, { At = 2.5, X = 2200, Y = 260, Z = 20 },
		{ At = 2.95, X = 420, Y = 200, Z = 10 }, { At = 3.2, X = -10, Y = 3, Z = 0 },
	},

	-- Radius is that of the opening. Spin: how the ring turns, in radians a second.
	Portals = {
		{ Biome = "Forest", Name = "SPEED", At = 10.95, X = 330, Y = 26, Z = 0, Radius = 17 },
		{ Biome = "Snow", Name = "FROST", At = 12.8, X = 1760, Y = 30, Z = 0, Radius = 21 },
		{ Biome = "Cosmic", Name = "GOLDEN", At = 14.75, X = 4250, Y = 34, Z = 0, Radius = 26 },
		{ Biome = "Volcano", Name = "INFERNO", At = 16.6, X = 5750, Y = 36, Z = 0, Radius = 31 },
		{ Biome = "Sky Temple", Name = "MYTHICAL", At = 18.6, X = 8040, Y = 42, Z = 0, Radius = 38 },
	},
	-- Seconds and studs around a portal in which the egg is slow.
	Slow = { Before = 0.2, After = 0.24, In = 46, Out = 34 },
	Egg = {
		Size = 4.6, EndSize = 11,
		Between = {
			{ At = 8, X = -6, Y = 5.6, Z = 0 }, { At = 8.12, X = -2, Y = 6, Z = 0 }, { At = 9.35, X = 15, Y = 9, Z = 0 },
			{ At = 11.9, X = 1000, Y = 13, Z = -20 }, { At = 13.8, X = 3000, Y = 17, Z = 18 },
			{ At = 15.7, X = 5000, Y = 48, Z = -14 }, { At = 17.6, X = 6900, Y = 15, Z = 20 },
			{ At = 19.5, X = 9250, Y = 36, Z = 0 }, { At = 20, X = 9742, Y = 38, Z = 0 },
		},
	},

	-- At: where it stands. Rise: when it comes up. Turn: degrees to the side, Eye and Look: its own
	-- low shot, in heights from its feet.
	Creatures = {
		{ Name = "Cinderplate Scorpion", Tier = "Mythic", Rise = 21.6, At = v(9850, -5, -62), Turn = 12 },
		{ Name = "Starveil Jellyfish", Tier = "Mythic", Rise = 22.6, At = v(9905, -5, 68), Turn = -10 },
		{ Name = "Reefmane Sea Dragon", Tier = "Mythic", Rise = 23.6, At = v(9915, -5, -185), Turn = 24 },
		{ Name = "Tempest Serpent", Tier = "Mythic", Rise = 24.6, At = v(9885, -5, 190), Turn = -24 },
	},
	Solo = { Eye = v(-1.15, 0.07, 0.42), EyeEnd = v(-0.98, 0.1, -0.12), Look = v(0, 0.56, 0), Fov = 66, FovEnd = 58, Seconds = 1 },

	Camera = {
		-- 1 ARRIVAL: through the clouds, over the whole map, down onto the pad
		{ At = 0, Frame = "Comet", Eye = v(150, -22, 40), Look = v(-60, 20, 0), Fov = 62, Roll = -8, Cut = true },
		{ At = 0.75, Frame = "Comet", Eye = v(80, 26, 22), Look = v(-160, -50, 0), Fov = 78, Roll = 5 },
		{ At = 1.6, Frame = "Comet", Eye = v(92, 40, -26), Look = v(-240, -95, 0), Fov = 92, Roll = -6 },
		{ At = 2.55, Frame = "Comet", Eye = v(84, 34, 20), Look = v(-220, -80, 0), Fov = 96, Roll = 5 },
		{ At = 2.95, Frame = "Comet", Eye = v(60, 34, 6), Look = v(-120, -80, 0), Fov = 100, Roll = 0 },
		{ At = 3.02, Frame = "Pad", Eye = v(21, 1.4, 11), Look = v(4, 13, 0), Fov = 74, Roll = -4, Cut = true },
		{ At = 3.2, Frame = "Pad", Eye = v(20, 1.5, 10.5), Look = v(0, 4, 0), Fov = 78, Roll = 3 },
		{ At = 4, Frame = "Pad", Eye = v(12, 1.5, 7.5), Look = v(0, 3.7, 0), Fov = 56, Roll = 0 },
		-- 2 CHARGE: low and slowly around the player
		{ At = 4, Frame = "Pad", Eye = v(9.5, 0.9, 6.5), Look = v(0, 4, 0), Fov = 60, Cut = true },
		{ At = 5.2, Frame = "Pad", Eye = v(10.5, 1.1, -3.5), Look = v(0.4, 4.1, 0), Fov = 57 },
		{ At = 6.4, Frame = "Pad", Eye = v(3.5, 1.4, -9.6), Look = v(0.2, 4.2, 0), Fov = 54 },
		{ At = 7.72, Frame = "Pad", Eye = v(-6.2, 2.4, -5.6), Look = v(3, 4.7, 0), Fov = 46, Roll = 3 },
		{ At = 8, Frame = "Pad", Eye = v(-6.4, 2.4, -5.3), Look = v(3, 4.7, 0), Fov = 40, Roll = 4 },
		-- 3 LAUNCH: the egg in slow motion, then gone
		{ At = 8, Frame = "Egg", Eye = v(8.5, -1.6, -8), Look = v(-1.5, 0.4, 0), Fov = 64, Roll = -6, Cut = true },
		{ At = 8.7, Frame = "Egg", Eye = v(3, -0.4, -9.5), Look = v(0, 0.2, 0), Fov = 50, Roll = 0 },
		{ At = 9.35, Frame = "Egg", Eye = v(-9, 2.2, -7), Look = v(6, 0, 0), Fov = 58, Roll = 5 },
		{ At = 9.7, Frame = "Egg", Eye = v(-30, 6, -4), Look = v(60, 0, 0), Fov = 100, Roll = 0 },
		{ At = 10, Frame = "Egg", Eye = v(-26, 6, 0), Look = v(80, 0, 0), Fov = 96, Roll = -3 },
		-- 4 PORTALS. Forest from behind
		{ At = 10.95, Frame = "Egg", Eye = v(-22, 4, 5), Look = v(40, 2, 0), Fov = 66, Roll = 0 },
		{ At = 11.3, Frame = "Egg", Eye = v(-34, 5, 0), Look = v(60, 0, 0), Fov = 104, Roll = 6 },
		-- low past the landmarks, then Snow from the side
		{ At = 11.75, Frame = "Egg", Eye = v(-26, -5, 14), Look = v(50, 10, -6), Fov = 100, Roll = -8 },
		{ At = 12.3, Frame = "Egg", Eye = v(6, 3, -46), Look = v(14, 0, 0), Fov = 78, Roll = 0, Cut = true },
		{ At = 12.8, Frame = "Egg", Eye = v(-4, 0, -34), Look = v(4, 1, 0), Fov = 60, Roll = 4 },
		{ At = 13.2, Frame = "Egg", Eye = v(-22, 3, -32), Look = v(20, 0, 0), Fov = 96, Roll = -4 },
		{ At = 13.75, Frame = "Egg", Eye = v(-30, -6, -16), Look = v(60, 14, 0), Fov = 102, Roll = 8 },
		-- Cosmic, looking back at the egg
		{ At = 14.3, Frame = "Egg", Eye = v(46, 6, 12), Look = v(-20, 0, 0), Fov = 84, Roll = -4, Cut = true },
		{ At = 14.75, Frame = "Egg", Eye = v(30, 2, -8), Look = v(-10, 0, 0), Fov = 58, Roll = 3 },
		{ At = 15.2, Frame = "Egg", Eye = v(40, 5, -16), Look = v(-30, 0, 0), Fov = 98, Roll = 7 },
		{ At = 15.6, Frame = "Egg", Eye = v(34, 16, -26), Look = v(-20, -4, 0), Fov = 92, Roll = 0 },
		-- Volcano from below
		{ At = 16.1, Frame = "Egg", Eye = v(-32, -20, 22), Look = v(40, 10, 0), Fov = 92, Roll = 8, Cut = true },
		{ At = 16.6, Frame = "Egg", Eye = v(-20, -12, 18), Look = v(20, 4, 0), Fov = 64, Roll = -3 },
		{ At = 17.05, Frame = "Egg", Eye = v(-40, -6, 10), Look = v(60, 0, 0), Fov = 106, Roll = -8 },
		{ At = 17.6, Frame = "Egg", Eye = v(-28, -4, -14), Look = v(60, 12, 6), Fov = 102, Roll = 8 },
		-- the gate: from far ahead, then straight through it behind the egg
		{ At = 18.1, Frame = "Egg", Eye = v(-60, 14, 0), Look = v(60, 6, 0), Fov = 72, Roll = 0, Cut = true },
		{ At = 18.6, Frame = "Egg", Eye = v(-34, 5, -4), Look = v(40, 4, 0), Fov = 56, Roll = 5 },
		{ At = 19.05, Frame = "Egg", Eye = v(-48, 8, 0), Look = v(80, 0, 0), Fov = 112, Roll = -6 },
		{ At = 19.6, Frame = "Egg", Eye = v(-36, 6, 8), Look = v(80, 0, 0), Fov = 108, Roll = 4 },
		{ At = 20, Frame = "Egg", Eye = v(-30, 4, 0), Look = v(40, 2, 0), Fov = 84, Roll = 0 },
		-- 5 FINALE: the freeze and the explosion. The four solo shots come from Creatures and Solo.
		{ At = 20, Frame = "Egg", Eye = v(-24, -8, -16), Look = v(0, 0, 0), Fov = 52, Roll = 4, Cut = true },
		{ At = 20.55, Frame = "Egg", Eye = v(-21, -8, -13), Look = v(0, 0, 0), Fov = 46, Roll = 4 },
		{ At = 20.8, Frame = "Egg", Eye = v(-150, -30, -30), Look = v(60, 20, 0), Fov = 96, Roll = -3 },
		{ At = 21.6, Frame = "Egg", Eye = v(-185, -34, 0), Look = v(60, 24, 0), Fov = 78, Roll = 0 },
		-- all four over the tiny player; the logo comes over the same shot
		{ At = 25.6, Frame = "Stage", Eye = v(-26, 2, 9), Look = v(120, 46, 0), Fov = 74, Roll = -2, Cut = true },
		{ At = 27, Frame = "Stage", Eye = v(-44, 5, 2), Look = v(120, 44, 0), Fov = 80, Roll = 0 },
		{ At = 29, Frame = "Stage", Eye = v(-56, 8, -3), Look = v(120, 42, 0), Fov = 82, Roll = 0 },
		-- 6 BACK TO ZERO
		{ At = 29, Frame = "Home", Eye = v(11, 1.6, 5), Look = v(0, 4, 0), Fov = 62, Roll = 0, Cut = true },
		{ At = 30.2, Frame = "Home", Eye = v(9.5, 1.2, -2.5), Look = v(0, 7, 0), Fov = 66, Roll = 3 },
		{ At = 30.5, Frame = "Home", Eye = v(9.5, 3.5, -4), Look = v(0, 4.6, 0), Fov = 50, Roll = 0, Cut = true },
		{ At = 31.15, Frame = "Home", Eye = v(8.6, 3.4, -3.2), Look = v(0, 3.8, 0), Fov = 46, Roll = 0 },
		{ At = 31.25, Frame = "Home", Eye = v(-9, 5, 5), Look = v(3, 2.6, 0), Fov = 62, Roll = 0, Cut = true },
		{ At = 32, Frame = "Home", Eye = v(-11.6, 6.2, 0), Look = v(0, 3.5, 0), Fov = 70, Roll = 0 },
	} :: { any },

	-- Shake, 0 to 1. The calm setting keeps a tenth of it.
	Shakes = {
		Slam = 1, Release = 0.9, Snap = 0.5, Explode = 1, Logo = 0.6, Bonk = 0.25, Portal = 0.45, PortalGrows = 0.12, Rise = 0.35,
	} :: { [string]: number },
	-- White flashes, 0 to 1. Never closer together than Gap; the calm setting has none.
	Flashes = { Slam = 0.5, Release = 0.6, Portal = 0.35, Explode = 1, Logo = 0.7, Gap = 0.45, Fade = 0.35 } :: { [string]: number },
}

return IntroConfig
