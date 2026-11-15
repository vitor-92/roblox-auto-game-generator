--!strict
-- Meteor Rush economy and mining rules, pure so they are tested in Lune
-- and shared by server and client. Numbers come from Config.

export type Equipment = {
	maxLevel: number,
	base: number,
	growth: number,
	costBase: number,
	costGrowth: number,
}
export type Backpack = { units: number, value: number }

local MeteorRules = {}

-- Value of a piece of equipment at a level (damage, capacity, speed...).
function MeteorRules.value(equipment: Equipment, level: number): number
	local clamped = math.clamp(level, 1, equipment.maxLevel)
	return math.floor(equipment.base * equipment.growth ^ (clamped - 1) + 0.5)
end

-- Coins to upgrade from `level` to `level + 1`, or nil at the max level.
function MeteorRules.upgradeCost(equipment: Equipment, level: number): number?
	if level >= equipment.maxLevel then
		return nil
	end
	return math.floor(equipment.costBase * equipment.costGrowth ^ (level - 1) + 0.5)
end

-- Seconds between meteor spawns for a player count.
function MeteorRules.spawnInterval(players: number, spawning: { [string]: number }): number
	local interval = spawning.baseSeconds * spawning.perPlayerFactor ^ math.max(players - 1, 0)
	return math.max(interval, spawning.minSeconds)
end

-- Who gets the reward when a meteor breaks: everyone who dealt at least
-- `minShare` of its health, plus the top contributor always.
function MeteorRules.eligible(damageBy: { [any]: number }, hp: number, minShare: number): { any }
	local winners = {}
	local top, topDamage = nil, -1
	for who, damage in damageBy do
		if damage >= hp * minShare then
			table.insert(winners, who)
		end
		if damage > topDamage then
			top, topDamage = who, damage
		end
	end
	if top ~= nil and not table.find(winners, top) then
		table.insert(winners, top)
	end
	return winners
end

-- Adds ore to a backpack up to its capacity. Returns the new backpack and
-- how many units did not fit. Inputs are not mutated.
function MeteorRules.addOre(
	backpack: Backpack,
	capacity: number,
	units: number,
	price: number
): (Backpack, number)
	local room = math.max(capacity - backpack.units, 0)
	local taken = math.min(room, units)
	return { units = backpack.units + taken, value = backpack.value + taken * price }, units - taken
end

-- Selling empties the backpack for its value.
function MeteorRules.sell(backpack: Backpack): (number, Backpack)
	return backpack.value, { units = 0, value = 0 }
end

return MeteorRules
