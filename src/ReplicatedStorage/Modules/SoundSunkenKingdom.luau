--!strict
-- The sounds of the Sunken Kingdom. SoundConfig adds them to its own lists: same fields, same rules.
local STORE = "rbxassetid://" -- Pro Sound Effects
return {
	-- The quiet loop while the camera is in this biome: { Id, Volume, Pitch }
	Ambience = {
		-- Bubbles that dribble up, slowed so they sound deep and large
		SunkenKingdom = { Id = STORE .. "9112752570", Volume = 0.16, Pitch = 0.75 },
	} :: { [string]: any },
	Sounds = {
		-- A breathy flute far below its own pitch: the whale's call.
		WhaleCall = { Id = STORE .. "9119035888", Volume = 0.5, Pitch = 0.42, Vary = 0.05, Voices = 2, Length = 5, FadeIn = 0.9, FadeOut = 2.2 },
		-- Air streaming past her as she moves.
		BubbleRush = { Id = STORE .. "9113603658", Volume = 0.3, Pitch = 0.8, Vary = 0.05, Voices = 1, Length = 5, FadeIn = 1, FadeOut = 2 },
	} :: { [string]: any },
	Cues = {
		-- Value: 0 to 1, how close the whale is. A call, and a deeper answer from the calf's mother.
		WhaleSong = {
			Share = true,
			Gap = 15,
			{ Sound = "BubbleRush", Volume = { 0.2, 0.4, 0.7 } },
			{ Sound = "WhaleCall", Delay = 0.3, Volume = { 0.35, 0.6, 0.85 } },
			{ Sound = "WhaleCall", Delay = 4.2, Pitch = 0.84, Volume = { 0.25, 0.4, 0.6 } },
		},
	} :: { [string]: any },
}
