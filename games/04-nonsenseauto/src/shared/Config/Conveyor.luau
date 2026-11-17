--!strict

return {
	SPAWN_INTERVAL = 4.5, -- seconds between spawns (events can change it)
	TRAVEL_TIME = 26, -- seconds to cross the whole belt
	MAX_ON_BELT = 8,
	-- Inside a rarity, earlier (cheaper) characters are more likely: weight = DECAY ^ position.
	IN_RARITY_DECAY = 0.8,
	-- If this many spawns pass without an Epic or better, force one.
	PITY_SPAWNS = 30,
	PITY_MIN_RARITY_ORDER = 3,
	-- Purchase price multiplier per mutation (relative to income multiplier).
	MUTATION_PRICE_FACTOR = 1,
}
