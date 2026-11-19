-- Run with: lune run toys/bait-buddy/run.spec
-- Checks the fishing rules and prints how a robot pair does per fish size,
-- which is the balance to tune before anyone plays.

local Bots = require("./src/client/Bots")
local Fishing = require("./src/client/Fishing")

local function check(condition, message)
	if not condition then
		error(message, 2)
	end
end

-- Deterministic random numbers in [0, 1).
local function lcg(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

local DT = 1 / 30
local IDLE = { moveX = 0, moveY = 0, grab = false, tickles = 0, reel = false }

-- 1. Grabbing: a lunging fish in reach is hooked; an empty grab is a miss.
do
	local sim = Fishing.new(lcg(1))
	table.clear(sim.fish)
	local fish = sim:spawnFish(true)
	fish.x, fish.y, fish.state = sim.bait.x + 2, sim.bait.y, "lunge"
	local events = sim:step(DT, { grab = true })
	check(
		events[1] and events[1].type == "grab" and sim.phase == "hooked",
		"a lunging fish in reach is hooked"
	)

	sim = Fishing.new(lcg(2))
	table.clear(sim.fish)
	events = sim:step(DT, { grab = true })
	check(
		events[1] and events[1].type == "miss" and sim.grabCooldown > 0,
		"an empty grab is a miss with a cooldown"
	)
end

-- 2. Breath runs out underwater.
do
	local sim = Fishing.new(lcg(3))
	table.clear(sim.fish)
	local saw = false
	for _ = 1, 30 * 40 do
		for _, event in sim:step(DT, { moveY = -1 }) do
			saw = saw or event.type == "breath"
		end
		if saw then
			break
		end
	end
	check(saw, "breath runs out after about 30 s underwater")
end

local function hookedSim(seed: number, sizeIndex: number)
	local sim = Fishing.new(lcg(seed))
	table.clear(sim.fish)
	local fish = sim:spawnFish(true)
	fish.size = Fishing.SIZES[sizeIndex]
	sim.bait.x, sim.bait.y = 10, -30
	fish.x, fish.y = 10, -30
	sim:hook(fish, {})
	return sim
end

-- 3. Holding the reel against a huge fish snaps the line; never reeling loses it to the deep.
do
	local sim = hookedSim(4, 4)
	local outcome
	for _ = 1, 30 * 30 do
		for _, event in sim:step(DT, { reel = true, tickles = 99 }) do
			outcome = outcome or event.reason
		end
		if outcome then
			break
		end
	end
	check(
		outcome == "snap",
		"reeling nonstop against a huge fish snaps the line, got " .. tostring(outcome)
	)

	sim = hookedSim(5, 2)
	outcome = nil
	for _ = 1, 30 * 60 do
		for _, event in sim:step(DT, IDLE) do
			outcome = outcome or event.reason
		end
		if outcome then
			break
		end
	end
	check(outcome == "deep", "never reeling lets the fish take the line, got " .. tostring(outcome))
end

-- 4. Swallowed: enough tickles make the fish spit; none loses it.
do
	local sim = hookedSim(6, 3)
	sim.swallowed, sim.swallowTimer, sim.tickles = true, 5, 0
	local events = sim:step(DT, { tickles = 14 })
	local spat = false
	for _, event in events do
		spat = spat or event.type == "spit"
	end
	check(spat and not sim.swallowed and sim.stun > 0, "14 tickles free the bait from a large fish")

	sim = hookedSim(7, 3)
	sim.swallowed, sim.swallowTimer, sim.tickles = true, 0.02, 0
	events = sim:step(DT, IDLE)
	local reason = nil
	for _, event in events do
		reason = reason or event.reason
	end
	check(reason == "swallowed", "no tickles: the fish swims off with the bait")
end

-- 5. A robot pair fishing for 30 minutes per spot: both outcomes must happen,
-- big fish must be harder, and each spot harder than the one before. Prints the
-- numbers used to tune the toy.
local landedShare = {}
for spotIndex, spot in Fishing.SPOTS do
	local rand = lcg(42)
	local sim = Fishing.new(rand, spotIndex)
	local rod = Bots.newRod(rand)
	local bait = Bots.newBait(rand)
	local hooks, landed, lost = {}, {}, {}
	local reasons = {}
	local breathOuts, misses, eaten = 0, 0, 0
	local seconds = 30 * 60
	for _ = 1, seconds * 30 do
		local input = Bots.bait(bait, sim, DT)
		input.reel = Bots.rod(rod, sim, DT)
		for _, event in sim:step(DT, input) do
			local id = event.fish and event.fish.size.id
			if event.type == "grab" then
				hooks[id] = (hooks[id] or 0) + 1
			elseif event.type == "caught" then
				landed[id] = (landed[id] or 0) + 1
			elseif event.type == "escape" then
				lost[id] = (lost[id] or 0) + 1
				reasons[event.reason] = (reasons[event.reason] or 0) + 1
			elseif event.type == "breath" then
				breathOuts += 1
			elseif event.type == "miss" then
				misses += 1
			elseif event.type == "eaten" then
				eaten += 1
			end
		end
	end
	local totalLanded, totalLost = 0, 0
	print(string.format("robot pair, 30 minutes at the %s:", spot.name))
	for _, size in Fishing.SIZES do
		local l, x = landed[size.id] or 0, lost[size.id] or 0
		totalLanded += l
		totalLost += x
		print(
			string.format(
				"  %-6s hooked %3d  landed %3d  lost %3d  (%d%% landed)",
				size.name,
				hooks[size.id] or 0,
				l,
				x,
				if l + x > 0 then math.floor(100 * l / (l + x)) else 0
			)
		)
	end
	print(
		string.format(
			"  lost by: snap %d, deep %d, swallowed %d, shark %d; out of breath %d; bait eaten %d; empty grabs %d",
			reasons.snap or 0,
			reasons.deep or 0,
			reasons.swallowed or 0,
			reasons.shark or 0,
			breathOuts,
			eaten,
			misses
		)
	)
	print(string.format("  one fish every %.0f s", seconds / math.max(1, totalLanded)))
	check(totalLanded > 20, "a robot pair lands fish regularly at the " .. spot.name)
	check(totalLost > 5, "a robot pair also loses fish")
	local function rate(id)
		local l, x = landed[id] or 0, lost[id] or 0
		return if l + x > 0 then l / (l + x) else 0
	end
	check(rate("S") > rate("XL"), "small fish are easier than huge ones")
	landedShare[spotIndex] = totalLanded / math.max(1, totalLanded + totalLost)
	if spot.sharks > 0 then
		check(eaten + (reasons.shark or 0) > 0, "sharks at the " .. spot.name .. " take something")
	end
end
check(
	landedShare[1] > landedShare[2] and landedShare[2] > landedShare[3],
	"each spot keeps fewer of its hooked fish than the one before"
)

print("bait-buddy toy: fishing rules ok")
