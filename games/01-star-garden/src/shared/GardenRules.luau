--!strict
-- Star Garden growing, harvesting, mutation and selling rules. Pure, so
-- they are tested in Lune and shared by server and client. `config` is
-- the game Config; times are os.time seconds.

export type Tile = { p: string, at: number, r: boolean?, m: { string } }
export type Fruit = { p: string, m: { string }, w: number }

local GardenRules = {}

-- Seconds this tile's current growth takes (first growth or regrowth).
function GardenRules.growSeconds(config: any, tile: Tile): number
	local plant = config.plants[tile.p]
	return if tile.r and plant.regrow then plant.regrow else plant.grow
end

function GardenRules.readyAt(config: any, tile: Tile): number
	return tile.at + GardenRules.growSeconds(config, tile)
end

-- Growth from 0 (just planted) to 1 (ready to harvest).
function GardenRules.progress(config: any, tile: Tile, now: number): number
	return math.clamp((now - tile.at) / GardenRules.growSeconds(config, tile), 0, 1)
end

function GardenRules.isReady(config: any, tile: Tile, now: number): boolean
	return now >= GardenRules.readyAt(config, tile)
end

function GardenRules.newTile(plantId: string, now: number): Tile
	return { p = plantId, at = now, m = {} }
end

-- Fruit weight from a uniform roll in [0, 1).
function GardenRules.weight(config: any, roll: number): number
	local raw = config.weight.min + config.weight.spread * roll ^ 3
	return math.floor(raw * 100 + 0.5) / 100
end

-- Harvests a ready tile. Returns the fruit and what stays in the tile:
-- a regrowing plant (mutations go with the fruit) or nil for single plants.
function GardenRules.harvest(config: any, tile: Tile, now: number, roll: number): (Fruit, Tile?)
	local plant = config.plants[tile.p]
	local fruit = { p = tile.p, m = table.clone(tile.m), w = GardenRules.weight(config, roll) }
	if plant.regrow then
		return fruit, { p = tile.p, at = now, r = true, m = {} }
	end
	return fruit, nil
end

-- Value multiplier of a set of mutations: their sum, at least 1.
function GardenRules.multiplier(config: any, mutations: { string }): number
	local total = 0
	for _, id in mutations do
		local mutation = config.mutations[id]
		if mutation then
			total += mutation.multiplier
		end
	end
	return math.max(total, 1)
end

function GardenRules.fruitValue(config: any, fruit: Fruit): number
	local plant = config.plants[fruit.p]
	if not plant then
		return 0
	end
	return math.floor(plant.price * fruit.w * GardenRules.multiplier(config, fruit.m) + 0.5)
end

function GardenRules.totalValue(config: any, fruits: { Fruit }): number
	local total = 0
	for _, fruit in fruits do
		total += GardenRules.fruitValue(config, fruit)
	end
	return total
end

-- Adds a mutation to a list. Returns the new list and whether it changed:
-- duplicates and lists already at the cap are left alone.
function GardenRules.addMutation(
	config: any,
	mutations: { string },
	id: string
): ({ string }, boolean)
	if table.find(mutations, id) or #mutations >= config.maxMutations then
		return mutations, false
	end
	local result = table.clone(mutations)
	table.insert(result, id)
	return result, true
end

-- Picks a mutation by weight. `rng` is a shared Rng.
function GardenRules.pickMutation(config: any, rng: any): string
	local options = {}
	for id, mutation in config.mutations do
		table.insert(options, { id = id, weight = mutation.weight })
	end
	-- Sorted so the pick does not depend on table iteration order.
	table.sort(options, function(a, b)
		return a.id < b.id
	end)
	return rng:weighted(options, function(option)
		return option.weight
	end).id
end

-- Picks the fragment a meteor leaves, by weight. `rng` is a shared Rng.
function GardenRules.pickFragment(config: any, rng: any): string
	local options = {}
	for id, weight in config.fragments.weights do
		table.insert(options, { id = id, weight = weight })
	end
	table.sort(options, function(a, b)
		return a.id < b.id
	end)
	return rng:weighted(options, function(option)
		return option.weight
	end).id
end

-- Coins per tile per hour of a plant at weight 1 with no mutation, used to
-- check that rarer plants are always worth more of the player's space.
function GardenRules.profitPerHour(plant: any): number
	if plant.regrow then
		return plant.price * 3600 / plant.regrow
	end
	return (plant.price - plant.cost) * 3600 / plant.grow
end

-- Coins for the next garden expansion from `tileCount` tiles, or nil when
-- the garden is already at the maximum.
function GardenRules.expansionCost(config: any, tileCount: number): number?
	if tileCount >= config.map.maxTiles then
		return nil
	end
	local start = config.template.tileCount
	local purchase = math.floor((tileCount - start) / config.expansion.step) + 1
	return math.floor(config.expansion.base * config.expansion.growth ^ (purchase - 1) + 0.5)
end

-- Tiles next to `index` (up, down, left, right) inside a grid of `columns`
-- and `count` tiles.
function GardenRules.neighbors(index: number, columns: number, count: number): { number }
	local result = {}
	local column = (index - 1) % columns
	if column > 0 then
		table.insert(result, index - 1)
	end
	if column < columns - 1 and index + 1 <= count then
		table.insert(result, index + 1)
	end
	if index - columns >= 1 then
		table.insert(result, index - columns)
	end
	if index + columns <= count then
		table.insert(result, index + columns)
	end
	return result
end

return GardenRules
