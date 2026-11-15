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
}

export type DayProgress = { day: number, segment: number }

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

-- Streak to show a player: it stays alive until a full day is missed.
-- `lastDay` is the last day a tower was finished.
function Rewards.activeStreak(lastDay: number?, streak: number, today: number): number
	if lastDay == nil or lastDay < today - 1 then
		return 0
	end
	return streak
end

function Rewards.finish(firstToday: boolean, streak: number, config: CoinConfig): number
	if not firstToday then
		return config.finish
	end
	return config.finish + config.firstFinishOfDay + Rewards.streakBonus(streak, config)
end

return Rewards
