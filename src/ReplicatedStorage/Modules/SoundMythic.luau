--!strict
-- The sounds of Mythical hatches. SoundConfig adds them to its own lists: same fields, same rules.
return {
	Sounds = {
		-- One soft thump of a heart: the ball kick of Thump and Boom, played much lower.
		Heart = { Id = "rbxassetid://9119328220", Volume = 0.6, Pitch = 0.5, Vary = 0.01, Voices = 3, Length = 0.5, FadeOut = 0.2,
			Fallback = { Id = "rbxasset://sounds/action_jump_land.mp3", Pitch = 1, Volume = 0.9 } },
	} :: { [string]: any },
	Cues = {
		-- "Lub-dub". Value: 1 (calm, far away) to 5 (right before the burst).
		Heartbeat = {
			Gap = 0.35,
			{ Sound = "Heart", Volume = { 0.6, 0.7, 0.8, 0.9, 1 } },
			{ Sound = "Heart", Delay = 0.17, Pitch = 0.86, Volume = { 0.45, 0.5, 0.6, 0.65, 0.75 } },
		},
		-- Time slows and the ground splits.
		GroundSplit = {
			{ Sound = "Heart", Pitch = 1.3 },
			{ Sound = "Crack", Pitch = 0.6, Volume = 0.8 },
			{ Sound = "Crack", Pitch = 0.7, Volume = 0.5, Delay = 0.16 },
			{ Sound = "Note", Note = -12, Volume = 0.6, Delay = 0.03 },
		},
		-- The camera sets off around it.
		MythicCircle = {
			{ Sound = "Whoosh", Pitch = 0.55, Volume = 0.7 },
			{ Sound = "Heart", Pitch = 1.2 },
			{ Sound = "Note", Tune = { -12, -5, 0 }, Gap = 0.03, Volume = 0.5 }, -- one low open chord
			{ Sound = "Shimmer", Pitch = 0.8, Volume = 0.6, Delay = 0.1 },
		},
		-- The name slams in. Value: whose tune (Tune in HatchConfig.Mythic.Entrances).
		MythicName = {
			Gap = 2,
			{ Sound = "Pop", Volume = 0.6 },
			{ Sound = "Bass", Volume = 0.8 },
			{ Sound = "Note", Delay = 0.12, Gap = 0.19, Tune = {
				{ 0, 4, 7, 12, 16, 12 }, -- Omega Yolk Dragon: a sunrise
				{ 19, 16, 14, 11, 7 }, -- Cryo Leviathan: icicles, falling
				{ -5, -5, 0, -5, 2 }, -- Frostquake Mammoth: heavy steps
				{ 0, 5, 4, 9, 7, 12 }, -- Hellwing Dragon: flames that leap
				{ -12, -5, -3, 0, 7 }, -- Caldera Colossus: up from the deep
				{ 4, 2, 0, -3, 0, 7 }, -- Tidecrown Kraken: a wave
				{ 7, 9, 12, 14, 16, 14, 19 }, -- Aurora Qilin: ribbons
				{ 0, 11, 0, 17, 5 }, -- ERR_EGG_NOT_FOUND: all over the place
				{ 9, 5, 2, -3 }, -- Eggsistential Dread: down into the dark
				{ 4, 7, 11, 14, 16 }, -- Cosmic Stag: star by star
				{ 0, 7, 5, 12, 9, 16, 19 }, -- Stormfeather Phoenix: beating wings
				{ 0, 4, 7, 12, 16, 19, 24 }, -- The Zeroth Hatchling: everything opens
				{ 12, 7, 14, 11, 19 }, -- Starveil Jellyfish: drifting stars
				{ -7, -4, -7, 0, 5 }, -- Cinderplate Scorpion: a sting
				{ 0, 2, 7, 5, 12, 14 }, -- Reefmane Sea Dragon: swells
				{ 5, 0, 9, 5, 14, 17 }, -- Tempest Serpent: gust after gust
			} },
			{ Sound = "Shimmer", Delay = 0.9, Volume = 0.8 },
			{ Sound = "Twinkle", Delay = 1.2, Volume = 0.8 },
		},
	} :: { [string]: any },
}
