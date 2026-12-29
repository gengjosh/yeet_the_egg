--!strict
-- The sounds of the Volcano. SoundConfig adds them to its own lists: same fields, same rules.
local STORE = "rbxassetid://"
return {
	-- The quiet loop while the camera is in this biome: { Id, Volume, Pitch }
	Ambience = {
		-- Lava rumbling deep below
		Volcano = { Id = STORE .. "9112823552", Volume = 0.2, Pitch = 1 },
	} :: { [string]: any },
	Sounds = {
		-- Rocks rolling down a mountain. The volcano erupting, far away.
		Avalanche = { Id = STORE .. "9113220677", Volume = 0.4, Pitch = 0.8, Vary = 0.04, Voices = 1, FadeOut = 0.6 },
	} :: { [string]: any },
	Cues = {
		-- Value: how close the volcano is, 1 (far) to 3.
		Eruption = {
			Gap = 15,
			{ Sound = "Thump", Pitch = 0.7, Volume = { 0.3, 0.5, 0.7 } },
			{ Sound = "Avalanche", Delay = 0.08, Volume = { 0.4, 0.65, 1 } },
		},
	} :: { [string]: any },
}
