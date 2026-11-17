-- Port of packages/sim/bench/modes.ts
-- Plays bot matches in every mode and prints how they end: score, duration, winner.
-- Usage (from the repo root): lune run tests/bench/modes [matches per mode] [mode filter]
-- Default: 40 matches per mode, like the TS bench (about 1.5 min; Colheita takes most of it).
local process = require("@lune/process")
local S = require("../lib/loadSim")

local perMode = tonumber(process.args[1]) or 40
local onlyMode = process.args[2]

local function play(mode, seed)
	local layout = S.layoutFor(mode)
	local world = S.createWorld({ seed = seed, layout = layout, mode = mode })
	local function pick(i)
		-- TS index (0-based) + 1 for the Luau array.
		return S.CHARACTER_IDS[(seed * 7 + i * 5) % #S.CHARACTER_IDS + 1]
	end
	for i = 0, 2 do
		S.spawnHero(world, pick(i), "blue", layout.spawns.blue[i + 1], { bot = true })
		S.spawnHero(world, pick(i + 3), "red", layout.spawns.red[i + 1], { bot = true })
	end
	local kos, goals, delivered = 0, 0, 0
	while world.match.phase ~= "ended" do
		S.step(world)
		for _, e in world.events do
			if e.type == "death" then
				kos += 1
			end
			if e.type == "goal" then
				goals += 1
			end
			if e.type == "deliver" then
				delivered += e.count
			end
		end
	end
	return {
		ticks = world.tick,
		score = world.match.score,
		winner = world.match.winner,
		kos = kos,
		goals = goals,
		delivered = delivered,
	}
end

for _, mode in S.MODE_IDS do
	if onlyMode and mode ~= onlyMode then
		continue
	end
	local started = os.clock()
	local results = {}
	for i = 0, perMode - 1 do
		table.insert(results, play(mode, 100 + i))
	end
	local function avg(f)
		local total = 0
		for _, r in results do
			total += f(r)
		end
		return string.format("%.1f", total / #results)
	end
	local function count(w)
		local n = 0
		for _, r in results do
			if r.winner == w then
				n += 1
			end
		end
		return n
	end
	local duration = avg(function(r)
		return r.ticks / S.TICK_RATE
	end)
	local high = avg(function(r)
		return math.max(r.score.blue, r.score.red)
	end)
	local low = avg(function(r)
		return math.min(r.score.blue, r.score.red)
	end)
	local kos = avg(function(r)
		return r.kos
	end)
	local goals = avg(function(r)
		return r.goals
	end)
	local bags = avg(function(r)
		return r.delivered
	end)
	print(
		string.format("%-10s", mode)
			.. ` duração {duration} s · placar {high} x {low}`
			.. ` · azul {count("blue")} vermelho {count("red")} empate {count("draw")} · KOs {kos} gols {goals} sacos {bags}`
			.. string.format("  [%d partidas, %.1fs]", #results, os.clock() - started)
	)
end
