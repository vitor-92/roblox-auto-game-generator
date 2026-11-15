--!strict
-- Daily Tower's developer products and game passes, wired into the shared
-- Monetization module. Ids live in Config; grant rules live here.
--
-- Grants must never fail once Roblox has charged the player, so each one
-- does something useful even when its ideal moment has passed (e.g. a
-- "save streak" with no streak to save pays coins instead).
--
-- Not here yet (next cycle): skipStage and checkpointsDay, which change a
-- run in progress and need RaceService.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Monetization = require(ServerStorage.Common.Monetization)
local Net = require(ServerStorage.Common.Net)
local PlayerData = require(ServerStorage.Common.PlayerData)
local StreakRules = require(ServerStorage.Common.DailyReward.Core)
local Config = require(ReplicatedStorage.Shared.Config)
local ShopService = require(script.Parent.ShopService)
local TowerService = require(script.Parent.TowerService)

local Products = {}

local function today(): number
	return TowerService.current().tower.day
end

local function giveCoins(player: Player, data: { [string]: any }, amount: number)
	data.coins += amount
	Net.fire(player, "Coins", data.coins)
end

local function coinPack(key: string)
	local product = (Config.products :: any)[key]
	return {
		id = product.id,
		grant = function(player: Player, data: { [string]: any })
			giveCoins(player, data, product.coins)
			Net.fire(player, "Notify", `+{product.coins} coins!`, "success")
		end,
	}
end

local function grantSaveStreak(player: Player, data: { [string]: any })
	local state = data.towerStreak
	if StreakRules.canRestore(state, today()) then
		data.towerStreak = StreakRules.restore(state, today())
		Net.fire(player, "Notify", `Streak saved: {data.towerStreak.streak} days!`, "success")
	else
		giveCoins(player, data, Config.saveStreakRefundCoins)
		Net.fire(
			player,
			"Notify",
			`No streak to save today; +{Config.saveStreakRefundCoins} coins instead`,
			"info"
		)
	end
end

local function onVip(player: Player)
	local data = PlayerData.waitFor(player)
	if not data then
		return
	end
	if not data.owned.trail_vip then
		data.owned.trail_vip = true
		data.equipped.trail = "trail_vip"
		ShopService.applyCosmetics(player)
		Net.fire(player, "Notify", "VIP active: 2x coins and the VIP trail!", "success")
	end
end

-- Coin multiplier from passes; RaceService applies it to every payout.
function Products.coinMultiplier(player: Player): number
	return if Monetization.ownsPass(player, "vip") then Config.vipCoinMultiplier else 1
end

function Products.start()
	local products = Config.products
	local passes = Config.passes
	Monetization.start({
		products = {
			saveStreak = { id = products.saveStreak.id, grant = grantSaveStreak },
			coinsSmall = coinPack("coinsSmall"),
			coinsMedium = coinPack("coinsMedium"),
			coinsLarge = coinPack("coinsLarge"),
		},
		passes = {
			vip = { id = passes.vip.id, onOwned = onVip },
			fullShop = { id = passes.fullShop.id },
			infiniteKit = { id = passes.infiniteKit.id },
		},
	})
	ShopService.canBuyAnything = function(player: Player): boolean
		return Monetization.ownsPass(player, "fullShop")
	end
end

return Products
