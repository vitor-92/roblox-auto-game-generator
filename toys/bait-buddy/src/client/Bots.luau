-- The partner the player does not have yet: a robot rod or a robot bait.
-- Pure, like Fishing, so the pair can be simulated under lune.

local Bots = {}

-- Robot on the rod: checks the tension every ~0.2 s and reels while it is
-- below a jittered limit. Good with small fish, shaky with huge ones.
function Bots.newRod(rand: () -> number)
	return { rand = rand, reel = false, wait = 0 }
end

function Bots.rod(bot, sim, dt: number): boolean
	if sim.phase ~= "hooked" then
		bot.reel = false
		bot.wait = 0
		return false
	end
	bot.wait -= dt
	if bot.wait <= 0 then
		bot.wait = 0.25 + bot.rand() * 0.2
		local limit = 0.72 + (bot.rand() - 0.5) * 0.3
		bot.reel = sim.tension < limit
	end
	return bot.reel
end

-- Robot bait: swims in front of the nearest calm fish, grabs after a human-ish
-- delay, pulls against the fish when hooked and tickles when swallowed.
function Bots.newBait(rand: () -> number)
	return { rand = rand, grabDelay = -1, tickleAcc = 0 }
end

function Bots.bait(bot, sim, dt: number)
	local input = { moveX = 0, moveY = 0, grab = false, tickles = 0, reel = false }
	if sim.phase == "hooked" then
		if sim.swallowed then
			bot.tickleAcc += dt * 4.3 * (0.8 + 0.4 * bot.rand())
			local taps = math.floor(bot.tickleAcc)
			bot.tickleAcc -= taps
			input.tickles = taps
		else
			local fx, fy = sim:fishDirection()
			input.moveX, input.moveY = -fx * 0.7, -fy * 0.7
		end
		return input
	end
	if sim.phase ~= "free" then
		return input
	end

	if sim.breath < 0.3 then
		input.moveY = 1
		return input
	end

	-- A shark coming close: get out of its depth.
	for _, shark in sim.sharks or {} do
		local dx, dy = sim.bait.x - shark.x, sim.bait.y - shark.y
		local coming = dx * shark.vx > 0
		if
			shark.wait <= 0
			and math.abs(dx) < 16
			and math.abs(dy) < 7
			and (coming or math.abs(dx) < 7)
		then
			input.moveY = if dy >= 0 then 1 else -1
			bot.grabDelay = -1
			return input
		end
	end

	if sim:grabbable() then
		if bot.grabDelay < 0 then
			-- Quicker on spots where mouths stay open for less time.
			local quick = if sim.spot then sim.spot.lunge / 0.55 else 1
			bot.grabDelay = (0.2 + bot.rand() * 0.4) * quick
		end
		bot.grabDelay -= dt
		if bot.grabDelay <= 0 then
			input.grab = true
			bot.grabDelay = -1
		end
		return input
	end
	bot.grabDelay = -1

	local best, bestDistance = nil, math.huge
	for _, fish in sim.fish do
		if fish.state == "swim" or fish.state == "curious" then
			local distance = math.abs(fish.x - sim.bait.x) + math.abs(fish.y - sim.bait.y)
			if distance < bestDistance then
				best, bestDistance = fish, distance
			end
		end
	end
	if best then
		local ahead = if best.vx >= 0 then 1 else -1
		local tx = best.x + ahead * (best.size.radius + 5)
		local dx, dy = tx - sim.bait.x, best.y - sim.bait.y
		local distance = math.sqrt(dx * dx + dy * dy)
		if distance > 1.5 then
			input.moveX, input.moveY = dx / distance, dy / distance
		end
	end
	return input
end

return Bots
