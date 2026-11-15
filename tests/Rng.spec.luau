local Rng = require("../shared/client/Rng")

return function(test: (name: string, body: () -> ()) -> ())
	test("same seed gives the same sequence", function()
		local a, b = Rng.new(42), Rng.new(42)
		for _ = 1, 100 do
			assert(a:nextFloat() == b:nextFloat(), "sequences differ")
		end
	end)

	test("Park-Miller reference value", function()
		-- With seed state 1, the 10000th draw of minstd (48271) is 399268537.
		local rng = Rng.new(0) -- maps to state 1
		for _ = 1, 9999 do
			rng:nextFloat()
		end
		rng:nextFloat()
		assert(rng.state == 399268537, `state {rng.state} differs from reference`)
	end)

	test("nextInt stays in range and covers it", function()
		local rng = Rng.new(7)
		local seen = {}
		for _ = 1, 2000 do
			local value = rng:nextInt(1, 6)
			assert(value >= 1 and value <= 6 and value % 1 == 0, "out of range")
			seen[value] = true
		end
		for value = 1, 6 do
			assert(seen[value], `value {value} never drawn`)
		end
	end)

	test("weighted pick follows weights", function()
		local rng = Rng.new(99)
		local items = { { id = "a", w = 1 }, { id = "b", w = 3 } }
		local counts = { a = 0, b = 0 }
		for _ = 1, 20000 do
			local item = rng:weighted(items, function(item)
				return item.w
			end)
			counts[item.id] += 1
		end
		local share = counts.b / 20000
		assert(share > 0.72 and share < 0.78, `b share {share} far from 0.75`)
	end)

	test("fromString differs by text and is stable", function()
		assert(Rng.fromString("x"):nextFloat() == Rng.fromString("x"):nextFloat(), "unstable")
		assert(Rng.fromString("x"):nextFloat() ~= Rng.fromString("y"):nextFloat(), "texts collide")
	end)
end
