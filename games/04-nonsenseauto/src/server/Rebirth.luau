-- Prestige: reset cash, characters and bought pedestals for a permanent income bonus.

local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Characters = require(Shared.Config.Characters)
local EconomyConfig = require(Shared.Config.Economy)

local Economy = require(script.Parent.Economy)
local Net = require(script.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)

local Rebirth = {}

local function rebirth(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return false
	end
	local cost = EconomyConfig.rebirthCost(data.rebirths)
	if data.coins < cost then
		return false, "Notify_RebirthNeed"
	end

	data.rebirths += 1
	data.coins = EconomyConfig.STARTING_COINS
	data.vault = 0
	data.pedestalsBought = 0
	data.characters = {
		{ uid = data.nextUid, id = Characters.STARTER_ID, mutation = "None", size = "Normal", slot = 1 },
	}
	data.nextUid += 1

	local mult = 1 + data.rebirths * EconomyConfig.REBIRTH_INCOME_BONUS
	Net.fire("Effect", player, "Rebirth", { rebirths = data.rebirths, mult = mult })
	Net.fireAll("Announce", "Rebirth", { player = player.DisplayName, n = data.rebirths })
	Economy.action(player, "rebirth", 1)
	pcall(AnalyticsService.LogCustomEvent, AnalyticsService, player, "Rebirth", data.rebirths)
	Economy.charactersChanged(player)
	return true
end

function Rebirth.init()
	Net.handle("rebirth", 2, rebirth)
end

return Rebirth
