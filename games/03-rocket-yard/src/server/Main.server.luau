--!strict
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local Telemetry = require(ServerStorage.Common.Telemetry)

Players.PlayerAdded:Connect(function(player)
	Telemetry.event(player, "session_start")
end)
