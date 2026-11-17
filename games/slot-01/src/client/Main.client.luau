--!strict
-- Star Garden client entry point.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(ReplicatedStorage.CommonClient.UIKit)
local BuildClient = require(script.Parent.BuildClient)
local ClientState = require(script.Parent.ClientState)
local CraftClient = require(script.Parent.CraftClient)
local GardenClient = require(script.Parent.GardenClient)
local Hud = require(script.Parent.Hud)
local ShopClient = require(script.Parent.ShopClient)

UIKit.listenToServer()
ClientState.start()
Hud.start()
ShopClient.start()
GardenClient.start()
BuildClient.start()
CraftClient.start()
