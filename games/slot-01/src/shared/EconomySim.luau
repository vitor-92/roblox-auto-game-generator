--!strict
-- Simulates one Meteor Rush player from a fresh profile to the first
-- rebirth, using the real Config and MeteorRules. Pure: runs in Lune
-- (tests and tools/economy-sim) to check balance before players see it.
--
-- Model (deliberately simple, one player alone on a server):
--   * Mines in the best unlocked zone; walks there and back at boots speed.
--   * A meteor takes travel + mining time, but never less than the spawn
--     interval (meteors cannot be mined faster than they fall).
--   * Mining runs at `efficiency` of the max swing rate.
--   * Sells when the backpack is full, then buys the cheapest affordable
--     upgrade (pickaxe, backpack, boots) until nothing is affordable.

export type Result = {
	rebirthMinutes: number,
	firstUpgradeSeconds: number,
	pickaxeMinutes: { number }, -- minutes when each pickaxe level was reached
	zoneMinutes: { number }, -- minutes when each zone unlocked
	meteors: number,
}

local EconomySim = {}

EconomySim.EFFICIENCY = 0.7
EconomySim.MAX_MINUTES = 600

local function bestZone(config: any, pickaxeLevel: number): any
	local best = config.zones[1]
	for _, zone in config.zones do
		if pickaxeLevel >= zone.minPickaxe then
			best = zone
		end
	end
	return best
end

-- Average ore and price per meteor in a zone, weighted by spawn weight.
local function zoneYield(config: any, zone: number): (number, number, number)
	local totalWeight, hp, ore, value = 0, 0, 0, 0
	for _, meteor in config.meteors do
		if meteor.zone == zone then
			totalWeight += meteor.weight
			hp += meteor.hp * meteor.weight
			ore += meteor.ore * meteor.weight
			value += meteor.ore * meteor.orePrice * meteor.weight
		end
	end
	return hp / totalWeight, ore / totalWeight, value / totalWeight
end

function EconomySim.run(config: any, MeteorRules: any): Result
	local equipment = config.equipment
	local levels = { pickaxe = 1, backpack = 1, boots = 1 }
	local coins, time, meteors = 0, 0, 0
	local bagUnits, bagValue = 0, 0
	local firstUpgrade: number? = nil
	local pickaxeMinutes = { 0 }
	local zoneMinutes = { 0 }

	local function buyUpgrades()
		while true do
			local cheapestItem, cheapestCost = nil, math.huge
			for _, item in { "pickaxe", "backpack", "boots" } do
				local cost = MeteorRules.upgradeCost(equipment[item], levels[item])
				if cost and cost < cheapestCost then
					cheapestItem, cheapestCost = item, cost
				end
			end
			if not cheapestItem or coins < cheapestCost then
				return
			end
			coins -= cheapestCost
			levels[cheapestItem] += 1
			firstUpgrade = firstUpgrade or time
			if cheapestItem == "pickaxe" then
				pickaxeMinutes[levels.pickaxe] = time / 60
				for _, zone in config.zones do
					if zone.minPickaxe == levels.pickaxe and zoneMinutes[zone.id] == nil then
						zoneMinutes[zone.id] = time / 60
					end
				end
			end
		end
	end

	while levels.pickaxe < config.rebirth.minPickaxe and time < EconomySim.MAX_MINUTES * 60 do
		local zone = bestZone(config, levels.pickaxe)
		local hp, ore, value = zoneYield(config, zone.id)
		local speed = MeteorRules.value(equipment.boots, levels.boots)
		local damage = MeteorRules.value(equipment.pickaxe, levels.pickaxe)
		local capacity = MeteorRules.value(equipment.backpack, levels.backpack)

		-- Walking between meteors inside the zone: about a third of its width.
		local hop = (zone.outer - zone.inner) / 3 / speed
		local mine = math.ceil(hp / damage) * config.mining.swingSeconds / EconomySim.EFFICIENCY
		local perMeteor = math.max(hop + mine, config.spawning.baseSeconds)

		time += perMeteor
		meteors += 1
		local taken = math.min(ore, capacity - bagUnits)
		bagUnits += taken
		bagValue += taken * value / ore

		if bagUnits >= capacity then
			-- Walk to the base and back from the middle of the zone.
			time += 2 * ((zone.inner + zone.outer) / 2) / speed
			coins += bagValue
			bagUnits, bagValue = 0, 0
			buyUpgrades()
		end
	end

	return {
		rebirthMinutes = time / 60,
		firstUpgradeSeconds = firstUpgrade or math.huge,
		pickaxeMinutes = pickaxeMinutes,
		zoneMinutes = zoneMinutes,
		meteors = meteors,
	}
end

return EconomySim
