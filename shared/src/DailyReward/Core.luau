--!strict
-- Pure streak rules for DailyReward. No Roblox APIs, so it runs under Lune.
-- Days are UTC day numbers (os.time() // 86400).

export type State = {
	lastDay: number?, -- day of the last claim
	streak: number, -- consecutive days claimed, including lastDay
	best: number,
	lostStreak: number?, -- streak broken on `lostOn`, restorable that day only
	lostOn: number?,
}

local Core = {}

function Core.new(): State
	return { streak = 0, best = 0 }
end

local function copy(state: State): State
	return {
		lastDay = state.lastDay,
		streak = state.streak,
		best = state.best,
		lostStreak = state.lostStreak,
		lostOn = state.lostOn,
	}
end

-- Returns whether a claim happened and the resulting state. The input is
-- never mutated.
function Core.claim(state: State, today: number): (boolean, State)
	if state.lastDay == today then
		return false, state
	end
	local result = copy(state)
	result.lostStreak = nil
	result.lostOn = nil
	if state.lastDay == today - 1 then
		result.streak = state.streak + 1
	else
		if state.lastDay ~= nil and state.streak > 1 then
			result.lostStreak = state.streak
			result.lostOn = today
		end
		result.streak = 1
	end
	result.lastDay = today
	result.best = math.max(result.best, result.streak)
	return true, result
end

function Core.canRestore(state: State, today: number): boolean
	return state.lostStreak ~= nil and state.lostOn == today
end

-- Puts back the streak lost today, counting today's claim on top of it.
function Core.restore(state: State, today: number): State
	assert(Core.canRestore(state, today), "nothing to restore today")
	local result = copy(state)
	result.streak = (state.lostStreak :: number) + 1
	result.best = math.max(result.best, result.streak)
	result.lostStreak = nil
	result.lostOn = nil
	return result
end

-- Which reward of a list of `count` applies to a streak. Past the end, either
-- start over (`loop`) or keep giving the last one.
function Core.rewardIndex(streak: number, count: number, loop: boolean?): number
	if streak <= count then
		return math.max(streak, 1)
	end
	if loop then
		return (streak - 1) % count + 1
	end
	return count
end

return Core
