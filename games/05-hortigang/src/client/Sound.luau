--!nocheck
-- Sound effects and music. The web version synthesizes everything with Web Audio; on
-- Roblox audio must be an uploaded asset, so each sound is an asset id in SOUNDS (empty
-- id = silent). Volume falls off with distance from the camera focus, as in game.ts.
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local S = require(ReplicatedStorage.Shared.Sim)

local Sound = {}

-- name -> "rbxassetid://..." (filled when the audio assets exist)
Sound.SOUNDS = {
	shot = "", pop = "", super = "", hit = "", hurt = "", ko = "", boom = "", ["big-boom"] = "",
	chaos = "", pickup = "", deliver = "", lose = "", win = "", goal = "", pass = "", shield = "", overtime = "",
}
Sound.MUSIC = {} -- list of music asset ids; one per match
Sound.VOLUME = {}

-- Asset ids of the rendered web sounds (tools/audio), when uploaded.
local okAssets, assets = pcall(require, script.Parent.SoundAssets)
if okAssets and type(assets) == "table" then
	for name, a in assets.sfx or {} do
		Sound.SOUNDS[name] = a.id
		Sound.VOLUME[name] = a.volume
	end
	for _, m in assets.music or {} do
		table.insert(Sound.MUSIC, m.id)
	end
end

Sound.enabled = true

local cache = {}
local function soundFor(name)
	local id = Sound.SOUNDS[name]
	if not id or id == "" then
		return nil
	end
	local s = cache[name]
	if not s then
		s = Instance.new("Sound")
		s.Name = name
		s.SoundId = id
		s.Parent = SoundService
		cache[name] = s
	end
	return s
end

function Sound.play(name, volume)
	if not Sound.enabled then
		return
	end
	local s = soundFor(name)
	if not s then
		return
	end
	local copy = s:Clone()
	copy.Volume = 0.9 * (Sound.VOLUME[name] or 0.5) * (volume or 1)
	copy.Parent = SoundService
	copy:Play()
	copy.Ended:Once(function()
		copy:Destroy()
	end)
end

local musicTrack = nil
local musicIndex = 0
function Sound.music(on, fast)
	if not on or #Sound.MUSIC == 0 then
		if musicTrack then
			musicTrack:Stop()
			musicTrack:Destroy()
			musicTrack = nil
		end
		return
	end
	if not musicTrack then
		musicIndex = musicIndex % #Sound.MUSIC + 1
		musicTrack = Instance.new("Sound")
		musicTrack.SoundId = Sound.MUSIC[musicIndex]
		musicTrack.Looped = true
		musicTrack.Volume = 0.25
		musicTrack.Parent = SoundService
		musicTrack:Play()
	end
	musicTrack.PlaybackSpeed = if fast then 1.22 else 1
end

-- Port of Game.soundFor: picks the sound of a sim event.
function Sound.forEvent(gameView, event)
	Sound.enabled = gameView.App.selection.sfx ~= false
	if not Sound.enabled then
		return
	end
	local function at(pos, loudness)
		if not pos then
			return loudness or 1
		end
		local focus = gameView.focus
		local d = S.hypot(pos.x - focus.X, pos.y - focus.Z)
		return math.max(0.12, 1 - d / 24) * (loudness or 1)
	end
	local t = event.type
	local name, volume
	if t == "fire" then
		local hero = gameView:hero(event.heroId)
		if not hero then
			return
		end
		if event.ability == "super" then
			name, volume = "super", at(hero.pos)
		else
			name = if hero.character == "corn-popper" or hero.character == "scarecrow" then "pop" else "shot"
			volume = at(hero.pos, if hero.id == gameView.playerId then 1 else 0.6)
		end
	elseif t == "heal" then
		if event.targetId == gameView.playerId or event.sourceId == gameView.playerId then
			name, volume = "pickup", at(event.pos, 0.6)
		end
	elseif t == "hit" then
		if event.targetId == gameView.playerId then
			name, volume = "hurt", 1
		else
			name, volume = "hit", at(event.pos, 0.7)
		end
	elseif t == "death" then
		name, volume = "ko", at(event.pos)
	elseif t == "explosion" or t == "overheat" then
		name = if event.kind == "farmer-stomp" then "big-boom" else "boom"
		volume = at(event.pos, math.min(1, 0.5 + event.radius / 4))
	elseif t == "chaos-warning" then
		name, volume = "chaos", 1
	elseif t == "goal" then
		name, volume = "goal", 1
	elseif t == "pickup" then
		if event.heroId == gameView.playerId then
			name, volume = "pickup", 1
		end
	elseif t == "deliver" then
		name, volume = "deliver", at(event.pos)
	elseif t == "potato-new" or t == "potato-pass" then
		name, volume = "pass", 1
	elseif t == "potato-boom" then
		name, volume = "big-boom", at(event.pos)
	elseif t == "shielded" then
		name, volume = "shield", at(event.pos, 0.6)
	elseif t == "overtime" then
		name, volume = "overtime", 1
	elseif t == "match-end" then
		local match = gameView.world.match
		local won = if match and S.MODES[match.mode].freeForAll then match.winnerHeroId == gameView.playerId else event.winner == gameView.viewerTeam
		name, volume = if won then "win" else "lose", 1
	end
	if name then
		Sound.play(name, volume)
	end
end

return Sound
