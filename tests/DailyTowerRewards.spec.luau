local Config = require("../games/slot-02/src/shared/Config")
local Rewards = require("../games/slot-02/src/shared/Rewards")

local coins = Config.coins

return function(test: (name: string, body: () -> ()) -> ())
	test("segments pay once per day", function()
		local progress = { day = 10, segment = 0 }
		local paid, next = Rewards.segment(progress, 10, 3, coins)
		assert(paid == 3 * coins.perSegment and next.segment == 3, "first climb wrong")
		local again = Rewards.segment(next, 10, 3, coins)
		assert(again == 0, "same segment paid twice")
		local lower = Rewards.segment(next, 10, 2, coins)
		assert(lower == 0, "lower segment paid after restart")
		local further = Rewards.segment(next, 10, 5, coins)
		assert(further == 2 * coins.perSegment, "only new segments should pay")
	end)

	test("a new day resets segment progress", function()
		local paid, next = Rewards.segment({ day = 10, segment = 25 }, 11, 1, coins)
		assert(
			paid == coins.perSegment and next.day == 11 and next.segment == 1,
			"new day not reset"
		)
	end)

	test("segment rewards do not mutate the input", function()
		local progress = { day = 10, segment = 1 }
		Rewards.segment(progress, 10, 4, coins)
		assert(progress.segment == 1, "input mutated")
	end)

	test("activeStreak survives until a full day is missed", function()
		assert(Rewards.activeStreak(nil, 0, 100) == 0, "no history should be 0")
		assert(Rewards.activeStreak(100, 4, 100) == 4, "finished today")
		assert(Rewards.activeStreak(99, 4, 100) == 4, "finished yesterday still alive")
		assert(Rewards.activeStreak(98, 4, 100) == 0, "missed day should show 0")
	end)

	test("finish pays more on the first finish and grows with the streak", function()
		local repeatFinish = Rewards.finish(false, 5, coins)
		assert(repeatFinish == coins.finish, "repeat finish wrong")
		local firstDay1 = Rewards.finish(true, 1, coins)
		local firstDay7 = Rewards.finish(true, 7, coins)
		local firstDay30 = Rewards.finish(true, 30, coins)
		assert(firstDay1 == coins.finish + coins.firstFinishOfDay, "day 1 bonus wrong")
		assert(firstDay7 > firstDay1, "streak bonus not growing")
		assert(firstDay30 == firstDay7, "streak bonus should cap at day 7")
	end)
end
