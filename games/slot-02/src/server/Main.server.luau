--!strict
-- Daily Tower server entry point. Starts the shared base, then the game.

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local Common = ServerStorage.Common
local Metrics = require(Common.Metrics)
local PlayerData = require(Common.PlayerData)
local Telemetry = require(Common.Telemetry)

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local RaceService = require(script.Parent.RaceService)
local Products = require(script.Parent.Products)
local RankService = require(script.Parent.RankService)
local ShopService = require(script.Parent.ShopService)
local TowerService = require(script.Parent.TowerService)

PlayerData.start({ store = Config.dataStore, template = Config.template })
Metrics.start({ game = Config.gameKey })
TowerService.start()
RankService.start()
RaceService.start()
ShopService.start()
Products.start()

Players.PlayerAdded:Connect(function(player)
	Telemetry.event(player, "session_start")
end)
