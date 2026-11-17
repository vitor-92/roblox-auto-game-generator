--!strict

export type Rarity = {
	key: string,
	order: number,
	color: Color3,
	-- Relative chance to appear on the conveyor.
	weight: number,
	-- Model scale multiplier, so rarer characters look bigger.
	scale: number,
	-- Announce to the whole server when it spawns on the conveyor.
	announce: boolean,
}

local list: { Rarity } = {
	{
		key = "Common",
		order = 1,
		color = Color3.fromRGB(190, 190, 190),
		weight = 60,
		scale = 1,
		announce = false,
	},
	{
		key = "Rare",
		order = 2,
		color = Color3.fromRGB(60, 150, 255),
		weight = 26,
		scale = 1.15,
		announce = false,
	},
	{
		key = "Epic",
		order = 3,
		color = Color3.fromRGB(180, 80, 255),
		weight = 10,
		scale = 1.3,
		announce = false,
	},
	{
		key = "Legendary",
		order = 4,
		color = Color3.fromRGB(255, 190, 30),
		weight = 3.4,
		scale = 1.5,
		announce = true,
	},
	{
		key = "Mythic",
		order = 5,
		color = Color3.fromRGB(255, 60, 90),
		weight = 0.5,
		scale = 1.8,
		announce = true,
	},
	{
		key = "Secret",
		order = 6,
		color = Color3.fromRGB(20, 255, 200),
		weight = 0.1,
		scale = 2.2,
		announce = true,
	},
}

local byKey: { [string]: Rarity } = {}
for _, rarity in list do
	byKey[rarity.key] = rarity
end

return {
	list = list,
	byKey = byKey,
}
