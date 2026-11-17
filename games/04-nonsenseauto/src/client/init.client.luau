-- Client bootstrap.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TextChatService = game:GetService("TextChatService")

local Store = require(script.Store)
local Sound = require(script.Sound)
local Juice = require(script.Juice)
local Panels = require(script.Panels)
local Hud = require(script.Hud)
local WorldFx = require(script.WorldFx)
local Effects = require(script.Effects)
local Tutorial = require(script.Tutorial)

for _, panel in script.panels:GetChildren() do
	require(panel)
end

Store.init()
Panels.init()
Hud.init()
WorldFx.init()
Effects.init()
Tutorial.init()

-- First state: apply settings and show the offline earnings popup.
local firstState = true
Store.onChanged(function(state, previous)
	Sound.setSfx(state.settings.sfx)
	Sound.setMusic(state.settings.music)
	Juice.lowFx = state.settings.lowFx
	if firstState then
		firstState = false
		if state.offlinePending > 0 then
			task.delay(1.5, Panels.open, "Offline")
		end
	end
	-- Quick Buy pass just bought: re-apply prompt hold times.
	if previous and state.passes.QuickBuy and not (previous.passes and previous.passes.QuickBuy) then
		WorldFx.refreshPrompts()
	end
end)

-- The rebirth altar prompt opens the panel.
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("PromptKind") == "Rebirth" then
		Panels.open("Rebirth")
	end
end)

-- VIP chat tag.
TextChatService.OnIncomingMessage = function(message: TextChatMessage)
	local props = Instance.new("TextChatMessageProperties")
	local source = message.TextSource
	local sender = source and Players:GetPlayerByUserId(source.UserId)
	if sender and sender:GetAttribute("VIP") then
		props.PrefixText = '<font color="#FFD23C">[VIP]</font> ' .. message.PrefixText
	end
	return props
end
