local Core = require("../shared/src/Leaderboard/Core")

local MONDAY = 1763337600 -- 2025-11-17 00:00 UTC, a Monday

return function(test: (name: string, body: () -> ()) -> ())
	test("weeks start on Monday 00:00 UTC", function()
		assert(Core.week(MONDAY) == Core.week(MONDAY + 6 * 86400 + 86399), "Monday-Sunday split")
		assert(
			Core.week(MONDAY - 1) == Core.week(MONDAY) - 1,
			"Sunday night in same week as Monday"
		)
	end)

	test("period keys separate days and weeks", function()
		assert(
			Core.periodKey("day", MONDAY) ~= Core.periodKey("day", MONDAY + 86400),
			"days collide"
		)
		assert(
			Core.periodKey("week", MONDAY) == Core.periodKey("week", MONDAY + 3 * 86400),
			"week split"
		)
		assert(Core.periodKey("all", MONDAY) == "all", "all-time key wrong")
	end)

	test("secondsLeft reaches the period boundary", function()
		assert(Core.secondsLeft("day", MONDAY + 3600) == 86400 - 3600, "day remaining wrong")
		assert(Core.secondsLeft("week", MONDAY) == 7 * 86400, "week remaining wrong")
		assert(Core.secondsLeft("all", MONDAY) == nil, "all-time should not expire")
	end)

	test("isBetter respects ordering", function()
		assert(Core.isBetter(5, nil, true), "first score should count")
		assert(Core.isBetter(4, 5, true) and not Core.isBetter(6, 5, true), "ascending wrong")
		assert(Core.isBetter(6, 5, false) and not Core.isBetter(4, 5, false), "descending wrong")
		assert(not Core.isBetter(5, 5, true), "ties should not overwrite")
	end)

	test("scores must be finite integers", function()
		assert(Core.isValidScore(12345), "integer rejected")
		assert(not Core.isValidScore(1.5), "fraction accepted")
		assert(not Core.isValidScore(0 / 0), "NaN accepted")
		assert(not Core.isValidScore(math.huge), "infinity accepted")
	end)
end
