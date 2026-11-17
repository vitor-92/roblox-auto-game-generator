local RaceRules = require("../games/02-daily-tower/src/shared/RaceRules")

local function fullRun(times: { number }, distance: number)
	local run = RaceRules.start(0)
	for number = 1, 4 do
		RaceRules.reachCheckpoint(run, number, times[number], distance)
	end
	RaceRules.finish(run, times[5], distance)
	return run
end

return function(test: (name: string, body: () -> ()) -> ())
	test("a clean run in order finishes with the elapsed time", function()
		local run = fullRun({ 30, 60, 95, 130, 170.25 }, 100)
		assert(run.finished, "run did not finish")
		assert(run.finishedMs == 170250, `time {run.finishedMs}`)
		assert(not run.suspicious, "clean run flagged")
	end)

	test("skip moves one checkpoint ahead and keeps the run out of the ranking", function()
		local run = RaceRules.start(0)
		assert(RaceRules.skip(run, 5) == 1, "skip did not reach checkpoint 1")
		assert(run.assisted, "skip not marked as assisted")
		for number = 2, 4 do
			RaceRules.reachCheckpoint(run, number, number * 30, 50)
		end
		assert(RaceRules.skip(run, 200) == nil, "skip allowed past the last checkpoint")
		RaceRules.finish(run, 240, 50)
		assert(run.finished and not RaceRules.isRankable(run), "assisted run ranked")
	end)

	test("runs faster than the route allows are suspicious", function()
		local minSeconds = RaceRules.minRunSeconds({ 300, 300, 300, 300, 300 })
		assert(minSeconds == 1500 / RaceRules.MAX_ROUTE_SPEED, "min time wrong")
		-- Every leg under MAX_PAD_SPEED, but the whole run is too quick.
		local run = RaceRules.start(0)
		for number = 1, 4 do
			RaceRules.reachCheckpoint(run, number, number * 8, 300)
		end
		RaceRules.finish(run, 40, 300, minSeconds)
		assert(run.finished and run.suspicious, "too-fast run not flagged")
		local honest = fullRun({ 30, 60, 95, 130, 170 }, 100)
		assert(not honest.suspicious, "honest run flagged")
	end)

	test("clean finished runs are rankable", function()
		local run = fullRun({ 30, 60, 95, 130, 170 }, 100)
		assert(RaceRules.isRankable(run), "clean run not rankable")
	end)

	test("checkpoints out of order are ignored", function()
		local run = RaceRules.start(0)
		assert(not RaceRules.reachCheckpoint(run, 2, 10, 50), "skipped checkpoint accepted")
		assert(RaceRules.reachCheckpoint(run, 1, 20, 50), "first checkpoint refused")
		assert(not RaceRules.reachCheckpoint(run, 1, 25, 50), "repeat checkpoint accepted")
		assert(run.checkpoint == 1, "checkpoint count wrong")
	end)

	test("finish requires every checkpoint", function()
		local run = RaceRules.start(0)
		RaceRules.reachCheckpoint(run, 1, 20, 50)
		assert(not RaceRules.finish(run, 40, 50), "finished without all checkpoints")
	end)

	test("teleport-speed segments mark the run suspicious but still finish", function()
		local run = fullRun({ 30, 31, 95, 130, 170 }, 100) -- 100 studs in 1 s
		assert(run.finished and run.suspicious, "teleport not flagged")
	end)

	test("speed strikes need consecutive samples over the limit", function()
		local strikes, flag = 0, false
		strikes, flag = RaceRules.speedSample(strikes, 60)
		strikes, flag = RaceRules.speedSample(strikes, 60)
		assert(strikes == 2 and not flag, "flagged too early")
		strikes, flag = RaceRules.speedSample(strikes, 20)
		assert(strikes == 0 and not flag, "legit sample did not reset")
		for _ = 1, 3 do
			strikes, flag = RaceRules.speedSample(strikes, 60)
		end
		assert(flag, "sustained speed not flagged")
	end)

	test("completedSegments lists only new segments, including skipped ones", function()
		local done = RaceRules.completedSegments(3, 6)
		assert(#done == 3 and done[1] == 4 and done[3] == 6, "skipped landings not counted")
		assert(#RaceRules.completedSegments(6, 6) == 0, "repeat landing counted")
		assert(#RaceRules.completedSegments(6, 2) == 0, "earlier landing counted")
	end)

	test("pruneDays keeps only the last days", function()
		local map = { ["90"] = 1, ["96"] = 2, ["100"] = 3, junk = 4 }
		RaceRules.pruneDays(map, 100, 7)
		assert(map["90"] == nil and map.junk == nil, "old or invalid days kept")
		assert(map["96"] == 2 and map["100"] == 3, "recent days dropped")
	end)

	test("formatTime pads minutes, seconds and milliseconds", function()
		assert(RaceRules.formatTime(170250) == "2:50.250", RaceRules.formatTime(170250))
		assert(RaceRules.formatTime(5007) == "0:05.007", RaceRules.formatTime(5007))
	end)
end
