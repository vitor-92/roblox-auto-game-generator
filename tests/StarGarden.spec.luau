local Rng = require("../shared/client/Rng")
local Config = require("../games/01-star-garden/src/shared/Config")
local GardenRules = require("../games/01-star-garden/src/shared/GardenRules")
local Hints = require("../games/01-star-garden/src/shared/Hints")
local PlotLayout = require("../games/01-star-garden/src/shared/PlotLayout")
local ShopRules = require("../games/01-star-garden/src/shared/ShopRules")
local ShowerRules = require("../games/01-star-garden/src/shared/ShowerRules")

local function rarityIndex(rarity: string): number
	return table.find(Config.rarities, rarity) or error(`unknown rarity {rarity}`)
end

return function(test: (name: string, body: () -> ()) -> ())
	test("every plant is profitable and rarer plants earn more per tile", function()
		local list = {}
		for id, plant in Config.plants do
			assert(plant.price > 0 and plant.cost > 0 and plant.grow > 0, `{id} numbers`)
			if not plant.regrow then
				assert(plant.price > plant.cost, `{id} loses money`)
			end
			assert(plant.stock.min <= plant.stock.max, `{id} stock range`)
			table.insert(list, plant)
		end
		table.sort(list, function(a, b)
			return GardenRules.profitPerHour(a) < GardenRules.profitPerHour(b)
		end)
		for index = 2, #list do
			assert(
				rarityIndex(list[index].rarity) >= rarityIndex(list[index - 1].rarity),
				`{list[index - 1].name} out-earns rarer {list[index].name}`
			)
		end
	end)

	test("growth, readiness and regrowing harvests", function()
		local tile = GardenRules.newTile("lunar_carrot", 1000)
		assert(GardenRules.progress(Config, tile, 1000) == 0, "starts at 0")
		assert(GardenRules.progress(Config, tile, 1015) == 0.5, "half way")
		assert(not GardenRules.isReady(Config, tile, 1029), "not ready early")
		assert(GardenRules.isReady(Config, tile, 1030), "ready on time")
		tile.m = { "golden" }
		local fruit, after = GardenRules.harvest(Config, tile, 1030, 0.5)
		assert(after == nil, "single harvest clears the tile")
		assert(fruit.p == "lunar_carrot" and fruit.m[1] == "golden", "fruit keeps mutation")

		local bush = GardenRules.newTile("star_berry", 0)
		assert(GardenRules.readyAt(Config, bush) == Config.plants.star_berry.grow, "first growth")
		local _, regrown = GardenRules.harvest(Config, bush, 400, 0)
		assert(regrown and regrown.r and #regrown.m == 0, "bush regrows clean")
		assert(
			GardenRules.readyAt(Config, regrown :: any) == 400 + Config.plants.star_berry.regrow,
			"regrowth uses regrow time"
		)
	end)

	test("weights average near 1 and mutations add up", function()
		local rng = Rng.new(7)
		local total, samples = 0, 20000
		for _ = 1, samples do
			total += GardenRules.weight(Config, rng:nextFloat())
		end
		local mean = total / samples
		assert(mean > 0.97 and mean < 1.03, `mean weight {mean}`)
		assert(GardenRules.weight(Config, 0) == 0.8, "smallest")

		assert(GardenRules.multiplier(Config, {}) == 1, "no mutation")
		assert(GardenRules.multiplier(Config, { "starlit", "frozen" }) == 5, "sum")
		local fruit = { p = "comet_pepper", m = { "golden" }, w = 1 }
		assert(GardenRules.fruitValue(Config, fruit) == 120, "pepper golden value")

		local list, changed = GardenRules.addMutation(Config, {}, "void")
		assert(changed and list[1] == "void", "adds")
		local same, again = GardenRules.addMutation(Config, list, "void")
		assert(not again and #same == 1, "no duplicates")
		local full = { "starlit", "frozen", "molten" }
		local _, capped = GardenRules.addMutation(Config, full, "golden")
		assert(not capped, "cap of 3")
	end)

	test("mutation picks follow weights", function()
		local rng = Rng.new(11)
		local counts = {}
		for _ = 1, 10000 do
			local id = GardenRules.pickMutation(Config, rng)
			counts[id] = (counts[id] or 0) + 1
		end
		assert(counts.starlit > counts.golden, "common beats rare")
		assert((counts.nebula or 0) < 300, "nebula stays rare")
	end)

	test("materials are defined and fragments follow weights", function()
		for id, plant in Config.plants do
			if plant.material then
				assert(Config.materials[plant.material.id], `{id} yields unknown material`)
				assert(plant.material.amount > 0, `{id} material amount`)
			end
		end
		for id in Config.fragments.weights do
			assert(Config.materials[id], `fragment {id} is not a material`)
		end
		local rng = Rng.new(5)
		local counts = {}
		for _ = 1, 5000 do
			local id = GardenRules.pickFragment(Config, rng)
			counts[id] = (counts[id] or 0) + 1
		end
		assert(counts.space_rock > counts.star_crystal, "rock more common than crystal")
		assert((counts.void_shard or 0) < 400, "void shard stays rare")
	end)

	test("neighbors stay inside the grid", function()
		local function sorted(list)
			table.sort(list)
			return table.concat(list, ",")
		end
		assert(sorted(GardenRules.neighbors(1, 6, 12)) == "2,7", "corner")
		assert(sorted(GardenRules.neighbors(6, 6, 12)) == "5,12", "right edge")
		-- Tile 8 is in the second (last unlocked) row: no row below.
		assert(sorted(GardenRules.neighbors(8, 6, 12)) == "2,7,9", "bottom row")
		assert(sorted(GardenRules.neighbors(8, 6, 18)) == "2,7,9,14", "middle")
	end)

	test("shop stock is the same for a window and changes between windows", function()
		local a = ShopRules.stock(Config, Rng, 500)
		local b = ShopRules.stock(Config, Rng, 500)
		for id, quantity in a do
			assert(b[id] == quantity, "deterministic")
		end
		local commons, mythics, windows = 0, 0, 2000
		for window = 1, windows do
			local stock = ShopRules.stock(Config, Rng, window)
			if stock.lunar_carrot then
				commons += 1
			end
			if stock.galaxy_pumpkin then
				mythics += 1
			end
		end
		assert(commons == windows, "carrots always in stock")
		assert(mythics > 0 and mythics < windows * 0.03, `mythic appeared {mythics} times`)
		assert(ShopRules.nextRestock(301, 300) == 600, "next restock")
	end)

	test("buying respects stock, coins and the window", function()
		local window = 42
		local stock = ShopRules.stock(Config, Rng, window)
		local quantity = stock.lunar_carrot
		local shop = { window = 0, bought = {} }
		local ok, after, cost = ShopRules.buy(Config, Rng, shop, 1000, window, "lunar_carrot", 2)
		assert(ok and cost == 2 * Config.plants.lunar_carrot.cost, "buy two")
		assert(after.bought.lunar_carrot == 2 and after.window == window, "tracked")
		assert(shop.window == 0, "input not mutated")
		local tooMany =
			ShopRules.buy(Config, Rng, after, 1000, window, "lunar_carrot", quantity - 1)
		assert(not tooMany, "cannot exceed stock")
		local poor = ShopRules.buy(Config, Rng, after, 1, window, "lunar_carrot", 1)
		assert(not poor, "not enough coins")
		local nextWindow = ShopRules.remaining(Config, Rng, after, window + 1, "lunar_carrot")
		assert(nextWindow == ShopRules.stock(Config, Rng, window + 1).lunar_carrot, "resets")
	end)

	test("shower windows follow the server clock", function()
		local shower = Config.shower
		local start, finish, active = ShowerRules.window(Config, 0, 10)
		assert(start == shower.firstDelay and not active, "first shower pending")
		assert(finish == start + shower.duration, "duration")
		local _, _, during = ShowerRules.window(Config, 0, shower.firstDelay + 5)
		assert(during, "running")
		local nextStart, _, after =
			ShowerRules.window(Config, 0, shower.firstDelay + shower.duration + 1)
		assert(not after and nextStart == shower.firstDelay + shower.interval, "next one")

		local rng = Rng.new(3)
		local hits = ShowerRules.targets(Config, rng, { 4, 5 }, 12, 200)
		local onPlanted = 0
		for _, tile in hits do
			assert(tile >= 1 and tile <= 12, "inside unlocked tiles")
			if tile == 4 or tile == 5 then
				onPlanted += 1
			end
		end
		assert(onPlanted > 140, "most impacts hit plants")
	end)

	test("hints walk a new gardener through plant, harvest, sell and buy", function()
		local function stats(coins, seeds, fruits, planted, harvested)
			return {
				coins = coins,
				seeds = { lunar_carrot = seeds },
				fruits = fruits,
				maxFruits = 300,
				planted = planted,
				harvested = harvested,
			}
		end
		assert(Hints.pick(Config, stats(0, 3, 0, 0, 0)):find("plant"), "plant first")
		assert(Hints.pick(Config, stats(0, 2, 0, 1, 0)):find("growing"), "wait")
		assert(Hints.pick(Config, stats(0, 0, 3, 0, 3)):find("Market"), "sell")
		assert(Hints.pick(Config, stats(50, 0, 0, 0, 3)):find("Seed Shop"), "buy")
		assert(Hints.pick(Config, stats(50, 2, 0, 3, 9)) == nil, "knows the loop")
		assert(Hints.pick(Config, stats(50, 2, 300, 3, 9)):find("full"), "bag full")
	end)

	test("plots and tiles do not overlap and tiles fit their plot", function()
		local map = Config.map
		local half = map.plotSize[1] / 2
		for a = 1, Config.maxPlayers do
			local ax, az = PlotLayout.plot(map, a)
			assert(math.abs(az) - map.plotSize[2] / 2 >= map.plazaSize[2] / 2, "plot on plaza")
			for b = a + 1, Config.maxPlayers do
				local bx, bz = PlotLayout.plot(map, b)
				local apart = math.abs(ax - bx) >= map.plotSize[1]
					or math.abs(az - bz) >= map.plotSize[2]
				assert(apart, `plots {a} and {b} overlap`)
			end
		end
		local garden = map.garden
		assert(garden.columns * garden.rows == map.maxTiles, "grid holds every tile")
		local buildLeft = map.buildArea.centerX - map.buildArea.size / 2
		for index = 1, map.maxTiles do
			local x, z = PlotLayout.tile(map, index)
			local edge = garden.tileSize / 2
			assert(x - edge >= -half and z - edge >= -map.plotSize[2] / 2, `tile {index} outside`)
			assert(z + edge <= map.plotSize[2] / 2, `tile {index} outside back`)
			assert(x + edge < buildLeft, `tile {index} inside the build area`)
		end
		-- North plots face the plaza: their local back (+Z) is world -Z.
		local cx, cz, yaw = PlotLayout.plot(map, 1)
		local _, backZ = PlotLayout.toWorld(cx, cz, yaw, 0, 10)
		assert(backZ < cz, "north plot back points away from the plaza")
	end)
end
