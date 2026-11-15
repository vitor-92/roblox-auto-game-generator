--!strict
-- Meteor Rush client entry point.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(ReplicatedStorage.CommonClient.UIKit)
local MineInput = require(script.Parent.MineInput)

UIKit.listenToServer()
MineInput.start()
