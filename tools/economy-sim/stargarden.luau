-- Prints Star Garden's simulated progression with the current Config.
-- Usage: lune run tools/economy-sim/stargarden [minutes]

local process = require("@lune/process")

local Rng = require("../../shared/client/Rng")
local Config = require("../../games/01-star-garden/src/shared/Config")
local EconomySim = require("../../games/01-star-garden/src/shared/EconomySim")
local GardenRules = require("../../games/01-star-garden/src/shared/GardenRules")
local ShopRules = require("../../games/01-star-garden/src/shared/ShopRules")
local ShowerRules = require("../../games/01-star-garden/src/shared/ShowerRules")

local minutes = tonumber(process.args[1]) or 240
local result = EconomySim.run(Config, {
	GardenRules = GardenRules,
	ShopRules = ShopRules,
	ShowerRules = ShowerRules,
	Rng = Rng,
}, minutes)

print(string.format("First harvest:        %.0f s", result.firstHarvestSeconds))
for _, rarity in Config.rarities do
	local at = result.rarityMinutes[rarity]
	print(
		if at
			then string.format("First %-10s seed: %.1f min", rarity, at)
			else `First {rarity} seed: not reached`
	)
end
for _, mark in EconomySim.CHECKPOINTS do
	if result.coinsPerHour[mark] then
		print(
			string.format(
				"At %3d min: %8d coins/hour, %d tiles",
				mark,
				result.coinsPerHour[mark],
				result.tilesAt[mark]
			)
		)
	end
end
print(`Expansions bought:    {result.expansions}`)
