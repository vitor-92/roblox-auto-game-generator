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

-- Buys one level of `item`. Returns ok, new levels, coins left, and an
-- error message when it fails. Inputs are not mutated.
function MeteorRules.upgrade(
	levels: { [string]: number },
	coins: number,
	item: string,
	equipment: { [string]: Equipment }
): (boolean, { [string]: number }, number, string?)
	local config = equipment[item]
	if not config then
		return false, levels, coins, "Unknown item"
	end
	local level = levels[item] or 1
	local cost = MeteorRules.upgradeCost(config, level)
	if not cost then
		return false, levels, coins, "Already at max level"
	end
	if coins < cost then
		return false, levels, coins, "Not enough coins"
	end
	local result = table.clone(levels)
	result[item] = level + 1
	return true, result, coins - cost, nil
end

-- Whether a hit from `distance` studs (character to meteor center) reaches
-- a meteor of the given size.
function MeteorRules.inReach(distance: number, meteorSize: number, reach: number): boolean
	return distance - meteorSize / 2 <= reach
end

-- Picks a meteor type for a zone by weight. `rng` is a shared Rng.
function MeteorRules.pickType(meteors: { [string]: any }, zone: number, rng: any): string
	local options = {}
	for id, meteor in meteors do
		if meteor.zone == zone then
			table.insert(options, { id = id, weight = meteor.weight })
		end
	end
	-- Sorted so the pick does not depend on table iteration order.
	table.sort(options, function(a, b)
		return a.id < b.id
	end)
	assert(#options > 0, `No meteors for zone {zone}`)
	return rng:weighted(options, function(option)
		return option.weight
	end).id
end

-- A landing point in a ring around the base: (x, z), uniform over the area.
function MeteorRules.spawnPoint(rng: any, minRadius: number, maxRadius: number): (number, number)
	local angle = rng:nextFloat() * 2 * math.pi
	-- sqrt keeps points uniform over the area instead of bunching inward.
	local radius = math.sqrt(minRadius ^ 2 + rng:nextFloat() * (maxRadius ^ 2 - minRadius ^ 2))
	return math.cos(angle) * radius, math.sin(angle) * radius
end

-- Onboarding hint for the HUD from the player's stats, or nil when the
-- player already knows the loop. Order matters: a full backpack wins.
function MeteorRules.hint(
	stats: {
		coins: number,
		backpack: Backpack,
		capacity: number,
		levels: { [string]: number },
		meteorsBroken: number,
	},
	equipment: { [string]: Equipment }
): string?
	if stats.backpack.units >= stats.capacity then
		return "Backpack full! Walk to the blue base to sell your ore."
	end
	if stats.meteorsBroken == 0 then
		return "Walk up to a fallen meteor and tap it with your pickaxe to mine."
	end
	local upgrades = 0
	for _, level in stats.levels do
		upgrades += level - 1
	end
	if upgrades > 0 then
		return nil
	end
	if stats.coins == 0 and stats.backpack.units > 0 then
		return "Keep mining, or sell your ore at the blue base for coins."
	end
	local cost = MeteorRules.upgradeCost(equipment.pickaxe, stats.levels.pickaxe or 1)
	if cost and stats.coins >= cost then
		return "Open Upgrades and buy a stronger pickaxe!"
	end
	return nil
end

-- The pickaxe look for a level: the last entry whose `level` is reached.
-- `looks` is sorted by level and starts at 1.
function MeteorRules.pickaxeLook(looks: { any }, level: number): any
	local current = looks[1]
	for _, look in looks do
		if level >= look.level then
			current = look
		end
	end
	return current
end

-- Visual size of a meteor from its health: bigger means tougher.
function MeteorRules.size(hp: number): number
	return math.clamp(3 + math.log(hp, 2), 4, 14)
end

return MeteorRules
