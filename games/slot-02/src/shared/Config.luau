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
	},

	-- Balancing. A full first climb of the day pays about
	-- 25 * 2 + 25 + 50 = 125 coins before the streak bonus.
	coins = {
		perSegment = 2,
		finish = 25,
		firstFinishOfDay = 50,
		streakBonus = { 0, 10, 20, 30, 40, 50, 60 },
	},
}
