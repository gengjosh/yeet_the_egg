--!strict
-- The sounds of the Sky Temple. SoundConfig adds them to its own lists: same fields, same rules.
local STORE = "rbxassetid://"

return {
	-- The quiet loop while the camera is in this biome: { Id, Volume, Pitch }
	-- Wind chimes, a little lower than recorded so they stay soft
	Ambience = {
		SkyTemple = { Id = STORE .. "9120750072", Volume = 0.14, Pitch = 0.9 },
	} :: { [string]: any },
	Sounds = {
		-- A metal ring struck once, more than an octave down: a temple gong
		Gong = { Id = STORE .. "9117197817", Volume = 0.32, Pitch = 0.42, Vary = 0.02, Voices = 1, Length = 9, FadeOut = 4 },
	} :: { [string]: any },
	Cues = {
		-- The lantern dragon passes overhead
		SkyGong = {
			Gap = 20,
			{ Sound = "Gong" },
			{ Sound = "Shimmer", Delay = 0.5, Volume = 0.35 },
		},
	} :: { [string]: any },
}
