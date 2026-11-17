--!strict
-- Star Garden server entry point. Starts the shared base, then the game.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Common = ServerStorage.Common
local Metrics = require(Common.Metrics)
local PlayerData = require(Common.PlayerData)
local Telemetry = require(Common.Telemetry)

local Config = require(ReplicatedStorage.Shared.Config)
local BuildService = require(script.Parent.BuildService)
local CraftService = require(script.Parent.CraftService)
local GardenService = require(script.Parent.GardenService)
local MapBuilder = require(script.Parent.MapBuilder)
local PlotService = require(script.Parent.PlotService)
local ShopService = require(script.Parent.ShopService)
local ShowerService = require(script.Parent.ShowerService)

PlayerData.start({ store = Config.dataStore, template = Config.template })
Metrics.start({ game = Config.gameKey })

local map = MapBuilder.build()
PlotService.start(map:WaitForChild("Plots") :: Folder)
-- BuildService first: it sets the plot hooks GardenService's plot
-- assignment calls, even for profiles that loaded already.
BuildService.start()
GardenService.start()
ShopService.start()
CraftService.start()
ShowerService.start()

Players.PlayerAdded:Connect(function(player)
	Telemetry.event(player, "session_start")
end)
