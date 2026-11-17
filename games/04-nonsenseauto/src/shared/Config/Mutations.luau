--!strict
-- Mutations multiply income. Chances are per conveyor spawn (events can boost them).

export type Mutation = {
	key: string,
	order: number,
	incomeMult: number,
	chance: number, -- base chance per conveyor spawn (0..1)
	color: Color3?,
	material: Enum.Material?,
}

local list: { Mutation } = {
	{ key = "None", order = 0, incomeMult = 1, chance = 0 },
	{
		key = "Gold",
		order = 1,
		incomeMult = 2,
		chance = 0.05,
		color = Color3.fromRGB(255, 200, 40),
		material = Enum.Material.Foil,
	},
	{
		key = "Diamond",
		order = 2,
		incomeMult = 3,
		chance = 0.015,
		color = Color3.fromRGB(120, 230, 255),
		material = Enum.Material.Glass,
	},
	{
		key = "Rainbow",
		order = 3,
		incomeMult = 5,
		chance = 0.004,
		color = Color3.fromRGB(255, 100, 200),
		material = Enum.Material.SmoothPlastic,
	},
	{
		key = "Cosmic",
		order = 4,
		incomeMult = 10,
		chance = 0, -- only during the Cosmic Storm event
		color = Color3.fromRGB(110, 40, 200),
		material = Enum.Material.Neon,
	},
}

local byKey: { [string]: Mutation } = {}
for _, mutation in list do
	byKey[mutation.key] = mutation
end

-- Fusion sizes: 2 equal characters fuse into the next size (+50% income, frees a pedestal).
export type Size = { key: string, order: number, incomeMult: number, scale: number }
local sizes: { Size } = {
	{ key = "Normal", order = 1, incomeMult = 1, scale = 1 },
	{ key = "Giant", order = 2, incomeMult = 3, scale = 1.7 },
	{ key = "Colossal", order = 3, incomeMult = 9, scale = 2.5 },
}
local sizeByKey: { [string]: Size } = {}
for _, size in sizes do
	sizeByKey[size.key] = size
end

return {
	list = list,
	byKey = byKey,
	sizes = sizes,
	sizeByKey = sizeByKey,
	FUSE_COUNT = 2,
}
