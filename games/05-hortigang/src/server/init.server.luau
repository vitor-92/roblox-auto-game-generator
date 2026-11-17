--!nocheck
-- HortiGang server: runs every room's simulation at 30 ticks/s and wires the remotes.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local S = require(ReplicatedStorage.Shared.Sim)
local Net = require(ReplicatedStorage.Shared.Net)
local Lobby = require(script.Lobby)
local Profiles = require(script.Profiles)
local Api = require(script.Api)
local Products = require(script.Products)
local Metrics = require(script.Metrics)
require(script.Ranking)

local Msg = Net.remote("Msg")

local function send(player, message)
	if player and player.Parent == Players then
		pcall(Metrics.message, player, message) -- counting must never block a message
		Msg:FireClient(player, message)
	end
end

Metrics.init(Profiles)
Lobby.init(send)

Products.onCredited(function(player, profile, seeds, robux)
	pcall(Metrics.purchase, robux, seeds)
	send(player, { t = "purchase", profile = profile, magicSeeds = seeds, seeds = seeds })
end)

Net.remote("Join").OnServerEvent:Connect(function(player, message)
	Lobby.join(player, message)
end)

Net.remote("Leave").OnServerEvent:Connect(function(player)
	Lobby.leave(player, false)
end)

Net.remote("Emote").OnServerEvent:Connect(function(player, emote)
	Lobby.emote(player, emote)
end)

Net.remote("Team").OnServerEvent:Connect(function(player, team)
	Lobby.switchTeam(player, team)
end)

-- Input: move x/y, aim x/y, flags (attack/super), seq.
local Room = require(script.Room)
Net.remote("Input").OnServerEvent:Connect(function(player, mx, my, ax, ay, flags, seq)
	Lobby.input(player, Room.sanitizeInput(mx, my, ax, ay, flags), seq)
end)

Net.remote("Api").OnServerInvoke = function(player, name, args)
	return Api.handle(player, name, args)
end

Players.PlayerAdded:Connect(function(player)
	task.spawn(Profiles.load, player)
end)
for _, player in Players:GetPlayers() do
	task.spawn(Profiles.load, player)
end

Players.PlayerRemoving:Connect(function(player)
	Lobby.leave(player, true)
end)

-- Fixed-step loop: as many sim ticks as real time asks for (at most 4 per frame to catch up).
local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	accumulator += dt
	local steps = 0
	while accumulator >= S.DT and steps < 4 do
		accumulator -= S.DT
		steps += 1
		Lobby.tick()
	end
	if accumulator > S.DT * 4 then
		accumulator = 0
	end
end)

print("[HortiGang] server ready")
