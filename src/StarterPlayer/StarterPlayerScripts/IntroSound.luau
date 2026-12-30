--!strict
-- IntroSound: music and sounds of the intro. It has players of its own, so that stop() can silence
-- everything at once; they end in the same limiter as every other sound of the game (Audio.luau)
-- and follow the player's two volume settings.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("IntroConfig"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Events = Config.Events

local LOCAL = "rbxasset://sounds/" -- ships with Roblox
local STORE = "rbxassetid://"

-- EVERY RECORDING ---------------------------------------------------------------------
-- NEW ids first: no other part of the game uses them yet. All are in Roblox's free audio library
-- (Creator Store), put there for every experience by its partners APM Music and Pro Sound Effects:
-- the accounts APMOfficial (7462718749) and ProSoundEffects (7462895450), listed as free and
-- public. Looked up on 2026-12-29.
--   9043657759    It Takes Heart - 30 second                           APM Music
--   9043657955    It Takes Heart - Sting Alt                           APM Music
--   1843054403    Orchestra Hit F (Alternate Version)                  APM Music
--   9125484367    Deep Hits Big Reverberant Booms Rumbling Tail 2      Pro Sound Effects
--   9114362396    Explosions 8                                         Pro Sound Effects
--   9114221261    Earthquake Debris 3                                  Pro Sound Effects
--   9114340693    Energy Pass By Sci Fi Tonal Whooshes 1               Pro Sound Effects
--   9125989548    Spirit Whooshes Low End Airy Growls Fast Bys 2       Pro Sound Effects
--   9125611419    Ice Freeze Large Piece Crackles Liquid Nitrogen 3    Pro Sound Effects
--   9116302511    Lion Roar Short Blast Attack Angry Sharp 4           Pro Sound Effects
--   9116309396    Lion Roar Very Deep 8                                Pro Sound Effects
--   9126100173    Thunder With Lion Roar Growl Low Rumble Roar 1       Pro Sound Effects
--   9114173350    Drinking Glass Smash 2                               Pro Sound Effects
--   9120897407    Wood Impact 13                                       Pro Sound Effects
-- The game already uses all the others (SoundConfig, SoundMythic, SoundSunkenKingdom, SoundSkyTemple).
--
-- Volume, Pitch: 1 is as recorded. Start: seconds of silence to skip at the front.
-- Copies: how many may overlap. Length: fades out after this many seconds.
local SOUNDS: { [string]: any } = {
	DeepHit = { Id = STORE .. "9125484367", Volume = 0.6, Copies = 2 },
	Explosion = { Id = STORE .. "9114362396", Volume = 0.5, Copies = 2 },
	Debris = { Id = STORE .. "9114221261", Volume = 0.35, Copies = 2 },
	Pass = { Id = STORE .. "9114340693", Volume = 0.4, Copies = 2 },
	Rush = { Id = STORE .. "9125989548", Volume = 0.5, Copies = 3 },
	Ice = { Id = STORE .. "9125611419", Volume = 0.5 },
	Roar = { Id = STORE .. "9116302511", Volume = 0.5 },
	DeepRoar = { Id = STORE .. "9116309396", Volume = 0.55 },
	StormRoar = { Id = STORE .. "9126100173", Volume = 0.45 },
	Glass = { Id = STORE .. "9114173350", Volume = 0.35 },
	Wood = { Id = STORE .. "9120897407", Volume = 0.7 },
	Orchestra = { Id = STORE .. "1843054403", Volume = 0.6 },

	Pop = { Id = STORE .. "9117848644", Volume = 0.35, Start = 0.13, Copies = 2 },
	Thump = { Id = STORE .. "9119328220", Volume = 0.4, Copies = 3 },
	Bass = { Id = STORE .. "9114079650", Volume = 0.55, Copies = 2 },
	Crack = { Id = STORE .. "9120190904", Volume = 1.6, Start = 0.15, Copies = 2 },
	Crackle = { Id = STORE .. "9119577515", Volume = 0.5, Start = 0.2, Copies = 2 },
	Note = { Id = STORE .. "9120288772", Volume = 0.3, Start = 0.09, Pitch = 2, Copies = 8 }, -- rings an A
	Shimmer = { Id = STORE .. "9116395089", Volume = 1.6, Copies = 3 },
	Twinkle = { Id = STORE .. "9125635430", Volume = 0.25, Start = 0.25, Copies = 2 },
	Gong = { Id = STORE .. "9117197817", Volume = 0.3, Pitch = 0.42 },
	Call = { Id = STORE .. "9119035888", Volume = 0.5, Pitch = 0.6, Length = 1.3 },
	Whoosh = { Id = LOCAL .. "action_jump.mp3", Volume = 0.4, Copies = 3 },
	Land = { Id = LOCAL .. "action_jump_land.mp3", Volume = 0.45, Copies = 2 },
	Splash = { Id = LOCAL .. "impact_water.mp3", Volume = 0.35 },
	Click = { Id = LOCAL .. "volume_slider.ogg", Volume = 0.35 },
}

-- MUSIC -------------------------------------------------------------------------------
-- Two pieces of one song, so they fit together: a build that opens into brass and drums 12
-- seconds in, and its finale. The first is lined up so that it opens exactly at the release.
--   From, To   when it plays, on the intro's clock       At   where in the recording it starts
--   Levels     { time, loudness } points; straight lines in between
local MUSIC_VOLUME = 0.42
local MUSIC: { any } = {
	{ Id = STORE .. "9043657759", From = 0, To = Events.Freeze, At = 12 - Events.Release, Levels = {
		{ 0, 0.35 }, { 3, 0.55 }, { Events.Slam + 0.8, 0.4 }, { Events.Silence - 0.05, 0.85 }, { Events.Silence, 0 }, { Events.Release, 0 },
		{ Events.Release + 0.02, 0.8 }, { Events.Snap, 0.65 }, { 12, 0.75 }, { Events.Freeze - 0.03, 1 }, { Events.Freeze, 0 },
	} },
	{ Id = STORE .. "9043657955", From = Events.Explode, To = Events.Home, At = 0, Levels = {
		{ Events.Explode, 1 }, { Events.LogoOut - 0.3, 1 }, { Events.Home, 0 },
	} },
}
-- The meteor shower's music, heard only if one of those could not be loaded.
local MUSIC_FALLBACK = { Id = STORE .. "1835323368", Volume = 0.4 }

-- LONG SOUNDS that glide from the first Pitch and Volume to the second. They follow the clock.
local GLIDES: { any } = {
	-- the comet comes down
	{ Id = LOCAL .. "action_falling.ogg", From = 0, To = Events.Slam, Pitch = { 0.7, 1.7 }, Volume = { 0.04, 0.3 } },
	-- the charge: up and up, until everything goes silent
	{ Id = STORE .. "9116409842", Start = 1.5, From = Events.Charge, To = Events.Silence, Pitch = { 0.5, 2.1 }, Volume = { 0.06, 0.45 } },
	-- wind while the egg flies
	{ Id = LOCAL .. "action_falling.ogg", From = Events.Snap, To = Events.Freeze, Pitch = { 0.9, 1.5 }, Volume = { 0.07, 0.16 } },
	-- the beam lifts the slingshot
	{ Id = STORE .. "9116409842", Start = 1.5, From = Events.Beam, To = Events.Shatter, Pitch = { 0.9, 1.6 }, Volume = { 0.08, 0.25 } },
	-- the wooden one falls: a tuning fork sliding down, like a slide whistle
	{ Id = STORE .. "9120288772", Start = 0.09, From = Events.Bonk - 0.42, To = Events.Bonk, Pitch = { 6, 2.4 }, Volume = { 0.12, 0.34 } },
}

-- CUES --------------------------------------------------------------------------------
-- { sound, pitch, volume (a share of its own), delay in seconds }. Notes are { "Note", key, volume,
-- delay } with key counted in piano keys from A. The music is in F minor: F is -4, A flat -1, C 3,
-- F again 8.
type Layer = { any }
local CUES: { [string]: { Layer } } = {
	Comet = { { "Pass", 0.85, 1, 0 }, { "Shimmer", 0.8, 0.7, 0.05 }, { "Rush", 0.8, 0.8, 2 } },
	Slam = {
		{ "Thump", 0.8, 1, 0 }, { "Bass", 1, 1, 0 }, { "DeepHit", 1, 0.9, 0 }, { "Explosion", 1, 0.6, 0 },
		{ "Debris", 1, 0.8, 0.12 }, { "Crackle", 0.8, 0.6, 0.05 },
	},
	Charge = {
		{ "Debris", 0.7, 0.4, 0.3 }, { "Crack", 0.7, 0.7, 0.9 }, { "Crack", 0.8, 0.8, 1.7 }, { "Debris", 0.8, 0.6, 2.1 }, { "Crack", 0.9, 1, 2.6 },
		{ "Note", -4, 0.4, 0.5 }, { "Note", -1, 0.45, 1.1 }, { "Note", 3, 0.5, 1.65 }, { "Note", 8, 0.6, 2.15 },
		{ "Note", 11, 0.65, 2.6 }, { "Note", 15, 0.75, 3 }, { "Note", 20, 0.85, 3.35 },
	},
	Release = {
		{ "Thump", 0.9, 1, 0 }, { "Bass", 1.1, 1, 0 }, { "DeepHit", 1.15, 0.8, 0 }, { "Rush", 0.8, 1, 0 }, { "Whoosh", 0.55, 1.2, 0 },
		{ "Shimmer", 0.8, 0.8, 0.1 },
	},
	Snap = { { "Pass", 1.5, 1, 0 }, { "Whoosh", 1.4, 1.2, 0 }, { "Bass", 1.3, 0.7, 0 } },
	Explode = {
		{ "Thump", 0.7, 1.2, 0 }, { "Bass", 0.85, 1.3, 0 }, { "DeepHit", 0.8, 1.3, 0 }, { "Explosion", 0.8, 1.2, 0 },
		{ "Debris", 0.8, 1, 0.2 }, { "Shimmer", 0.8, 1, 0.45 }, { "Twinkle", 0.9, 1, 0.6 },
	},
	Wide = { { "Rush", 0.65, 0.8, 0 }, { "Gong", 1, 0.8, 0 } },
	Logo = {
		{ "Orchestra", 1, 1, 0 }, { "Thump", 0.75, 1.2, 0 }, { "Bass", 0.9, 1.2, 0 }, { "DeepHit", 0.9, 1, 0 }, { "Pop", 0.8, 1, 0 },
		{ "Note", -16, 1, 0.02 }, { "Note", -4, 1, 0.02 }, { "Note", 3, 0.8, 0.04 }, { "Note", 8, 0.8, 0.06 },
		{ "Shimmer", 1, 1, 0.2 }, { "Pop", 1.4, 0.8, 0.26 }, { "Twinkle", 1, 1, 0.35 },
	},
	LogoOut = { { "Whoosh", 1.2, 0.7, 0 } },
	Beam = {
		{ "Twinkle", 0.9, 0.9, 0 }, { "Note", 0, 0.5, 0.05 }, { "Note", 4, 0.5, 0.2 }, { "Note", 7, 0.55, 0.35 },
		{ "Note", 12, 0.6, 0.5 }, { "Note", 16, 0.65, 0.65 },
	},
	Shatter = {
		{ "Glass", 1.1, 1, 0 }, { "Pop", 1.2, 1, 0 }, { "Crackle", 1.4, 0.7, 0 }, { "Shimmer", 1.2, 1, 0.05 },
		{ "Note", 14, 0.45, 0.06 }, { "Note", 9, 0.4, 0.14 }, { "Note", 5, 0.35, 0.22 },
	},
	-- hollow wood, then two little birds around the head
	Bonk = { { "Wood", 1.1, 1, 0 }, { "Pop", 0.75, 1.2, 0 }, { "Land", 1.7, 0.6, 0 }, { "Note", 21, 0.3, 0.14 }, { "Note", 19, 0.3, 0.24 } },
	Catch = { { "Land", 1.2, 1, 0 }, { "Click", 1, 1, 0 }, { "Note", 7, 0.8, 0.04 }, { "Note", 12, 0.9, 0.14 } },
	Curtain = { { "Whoosh", 1, 0.8, 0 }, { "Shimmer", 1.1, 0.6, 0.1 } },
}
-- Each portal: the same hit, deeper and louder every time (see PORTAL), with something of its own.
local PORTAL = { Volume = { 0.4, 0.55, 0.7, 0.85, 1.1 }, Pitch = { 1.3, 1.2, 1.08, 0.95, 0.8 } }
local PORTALS: { { Layer } } = {
	{ { "Pass", 1.6, 0.6, 0 }, { "Note", -4, 0.6, 0.02 }, { "Note", 3, 0.6, 0.08 } },
	{ { "Ice", 1.2, 1, 0 }, { "Shimmer", 1.3, 0.8, 0 }, { "Note", -1, 0.65, 0.02 }, { "Note", 6, 0.65, 0.08 }, { "Note", 11, 0.65, 0.14 } },
	{ { "Twinkle", 1.1, 1.2, 0 }, { "Gong", 1.5, 0.7, 0 }, { "Note", 3, 0.7, 0.02 }, { "Note", 8, 0.7, 0.08 }, { "Note", 11, 0.7, 0.14 }, { "Note", 15, 0.7, 0.2 } },
	{ { "Explosion", 1, 0.9, 0 }, { "Crackle", 0.8, 1, 0.02 }, { "Rush", 0.8, 0.8, 0 }, { "Note", 6, 0.75, 0.02 }, { "Note", 11, 0.75, 0.08 }, { "Note", 15, 0.75, 0.14 } },
	{ { "Explosion", 0.8, 1, 0 }, { "StormRoar", 1.3, 0.6, 0.05 }, { "Ice", 0.9, 0.8, 0.02 }, { "Twinkle", 1, 1.4, 0.1 }, { "Shimmer", 1, 1, 0.05 },
		{ "Note", -4, 0.9, 0.02 }, { "Note", 3, 0.9, 0.06 }, { "Note", 8, 0.9, 0.1 }, { "Note", 15, 0.9, 0.15 }, { "Note", 20, 0.9, 0.2 } },
}
-- Each creature: the rise is the same, the voice its own (in the order of IntroConfig.Creatures).
local RISE: { Layer } = { { "Thump", 0.85, 1, 0 }, { "Bass", 1, 1, 0 }, { "Debris", 0.8, 0.5, 0 }, { "Pop", 0.8, 0.8, 0.02 } }
local VOICES: { { Layer } } = {
	{ { "Roar", 0.7, 1, 0.12 }, { "Crackle", 0.9, 0.7, 0.1 } }, -- Cinderplate Scorpion: a hot, sharp roar
	{ { "Call", 1, 1.2, 0.05 }, { "Shimmer", 0.8, 1, 0.1 }, { "Twinkle", 0.8, 1, 0.25 } }, -- Starveil Jellyfish: a deep flute and stars
	{ { "DeepRoar", 0.8, 1.1, 0.1 }, { "Splash", 0.7, 1, 0.02 } }, -- Reefmane Sea Dragon: deep, out of the water
	{ { "StormRoar", 0.85, 1.2, 0.08 }, { "Rush", 0.9, 0.8, 0 } }, -- Tempest Serpent: thunder and wind
}

-- PLAYING ----------------------------------------------------------------------------
local LOAD_SECONDS = 4 -- the loading screen waits this long for the sounds, then goes on without the missing ones
local CUT = 0.04 -- seconds in which everything goes quiet for a silence
local FADE = 0.3 -- end of a sound with a Length
local OWN_MUSIC_FADE = 0.6 -- the game's own music goes in this many seconds, and is back from Curtain on
local STILL = 0.25 -- the clock stood still this long: music waits with it
local DRIFT = 0.2 -- seconds that music may run apart from the clock before it is put right

type Voice = { Player: AudioPlayer, Row: any, Volume: number, Ends: number }
type Clocked = { Player: AudioPlayer, Row: any, Fixed: number }
type Waiting = { At: number, Layer: Layer, Share: number, Pitch: number }

local folder: Folder? = nil -- holds everything; nil while the intro is not playing
local effects: AudioFader, music: AudioFader, gate: AudioFader
local gameWire: Wire? = nil -- from the game's music to the limiter; leads through the gate meanwhile
local limiter: Instance? = nil
local voices: { [string]: { Voice } } = {}
local songs: { Clocked } = {}
local glides: { Clocked } = {}
local waiting: { Waiting } = {}
local clock, movedAt, mutedAt = -1, 0, 0 -- clock is -1 until the first step
local cueAt = 0 -- when the event that is being played belongs, on the clock
local silent = false

local IntroSound = {}

local function setting(name: string): number
	local value = Players.LocalPlayer:GetAttribute(name)
	return if type(value) == "number" and value == value then math.clamp(value, 0, 1) else 1
end
local function wire(source: Instance, target: Instance)
	local made = Instance.new("Wire")
	made.SourceInstance, made.TargetInstance = source, target
	made.Parent = source
end
local function newFader(name: string, target: Instance, parent: Instance): AudioFader
	local fader = Instance.new("AudioFader")
	fader.Name = name
	fader.Parent = parent
	wire(fader, target)
	return fader
end
local function newPlayer(name: string, id: string, target: Instance, parent: Instance): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Name, player.Asset = name, id
	wire(player, target)
	player.Parent = parent
	return player
end

-- Leads the game's own music through a fader of ours. Whatever the game plays meanwhile stays quiet.
local function muteGame(parent: Instance)
	local mixer = SoundService:FindFirstChild("GameAudio")
	local fader = mixer and mixer:FindFirstChild("Music")
	local found = fader and fader:FindFirstChildOfClass("Wire")
	if found and limiter then
		gate = newFader("GameMusic", limiter, parent)
		gameWire = found
		found.TargetInstance = gate
		mutedAt = os.clock()
	end
end
local function stepGate(time: number)
	if gameWire then
		local out = 1 - math.clamp((os.clock() - mutedAt) / OWN_MUSIC_FADE, 0, 1)
		local back = math.clamp((time - Events.Curtain) / math.max(Config.Length - Events.Curtain, 0.1), 0, 1)
		gate.Volume = math.max(out, back)
	end
end

local function play(layer: Layer, share: number, pitch: number)
	local row, list = SOUNDS[layer[1]], voices[layer[1]]
	if not row or not list then
		return
	end
	local voice = list[1]
	for _, other in list do
		if other.Ends < voice.Ends then
			voice = other -- a free one, or else the one that has played longest
		end
	end
	local player = voice.Player
	if not player.IsReady then
		return
	end
	local speed = (row.Pitch or 1) * (if layer[1] == "Note" then 2 ^ (layer[2] / 12) else layer[2]) * pitch
	local length = math.max(player.TimeLength - (row.Start or 0), 0.1) / speed
	voice.Volume = math.min(row.Volume * layer[3] * share, 3)
	voice.Ends = os.clock() + math.min(row.Length or length, length)
	player:Stop()
	player.PlaybackSpeed, player.Volume = speed, voice.Volume
	player.TimePosition = row.Start or 0
	player:Play()
end
local function cue(layers: { Layer }, share: number?, pitch: number?)
	for _, layer in layers do
		if layer[4] <= 0 then
			play(layer, share or 1, pitch or 1)
		else
			table.insert(waiting, { At = cueAt + layer[4], Layer = layer, Share = share or 1, Pitch = pitch or 1 })
		end
	end
end
local function quiet()
	table.clear(waiting)
	for _, list in voices do
		for _, voice in list do
			voice.Player:Stop()
			voice.Ends = 0
		end
	end
end

-- Music and glides: they play while the clock is between From and To, at the place that belongs
-- to it. When the clock jumps, so do they; when it stands still, they wait.
local function follow(item: Clocked, moving: boolean, at: number?)
	local row, player = item.Row, item.Player
	local wanted = moving and clock >= row.From and clock < row.To and player.IsReady
	if not wanted then
		if player.IsPlaying then
			player:Stop()
		end
		return
	end
	if not player.IsPlaying then
		player.TimePosition = at or row.Start or 0
		player:Play()
		item.Fixed = os.clock()
	elseif at and math.abs(player.TimePosition - at) > DRIFT and os.clock() - item.Fixed > 0.5 then
		player.TimePosition = at
		item.Fixed = os.clock()
	end
end
local function levelAt(levels: { { number } }, time: number): number
	local last = levels[1]
	for _, point in levels do
		if time < point[1] then
			return last[2] + (point[2] - last[2]) * math.clamp((time - last[1]) / math.max(point[1] - last[1], 1e-3), 0, 1)
		end
		last = point
	end
	return last[2]
end

-- Fetches the sounds during the loading screen. It may yield.
function IntroSound.build()
	IntroSound.stop()
	local mixer = SoundService:WaitForChild("GameAudio", 2)
	limiter = mixer and mixer:FindFirstChildOfClass("AudioLimiter")
	if not limiter then
		return -- no mixer: better a silent intro than none
	end
	local mine = Instance.new("Folder")
	mine.Name = "IntroAudio"
	mine.Parent = SoundService
	folder = mine
	effects, music = newFader("Effects", limiter, mine), newFader("Music", limiter, mine)
	muteGame(mine)

	local all: { AudioPlayer } = {}
	for name, row in SOUNDS do
		local list: { Voice } = {}
		for index = 1, row.Copies or 1 do
			list[index] = { Player = newPlayer(name, row.Id, effects, mine), Row = row, Volume = 0, Ends = 0 }
			table.insert(all, list[index].Player)
		end
		voices[name] = list
	end
	for index, row in MUSIC do
		songs[index] = { Player = newPlayer("Music" .. index, row.Id, music, mine), Row = row, Fixed = 0 }
		table.insert(all, songs[index].Player)
	end
	for index, row in GLIDES do
		local player = newPlayer("Glide" .. index, row.Id, effects, mine)
		player.Looping = true -- short recordings; From and To end them
		glides[index] = { Player = player, Row = row, Fixed = 0 }
		table.insert(all, player)
	end

	local began = os.clock()
	local missing = #all
	while missing > 0 and os.clock() - began < LOAD_SECONDS do
		task.wait(0.05)
		if folder ~= mine then
			return -- stopped meanwhile
		end
		stepGate(0)
		missing = 0
		for _, player in all do
			if not player.IsReady then
				missing += 1
			end
		end
	end
	for _, song in songs do
		if not song.Player.IsReady then
			warn("[IntroSound] The music " .. song.Row.Id .. " did not load; playing the meteor music instead")
			song.Row = table.clone(song.Row)
			song.Row.Volume = MUSIC_FALLBACK.Volume
			song.Player.Asset = MUSIC_FALLBACK.Id
		end
	end
end

function IntroSound.event(name: string, index: number, late: boolean)
	if late or not folder then
		return
	end
	cueAt = if name == "PortalIn" then Config.Portals[index].At
		elseif name == "PortalOut" then Config.Portals[index].At + Config.Slow.After
		elseif name == "Rise" then Config.Creatures[index].Rise
		else (Events :: any)[name] or clock
	if name == "Silence" or name == "Freeze" then
		-- The places the egg flies through hush too, and are back right on time.
		Audio.hush(if name == "Silence" then Events.Release - Events.Silence else Events.Explode - Events.Freeze)
		table.clear(waiting)
	elseif name == "PortalIn" then
		local size = math.min(index, #PORTALS)
		cue({ { "Thump", 1, 1, 0 }, { "Bass", 1, 1, 0 }, { "DeepHit", 1, 0.9, 0 }, { "Whoosh", 0.7, 1, 0 } }, PORTAL.Volume[size], PORTAL.Pitch[size])
		cue(PORTALS[size], 0.6 + 0.4 * PORTAL.Volume[size])
	elseif name == "PortalOut" then
		local size = math.min(index, #PORTALS)
		cue({ { "Rush", 1.3, 0.9, 0 }, { "Whoosh", 1.3, 1.1, 0 }, { "Pass", 1.7, 0.6, 0.03 } }, 0.5 + 0.5 * PORTAL.Volume[size])
	elseif name == "Rise" then
		cue(RISE)
		cue(VOICES[math.min(index, #VOICES)])
	elseif CUES[name] then
		if name == "Release" or name == "Explode" then
			quiet() -- what rang before the silence must not come back
		end
		cue(CUES[name])
	end
end

function IntroSound.step(_dt: number, time: number)
	if not folder then
		return
	end
	local now = os.clock()
	if time ~= clock then
		if clock >= 0 and (time < clock or time > clock + 0.5) then
			table.clear(waiting) -- a jump
		end
		clock, movedAt = time, now
	end
	local moving = now - movedAt < STILL

	-- Silence before the release and before the explosion.
	local since = if time >= Events.Freeze and time < Events.Explode then time - Events.Freeze
		elseif time >= Events.Silence and time < Events.Release then time - Events.Silence
		else -1
	local loud = if since < 0 then 1 else math.clamp(1 - since / CUT, 0, 1)
	if loud <= 0 and not silent then
		quiet()
	end
	silent = loud <= 0
	effects.Volume = setting("EffectsVolume") * loud
	music.Volume = setting("MusicVolume") * MUSIC_VOLUME
	stepGate(time)

	for index = #waiting, 1, -1 do
		local item = waiting[index]
		if time >= item.At then
			table.remove(waiting, index)
			play(item.Layer, item.Share, item.Pitch)
		end
	end
	for _, list in voices do
		for _, voice in list do
			if voice.Row.Length and voice.Player.IsPlaying then
				local left = voice.Ends - now
				voice.Player.Volume = voice.Volume * math.clamp(left / FADE, 0, 1)
				if left <= 0 then
					voice.Player:Stop()
				end
			end
		end
	end
	for _, song in songs do
		local row = song.Row
		song.Player.Volume = levelAt(row.Levels, time) * (row.Volume or 1)
		follow(song, moving, time - row.From + row.At)
	end
	for _, glide in glides do
		local row = glide.Row
		local s = math.clamp((time - row.From) / (row.To - row.From), 0, 1)
		glide.Player.Volume = row.Volume[1] + (row.Volume[2] - row.Volume[1]) * s * s
		glide.Player.PlaybackSpeed = row.Pitch[1] + (row.Pitch[2] - row.Pitch[1]) * s
		follow(glide, moving)
	end
end

-- Silences everything at once and gives the game its own music back.
function IntroSound.stop()
	if gameWire then
		gameWire.TargetInstance = limiter
		gameWire = nil
	end
	if folder then
		folder:Destroy()
		folder = nil
	end
	table.clear(voices)
	table.clear(songs)
	table.clear(glides)
	table.clear(waiting)
	clock, silent = -1, false
end

return IntroSound
