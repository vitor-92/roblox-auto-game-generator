-- Port of packages/sim/bench/levels.ts
-- Checks that bot difficulty levels are ordered: level A plays level B with the
-- same characters (every team split, both sides), and we count A's win rate.
--
--   lune run tests/bench/levels [--seeds 4] [--lineups N]
--
-- Default: 4 seeds over every lineup (2 per character), like the TS bench (about 35 s).
-- `--lineups N` plays only N of the lineups, spread over the roster, for a quicker check.
local process = require("@lune/process")
local S = require("../lib/loadSim")

local function argValue(name)
	local i = table.find(process.args, name)
	return if i then tonumber(process.args[i + 1]) else nil
end

local SEEDS = argValue("--seeds") or 4
local LINEUP_LIMIT = argValue("--lineups") or 0
local foodFight = S.MODES["food-fight"]
local maxTicks = (foodFight.durationSeconds + foodFight.overtimeSeconds + 5) * S.TICK_RATE

-- Lineups: six characters in a row from the roster (starting at each one in turn), split into two
-- teams in two ways. Works for a roster of any size, and everyone plays the same number of matches.
local ids = S.CHARACTER_IDS
local lineups = {}
for start = 0, #ids - 1 do
	local six = {}
	for i = 0, 5 do
		six[i + 1] = ids[(start + i) % #ids + 1]
	end
	table.insert(lineups, { blue = { six[1], six[2], six[3] }, red = { six[4], six[5], six[6] } })
	table.insert(lineups, { blue = { six[1], six[3], six[5] }, red = { six[2], six[4], six[6] } })
end
if LINEUP_LIMIT > 0 and LINEUP_LIMIT < #lineups then
	-- Spread the subset over the roster instead of taking only the first characters.
	local subset = {}
	for k = 0, LINEUP_LIMIT - 1 do
		table.insert(subset, lineups[math.floor(k * #lineups / LINEUP_LIMIT) + 1])
	end
	lineups = subset
end

-- Win rate of `levelA` against `levelB` (draws count as half).
local function versus(levelA, levelB)
	local points = 0
	local games = 0
	for index, lineup in lineups do
		local s = index - 1 -- TS forEach index
		for seed = 1, SEEDS do
			for _, aIsBlue in { true, false } do
				local world = S.createWorld({ seed = seed * 4099 + s * 7, layout = S.HORTA_ARENA, mode = "food-fight" })
				for i, id in lineup.blue do
					S.spawnHero(world, id, "blue", S.HORTA_ARENA.spawns.blue[i], {
						bot = true,
						botLevel = if aIsBlue then levelA else levelB,
					})
				end
				for i, id in lineup.red do
					S.spawnHero(world, id, "red", S.HORTA_ARENA.spawns.red[i], {
						bot = true,
						botLevel = if aIsBlue then levelB else levelA,
					})
				end
				local t = 0
				while t < maxTicks and world.match.phase ~= "ended" do
					S.step(world)
					t += 1
				end
				local winner = world.match.winner
				local aTeam = if aIsBlue then "blue" else "red"
				points += if winner == "draw" then 0.5 elseif winner == aTeam then 1 else 0
				games += 1
			end
		end
	end
	return points / games
end

for i = 1, #S.BOT_LEVELS do
	for j = i + 1, #S.BOT_LEVELS do
		local a = S.BOT_LEVELS[j]
		local b = S.BOT_LEVELS[i]
		local started = os.clock()
		local rate = versus(a, b)
		print(
			`{a} vs {b}: {S.round(rate * 100)}% ({#lineups * SEEDS * 2} partidas)`
				.. string.format("  [%.1fs]", os.clock() - started)
		)
	end
end
