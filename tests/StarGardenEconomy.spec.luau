-- Guards Star Garden's balance targets (games/01-star-garden/PLAN.md): fast first
-- harvest, steady climb through rarities, expansion as a long-term sink.
-- If a Config change breaks these, rerun tools/economy-sim/stargarden.
local Rng = require("../shared/client/Rng")
local Config = require("../games/01-star-garden/src/shared/Config")
local EconomySim = require("../games/01-star-garden/src/shared/EconomySim")
local GardenRules = require("../games/01-star-garden/src/shared/GardenRules")
local ShopRules = require("../games/01-star-garden/src/shared/ShopRules")
local ShowerRules = require("../games/01-star-garden/src/shared/ShowerRules")

return function(test: (name: string, body: () -> ()) -> ())
	test("progression pace matches the plan", function()
		local result = EconomySim.run(Config, {
			GardenRules = GardenRules,
			ShopRules = ShopRules,
			ShowerRules = ShowerRules,
			Rng = Rng,
		}, 240)
		assert(result.firstHarvestSeconds <= 60, "first harvest within a minute")
		local minutes = result.rarityMinutes
		assert(minutes.uncommon and minutes.uncommon <= 5, `uncommon at {minutes.uncommon}`)
		assert(minutes.rare and minutes.rare >= 5 and minutes.rare <= 30, `rare at {minutes.rare}`)
		assert(
			minutes.epic and minutes.epic >= 30 and minutes.epic <= 120,
			`epic at {minutes.epic}`
		)
		assert(result.tilesAt[120] < Config.map.maxTiles, "garden not maxed in two hours")
		assert(
			result.coinsPerHour[240] > result.coinsPerHour[60],
			"income keeps growing with progress"
		)
	end)

	test("expansion costs grow and stop at the maximum", function()
		local previous = 0
		for tiles = Config.template.tileCount, Config.map.maxTiles - 1, Config.expansion.step do
			local cost = GardenRules.expansionCost(Config, tiles)
			assert(cost and cost > previous, `cost at {tiles}`)
			previous = cost
		end
		assert(GardenRules.expansionCost(Config, Config.map.maxTiles) == nil, "no cost at max")
		assert(GardenRules.expansionCost(Config, 12) == Config.expansion.base, "first costs base")
	end)
end
