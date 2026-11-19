-- Run with: lune run toys/stampede-valley/run.spec
local Config = require("./src/client/Config")
local Run = require("./src/client/Run")

local function check(condition, message)
	if not condition then
		error(message, 2)
	end
end

local run = Run.new(Config)
check(run:stackValue() == 0, "empty pile is worth nothing")
run:pickUp(9)
check(run:stackValue() == 9, "9 pieces, no bonus")
run:pickUp(1)
check(run:stackValue() == 11, "10 pieces earn 10%")
run:pickUp(15)
check(run:stackValue() == 30, "25 pieces earn 20%")

local lost = run:knockTop()
check(lost == 8 and run.stack == 17, "a branch knocks 30% off the top, rounded up")

run:advance(1)
check(run:laneChanged() == 0, "a single lane change costs nothing")
run:advance(0.1)
check(
	run:laneChanged() == Config.zigzagDrop and run.stack == 15,
	"a zigzag sheds pieces from a tall pile"
)
run:advance(1)
check(run:laneChanged() == 0, "a calm lane change costs nothing")

local speedBefore = run.speed
local value = run:bank()
check(value == 17 and run.banked == 17 and run.stack == 0, "banking pays the pile with its bonus")
check(run.speed > speedBefore, "the run speeds up after a barn")

run:pickUp(5)
check(
	run:crash() == 5 and not run.alive and run.banked == 17,
	"a crash loses the pile, not the bank"
)
run:advance(1)
check(run.distance > 0 and run.time < 2.2, "a dead run does not advance")
run:reset()
check(
	run.alive and run.stack == 0 and run.banked == 17 and run.bestStack == 25,
	"reset keeps the session totals"
)

print("stampede-valley toy: run rules ok")
