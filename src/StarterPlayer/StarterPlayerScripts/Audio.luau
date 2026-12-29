--!strict
-- Audio: every sound in the game goes through here. Which sounds, how loud and
-- what they are for is all in ReplicatedStorage.Modules.SoundConfig.
--   Audio.play(name, pitch?, volume?)   one sound; volume is a share of its own
--   Audio.cue(name, value?)             a big moment, made of several light layers
--   Audio.hush(seconds)                 the silent beat; the interface stays audible
--   Audio.music(name?)                  "Hub", "Meteor" or nil; crossfades
--   Audio.place(key?)                   the biome the camera is in: its own quiet loop
--   Audio.wind(0 to 1)   Audio.fanfare(rank)
-- Nothing here yields the caller or raises an error: mistakes warn once.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Launch = require(Modules:WaitForChild("GameConfig")).Launch
local Config = require(Modules:WaitForChild("SoundConfig")) :: any
local Mixer, Hush, Music = Config.Mixer, Config.Hush, Config.Music
local Sounds: { [string]: any } = Config.Sounds

local Audio = {
	-- For tests: called for every sound that really starts, with the cue it belongs to.
	-- A sound with Variants says which one: "Static 2".
	heard = nil :: ((name: string, cue: string?) -> ())?,
}

type Voice = {
	Player: AudioPlayer,
	Group: string,
	Name: string, -- of the sound it plays or last played
	FadeIn: number,
	FadeOut: number,
	Started: number,
	Ends: number, -- free again from this moment
	Volume: number,
	Shaped: boolean, -- fades in or out, and stops at Ends instead of ringing on
	Listed: boolean, -- already in the shaping list
}

local warned: { [string]: boolean } = {}
local function warnOnce(message: string)
	if not warned[message] then
		warned[message] = true
		warn("[Audio] " .. message)
	end
end

-- A usable number, or the default.
local function number(value: any, default: number): number
	if type(value) == "number" and value == value and math.abs(value) < math.huge then
		return value
	end
	return default
end

local function report(name: string, cue: string?)
	if Audio.heard then
		local ok, problem = pcall(Audio.heard, name, cue)
		if not ok then
			warnOnce(`Audio.heard: {problem}`)
		end
	end
end

-- MIXER -------------------------------------------------------------------------
local folder = Instance.new("Folder")
folder.Name = "GameAudio"
folder.Parent = SoundService

local function connect(source: Instance, target: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = source, target
	wire.Parent = source
end

local output = Instance.new("AudioDeviceOutput")
output.Parent = folder
local limiter = Instance.new("AudioLimiter")
limiter.MaxLevel, limiter.Release = Mixer.MaxLevel, Mixer.Release
limiter.Parent = folder
connect(limiter, output)

local faders: { [string]: AudioFader } = {}
for _, name in { "Music", "Effects", "Interface" } do
	local fader = Instance.new("AudioFader")
	fader.Name = name
	fader.Parent = folder
	connect(fader, limiter)
	faders[name] = fader
end

-- Where the sounds of a group go in. Lightning passes a filter on its way to Effects;
-- as only one of them plays at a time, each sets the filter for itself.
local filter = Instance.new("AudioFilter")
filter.Name = "Lightning"
filter.FilterType = Enum.AudioFilterType.Lowpass12dB
filter.Q = 0.707 -- flat: no whistle at the edge
filter.Frequency = 2500
filter.Parent = folder
connect(filter, faders.Effects)
local inputs: { [string]: Instance } =
	{ Music = faders.Music, Effects = faders.Effects, Interface = faders.Interface, Lightning = filter }

local function newPlayer(id: string, group: string, looping: boolean): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Asset = id
	player.Looping = looping
	connect(player, inputs[group])
	player.Parent = folder
	return player
end

-- The player's own settings.
local volumes = { MusicVolume = 1, EffectsVolume = 1 }
local me = Players.LocalPlayer
for name in volumes do
	local function read()
		volumes[name] = math.clamp(number(me:GetAttribute(name), 1), 0, 1)
	end
	me:GetAttributeChangedSignal(name):Connect(read)
	read()
end

-- VOICES ------------------------------------------------------------------------
-- All players are made once, here, and used again and again. Sounds with the same
-- recording share them.
local pools: { [string]: { Voice } } = {}
local voices: { Voice } = {}
local function getPool(id: string, group: string, count: number): { Voice }
	local key = group .. id
	local pool = pools[key]
	if not pool then
		pool = {}
		pools[key] = pool
	end
	while #pool < count do
		local voice: Voice = { Player = newPlayer(id, group, false), Group = group, Name = "", FadeIn = 0, FadeOut = 0, Started = 0, Ends = 0, Volume = 0, Shaped = false, Listed = false }
		table.insert(pool, voice)
		table.insert(voices, voice)
	end
	return pool
end

type Take = { Pool: { Voice }, Start: number, Volume: number }
local takes: { [string]: { Take } } = {} -- one for each recording of a sound
local lastTake: { [string]: number } = {}
local backupPools: { [string]: { Voice } } = {}
for name, row in Sounds do
	local group = row.Group or "Effects"
	local list: { Take } = {}
	for _, take in row.Variants or { row } do
		table.insert(list, {
			Pool = getPool(take.Id, group, row.Voices or 3),
			Start = take.Start or 0,
			Volume = if row.Variants then take.Volume or 1 else 1,
		})
	end
	takes[name] = list
	if row.Fallback then
		backupPools[name] = getPool(row.Fallback.Id, group, math.min(row.Voices or 3, 3))
	end
end

local function stopVoice(voice: Voice)
	voice.Ends = 0
	voice.Player:Stop()
end

-- How much a sound would be missed: loud and new ones most.
local function weight(voice: Voice, now: number): number
	return voice.Volume / (1 + 2 * (now - voice.Started))
end

local function lightest(list: { Voice }, now: number): (Voice?, number)
	local best: Voice?, bestWeight, busy = nil, math.huge, 0
	for _, voice in list do
		if now < voice.Ends then
			busy += 1
			local w = weight(voice, now)
			if w < bestWeight then
				best, bestWeight = voice, w
			end
		end
	end
	return best, busy
end

local function pick(pool: { Voice }, now: number): Voice
	for _, voice in pool do
		if now >= voice.Ends then
			return voice
		end
	end
	return lightest(pool, now) or pool[1]
end

local hushUntil = 0
local cleared = true -- what rang before the hush has been stopped
local shaping: { Voice } = {}
local random = Random.new()

local function shape(voice: Voice)
	voice.Shaped = true
	if not voice.Listed then
		voice.Listed = true
		table.insert(shaping, voice)
	end
end

-- Any recording but the one that was heard last.
local function pickTake(name: string): number
	local count = #takes[name]
	local last = lastTake[name]
	if count < 2 or not last then
		return random:NextInteger(1, count)
	end
	return (last - 1 + random:NextInteger(1, count - 1)) % count + 1
end

local lightning: Voice? = nil -- the one that plays or played last
local lightningWaits = false
local tryStart: (name: string, pitch: number, share: number, cue: string?) -> ()

local function start(name: string, pitch: number, share: number, cue: string?)
	local row = Sounds[name]
	if not row then
		warnOnce(`there is no sound called "{name}" in SoundConfig.Sounds`)
		return
	end
	local volume = row.Volume * share
	if volume < 0.004 or volumes.EffectsVolume <= 0 then
		return
	end
	local now = os.clock()
	if now < hushUntil and cleared and row.Group ~= "Interface" then
		return -- the silent beat: a late layer would swell up when the volume returns
	end
	if row.Group == "Lightning" and lightning and now < lightning.Ends then
		local wait = lightning.Ends - now + 0.05
		if not lightningWaits and wait <= (row.Wait or 0) then
			lightningWaits = true
			task.delay(wait, function()
				lightningWaits = false
				tryStart(name, pitch, share, cue)
			end)
		end
		return
	end

	local speed = math.max(pitch, row.MinPitch or 0) * row.Pitch
	local index = pickTake(name)
	local take = takes[name][index]
	local voice = pick(take.Pool, now)
	local skip = take.Start
	volume *= take.Volume
	if row.Fallback and not voice.Player.IsReady then
		voice = pick(backupPools[name], now)
		skip = 0
		speed *= row.Fallback.Pitch or 1
		volume *= row.Fallback.Volume or 1
	end
	lastTake[name] = index
	local vary = row.Vary or 0
	speed = math.clamp(speed * (1 + random:NextNumber(-vary, vary)), 0.05, 20)

	if now < voice.Ends then
		stopVoice(voice)
	end
	local quietest, busy = lightest(voices, now)
	if quietest and busy >= Mixer.MaxVoices then
		stopVoice(quietest)
	end

	local player = voice.Player
	local length = math.max((if player.TimeLength > 0 then player.TimeLength else 1) - skip, 0.1) / speed
	voice.Name, voice.Started, voice.Volume = name, now, math.min(volume, 3)
	voice.FadeIn, voice.FadeOut = row.FadeIn or 0, row.FadeOut or Mixer.CutFade
	voice.Shaped = false
	if row.FadeIn or row.FadeOut or (row.Length and row.Length < length) then
		length = math.min(length, row.Length or length)
		shape(voice)
	end
	voice.Ends = now + length

	if row.Group == "Lightning" then
		lightning = voice
		filter.Frequency = row.Highs or 2500
	end
	player.PlaybackSpeed = speed
	player.Volume = if voice.FadeIn > 0 then 0 else voice.Volume
	player.TimePosition = skip
	player:Play()
	report(if #takes[name] > 1 then `{name} {index}` else name, cue)
end

function tryStart(name: string, pitch: number, share: number, cue: string?)
	local ok, problem = pcall(start, name, pitch, share, cue)
	if not ok then
		warnOnce(`sound "{name}": {problem}`)
	end
end

local lastPlayed: { [string]: number } = {}
local lastCue: { [string]: number } = {}
local function tooSoon(list: { [string]: number }, name: string, gap: number?): boolean
	local now = os.clock()
	if now - (list[name] or -math.huge) < math.max(gap or 0, Mixer.Cooldown) then
		return true
	end
	list[name] = now
	return false
end

function Audio.play(name: string, pitch: number?, volume: number?)
	name = tostring(name)
	if not tooSoon(lastPlayed, name) then
		tryStart(name, math.max(number(pitch, 1), 0.05), math.max(number(volume, 1), 0))
	end
end

-- RISER -------------------------------------------------------------------------
local Riser = Config.Riser
local riserMain = newPlayer(Riser.Id, "Effects", true)
local riserBackup = newPlayer(Riser.Fallback.Id, "Effects", true)
local riser: AudioPlayer? = nil -- the one that is playing
local riserStarted, riserSeconds = 0, 1

local function stopRiser()
	if riser then
		riser:Stop()
		riser = nil
	end
end

local function stepRiser(now: number)
	if not riser then
		return
	end
	local done = (now - riserStarted) / riserSeconds
	local fade = 1 - math.max(now - riserStarted - riserSeconds, 0) / Riser.FadeOut
	if fade <= 0 then
		stopRiser()
		return
	end
	local s = math.min(done, 1)
	local volume = Riser.Volume[1] + (Riser.Volume[2] - Riser.Volume[1]) * s * s
	local pitch = Riser.Pitch[1] + (Riser.Pitch[2] - Riser.Pitch[1]) * s
	if riser == riserBackup then
		volume *= Riser.Fallback.Volume
		pitch *= Riser.Fallback.Pitch
	end
	riser.Volume = volume * fade
	riser.PlaybackSpeed = pitch
end

local function startRiser(seconds: any)
	stopRiser()
	local player = if riserMain.IsReady then riserMain else riserBackup
	riser = player
	riserStarted, riserSeconds = os.clock(), math.clamp(number(seconds, Riser.Seconds), 0.2, 30)
	stepRiser(riserStarted)
	player.TimePosition = if player == riserMain then Riser.Start or 0 else 0
	player:Play()
	report("Riser", "Riser")
end

-- HUSH --------------------------------------------------------------------------
-- The Heartbeat below moves both levels toward where they should be, every frame,
-- so they always come back, whatever was asked and however often.
local effectsLevel, musicLevel = 1, 1

-- Otherwise old tails would be heard again when the volume returns.
local function clearEffects()
	cleared = true
	stopRiser()
	local now = os.clock()
	for _, voice in voices do
		if voice.Group ~= "Interface" and now < voice.Ends then
			stopVoice(voice)
		end
	end
end

function Audio.hush(seconds: number?)
	local now = os.clock()
	if now >= hushUntil then
		cleared = false
	end
	hushUntil = math.max(hushUntil, now + math.clamp(number(seconds, 0.4), 0, Hush.Longest))
end

local function endHush()
	if os.clock() < hushUntil and not cleared then
		clearEffects()
	end
	hushUntil, cleared = 0, true
	effectsLevel = 1
	faders.Effects.Volume = volumes.EffectsVolume
end

-- CUES --------------------------------------------------------------------------
-- A number stays itself; from a list, the cue's value picks one.
local function at(setting: any, value: number, share: boolean, default: any): any
	if type(setting) ~= "table" then
		return if setting == nil then default else setting
	end
	local index = if share then 1 + value * (#setting - 1) else value
	return setting[math.clamp(math.round(index), 1, #setting)]
end

local function later(delay: number, name: string, pitch: number, share: number, cue: string)
	if delay <= 0 then
		tryStart(name, pitch, share, cue)
	else
		task.delay(delay, tryStart, name, pitch, share, cue)
	end
end

local function playCue(name: string, cue: any, given: any)
	if cue.EndsHush then
		endHush()
	end
	if cue.Stops then
		local now = os.clock()
		for _, voice in voices do
			if voice.Name == cue.Stops and voice.Ends - now > Mixer.CutFade then
				voice.Ends, voice.FadeOut = now + Mixer.CutFade, Mixer.CutFade
				shape(voice)
			end
		end
	end
	local share = cue.Share == true
	local value = number(given, if share then 0 else 1)
	if share then
		value = math.clamp(value, 0, 1)
	end
	for _, layer in ipairs(cue) do
		if value >= (layer.From or -math.huge) then
			local delay = at(layer.Delay, value, share, 0)
			local pitch = at(layer.Pitch, value, share, 1)
			local volume = at(layer.Volume, value, share, 1)
			local tune = layer.Tune
			if tune then
				if type(tune[1]) == "table" then
					tune = at(tune, value, share, nil)
				end
				for index, note in tune do
					later(delay + (index - 1) * (layer.Gap or 0.1), layer.Sound, pitch * 2 ^ (note / 12), volume, name)
				end
			else
				later(delay, layer.Sound, pitch * 2 ^ (at(layer.Note, value, share, 0) / 12), volume, name)
			end
		end
	end
end

-- True when a cue has been asked for too often; stays so until it is left alone.
local asked: { [string]: { number } } = {}
local function tooOften(name: string): boolean
	local now, times = os.clock(), asked[name]
	if not times then
		times = {}
		asked[name] = times
	end
	while times[1] and now - times[1] > Mixer.Guard.Within do
		table.remove(times, 1)
	end
	table.insert(times, now)
	if #times > Mixer.Guard.Most + 1 then
		table.remove(times, 1) -- no need to remember more
	end
	return #times > Mixer.Guard.Most
end

function Audio.cue(name: string, value: number?)
	name = tostring(name)
	if value ~= nil and type(value) ~= "number" then
		warnOnce(`cue "{name}" was given a {typeof(value)} instead of a number`)
	end
	local cue = Config.Cues[name]
	if tooSoon(lastCue, name, if cue then cue.Gap else nil) or tooOften(name) then
		return
	end
	local ok, problem = true, nil
	if name == "Riser" then
		ok, problem = pcall(startRiser, value)
	elseif cue then
		ok, problem = pcall(playCue, name, cue, value)
	else
		warnOnce(`there is no cue called "{name}" in SoundConfig.Cues`)
	end
	if not ok then
		warnOnce(`cue "{name}": {problem}`)
	end
end

function Audio.fanfare(rank: number)
	Audio.cue("Fanfare", rank)
end

-- WIND --------------------------------------------------------------------------
-- One looping wind sound, faded with the egg's speed. 0 stops it.
local wind = newPlayer(Config.Wind.Id, "Effects", true)
wind.Name = "Wind"
wind.Volume = 0
function Audio.wind(amount: number)
	amount = number(amount, 0)
	if amount <= 0 then
		wind:Stop()
		return
	end
	wind.Volume = Launch.WindVolume * Config.Wind.Volume * amount
	wind.PlaybackSpeed = (Launch.WindPitchMin + (Launch.WindPitchMax - Launch.WindPitchMin) * amount) * Config.Wind.Pitch
	if not wind.IsPlaying then
		wind:Play()
		report("Wind")
	end
end

-- PLACES ------------------------------------------------------------------------
-- Some biomes have a sound of their own (SoundConfig.Ambience). Only made while heard.
local Ambience = Config.Ambience
local placeKey: string? = nil
local places: { [string]: { Player: AudioPlayer, Level: number } } = {}
function Audio.place(key: string?)
	placeKey = key
end

local function stepPlaces(dt: number)
	if placeKey and Ambience.Biomes[placeKey] and not places[placeKey] then
		local row = Ambience.Biomes[placeKey]
		local loop = newPlayer(row.Id, "Effects", true)
		loop.Name, loop.PlaybackSpeed, loop.Volume = placeKey, row.Pitch or 1, 0
		places[placeKey] = { Player = loop, Level = 0 }
	end
	for key, place in places do
		if place.Player.IsReady and not place.Player.IsPlaying then
			place.Player:Play()
			report("Place " .. key)
		end
		place.Level = math.clamp(place.Level + (if key == placeKey then dt else -dt) / Ambience.Fade, 0, 1)
		place.Player.Volume = Ambience.Biomes[key].Volume * place.Level
		if key ~= placeKey and place.Level <= 0 then
			place.Player:Destroy()
			places[key] = nil
		end
	end
end

-- MUSIC -------------------------------------------------------------------------
-- A track exists only while it is heard: silent music costs no memory.
type Track = { Player: AudioPlayer, Volume: number, Level: number, Made: number, Playing: boolean }
local tracks: { [string]: Track } = {}
local wanted: string? = nil

function Audio.music(name: string?)
	if name ~= nil and not Music.Tracks[name] then
		warnOnce(`there is no music called "{tostring(name)}" in SoundConfig.Music`)
		return
	end
	wanted = name
end

local function stepMusic(now: number, dt: number)
	local audible = volumes.MusicVolume > 0
	if wanted and audible and not tracks[wanted] then
		local row = Music.Tracks[wanted]
		local player = newPlayer(row.Id, "Music", true)
		player.Name = wanted
		player.PlaybackSpeed = row.Pitch
		player.Volume = 0
		tracks[wanted] = { Player = player, Volume = row.Volume, Level = 0, Made = now, Playing = false }
	end
	for name, track in tracks do
		local player = track.Player
		local target = if audible and wanted == name then 1 else 0
		if not track.Playing then
			local backup = Music.Tracks[name].Fallback
			if player.IsReady then
				track.Playing = true
				player:Play()
				report(`Music {name}`)
			elseif backup and now - track.Made > Music.Wait then
				warnOnce(`the music "{name}" did not load; playing its fallback`)
				track.Playing = true
				track.Volume *= backup.Volume
				player.Asset = backup.Id
				player.PlaybackSpeed = backup.Pitch
				player:Play()
				report(`Music {name}`)
			end
		end
		if track.Playing or target == 0 then
			local step = dt / Music.Crossfade
			track.Level = math.clamp(track.Level + (if target == 1 then step else -step), 0, 1)
			player.Volume = track.Volume * track.Level
		end
		if target == 0 and track.Level <= 0 then
			player:Destroy()
			tracks[name] = nil
		end
	end
end

-- EVERY FRAME -------------------------------------------------------------------
local function approach(level: number, target: number, seconds: number, dt: number): number
	local step = dt / math.max(seconds, 0.001)
	return if level < target then math.min(level + step, target) else math.max(level - step, target)
end

RunService.Heartbeat:Connect(function(dt: number)
	local now = os.clock()
	local quiet = now < hushUntil
	effectsLevel = approach(effectsLevel, if quiet then Hush.Level else 1, if quiet then Hush.FadeOut else Hush.FadeIn, dt)
	musicLevel = approach(musicLevel, if quiet then Hush.Level else 1, if quiet then Hush.FadeOut else Hush.MusicFadeIn, dt)
	if quiet and not cleared and effectsLevel <= Hush.Level then
		clearEffects()
	end
	faders.Effects.Volume = effectsLevel * volumes.EffectsVolume
	faders.Interface.Volume = volumes.EffectsVolume
	faders.Music.Volume = musicLevel * volumes.MusicVolume

	stepRiser(now)
	stepMusic(now, dt)
	stepPlaces(dt)

	-- Sounds that fade in or out, or stop before their recording does.
	for index = #shaping, 1, -1 do
		local voice = shaping[index]
		if not voice.Shaped or now >= voice.Ends then
			if voice.Shaped then
				stopVoice(voice)
				voice.Shaped = false
			end
			voice.Listed = false
			table.remove(shaping, index)
		else
			local rise = if voice.FadeIn > 0 then (now - voice.Started) / voice.FadeIn else 1
			local fall = if voice.FadeOut > 0 then (voice.Ends - now) / voice.FadeOut else 1
			voice.Player.Volume = voice.Volume * math.clamp(math.min(rise, fall), 0, 1)
		end
	end
end)

return Audio
