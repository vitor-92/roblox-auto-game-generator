-- Plays configured sounds, respecting the player's settings.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Sounds = require(ReplicatedStorage:WaitForChild("Shared").Config.Sounds)

local Sound = {}

local sfxEnabled = true
local musicEnabled = true
local music: Sound? = nil
local cache: { [string]: Sound } = {}

local VOLUMES: { [string]: number } = {
	Coin = 0.5,
	Buy = 0.6,
	Error = 0.4,
	NewCharacter = 0.7,
	RareSpawn = 0.8,
	Fuse = 0.8,
	Rebirth = 0.9,
	Click = 0.35,
	Reward = 0.6,
	EventStart = 0.7,
}

function Sound.play(key: string, pitch: number?)
	if not sfxEnabled then
		return
	end
	local id = (Sounds :: any)[key]
	if not id or id == 0 then
		return
	end
	local template = cache[key]
	if not template then
		template = Instance.new("Sound")
		template.SoundId = "rbxassetid://" .. id
		template.Volume = VOLUMES[key] or 0.5
		template.Parent = SoundService
		cache[key] = template
	end
	local sound = template:Clone()
	sound.PlaybackSpeed = pitch or 1
	sound.Parent = SoundService
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	task.delay(10, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

function Sound.setSfx(enabled: boolean)
	sfxEnabled = enabled
end

function Sound.setMusic(enabled: boolean)
	musicEnabled = enabled
	if Sounds.Music == 0 then
		return
	end
	if not music then
		local sound = Instance.new("Sound")
		sound.SoundId = "rbxassetid://" .. Sounds.Music
		sound.Looped = true
		sound.Volume = 0.25
		sound.Parent = SoundService
		music = sound
	end
	local current = music :: Sound
	if musicEnabled and not current.IsPlaying then
		current:Play()
	elseif not musicEnabled then
		current:Stop()
	end
end

return Sound
