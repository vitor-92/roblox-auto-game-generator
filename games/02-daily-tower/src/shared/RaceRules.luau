--!strict
-- Rules of a Daily Tower run, kept pure so they are tested in Lune.
-- Times are seconds from Workspace:GetServerTimeNow().
--
-- A run starts on the start pad, must touch checkpoints 1-4 in order and
-- ends on the finish. Runs that look impossible (moving faster than any
-- legit route allows, or the server's speed checks firing) still finish
-- and pay out, but are marked suspicious and kept off the leaderboard.

export type Run = {
	startedAt: number,
	checkpoint: number, -- last checkpoint reached, 0 = none
	checkpointAt: number, -- time the last checkpoint (or start) was reached
	suspicious: boolean,
	assisted: boolean, -- used a paid skip or extra checkpoints
	finished: boolean,
	finishedMs: number?,
}

local RaceRules = {}

RaceRules.CHECKPOINTS = 4
-- Straight-line studs per second between consecutive pads. Real routes are
-- longer than the straight line, so honest runs stay far below this; it
-- only catches teleports.
RaceRules.MAX_PAD_SPEED = 40
-- Horizontal speed a character can legitimately reach: walking (16) plus
-- the fastest conveyor or moving platform, with margin.
RaceRules.SPEED_LIMIT = 45
RaceRules.SPEED_STRIKES = 3
-- Fastest believable average speed along the straight lines between pads.
-- A run quicker than that (e.g. teleporting pad to pad at a speed that
-- stays under MAX_PAD_SPEED) is suspicious. Clients control their own
-- character's physics, so the server cannot trust velocity alone.
RaceRules.MAX_ROUTE_SPEED = 30

-- Shortest believable run, in seconds, for a route whose consecutive pad
-- distances (start, checkpoints, finish) are given.
function RaceRules.minRunSeconds(distances: { number }): number
	local total = 0
	for _, distance in distances do
		total += distance
	end
	return total / RaceRules.MAX_ROUTE_SPEED
end

function RaceRules.start(now: number): Run
	return {
		startedAt = now,
		checkpoint = 0,
		checkpointAt = now,
		suspicious = false,
		assisted = false,
		finished = false,
	}
end

local function tooFast(run: Run, now: number, distance: number): boolean
	local elapsed = math.max(now - run.checkpointAt, 1e-3)
	return distance / elapsed > RaceRules.MAX_PAD_SPEED
end

-- Records checkpoint `number` if it is the next one. Returns whether it was
-- accepted. Touching an earlier checkpoint again is simply ignored.
function RaceRules.reachCheckpoint(run: Run, number: number, now: number, distance: number): boolean
	if run.finished or number ~= run.checkpoint + 1 then
		return false
	end
	if tooFast(run, now, distance) then
		run.suspicious = true
	end
	run.checkpoint = number
	run.checkpointAt = now
	return true
end

-- Ends the run if every checkpoint was reached. Returns whether it finished.
function RaceRules.finish(run: Run, now: number, distance: number, minSeconds: number?): boolean
	if run.finished or run.checkpoint ~= RaceRules.CHECKPOINTS then
		return false
	end
	if tooFast(run, now, distance) then
		run.suspicious = true
	end
	if minSeconds and now - run.startedAt < minSeconds then
		run.suspicious = true
	end
	run.finished = true
	run.finishedMs = math.floor((now - run.startedAt) * 1000 + 0.5)
	return true
end

-- Whether a finished run may enter the ranking and set a record: paid help
-- and impossible movement both keep it out.
function RaceRules.isRankable(run: Run): boolean
	return run.finished and not run.suspicious and not run.assisted
end

-- Skips to the next checkpoint (paid). Returns the checkpoint reached, or
-- nil when there is nothing to skip (no run, finished, or past the last
-- checkpoint, where only the final climb is left).
function RaceRules.skip(run: Run, now: number): number?
	if run.finished or run.checkpoint >= RaceRules.CHECKPOINTS then
		return nil
	end
	run.assisted = true
	run.checkpoint += 1
	run.checkpointAt = now
	return run.checkpoint
end

-- Tracks consecutive speed samples over the limit. Returns the new strike
-- count and whether the run should be marked suspicious.
function RaceRules.speedSample(strikes: number, horizontalSpeed: number): (number, boolean)
	if horizontalSpeed <= RaceRules.SPEED_LIMIT then
		return 0, false
	end
	local next = strikes + 1
	return next, next >= RaceRules.SPEED_STRIKES
end

-- Segment indexes newly completed when the player reaches the landing of
-- segment `reached`, given the furthest one completed so far this run.
-- Landings can be skipped (e.g. jumping past one), so every segment in
-- between counts as completed.
function RaceRules.completedSegments(furthest: number, reached: number): { number }
	local completed = {}
	for index = furthest + 1, reached do
		table.insert(completed, index)
	end
	return completed
end

-- Drops per-day entries older than `keep` days (keys are day numbers as
-- strings), so profiles do not grow forever. Mutates and returns `map`.
function RaceRules.pruneDays(map: { [string]: any }, today: number, keep: number): { [string]: any }
	for key in map do
		local day = tonumber(key)
		if day == nil or day <= today - keep then
			map[key] = nil
		end
	end
	return map
end

-- Formats milliseconds as m:ss.mmm for the HUD and messages.
function RaceRules.formatTime(ms: number): string
	local minutes = ms // 60000
	local seconds = (ms % 60000) // 1000
	local millis = ms % 1000
	return string.format("%d:%02d.%03d", minutes, seconds, millis)
end

return RaceRules
