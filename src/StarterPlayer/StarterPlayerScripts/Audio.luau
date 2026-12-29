--!strict
-- Audio: every sound in the game goes through here. Uses the sounds that ship
-- with Roblox, pitched for variety; put your own ids in SOUNDS when you have them.
--   Audio.play("Boom", pitch, volume)   Audio.fanfare(rank)   Audio.wind(0 to 1)
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Launch = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig")).Launch

local Audio = {}

local audioOut = Instance.new("AudioDeviceOutput")
audioOut.Parent = SoundService
Audio.SOUNDS = {
	Boom = "rbxasset://sounds/impact_explosion_03.mp3",
	Whoosh = "rbxasset://sounds/action_jump.mp3",
	Land = "rbxasset://sounds/action_jump_land.mp3",
	Splat = "rbxasset://sounds/impact_water.mp3",
	Tick = "rbxasset://sounds/volume_slider.ogg",
}
function Audio.play(name: string, pitch: number?, volume: number?)
	local audio = Instance.new("AudioPlayer")
	audio.Asset = Audio.SOUNDS[name]
	audio.PlaybackSpeed = pitch or 1
	audio.Volume = volume or 0.6
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = audioOut
	wire.Parent = audio
	audio.Parent = SoundService
	audio:Play()
	Debris:AddItem(audio, 5)
end
-- One looping wind sound, faded with the egg's speed. 0 stops it.
local wind = Instance.new("AudioPlayer")
wind.Name = "Wind"
wind.Asset = "rbxasset://sounds/action_falling.ogg"
wind.Looping = true
wind.Volume = 0
local windWire = Instance.new("Wire")
windWire.SourceInstance, windWire.TargetInstance = wind, audioOut
windWire.Parent = wind
wind.Parent = SoundService
function Audio.wind(amount: number)
	if amount <= 0 then
		wind:Stop()
		return
	end
	wind.Volume = Launch.WindVolume * amount
	wind.PlaybackSpeed = Launch.WindPitchMin + (Launch.WindPitchMax - Launch.WindPitchMin) * amount
	if not wind.IsPlaying then
		wind:Play()
	end
end
function Audio.fanfare(rank: number)
	task.spawn(function()
		for note = 1, rank do
			Audio.play("Tick", 0.8 + note * 0.18, 1)
			task.wait(0.07)
		end
	end)
end

return Audio
