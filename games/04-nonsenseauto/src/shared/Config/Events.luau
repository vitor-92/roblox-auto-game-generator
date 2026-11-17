--!strict
-- Server-wide timed events. Effects are read by the conveyor.

export type EventDef = {
	key: string,
	duration: number,
	weight: number,
	spawnIntervalMult: number?,
	mutationChanceMult: { [string]: number }?,
	rarityWeightMult: { [string]: number }?,
	color: Color3,
}

local list: { EventDef } = {
	{
		key = "GoldenRain",
		duration = 150,
		weight = 35,
		mutationChanceMult = { Gold = 5 },
		color = Color3.fromRGB(255, 200, 40),
	},
	{
		key = "ChaosHour",
		duration = 150,
		weight = 35,
		spawnIntervalMult = 0.5,
		color = Color3.fromRGB(255, 80, 80),
	},
	{
		key = "Blackout",
		duration = 120,
		weight = 22,
		rarityWeightMult = { Rare = 1.5, Epic = 1.5, Legendary = 1.5, Mythic = 1.5, Secret = 1.5 },
		color = Color3.fromRGB(120, 80, 255),
	},
	{
		key = "CosmicStorm",
		duration = 100,
		weight = 8,
		mutationChanceMult = { Rainbow = 3 },
		color = Color3.fromRGB(150, 60, 255),
	},
}

local byKey: { [string]: EventDef } = {}
for _, event in list do
	byKey[event.key] = event
end

return {
	list = list,
	byKey = byKey,
	INTERVAL = 15 * 60, -- seconds between event starts
	FIRST_DELAY = 4 * 60,
	COSMIC_CHANCE = 0.01, -- Cosmic mutation chance during the Cosmic Storm
}
