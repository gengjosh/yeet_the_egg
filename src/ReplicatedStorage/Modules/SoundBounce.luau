--!strict
-- The sounds of bounces and meteor launches. SoundConfig adds them to its own lists: same fields, same rules.
return {
	Sounds = {
		-- "Up the Swanee": a slide whistle going up. The mega bounce.
		Swanee = { Id = "rbxassetid://1841185157", Volume = 0.3, Pitch = 1.5, Vary = 0.02, Voices = 1, Length = 1.7, FadeOut = 0.35,
			Fallback = { Id = "rbxasset://sounds/action_jump.mp3", Pitch = 0.45, Volume = 1.2 } },
	} :: { [string]: any },
	Cues = {
		-- Value: which bounce, 1 to 3. A pop, then two quick notes up: "bo-ing". Each
		-- bounce starts higher than the last: A, C sharp, E.
		Bounce = {
			{ Sound = "Pop", Pitch = { 1, 1.12, 1.26 } },
			{ Sound = "Thump", Volume = 0.7, Pitch = { 1.2, 1.3, 1.4 } },
			{ Sound = "Note", Delay = 0.03, Gap = 0.07, Volume = 0.8, Tune = { { 0, 7 }, { 4, 12 }, { 7, 16 } } },
			{ Sound = "Whoosh", Delay = 0.08, Volume = 0.6, Pitch = { 1.2, 1.35, 1.5 } },
			{ Sound = "Shimmer", Delay = 0.12, From = 2, Volume = { 0, 0.3, 0.5 } },
		},
		-- A heavy thump, a held breath (the egg stands still for 0.2 s), then up it goes.
		MegaBounce = {
			{ Sound = "Pop", Pitch = 0.8 },
			{ Sound = "Thump", Pitch = 0.8 },
			{ Sound = "Swanee", Delay = 0.2 },
			{ Sound = "Whoosh", Delay = 0.2, Pitch = 0.8 },
			{ Sound = "Whoosh", Delay = 0.45, Pitch = 1.3, Volume = 0.8 },
			{ Sound = "Note", Delay = 0.2, Gap = 0.09, Volume = 0.8, Tune = { 0, 4, 7, 12, 16, 19 } },
			{ Sound = "Twinkle", Delay = 0.6 },
		},
		-- The egg catches fire as it takes off.
		MeteorLaunch = {
			{ Sound = "Crackle", Volume = 0.6, Pitch = 0.8 },
			{ Sound = "Thump", Pitch = 0.85 },
			{ Sound = "Whoosh", Delay = 0.06, Pitch = 0.6 },
			{ Sound = "Note", Delay = 0.1, Gap = 0.08, Volume = 0.6, Tune = { -5, 0, 7 } },
		},
	} :: { [string]: any },
}
