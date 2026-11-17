--!strict
-- Robux purchases. No paid random rewards, ever (see docs/PLANO.md, section 5).
-- id = 0 means "not created yet": the shop hides it. Create the pass/product on the
-- Creator Dashboard and paste its id here.

local Monetization = {}

export type Pass = { key: string, id: number, suggestedPrice: number }
Monetization.PASSES = {
	{ key = "VIP", id = 2089221752, suggestedPrice = 249 }, -- 2x cash, 12h offline cap, VIP tag
	{ key = "AutoCollect", id = 2088663774, suggestedPrice = 99 }, -- income goes straight to coins
	{ key = "ExtraPedestals", id = 2087931817, suggestedPrice = 149 }, -- +5 pedestals
	{ key = "QuickBuy", id = 2087997787, suggestedPrice = 49 }, -- conveyor prompt has no hold time
} :: { Pass }

export type Product = {
	key: string,
	id: number,
	suggestedPrice: number,
	coinsSeconds: number?, -- coin packs pay N seconds of current income
	minCoins: number?,
	boostMinutes: number?,
	doubleOffline: boolean?,
	starterPack: boolean?,
}
Monetization.PRODUCTS = {
	{ key = "CoinsSmall", id = 3731571507, suggestedPrice = 15, coinsSeconds = 600, minCoins = 2_000 },
	{ key = "CoinsMedium", id = 3731571647, suggestedPrice = 59, coinsSeconds = 3_600, minCoins = 15_000 },
	{ key = "CoinsLarge", id = 3731571665, suggestedPrice = 199, coinsSeconds = 6 * 3_600, minCoins = 120_000 },
	{ key = "Boost15", id = 3731571679, suggestedPrice = 29, boostMinutes = 15 },
	{ key = "DoubleOffline", id = 3731571698, suggestedPrice = 19, doubleOffline = true },
	{ key = "StarterPack", id = 3731571715, suggestedPrice = 49, starterPack = true },
} :: { Product }

-- Starter pack contents: shown in full before purchase. One purchase per player.
Monetization.STARTER_PACK = {
	coins = 25_000,
	boostMinutes = 30,
	character = { id = "turbo_capybara", mutation = "Gold" },
}

Monetization.VIP_CASH_MULT = 2
Monetization.BOOST_CASH_MULT = 2

return Monetization
