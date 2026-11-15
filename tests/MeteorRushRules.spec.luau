local Config = require("../games/slot-01/src/shared/Config")
local MeteorRules = require("../games/slot-01/src/shared/MeteorRules")

local pickaxe = Config.equipment.pickaxe
local backpack = Config.equipment.backpack

return function(test: (name: string, body: () -> ()) -> ())
	test("equipment values and costs grow every level", function()
		for name, equipment in Config.equipment do
			local previousValue, previousCost = -1, -1
			for level = 1, equipment.maxLevel do
				local value = MeteorRules.value(equipment, level)
				assert(value >= previousValue, `{name} value drops at {level}`)
				previousValue = value
				local cost = MeteorRules.upgradeCost(equipment, level)
				if level < equipment.maxLevel then
					assert(cost and cost > previousCost, `{name} cost not growing at {level}`)
					previousCost = cost
				else
					assert(cost == nil, `{name} upgradable past max`)
				end
			end
		end
		assert(MeteorRules.value(pickaxe, 1) == 1, "starting damage")
		assert(
			MeteorRules.value(pickaxe, 3) > MeteorRules.value(pickaxe, 1),
			"level 3 pickaxe not stronger"
		)
	end)

	test("the first upgrade comes within a few meteors", function()
		local rock = Config.meteors.rock
		local cost = MeteorRules.upgradeCost(pickaxe, 1) :: number
		local perMeteor = rock.ore * rock.orePrice
		local meteors = math.ceil(cost / perMeteor)
		assert(meteors <= 4, `first upgrade needs {meteors} rock meteors`)
		-- And the starting backpack holds that many without selling.
		assert(
			MeteorRules.value(backpack, 1) >= rock.ore * meteors,
			"backpack too small for the first upgrade"
		)
	end)

	test("cooperative rewards: everyone over the share wins, top always wins", function()
		local winners = MeteorRules.eligible({ a = 6, b = 3, c = 0.5 }, 10, 0.1)
		table.sort(winners)
		assert(#winners == 2 and winners[1] == "a" and winners[2] == "b", "share rule wrong")
		local solo = MeteorRules.eligible({ a = 0.2 }, 10, 0.1)
		assert(#solo == 1 and solo[1] == "a", "top contributor must always win")
		assert(#MeteorRules.eligible({}, 10, 0.1) == 0, "nobody should win an untouched meteor")
	end)

	test("backpack fills to capacity and reports overflow", function()
		local bag, overflow = MeteorRules.addOre({ units = 8, value = 16 }, 10, 3, 2)
		assert(bag.units == 10 and bag.value == 20 and overflow == 1, "overflow wrong")
		local coins, empty = MeteorRules.sell(bag)
		assert(coins == 20 and empty.units == 0 and empty.value == 0, "sell wrong")
	end)

	test("spawn interval shrinks with players and has a floor", function()
		local spawning = Config.spawning
		local one = MeteorRules.spawnInterval(1, spawning)
		local ten = MeteorRules.spawnInterval(10, spawning)
		assert(one == spawning.baseSeconds and ten < one, "interval not scaling")
		assert(MeteorRules.spawnInterval(100, spawning) == spawning.minSeconds, "floor ignored")
	end)
end
