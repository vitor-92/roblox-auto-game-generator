--!strict
-- Coin rewards for Daily Tower, pure so they are tested in Lune.
-- Amounts live in Config.coins; these functions only apply the rules.
--
-- Segment coins are paid once per segment per day (the highest segment
-- reached today is stored in the profile), so restarting a run to farm the
-- easy bottom segments pays nothing. Finishing pays every time, with a
-- bonus for the first finish of the day that grows with the day streak.

export type CoinConfig = {
	perSegment: number,
	finish: number,
	firstFinishOfDay: number,
	streakBonus: { number }, -- index = streak day, last value repeats
	maxPaidFinishesPerDay: number,
}

export type DayProgress = { day: number, segment: number }
export type FinishCount = { day: number, count: number }

local Rewards = {}

-- Coins for reaching `segment` today, and the updated progress.
function Rewards.segment(
	progress: DayProgress,
	day: number,
	segment: number,
	config: CoinConfig
): (number, DayProgress)
	local best = if progress.day == day then progress.segment else 0
	if segment <= best then
		return 0, progress
	end
	return (segment - best) * config.perSegment, { day = day, segment = segment }
end

function Rewards.streakBonus(streak: number, config: CoinConfig): number
	local bonuses = config.streakBonus
	if streak <= 0 or #bonuses == 0 then
		return 0
	end
	return bonuses[math.min(streak, #bonuses)]
end

-- Whether a finish today still pays coins, and the updated count. Finishes
-- beyond the daily cap still count for time and ranking, just not coins,
-- so repeating the tower cannot mint unlimited coins.
function Rewards.finishPays(
	count: FinishCount,
	day: number,
	config: CoinConfig
): (boolean, FinishCount)
	return Rewards.capped(count, day, config.maxPaidFinishesPerDay)
end

-- A per-day counter with a cap: whether one more unit is allowed today,
-- and the updated counter. Used for every payout a client could repeat.
function Rewards.capped(count: FinishCount, day: number, cap: number): (boolean, FinishCount)
	local current = if count.day == day then count.count else 0
	if current >= cap then
		return false, { day = day, count = current }
	end
	return true, { day = day, count = current + 1 }
end

-- Streak to show a player: it stays alive until a full day is missed.
-- `lastDay` is the last day a tower was finished.
function Rewards.activeStreak(lastDay: number?, streak: number, today: number): number
	if lastDay == nil or lastDay < today - 1 then
		return 0
	end
	return streak
end

-- Whether a "save streak" purchase would help today, and how:
--   "restore": the streak broke on today's first finish (DailyReward state
--              has lostStreak for today), put it back.
--   "bridge":  the streak is broken but today's first finish has not
--              happened yet; treat yesterday as played so the next finish
--              continues it.
--   nil:       nothing to save.
-- `state` is DailyReward.Core state (lastDay, streak, lostStreak, lostOn).
function Rewards.streakSave(state: { [string]: any }, today: number): string?
	if state.lostStreak ~= nil and state.lostOn == today then
		return "restore"
	end
	local lastDay = state.lastDay
	if lastDay ~= nil and lastDay < today - 1 and (state.streak or 0) > 1 then
		return "bridge"
	end
	return nil
end

-- The state after a "bridge" save: same streak, last day moved to yesterday.
function Rewards.bridgeStreak(state: { [string]: any }, today: number): { [string]: any }
	local result = table.clone(state)
	result.lastDay = today - 1
	return result
end

function Rewards.finish(firstToday: boolean, streak: number, config: CoinConfig): number
	if not firstToday then
		return config.finish
	end
	return config.finish + config.firstFinishOfDay + Rewards.streakBonus(streak, config)
end

return Rewards
