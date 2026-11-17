--!strict
-- Free rewards: playtime gifts, daily streak and daily quests.
-- "coinsSeconds" rewards pay that many seconds of the player's current income (min "minCoins").

export type Reward = {
	coinsSeconds: number?,
	minCoins: number?,
	boostMinutes: number?, -- 2x cash boost
	character: { id: string, mutation: string }?,
}

local Retention = {}

Retention.PLAYTIME_GIFTS = {
	{ minutes = 5, reward = { coinsSeconds = 120, minCoins = 200 } :: Reward },
	{ minutes = 10, reward = { boostMinutes = 5 } :: Reward },
	{ minutes = 20, reward = { coinsSeconds = 400, minCoins = 1_000 } :: Reward },
	{ minutes = 30, reward = { character = { id = "sleepy_rock", mutation = "Gold" } } :: Reward },
	{ minutes = 45, reward = { coinsSeconds = 900, minCoins = 5_000 } :: Reward },
	{ minutes = 60, reward = { boostMinutes = 15, coinsSeconds = 600, minCoins = 10_000 } :: Reward },
}

Retention.DAILY_REWARDS = {
	{ coinsSeconds = 300, minCoins = 500 } :: Reward,
	{ coinsSeconds = 450, minCoins = 1_000 } :: Reward,
	{ boostMinutes = 10 } :: Reward,
	{ coinsSeconds = 900, minCoins = 3_000 } :: Reward,
	{ coinsSeconds = 1_200, minCoins = 6_000 } :: Reward,
	{ boostMinutes = 20, coinsSeconds = 600, minCoins = 8_000 } :: Reward,
	{ character = { id = "astronaut_pastel", mutation = "None" }, boostMinutes = 15 } :: Reward,
}

export type QuestDef = { key: string, kind: string, target: number, reward: Reward }

-- kind: "buy" (conveyor purchases), "collect" (vault collections), "fuse", "playMinutes", "buyRare" (Rare or better)
Retention.QUEST_POOL = {
	{ key = "buy5", kind = "buy", target = 5, reward = { coinsSeconds = 200, minCoins = 300 } },
	{ key = "buy15", kind = "buy", target = 15, reward = { coinsSeconds = 600, minCoins = 1_500 } },
	{ key = "collect10", kind = "collect", target = 10, reward = { coinsSeconds = 300, minCoins = 500 } },
	{ key = "collect30", kind = "collect", target = 30, reward = { boostMinutes = 10 } },
	{ key = "fuse1", kind = "fuse", target = 1, reward = { coinsSeconds = 600, minCoins = 2_000 } },
	{ key = "play15", kind = "playMinutes", target = 15, reward = { coinsSeconds = 450, minCoins = 1_000 } },
	{ key = "play30", kind = "playMinutes", target = 30, reward = { boostMinutes = 10 } },
	{ key = "rare3", kind = "buyRare", target = 3, reward = { coinsSeconds = 500, minCoins = 1_500 } },
} :: { QuestDef }

Retention.QUESTS_PER_DAY = 3

return Retention
