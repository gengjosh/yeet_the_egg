--!strict
-- SOUND SETTINGS: every sound in the game, how loud it is and where it plays.
-- Change a number, press Play, listen. Audio.luau does the playing.
--
-- HOW IT FLOWS
--   sounds > three volume groups (Music, Effects, Interface) > one limiter > speakers.
--   This is Roblox's current Audio API: an AudioFader is what a SoundGroup used to be,
--   and the AudioLimiter turns the mix down for a moment when too much plays at once.
--   Players have two volume settings: MusicVolume (Music) and EffectsVolume (Effects
--   and Interface), each 0 to 1.
--
-- VOLUME   0 is silent, 1 is as recorded, 3 is the most. Quiet recordings (Shimmer,
--          Crack, Ding) need a bigger number than loud ones to sound the same.
-- PITCH    1 is as recorded, 2 is an octave higher (and twice as fast), 0.5 an octave lower.
-- NOTES    counted in piano keys (semitones) from A: 0 = A, 4 = C sharp, 7 = E,
--          12 = the next A. Everything is in A major so that sounds that overlap
--          never clash. Safe notes: 0 2 4 5 7 9 11, and the same plus or minus 12.
local SoundConfig = {}

SoundConfig.Mixer = {
	MaxLevel = -3, -- the limiter: nothing gets louder than this, in decibels (-12 to 0)
	Release = 0.12, -- seconds until the limiter lets go again
	MaxVoices = 20, -- sounds at the same moment; the oldest, quietest one gives way
	Cooldown = 0.03, -- the same sound asked for again within this many seconds plays once
	CutFade = 0.12, -- seconds of fade when a sound is cut short by its Length
}

-- The silent beat before the burst.
SoundConfig.Hush = {
	Level = 0.03, -- share of the volume that is left
	FadeOut = 0.1, -- seconds
	FadeIn = 0.03, -- effects come back at once, so that the burst is crisp
	MusicFadeIn = 1.5, -- the music creeps back
	Longest = 2, -- never quiet for longer than this, whatever is asked
}

local LOCAL = "rbxasset://sounds/" -- sounds that ship with Roblox itself: these always play
local STORE = "rbxassetid://" -- Creator Store sounds by Pro Sound Effects and APM Music

-- SOUNDS ------------------------------------------------------------------------
--   Id        the recording          Volume, Pitch   see above
--   Vary      random pitch change each time: 0.05 = up to 5% higher or lower
--   Voices    how many copies may overlap
--   Start     skip this many seconds of silence at the front of the recording
--   Length    stop after this many seconds
--   MinPitch  never deeper than this
--   Group     "Interface" keeps playing during the silent beat; the rest is "Effects"
--   Fallback  plays instead while the recording isn't loaded, or if it can't be
SoundConfig.Sounds = {
	-- CRISP STARTS
	-- Tiny click. Die bounces and teeter, landings, each skin that flicks past, money ticks.
	Click = { Id = LOCAL .. "volume_slider.ogg", Volume = 0.35, Pitch = 1.3, Vary = 0.04, Voices = 5 },
	-- Mouth pop. Die drops in, egg lands, burst, creature lands, each size, new best.
	Pop = { Id = STORE .. "9117848644", Volume = 0.35, Start = 0.13, Pitch = 1.1, Vary = 0.05, Voices = 3,
		Fallback = { Id = LOCAL .. "action_jump_land.mp3", Pitch = 2, Volume = 0.8 } },
	-- One small dry snap. Every crack in the shell.
	Crack = { Id = STORE .. "9120190904", Volume = 1.8, Start = 0.15, Pitch = 1.1, Vary = 0.08, Voices = 3,
		Fallback = { Id = LOCAL .. "action_jump_land.mp3", Pitch = 2.6, Volume = 0.8 } },
	-- A handful of crisp snaps. The shell flying apart.
	Crackle = { Id = STORE .. "9119577515", Volume = 0.55, Start = 0.2, Pitch = 1.2, Vary = 0.05, Voices = 2, Length = 1.2,
		Fallback = { Id = LOCAL .. "action_footsteps_plastic.mp3", Pitch = 2.2, Volume = 0.6 } },
	-- One die shaken and rolled. The die falls in.
	Rattle = { Id = STORE .. "9114073627", Volume = 0.6, Start = 0.2, Pitch = 1.1, Vary = 0.04, Voices = 1, Length = 1.4,
		Fallback = { Id = LOCAL .. "action_footsteps_plastic.mp3", Pitch = 1.8, Volume = 0.5 } },
	-- Short electric arc. Sparks jumping over the shell.
	Zap = { Id = STORE .. "9116279560", Volume = 0.2, Start = 0.07, Pitch = 1.25, Vary = 0.12, Voices = 3,
		Fallback = { Id = LOCAL .. "volume_slider.ogg", Pitch = 4, Volume = 1 } },
	-- Longer electric burst. A lightning strike, and the meteor hitting the multiplier.
	Bolt = { Id = STORE .. "9116275998", Volume = 0.3, Start = 0.07, Pitch = 1, Vary = 0.08, Voices = 3,
		Fallback = { Id = LOCAL .. "impact_water.mp3", Pitch = 2.2, Volume = 0.7 } },
	-- Cash drawer springing open. The "cha" of cha-ching.
	Register = { Id = STORE .. "9113728049", Volume = 0.6, Start = 0.4, Pitch = 1.2, Vary = 0.02, Voices = 1, Length = 1.2,
		Fallback = { Id = LOCAL .. "action_footsteps_plastic.mp3", Pitch = 2.5, Volume = 0.6 } },

	-- SHORT BODIES
	-- Soft ball kick. The gentle thump inside every big moment.
	Thump = { Id = STORE .. "9119328220", Volume = 0.35, Pitch = 1, Vary = 0.05, Voices = 4, Length = 0.6,
		Fallback = { Id = LOCAL .. "action_jump_land.mp3", Pitch = 0.85, Volume = 1 } },
	-- Low, short bass. ONLY Legendary and rarer: their burst and their landing.
	Bass = { Id = STORE .. "9114079650", Volume = 0.5, Pitch = 1, Vary = 0.02, Voices = 1, Length = 0.5,
		Fallback = { Id = LOCAL .. "impact_explosion_03.mp3", Pitch = 0.7, Volume = 0.5 } },

	-- SPARKLY TAILS
	-- A tuning fork that rings an A. Every note, scale, chord and melody is made from it.
	Note = { Id = STORE .. "9120288772", Volume = 0.3, Start = 0.09, Pitch = 2, Vary = 0.003, Voices = 9,
		Fallback = { Id = LOCAL .. "volume_slider.ogg", Pitch = 0.6, Volume = 1 } },
	-- Finger cymbal. The bright "ding" of the die and the "ching" of cha-ching.
	Ding = { Id = STORE .. "1842361193", Volume = 1.2, Start = 0.43, Pitch = 1, Vary = 0.01, Voices = 3, Length = 2.5,
		Fallback = { Id = LOCAL .. "volume_slider.ogg", Pitch = 2, Volume = 1 } },
	-- Soft cluster of chimes. The glitter after most big moments.
	Shimmer = { Id = STORE .. "9116395089", Volume = 1.8, Pitch = 1.1, Vary = 0.04, Voices = 3,
		Fallback = { Id = LOCAL .. "volume_slider.ogg", Pitch = 3, Volume = 0.6 } },
	-- Chimes that sweep away. x100 and up, meteor hits, the rarest creatures and skins.
	Twinkle = { Id = STORE .. "9125635430", Volume = 0.25, Start = 0.25, Pitch = 1, Vary = 0.03, Voices = 2,
		Fallback = { Id = LOCAL .. "volume_slider.ogg", Pitch = 3.5, Volume = 0.6 } },

	-- OLD NAMES, still used all over the game through Audio.play(name, pitch, volume).
	-- There, volume is a share of the Volume here.
	-- Used to be an explosion, now a soft thump. Launch grades, slingshots, giant steps.
	Boom = { Id = STORE .. "9119328220", Volume = 0.3, Pitch = 1, Vary = 0.05, Voices = 3, Length = 0.6, MinPitch = 0.8,
		Fallback = { Id = LOCAL .. "action_jump_land.mp3", Pitch = 0.85, Volume = 1 } },
	-- Air rushing past. Slingshots, flight and leaps.
	Whoosh = { Id = LOCAL .. "action_jump.mp3", Volume = 0.4, Pitch = 1, Vary = 0.05, Voices = 3 },
	-- Feet or egg on the ground. Bounces, putting a creature down, giants walking.
	Land = { Id = LOCAL .. "action_jump_land.mp3", Volume = 0.45, Pitch = 1, Vary = 0.04, Voices = 4 },
	-- Wet splash. A broken egg, and the Inferno slingshot.
	Splat = { Id = LOCAL .. "impact_water.mp3", Volume = 0.3, Pitch = 1, Vary = 0.05, Voices = 2 },
	-- Buttons, the shop, charging a throw and slingshots.
	Tick = { Id = LOCAL .. "volume_slider.ogg", Volume = 0.4, Pitch = 1, Vary = 0.01, Voices = 5, Group = "Interface" },
} :: { [string]: any }

-- LOOPS -------------------------------------------------------------------------
-- Wind in the egg's ears: gets louder and higher with its speed (see GameConfig.Launch).
SoundConfig.Wind = { Id = LOCAL .. "action_falling.ogg", Volume = 0.5, Pitch = 1 }

-- The quiet riser under the climb and the cracks: glides from the first Pitch and
-- Volume to the second in the time the show asks for.
SoundConfig.Riser = {
	Id = STORE .. "9116409842", Start = 1.5, Volume = { 0.06, 0.3 }, Pitch = { 0.7, 1.5 }, FadeOut = 0.15, Seconds = 3,
	Fallback = { Id = LOCAL .. "action_falling.ogg", Pitch = 0.9, Volume = 1.2 },
}

-- The music. The fallbacks are only a soft breeze and a low rumbling wind.
SoundConfig.Music = {
	Crossfade = 2, -- seconds from one track to the other
	Wait = 15, -- seconds a track may take to load before its fallback plays
	Tracks = {
		-- "Maypole Summer (d)": happy acoustic guitar. All the time, except during meteors.
		Hub = { Id = STORE .. "1840007392", Volume = 0.13, Pitch = 1,
			Fallback = { Id = LOCAL .. "action_falling.ogg", Pitch = 0.4, Volume = 0.3 } },
		-- "Villain's Lair 60A": frantic strings, drums and brass. The meteor shower.
		Meteor = { Id = STORE .. "1835323368", Volume = 0.17, Pitch = 1,
			Fallback = { Id = LOCAL .. "action_falling.ogg", Pitch = 0.7, Volume = 0.6 } },
	} :: { [string]: any },
}

-- CUES --------------------------------------------------------------------------
-- A cue is a moment in the game: a few of the sounds above, layered.
--   Sound    a name from the list above
--   Volume   share of that sound's own volume      Pitch  times that sound's own pitch
--   Delay    seconds after the cue starts          Note   a note, see the top
--   Tune     several notes, Gap seconds apart (a tiny Gap makes a chord)
--   From     only from this value on: From = 5 on a creature's rank is Legendary and up
-- Volume, Pitch, Delay and Note may be a list { first, second, third... }: the value of
-- the cue picks one, and past the end the last one stays. A Tune then is a list of tunes.
-- Share = true: the value runs from 0 to 1 and picks a place along the list.
-- Ranks: 1 Common, 2 Uncommon, 3 Rare, 4 Epic, 5 Legendary, 6 Mythic, 7 Secret,
-- 8 Celestial, 9 Eternal.
local SCALE = { 0, 2, 4, 5, 7, 9, 11, 12, 14, 16 } -- A major, going up

SoundConfig.Cues = {
	-- THE DIE
	DieDrop = {
		{ Sound = "Pop", Pitch = 1.2, Volume = 0.6 },
		{ Sound = "Rattle", Delay = 0.05 },
		{ Sound = "Shimmer", Delay = 0.15, Volume = 0.4 },
	},
	-- Value: which bounce. Softer every time.
	DieBounce = {
		{ Sound = "Click", Volume = { 1, 0.8, 0.6, 0.45, 0.3 }, Pitch = { 1, 1.1, 1.2, 1.3, 1.4 } },
		{ Sound = "Thump", Volume = { 0.6, 0.45, 0.3, 0.2, 0.1 }, Pitch = { 1.3, 1.4, 1.5, 1.6, 1.7 } },
	},
	DieTeeter = {
		{ Sound = "Click", Volume = 0.5, Pitch = 1.3 },
		{ Sound = "Click", Volume = 0.4, Pitch = 1.1, Delay = 0.14 },
		{ Sound = "Click", Volume = 0.3, Pitch = 1.3, Delay = 0.3 },
	},
	-- Value: the face, x2 x3 x5 x10 x25 x50 x100 x1000. Longer and higher for bigger ones.
	DieLand = {
		{ Sound = "Click" },
		{ Sound = "Thump", Volume = { 0.6, 0.6, 0.7, 0.8, 0.9, 1 } },
		{ Sound = "Ding", Delay = 0.03, Volume = { 0.6, 0.65, 0.7, 0.8, 0.9, 1 }, Pitch = { 1, 1.04, 1.08, 1.12, 1.18, 1.24, 1.32, 1.4 } },
		{ Sound = "Note", Delay = 0.08, Gap = 0.08, Volume = 0.8, Tune = {
			{ 0 },
			{ 0, 4 },
			{ 0, 4, 7 },
			{ 0, 4, 7, 12 },
			{ 4, 7, 12, 16, 12 },
			{ 4, 7, 12, 16, 12, 16 },
			{ 0, 4, 7, 12, 16, 12, 16, 19 },
			{ 0, 4, 7, 12, 16, 12, 16, 19, 16, 19, 24 },
		} },
		{ Sound = "Shimmer", Delay = 0.15, From = 4, Volume = { 0, 0, 0, 0.5, 0.7, 0.9, 1 } },
		{ Sound = "Twinkle", Delay = 0.4, From = 7 },
	},
	MeteorHit = {
		{ Sound = "Bolt", Volume = 0.8, Pitch = 0.9 },
		{ Sound = "Thump", Delay = 0.02 },
		{ Sound = "Note", Delay = 0.12, Gap = 0.07, Volume = 0.8, Tune = { 0, 7, 12 } },
		{ Sound = "Twinkle", Delay = 0.15, Volume = 0.7 },
	},

	-- THE EGG
	EggLand = {
		{ Sound = "Pop", Volume = 0.6 },
		{ Sound = "Thump", Volume = 0.9, Pitch = 0.9 },
		{ Sound = "Shimmer", Delay = 0.1, Volume = 0.4 },
	},
	-- Value: which step up. The next note of the scale, with its octave on top.
	TierUp = {
		{ Sound = "Pop", Volume = 0.5, Pitch = { 1, 1.04, 1.08, 1.12, 1.16, 1.2, 1.24, 1.28, 1.32 } },
		{ Sound = "Thump", Volume = 0.45, Pitch = 1.2 },
		{ Sound = "Note", Delay = 0.02, Note = SCALE },
		{ Sound = "Note", Delay = 0.1, Note = { 12, 14, 16, 17, 19, 21, 23, 24, 26, 28 }, Volume = 0.35 },
		{ Sound = "Shimmer", Delay = 0.1, From = 3, Volume = 0.5 },
	},
	-- Value: which crack.
	Crack = {
		{ Sound = "Crack", Volume = { 0.7, 0.8, 0.9, 1 }, Pitch = { 1, 1.05, 1.1, 1.15 } },
		{ Sound = "Thump", Volume = { 0.2, 0.25, 0.3, 0.35 }, Pitch = 1.4 },
		{ Sound = "Shimmer", Delay = 0.05, Volume = 0.25 },
	},
	Zap = {
		{ Sound = "Zap" },
	},
	Bolt = {
		{ Sound = "Bolt" },
		{ Sound = "Thump", Volume = 0.4, Pitch = 1.1 },
		{ Sound = "Shimmer", Delay = 0.08, Volume = 0.3 },
	},
	-- Value: the creature's rank. Always ends the silent beat, even if it comes early.
	Burst = {
		EndsHush = true,
		{ Sound = "Pop" },
		{ Sound = "Crackle" },
		{ Sound = "Thump", Delay = 0.03 },
		{ Sound = "Bass", Delay = 0.03, From = 5 },
		{ Sound = "Note", Delay = 0.12, Gap = 0.025, Volume = 0.75, Tune = {
			{ 0, 4, 7 },
			{ 0, 4, 7 },
			{ 0, 4, 7, 12 },
			{ 0, 4, 7, 12 },
			{ -5, 0, 4, 7, 12 },
			{ -5, 0, 4, 7, 12 },
			{ -5, 0, 4, 7, 12, 16 },
		} },
		{ Sound = "Shimmer", Delay = 0.18, Volume = { 0.6, 0.65, 0.7, 0.8, 1 } },
	},

	-- THE CREATURE
	-- Value: its rank. One tune that grows longer the rarer it is.
	Melody = {
		{ Sound = "Note", Gap = 0.14, Tune = {
			{ 7, 12 },
			{ 4, 7, 12 },
			{ 0, 4, 7, 12 },
			{ 0, 4, 7, 9, 12 },
			{ 0, 4, 7, 12, 9, 12 },
			{ 0, 4, 7, 12, 9, 14, 12 },
			{ 0, 4, 7, 12, 9, 14, 12, 16 },
			{ 0, 4, 7, 12, 9, 14, 12, 16, 14, 19 },
			{ 0, 4, 7, 12, 9, 14, 12, 16, 14, 19, 16, 24 },
		} },
		{ Sound = "Shimmer", Delay = { 0.2, 0.3, 0.5, 0.6, 0.7, 0.9, 1, 1.2, 1.5 }, Volume = { 0.4, 0.5, 0.6, 0.8, 1 } },
		{ Sound = "Twinkle", Delay = { 0, 0, 0, 0, 0, 1, 1.1, 1.4, 1.7 }, From = 6 },
	},
	-- Value: its rank.
	CreatureLand = {
		{ Sound = "Pop", Volume = 0.5 },
		{ Sound = "Thump", Pitch = { 1.2, 1.15, 1.1, 1.05, 1 } },
		{ Sound = "Bass", From = 5, Volume = 0.8 },
		{ Sound = "Shimmer", Delay = 0.06, Volume = 0.35 },
	},
	-- Value: which size it grows into.
	SizeUp = {
		{ Sound = "Pop", Pitch = { 1.3, 1.2, 1.1, 1, 0.9 } },
		{ Sound = "Thump", Delay = 0.02, Volume = { 0.4, 0.55, 0.7, 0.85, 1 } },
		{ Sound = "Note", Delay = 0.04, Note = { 0, 4, 7, 12, 16 } },
		{ Sound = "Shimmer", Delay = 0.08, From = 3, Volume = 0.5 },
	},
	-- Value: 0 to 1, how far the skins have spun.
	SkinTick = {
		Share = true,
		{ Sound = "Click", Volume = 0.7, Pitch = { 1, 1.1, 1.2, 1.3 } },
		{ Sound = "Note", Volume = 0.25, Note = { 0, 2, 4, 7, 9, 12 } },
	},
	-- Value: Normal, Golden, Frost, Rainbow, Cosmic.
	SkinLock = {
		{ Sound = "Click" },
		{ Sound = "Thump", Volume = 0.7 },
		{ Sound = "Note", Delay = 0.04, Gap = 0.07, Volume = 0.85, Tune = {
			{ 7, 12 },
			{ 0, 7, 12 },
			{ 4, 7, 12, 16 },
			{ 0, 4, 7, 12, 16 },
			{ 0, 4, 7, 12, 16, 19, 24 },
		} },
		{ Sound = "Shimmer", Delay = 0.1, Volume = { 0.3, 0.6, 0.7, 0.9, 1 } },
		{ Sound = "Twinkle", Delay = 0.3, From = 4 },
	},
	NewBest = {
		{ Sound = "Pop", Volume = 0.8 },
		{ Sound = "Thump", Volume = 0.6 },
		{ Sound = "Note", Delay = 0.03, Gap = 0.1, Tune = { 7, 7, 12, 16 } },
		{ Sound = "Shimmer", Delay = 0.3, Volume = 0.8 },
	},

	-- MONEY
	-- Value: 0 to 1, how far the counter is.
	CashTick = {
		Share = true,
		{ Sound = "Click", Volume = 0.6, Pitch = { 1, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.8 } },
		{ Sound = "Note", Volume = 0.3, Note = { 0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24 } },
	},
	ChaChing = {
		{ Sound = "Register" },
		{ Sound = "Thump", Volume = 0.4, Pitch = 1.2 },
		{ Sound = "Ding", Delay = 0.1, Pitch = 1.2 },
		{ Sound = "Ding", Delay = 0.2, Pitch = 1.35, Volume = 0.8 },
		{ Sound = "Shimmer", Delay = 0.2, Volume = 0.6 },
	},

	-- Audio.fanfare(rank): a quick run upwards, one note per rank.
	Fanfare = {
		{ Sound = "Note", Gap = 0.07, Tune = {
			{ 0 },
			{ 0, 4 },
			{ 0, 4, 7 },
			{ 0, 4, 7, 12 },
			{ 0, 4, 7, 12, 16 },
			{ 0, 4, 7, 12, 16, 19 },
			{ 0, 4, 7, 9, 12, 16, 19 },
			{ 0, 4, 7, 9, 12, 16, 19, 21 },
			{ 0, 4, 7, 9, 12, 16, 19, 21, 24 },
		} },
	},
} :: { [string]: any }

return SoundConfig
