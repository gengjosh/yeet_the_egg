--!strict
-- Audio: every sound in the game goes through here. Which sounds, how loud and
-- what they are for is all in ReplicatedStorage.Modules.SoundConfig.
--   Audio.play(name, pitch?, volume?)   one sound; volume is a share of its own
--   Audio.cue(name, value?)             a big moment, made of several light layers
--   Audio.hush(seconds)                 the silent beat; the interface stays audible
--   Audio.music(name?)                  "Hub", "Meteor" or nil; crossfades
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

local Audio = {}

type Voice = {
	Player: AudioPlayer,
	Group: string,
	Started: number,
	Ends: number, -- free again from this moment
	Volume: number,
	Cut: boolean, -- fade out at Ends instead of ringing on
	Listed: boolean, -- already in the cutting list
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

local function newPlayer(id: string, group: string, looping: boolean): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Asset = id
	player.Looping = looping
	connect(player, faders[group])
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
		local voice: Voice = { Player = newPlayer(id, group, false), Group = group, Started = 0, Ends = 0, Volume = 0, Cut = false, Listed = false }
		table.insert(pool, voice)
		table.insert(voices, voice)
	end
	return pool
end

local mainPools: { [string]: { Voice } } = {}
local backupPools: { [string]: { Voice } } = {}
for name, row in Sounds do
	local group = row.Group or "Effects"
	mainPools[name] = getPool(row.Id, group, row.Voices or 3)
	if row.Fallback then
		backupPools[name] = getPool(row.Fallback.Id, group, 3)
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
local cutting: { Voice } = {}
local random = Random.new()

local function start(name: string, pitch: number, share: number)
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
	local speed = math.max(pitch, row.MinPitch or 0) * row.Pitch
	local voice = pick(mainPools[name], now)
	if row.Fallback and not voice.Player.IsReady then
		voice = pick(backupPools[name], now)
		speed *= row.Fallback.Pitch or 1
		volume *= row.Fallback.Volume or 1
	end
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
	player.PlaybackSpeed = speed
	player.Volume = math.min(volume, 3)
	local skip = if voice.Player.Asset == row.Id then row.Start or 0 else 0
	player.TimePosition = skip
	player:Play()

	local length = math.max((if player.TimeLength > 0 then player.TimeLength else 1) - skip, 0.1) / speed
	voice.Cut = row.Length ~= nil and row.Length < length
	voice.Started, voice.Volume = now, player.Volume
	voice.Ends = now + (if voice.Cut then row.Length else length)
	if voice.Cut and not voice.Listed then
		voice.Listed = true
		table.insert(cutting, voice)
	end
end

local function tryStart(name: string, pitch: number, share: number)
	local ok, problem = pcall(start, name, pitch, share)
	if not ok then
		warnOnce(`sound "{name}": {problem}`)
	end
end

local lastPlayed: { [string]: number } = {}
local lastCue: { [string]: number } = {}
local function tooSoon(list: { [string]: number }, name: string): boolean
	local now = os.clock()
	if now - (list[name] or -1) < Mixer.Cooldown then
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
		if voice.Group == "Effects" and now < voice.Ends then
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

local function later(delay: number, name: string, pitch: number, share: number)
	if delay <= 0 then
		tryStart(name, pitch, share)
	else
		task.delay(delay, tryStart, name, pitch, share)
	end
end

local function playCue(cue: any, given: any)
	if cue.EndsHush then
		endHush()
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
					later(delay + (index - 1) * (layer.Gap or 0.1), layer.Sound, pitch * 2 ^ (note / 12), volume)
				end
			else
				later(delay, layer.Sound, pitch * 2 ^ (at(layer.Note, value, share, 0) / 12), volume)
			end
		end
	end
end

function Audio.cue(name: string, value: number?)
	name = tostring(name)
	if value ~= nil and type(value) ~= "number" then
		warnOnce(`cue "{name}" was given a {typeof(value)} instead of a number`)
	end
	if tooSoon(lastCue, name) then
		return
	end
	local ok, problem = true, nil
	if name == "Riser" then
		ok, problem = pcall(startRiser, value)
	elseif Config.Cues[name] then
		ok, problem = pcall(playCue, Config.Cues[name], value)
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
			elseif backup and now - track.Made > Music.Wait then
				warnOnce(`the music "{name}" did not load; playing its fallback`)
				track.Playing = true
				track.Volume *= backup.Volume
				player.Asset = backup.Id
				player.PlaybackSpeed = backup.Pitch
				player:Play()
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

	-- Sounds with a Length fade out instead of ringing on.
	for index = #cutting, 1, -1 do
		local voice = cutting[index]
		if not voice.Cut or now >= voice.Ends then
			if voice.Cut then
				stopVoice(voice)
			end
			voice.Listed = false
			table.remove(cutting, index)
		elseif voice.Ends - now < Mixer.CutFade then
			voice.Player.Volume = voice.Volume * (voice.Ends - now) / Mixer.CutFade
		end
	end
end)

return Audio
