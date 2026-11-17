--!strict
-- Simulates one Star Garden player playing actively from a fresh profile,
-- with the real Config, shop stock and shower rhythm. Pure: runs in Lune
-- (tests and tools/economy-sim) to check balance before players see it.
--
-- Strategy (a reasonable, not optimal, player):
--   * Every tick harvests ready plants and sells at once.
--   * Keeps every unlocked tile planted, choosing owned seeds by profit
--     per tile-hour; buys stock in that order when tiles would sit empty.
--   * Buys a garden expansion when it costs under `expandShare` of coins.
--   * Showers mutate planted tiles (fruit weight is taken as its mean, 1).

export type Result = {
	firstHarvestSeconds: number,
	rarityMinutes: { [string]: number }, -- first seed bought of each rarity
	coinsPerHour: { [number]: number }, -- income over the hour ending at minute N
	tilesAt: { [number]: number },
	expansions: number,
}

type Tile = { p: string, at: number, r: boolean?, m: { string } }

local EconomySim = {}

EconomySim.TICK = 5
EconomySim.EXPAND_SHARE = 0.5
EconomySim.CHECKPOINTS = { 30, 60, 120, 240 }

-- `modules` holds GardenRules, ShopRules, ShowerRules and the shared Rng,
-- passed in so this file stays pure.
function EconomySim.run(config: any, modules: any, minutes: number): Result
	local GardenRules, ShopRules, ShowerRules, Rng =
		modules.GardenRules, modules.ShopRules, modules.ShowerRules, modules.Rng
	local rng = Rng.new(12345)
	local coins = 0
	local seeds: { [string]: number } = table.clone(config.starterSeeds)
	local tiles: { [number]: Tile } = {}
	local tileCount = config.template.tileCount
	local shop = { window = -1, bought = {} }
	local firstHarvest: number? = nil
	local rarityMinutes: { [string]: number } = {}
	local earned: { { t: number, coins: number } } = {}
	local coinsPerHour: { [number]: number } = {}
	local tilesAt: { [number]: number } = {}
	local expansions = 0
	local origin = 0

	-- Seeds ranked by profit per tile-hour, best first.
	local ranked = {}
	for id in config.plants do
		table.insert(ranked, id)
	end
	table.sort(ranked, function(a, b)
		return GardenRules.profitPerHour(config.plants[a])
			> GardenRules.profitPerHour(config.plants[b])
	end)

	local function emptyTiles(): { number }
		local list = {}
		for index = 1, tileCount do
			if not tiles[index] then
				table.insert(list, index)
			end
		end
		return list
	end

	local wasShower = false
	local endTime = minutes * 60
	local checkpoint = 1
	local time = 0
	while time <= endTime do
		-- Harvest and sell.
		for index, tile in tiles do
			if GardenRules.isReady(config, tile, time) then
				local fruit, after = GardenRules.harvest(config, tile, time, 0.7937) -- r^3 = 0.5: mean weight
				local value = GardenRules.fruitValue(config, fruit)
				coins += value
				table.insert(earned, { t = time, coins = value })
				tiles[index] = after
				firstHarvest = firstHarvest or time
			end
		end

		-- Expand when cheap relative to savings.
		local cost = GardenRules.expansionCost(config, tileCount)
		if cost and cost <= coins * EconomySim.EXPAND_SHARE then
			coins -= cost
			tileCount += config.expansion.step
			expansions += 1
		end

		-- Buy seeds for tiles that would sit empty, best first.
		local window = ShopRules.window(time, config.shop.restockSeconds)
		local free = #emptyTiles()
		local owned = 0
		for _, count in seeds do
			owned += count
		end
		local need = free - owned
		if need > 0 then
			for _, id in ranked do
				if need <= 0 then
					break
				end
				local plant = config.plants[id]
				local left = ShopRules.remaining(config, Rng, shop, window, id)
				local quantity = math.min(left, need, math.floor(coins / plant.cost))
				if quantity > 0 then
					local ok, after, paid =
						ShopRules.buy(config, Rng, shop, coins, window, id, quantity)
					if ok then
						shop = after
						coins -= paid
						seeds[id] = (seeds[id] or 0) + quantity
						need -= quantity
						if rarityMinutes[plant.rarity] == nil then
							rarityMinutes[plant.rarity] = time / 60
						end
					end
				end
			end
		end

		-- Plant best owned seeds first.
		for _, index in emptyTiles() do
			for _, id in ranked do
				if (seeds[id] or 0) > 0 then
					seeds[id] -= 1
					tiles[index] = GardenRules.newTile(id, time)
					break
				end
			end
		end

		-- Shower impacts at the start of each shower.
		local _, _, active = ShowerRules.window(config, origin, time)
		if active and not wasShower then
			local planted = {}
			for index in tiles do
				table.insert(planted, index)
			end
			table.sort(planted)
			if #planted > 0 then
				for _ = 1, config.shower.impactsPerPlot do
					local index = rng:pick(planted)
					local tile = tiles[index]
					tile.m = GardenRules.addMutation(
						config,
						tile.m,
						GardenRules.pickMutation(config, rng)
					)
				end
			end
		end
		wasShower = active

		-- Checkpoints.
		local mark = EconomySim.CHECKPOINTS[checkpoint]
		if mark and time >= mark * 60 then
			local sum = 0
			for _, entry in earned do
				if entry.t > time - 3600 then
					sum += entry.coins
				end
			end
			coinsPerHour[mark] = sum
			tilesAt[mark] = tileCount
			checkpoint += 1
		end

		time += EconomySim.TICK
	end

	return {
		firstHarvestSeconds = firstHarvest or math.huge,
		rarityMinutes = rarityMinutes,
		coinsPerHour = coinsPerHour,
		tilesAt = tilesAt,
		expansions = expansions,
	}
end

return EconomySim
