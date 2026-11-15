local Core = require("../shared/src/DailyReward/Core")

return function(test: (name: string, body: () -> ()) -> ())
	test("first claim starts a streak of one", function()
		local claimed, state = Core.claim(Core.new(), 100)
		assert(claimed and state.streak == 1 and state.best == 1, "first claim wrong")
		assert(state.lostStreak == nil, "nothing should be lost on first claim")
	end)

	test("claiming twice on the same day does nothing", function()
		local _, state = Core.claim(Core.new(), 100)
		local claimed, again = Core.claim(state, 100)
		assert(not claimed and again.streak == 1, "second claim same day counted")
	end)

	test("consecutive days grow the streak and best", function()
		local state = Core.new()
		for day = 100, 104 do
			_, state = Core.claim(state, day)
		end
		assert(state.streak == 5 and state.best == 5, "streak not growing")
	end)

	test("a gap resets the streak and keeps it restorable that day only", function()
		local state = Core.new()
		for day = 100, 103 do
			_, state = Core.claim(state, day)
		end
		local _, broken = Core.claim(state, 106)
		assert(broken.streak == 1 and broken.best == 4, "gap did not reset")
		assert(broken.lostStreak == 4, "lost streak not recorded")
		assert(Core.canRestore(broken, 106), "should be restorable on return day")
		assert(not Core.canRestore(broken, 107), "should not be restorable next day")

		local restored = Core.restore(broken, 106)
		assert(restored.streak == 5 and restored.best == 5, "restore wrong")
		assert(not Core.canRestore(restored, 106), "restore usable twice")
		assert(broken.streak == 1, "restore mutated input")
	end)

	test("losing a one-day streak is not offered for restore", function()
		local _, state = Core.claim(Core.new(), 100)
		local _, after = Core.claim(state, 105)
		assert(after.lostStreak == nil, "one-day streak offered for restore")
	end)

	test("rewardIndex holds or loops past the end", function()
		assert(Core.rewardIndex(3, 7) == 3, "within range wrong")
		assert(Core.rewardIndex(10, 7) == 7, "hold wrong")
		assert(Core.rewardIndex(8, 7, true) == 1, "loop wrong")
		assert(Core.rewardIndex(14, 7, true) == 7, "loop end wrong")
	end)
end
