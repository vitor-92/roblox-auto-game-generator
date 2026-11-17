local Config = require("../games/02-daily-tower/src/shared/Config")
local Rewards = require("../games/02-daily-tower/src/shared/Rewards")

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

	test("finish payouts are capped per day and reset the next day", function()
		local count = { day = 10, count = 0 }
		local paid = 0
		for _ = 1, coins.maxPaidFinishesPerDay + 5 do
			local pays
			pays, count = Rewards.finishPays(count, 10, coins)
			if pays then
				paid += 1
			end
		end
		assert(paid == coins.maxPaidFinishesPerDay, `paid {paid} finishes`)
		local pays = Rewards.finishPays(count, 11, coins)
		assert(pays, "new day should pay again")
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

	test("streakSave tells restore, bridge or nothing", function()
		assert(
			Rewards.streakSave({ streak = 1, lostStreak = 6, lostOn = 100 }, 100) == "restore",
			"restore"
		)
		assert(Rewards.streakSave({ streak = 6, lastDay = 97 }, 100) == "bridge", "bridge")
		assert(
			Rewards.streakSave({ streak = 6, lastDay = 99 }, 100) == nil,
			"alive streak needs no save"
		)
		assert(
			Rewards.streakSave({ streak = 1, lastDay = 90 }, 100) == nil,
			"one-day streak not worth saving"
		)
		assert(Rewards.streakSave({ streak = 0 }, 100) == nil, "new player")
	end)

	test("a bridged streak continues on the next finish", function()
		local StreakRules = require("../shared/src/DailyReward/Core")
		local bridged = Rewards.bridgeStreak({ streak = 6, best = 6, lastDay = 97 }, 100)
		local claimed, after = StreakRules.claim(bridged :: any, 100)
		assert(claimed and after.streak == 7, `streak {after.streak} after bridge`)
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
