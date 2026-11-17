local Config = require("../games/slot-01/src/shared/Config")
local MeteorRules = require("../games/slot-01/src/shared/MeteorRules")

local pickaxe = Config.equipment.pickaxe
local backpack = Config.equipment.backpack

return function(test: (name: string, body: () -> ()) -> ())
	test("pickaxe looks change with level and cover every level", function()
		local looks = Config.pickaxeLooks
		assert(looks[1].level == 1, "first look must start at level 1")
		for index = 2, #looks do
			assert(looks[index].level > looks[index - 1].level, "looks must be sorted")
		end
		assert(MeteorRules.pickaxeLook(looks, 1).name == "Stone", "level 1")
		assert(MeteorRules.pickaxeLook(looks, 2).name == "Stone", "level 2")
		assert(MeteorRules.pickaxeLook(looks, 3).name == "Copper", "level 3")
		assert(MeteorRules.pickaxeLook(looks, pickaxe.maxLevel).name == "Nebula", "max level")
	end)

	test("onboarding hints walk a new player through the loop", function()
		local levels = { pickaxe = 1, backpack = 1, boots = 1, radar = 1 }
		local function stats(coins, units, broken, lv)
			return {
				coins = coins,
				backpack = { units = units, value = units * 2 },
				capacity = 10,
				levels = lv or levels,
				meteorsBroken = broken,
			}
		end
		local equipment = Config.equipment
		assert(MeteorRules.hint(stats(0, 0, 0), equipment):find("mine"), "first hint")
		assert(MeteorRules.hint(stats(0, 10, 4), equipment):find("full"), "full bag")
		assert(MeteorRules.hint(stats(0, 3, 1), equipment):find("sell"), "sell hint")
		assert(MeteorRules.hint(stats(100, 0, 5), equipment):find("Upgrades"), "upgrade hint")
		assert(MeteorRules.hint(stats(2, 0, 5), equipment) == nil, "nothing to say")
		local upgraded = table.clone(levels)
		upgraded.pickaxe = 2
		assert(MeteorRules.hint(stats(100, 0, 9, upgraded), equipment) == nil, "knows the loop")
		assert(
			MeteorRules.hint(stats(100, 10, 9, upgraded), equipment):find("full"),
			"full bag always shown"
		)
	end)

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

	test("upgrade spends coins, raises one level and refuses past max or broke", function()
		local levels = { pickaxe = 1, backpack = 1 }
		local cost = MeteorRules.upgradeCost(pickaxe, 1) :: number
		local ok, after, left = MeteorRules.upgrade(levels, cost + 5, "pickaxe", Config.equipment)
		assert(ok and after.pickaxe == 2 and left == 5, "upgrade wrong")
		assert(levels.pickaxe == 1, "input mutated")
		local poor, _, _, why = MeteorRules.upgrade(levels, cost - 1, "pickaxe", Config.equipment)
		assert(not poor and why == "Not enough coins", "allowed without coins")
		local maxed = { pickaxe = pickaxe.maxLevel }
		local capped, _, _, reason = MeteorRules.upgrade(maxed, 1e12, "pickaxe", Config.equipment)
		assert(not capped and reason == "Already at max level", "upgraded past max")
		assert(
			not MeteorRules.upgrade(levels, 1e12, "laser", Config.equipment),
			"unknown item accepted"
		)
	end)

	test("reach counts from the meteor's surface", function()
		assert(MeteorRules.inReach(15, 8, 12), "surface at 11 should be in reach")
		assert(not MeteorRules.inReach(17, 8, 12), "surface at 13 should be out of reach")
	end)

	test("meteor types follow zone and weight", function()
		local Rng = require("../shared/client/Rng")
		local rng = Rng.new(3)
		local counts = {}
		for _ = 1, 13000 do
			local id = MeteorRules.pickType(Config.meteors, 1, rng)
			assert(Config.meteors[id].zone == 1, `{id} is not a zone 1 meteor`)
			counts[id] = (counts[id] or 0) + 1
		end
		local share = counts.rock / 13000
		assert(share > 0.74 and share < 0.80, `rock share {share} far from 10/13`)
	end)

	test("spawn points stay inside the ring", function()
		local Rng = require("../shared/client/Rng")
		local rng = Rng.new(9)
		for _ = 1, 2000 do
			local x, z = MeteorRules.spawnPoint(rng, 10, 60)
			local distance = math.sqrt(x * x + z * z)
			assert(distance >= 10 - 1e-9 and distance <= 60 + 1e-9, `distance {distance}`)
		end
	end)

	test("meteor size grows with health within bounds", function()
		assert(MeteorRules.size(10) < MeteorRules.size(800), "size not growing")
		assert(MeteorRules.size(1) >= 4 and MeteorRules.size(1e9) <= 14, "size out of bounds")
	end)

	test("spawn interval shrinks with players and has a floor", function()
		local spawning = Config.spawning
		local one = MeteorRules.spawnInterval(1, spawning)
		local ten = MeteorRules.spawnInterval(10, spawning)
		assert(one == spawning.baseSeconds and ten < one, "interval not scaling")
		assert(MeteorRules.spawnInterval(100, spawning) == spawning.minSeconds, "floor ignored")
	end)
end
