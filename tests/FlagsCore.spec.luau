local Core = require("../shared/src/Flags/Core")

return function(test: (name: string, body: () -> ()) -> ())
	test("hash matches FNV-1a reference values", function()
		assert(Core.hash("") == 2166136261, "empty string hash wrong")
		assert(Core.hash("a") == 0xE40C292C, "hash of 'a' wrong")
		assert(Core.hash("foobar") == 0xBF9CF968, "hash of 'foobar' wrong")
	end)

	test("assignment is stable for the same player", function()
		local experiment = { variants = { control = 50, b = 50 } }
		for userId = 1, 50 do
			local first = Core.assign("exp", experiment, userId)
			assert(Core.assign("exp", experiment, userId) == first, "variant changed")
		end
	end)

	test("assignment follows weights within a few percent", function()
		local experiment = { variants = { control = 70, b = 30 } }
		local counts = { control = 0, b = 0 }
		for userId = 1, 20000 do
			local variant = Core.assign("split", experiment, userId)
			counts[variant] += 1
		end
		local share = counts.b / 20000
		assert(share > 0.27 and share < 0.33, `b share {share} far from 0.30`)
	end)

	test("zero weight variants are never assigned", function()
		local experiment = { variants = { control = 1, off = 0 } }
		for userId = 1, 2000 do
			assert(
				Core.assign("zero", experiment, userId) == "control",
				"zero weight variant assigned"
			)
		end
	end)

	test("winner and inactive override assignment", function()
		local decided = { variants = { control = 50, b = 50 }, winner = "b" }
		local paused = { variants = { control = 50, b = 50 }, active = false }
		for userId = 1, 200 do
			assert(Core.assign("d", decided, userId) == "b", "winner ignored")
			assert(Core.assign("p", paused, userId) == "control", "pause ignored")
		end
	end)

	test("validate rejects bad experiments", function()
		assert(not pcall(Core.validate, "x", { variants = { b = 1 } }), "missing control accepted")
		assert(
			not pcall(Core.validate, "x", { variants = { control = -1 } }),
			"negative weight accepted"
		)
		assert(
			not pcall(Core.validate, "x", { variants = { control = 1 }, winner = "z" }),
			"unknown winner accepted"
		)
	end)
end
