--!strict
-- Daily Tower configuration shared by server and client.

return {
	gameKey = "dailytower",
	dataStore = "dailytower_v1",

	-- Saved player profile. New fields are added to existing players on load.
	template = {
		coins = 0,
		towersCompleted = 0,
		bestTime = {} :: { [string]: number }, -- day number (string) -> best ms
		dayProgress = { day = 0, segment = 0 }, -- highest segment paid today
		-- Days in a row with a finished tower (DailyReward.Core state). Its
		-- lastDay also marks "already finished today" for the first-finish bonus.
		towerStreak = { streak = 0, best = 0 },
		owned = {} :: { [string]: boolean }, -- cosmetic id -> owned
		equipped = {} :: { [string]: string }, -- kind ("trail" | "aura") -> id
		skipCredits = 0, -- paid skips not used yet
		checkpointsDay = 0, -- day "checkpoints everywhere" is active
		streakOfferDay = 0, -- last day the save-streak offer was shown
		finishPay = { day = 0, count = 0 }, -- paid finishes today
		endlessPay = { day = 0, count = 0 }, -- paid endless segments today
		endlessBest = 0, -- highest endless segment ever reached
	},

	-- Offer moments (see portfolio/PLAN.md: never before the first fun moment).
	offers = {
		skipAfterFalls = 5, -- falls on the same segment before offering a skip
		streakOfferDelay = 6, -- seconds after joining before the save-streak offer
	},

	-- Developer products and game passes. Ids stay 0 until they are created
	-- in the Creator Hub; Monetization then skips prompts and logs them as
	-- not created. Prices (Robux) are set in the Creator Hub and listed here
	-- only as the plan's reference.
	products = {
		skipStage = { id = 0, robux = 25 },
		saveStreak = { id = 0, robux = 49 },
		coinsSmall = { id = 0, robux = 49, coins = 300 },
		coinsMedium = { id = 0, robux = 149, coins = 1000 },
		coinsLarge = { id = 0, robux = 399, coins = 3000 },
		checkpointsDay = { id = 0, robux = 39 },
	},
	passes = {
		vip = { id = 0, robux = 249 }, -- 2x coins, VIP trail
		fullShop = { id = 0, robux = 149 }, -- buy any cosmetic, any day
		infiniteKit = { id = 0, robux = 199 }, -- boosts in the endless tower (M3)
	},
	vipCoinMultiplier = 2,
	-- Endless tower kit pass: walk speed in the endless tower only. Jump is
	-- left alone, since every layout is validated for the default jump.
	endlessKitWalkSpeed = 20,
	-- Paid back when a "save streak" purchase arrives with nothing to save.
	saveStreakRefundCoins = 300,

	-- Balancing. A full first climb of the day pays about
	-- 25 * 2 + 25 + 50 = 125 coins before the streak bonus.
	coins = {
		perSegment = 2,
		finish = 25,
		firstFinishOfDay = 50,
		streakBonus = { 0, 10, 20, 30, 40, 50, 60 },
		-- Finishes per day that pay coins; later ones still rank, unpaid.
		maxPaidFinishesPerDay = 10,
		-- Endless tower: coins per new segment, and paid segments per day.
		endlessPerSegment = 2,
		maxPaidEndlessPerDay = 100,
	},
}
