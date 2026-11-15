--!strict
-- Meteor Rush server entry point. Starts the shared base, then the game.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Common = ServerStorage.Common
local Metrics = require(Common.Metrics)
local PlayerData = require(Common.PlayerData)
local Telemetry = require(Common.Telemetry)

local Config = require(ReplicatedStorage.Shared.Config)
local MeteorService = require(script.Parent.MeteorService)
local MiningService = require(script.Parent.MiningService)

PlayerData.start({ store = Config.dataStore, template = Config.template })
Metrics.start({ game = Config.gameKey })
MeteorService.start()
MiningService.start()

Players.PlayerAdded:Connect(function(player)
	Telemetry.event(player, "session_start")
end)
