--!strict
-- Global economy tuning. Server and client both read this; only the server acts on it.

local Economy = {}

Economy.STARTING_COINS = 100
Economy.TICK_SECONDS = 1
Economy.AUTOSAVE_SECONDS = 60

-- Pedestals
Economy.BASE_PEDESTALS = 8
Economy.MAX_BOUGHT_PEDESTALS = 12
Economy.PASS_PEDESTALS = 5
Economy.MAX_REBIRTH_PEDESTALS = 10
Economy.MAX_PEDESTALS = 8 + 12 + 5 + 10 -- 35 = grid 7 x 5

function Economy.pedestalPrice(alreadyBought: number): number
	return math.floor(500 * 4 ^ alreadyBought)
end

-- Selling returns this share of the character's value.
Economy.SELL_RATIO = 0.5

-- Rebirth
function Economy.rebirthCost(rebirths: number): number
	return 2_500_000 * 15 ^ rebirths
end
Economy.REBIRTH_INCOME_BONUS = 0.5 -- +50% per rebirth, additive

-- Offline earnings
Economy.OFFLINE_RATE = 0.5
Economy.OFFLINE_CAP_HOURS = 8
Economy.OFFLINE_CAP_HOURS_VIP = 12
Economy.OFFLINE_MIN_SECONDS = 60

-- Social bonuses
Economy.FRIEND_BONUS = 0.1
Economy.FRIEND_BONUS_MAX = 0.5
Economy.PREMIUM_BONUS = 0.1
Economy.GROUP_BONUS = 0.1
Economy.GROUP_ID = 0 -- set to the Roblox group id once it exists; 0 disables

-- Index: completing every character of a rarity gives this permanent bonus.
Economy.INDEX_RARITY_BONUS = 0.05

return Economy
