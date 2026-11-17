-- Server cost per sim tick: `lune run tests/bench/step [mode]`.
local process = require("@lune/process")
local S = require("../lib/loadSim")
local mode = if process.args[1] and process.args[1] ~= "" then process.args[1] else "food-fight"
local layout = S.layoutFor(mode)
local world = S.createWorld({ seed = 7, layout = layout, mode = mode })
for i, character in { "carrot-sniper", "et-cloner", "toaster-bot", "corn-popper", "onion-ninja", "vacuum-bot" } do
	local team = if i <= 3 then "blue" else "red"
	S.spawnHero(world, character, team, layout.spawns[team][((i - 1) % 3) + 1], { bot = true, botLevel = "hard" })
end
local n, t0 = 0, os.clock()
while n < 30 * 90 and not (world.match and world.match.phase == "ended") do
	S.step(world)
	n += 1
end
print(string.format("%s: %d ticks, %.3f ms/tick (budget at 30 Hz: 33 ms)", mode, n, (os.clock() - t0) / n * 1000))
