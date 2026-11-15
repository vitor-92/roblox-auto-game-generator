--!strict
-- Pure helpers for Leaderboard. No Roblox APIs, so it runs under Lune.

export type Period = "day" | "week" | "all"

local Core = {}

-- UTC day number for a Unix time.
function Core.day(time: number): number
	return time // 86400
end

-- Weeks start on Monday 00:00 UTC. Day 0 (1970-01-01) was a Thursday, so
-- shifting by 3 puts every Monday at the start of a week.
function Core.week(time: number): number
	return (Core.day(time) + 3) // 7
end

-- Scope used to keep each period's board separate in the OrderedDataStore.
function Core.periodKey(period: Period, time: number): string
	if period == "day" then
		return "d" .. Core.day(time)
	elseif period == "week" then
		return "w" .. Core.week(time)
	end
	return "all"
end

-- Seconds until the current period ends, or nil for "all".
function Core.secondsLeft(period: Period, time: number): number?
	if period == "day" then
		return (Core.day(time) + 1) * 86400 - time
	elseif period == "week" then
		return ((Core.week(time) + 1) * 7 - 3) * 86400 - time
	end
	return nil
end

function Core.isBetter(value: number, current: number?, ascending: boolean): boolean
	if current == nil then
		return true
	end
	return if ascending then value < current else value > current
end

-- OrderedDataStore only holds integers.
function Core.isValidScore(value: number): boolean
	return value == value and value % 1 == 0 and math.abs(value) < 2 ^ 53
end

return Core
