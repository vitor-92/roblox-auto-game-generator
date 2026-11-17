--!strict
-- The onboarding line under the HUD, from the player's stats. Pure.
-- Returns nil once the player knows the loop.

export type Stats = {
	coins: number,
	seeds: { [string]: number },
	fruits: number,
	maxFruits: number,
	planted: number,
	harvested: number,
}

local Hints = {}

function Hints.pick(config: any, stats: Stats): string?
	local seeds = 0
	for _, count in stats.seeds do
		seeds += count
	end
	local cheapest = math.huge
	for _, plant in config.plants do
		cheapest = math.min(cheapest, plant.cost)
	end

	if stats.fruits >= stats.maxFruits then
		return "Fruit bag full! Sell it at the Market in the plaza."
	end
	if stats.harvested == 0 then
		if stats.planted == 0 and seeds > 0 then
			return "Pick a seed below, then tap a soil tile to plant it."
		end
		if stats.planted > 0 then
			return "Your plant is growing. Tap it when it says Ready!"
		end
	end
	if stats.fruits > 0 and stats.coins < cheapest then
		return "Sell your harvest at the Market in the plaza."
	end
	if seeds == 0 and stats.planted == 0 then
		return "Buy seeds at the Seed Shop in the plaza."
	end
	return nil
end

return Hints
