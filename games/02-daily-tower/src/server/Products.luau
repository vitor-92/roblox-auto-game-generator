--!strict
-- Daily Tower's developer products and game passes, wired into the shared
-- Monetization module. Ids live in Config; grant rules live here.
--
-- Grants must never fail once Roblox has charged the player, so each one
-- does something useful even when its ideal moment has passed (e.g. a
-- "save streak" with no streak to save pays coins instead).
--
-- skipStage and checkpointsDay change a run in progress. RaceService fills
-- the `useSkip` and `sendState` hooks below at start, which avoids a
-- require cycle (RaceService already needs Products for coin payouts).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Monetization = require(ServerStorage.Common.Monetization)
local Net = require(ServerStorage.Common.Net)
local PlayerData = require(ServerStorage.Common.PlayerData)
local StreakRules = require(ServerStorage.Common.DailyReward.Core)
local Config = require(ReplicatedStorage.Shared.Config)
local Rewards = require(ReplicatedStorage.Shared.Rewards)
local ShopService = require(script.Parent.ShopService)
local TowerService = require(script.Parent.TowerService)

local Products = {}

-- Set by RaceService.start.
Products.useSkip = function(_player: Player): boolean
	return false
end
Products.sendState = function(_player: Player) end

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
	local how = Rewards.streakSave(state, today())
	if how == "restore" then
		data.towerStreak = StreakRules.restore(state, today())
		Net.fire(player, "Notify", `Streak saved: {data.towerStreak.streak} days!`, "success")
		Products.sendState(player)
	elseif how == "bridge" then
		data.towerStreak = Rewards.bridgeStreak(state, today())
		Net.fire(
			player,
			"Notify",
			`Streak saved! Finish today's tower to reach day {state.streak + 1}`,
			"success"
		)
		Products.sendState(player)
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

-- A skip is always granted as a stored credit, then spent at once if the
-- player is in a run; otherwise it waits for the Skip button.
local function grantSkip(player: Player, data: { [string]: any })
	-- Try to use it now; any error there must not fail the grant (Roblox
	-- would retry and grant again), so it just falls back to a credit.
	local ok, used = pcall(Products.useSkip, player)
	if not (ok and used) then
		data.skipCredits += 1
		Net.fire(player, "Notify", "Skip saved: press Skip during a run to use it", "info")
	end
	pcall(Products.sendState, player)
end

local function grantCheckpointsDay(player: Player, data: { [string]: any })
	data.checkpointsDay = today()
	Net.fire(
		player,
		"Notify",
		"Checkpoints everywhere today! Runs won't be ranked when used.",
		"success"
	)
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
			skipStage = { id = products.skipStage.id, grant = grantSkip },
			checkpointsDay = { id = products.checkpointsDay.id, grant = grantCheckpointsDay },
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
