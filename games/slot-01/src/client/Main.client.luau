--!strict
-- Meteor Rush client entry point.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(ReplicatedStorage.CommonClient.UIKit)
local Hud = require(script.Parent.Hud)
local MineInput = require(script.Parent.MineInput)

UIKit.listenToServer()
Hud.start()
MineInput.start()
