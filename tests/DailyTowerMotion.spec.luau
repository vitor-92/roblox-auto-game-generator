local Motion = require("../games/02-daily-tower/src/shared/Motion")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

return function(test: (name: string, body: () -> ()) -> ())
	test("oscillate stays in range and repeats each period", function()
		for time = 0, 20, 0.37 do
			local position = Motion.oscillate(time, 4)
			assert(position >= -1 and position <= 1, "out of range")
			assert(near(position, (Motion.oscillate(time + 4, 4))), "not periodic")
		end
	end)

	test("oscillate velocity matches the position's slope", function()
		local time, period, dt = 1.3, 3, 1e-5
		local before = Motion.oscillate(time - dt, period)
		local after = Motion.oscillate(time + dt, period)
		local _, rate = Motion.oscillate(time, period)
		assert(
			math.abs((after - before) / (2 * dt) - rate) < 1e-4,
			"velocity does not match motion"
		)
	end)

	test("spin wraps to one turn", function()
		assert(near(Motion.spin(0, 2), 0), "spin start wrong")
		assert(near(Motion.spin(1, 2), math.pi), "half period should be half a turn")
		assert(Motion.spin(123.4, 2) < 2 * math.pi, "spin not wrapped")
	end)

	test("laser is on 60 percent of the time", function()
		local on = 0
		for step = 0, 999 do
			if Motion.laser(step / 1000 * 2.5, 2.5, 0.3) then
				on += 1
			end
		end
		assert(on >= 590 and on <= 610, `on {on} of 1000 samples`)
	end)
end
