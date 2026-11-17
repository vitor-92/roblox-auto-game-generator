--!strict
-- Star Garden configuration shared by server and client. All balancing
-- lives here so it can be tuned (and A/B tested) without touching logic.
-- Times are in seconds; prices in coins.

return {
	gameKey = "stargarden",
	dataStore = "stargarden_v1",
	maxPlayers = 10, -- plots per server; also set Max Players in the Creator Hub

	-- Saved player profile. New fields are added to existing players on load.
	template = {
		coins = 0,
		starterGiven = false, -- starter seeds are granted once
		seeds = {}, -- [plantId] = count
		fruits = {}, -- list of { p = plantId, m = { mutationId }, w = weight }
		tiles = {}, -- ["<index>"] = { p = plantId, at = os.time planted, r = regrowing?, m = {} }
		tileCount = 12,
		shop = { window = 0, bought = {} }, -- seed purchases in the current restock
		harvested = 0,
		mutated = 0,
		materials = {}, -- [materialId] = count
		blocks = {}, -- [blockId] = count, placeable in any shape
		build = {}, -- ["x,y,z" cell] = { b = blockId, s = shape, r = 0..3 }
		onboarding = 0, -- furthest onboarding funnel step logged (see onboardingSteps)
	},

	-- Onboarding funnel, logged once per player ever, in order.
	onboardingSteps = { "joined", "planted", "harvested", "sold", "saw_shower", "mutation" },

	starterSeeds = { lunar_carrot = 3 },

	-- Garden expansion: each purchase unlocks one more row of `step` tiles,
	-- up to map.maxTiles. Cost of purchase k (1-based) = base * growth^(k-1).
	expansion = { step = 6, base = 150, growth = 2.5 },
	maxFruits = 300, -- fruit inventory cap; harvesting stops when full

	rarities = { "common", "uncommon", "rare", "epic", "legendary", "mythic" },

	-- grow: seconds from planting to the first harvest. regrow: seconds to
	-- the next harvest for plants that stay after harvesting (nil = single).
	-- price: coins for a weight-1 fruit with no mutation. stock: chance the
	-- seed appears in a restock and how many each player can buy.
	-- Profit per tile-hour rises with rarity (spec: GardenRules).
	plants = {
		lunar_carrot = {
			name = "Lunar Carrot",
			rarity = "common",
			cost = 2,
			price = 5,
			grow = 30,
			color = { 255, 150, 60 },
			stock = { chance = 1, min = 10, max = 20 },
		},
		comet_pepper = {
			name = "Comet Pepper",
			rarity = "common",
			cost = 8,
			price = 20,
			grow = 60,
			color = { 230, 60, 50 },
			stock = { chance = 0.9, min = 8, max = 15 },
		},
		moon_cotton = {
			name = "Moon Cotton",
			rarity = "uncommon",
			cost = 30,
			price = 75,
			grow = 180,
			color = { 235, 235, 255 },
			material = { id = "fiber", amount = 1 },
			stock = { chance = 0.6, min = 4, max = 8 },
		},
		glowcap = {
			name = "Glowcap",
			rarity = "uncommon",
			cost = 45,
			price = 110,
			grow = 240,
			color = { 120, 255, 160 },
			material = { id = "glow_spore", amount = 1 },
			stock = { chance = 0.5, min = 3, max = 6 },
		},
		star_berry = {
			name = "Star Berry",
			rarity = "uncommon",
			cost = 120,
			price = 40,
			grow = 300,
			regrow = 120,
			color = { 90, 120, 255 },
			stock = { chance = 0.4, min = 2, max = 4 },
		},
		frost_lily = {
			name = "Frost Lily",
			rarity = "rare",
			cost = 300,
			price = 700,
			grow = 600,
			color = { 170, 230, 255 },
			stock = { chance = 0.25, min = 1, max = 3 },
		},
		nebula_melon = {
			name = "Nebula Melon",
			rarity = "rare",
			cost = 450,
			price = 1000,
			grow = 720,
			color = { 200, 90, 255 },
			stock = { chance = 0.2, min = 1, max = 3 },
		},
		starbark_tree = {
			name = "Starbark Tree",
			rarity = "rare",
			cost = 900,
			price = 300,
			grow = 900,
			regrow = 360,
			color = { 140, 100, 70 },
			material = { id = "star_wood", amount = 2 },
			stock = { chance = 0.15, min = 1, max = 2 },
		},
		solar_sunflower = {
			name = "Solar Sunflower",
			rarity = "epic",
			cost = 3000,
			price = 6500,
			grow = 1800,
			color = { 255, 210, 40 },
			stock = { chance = 0.08, min = 1, max = 2 },
		},
		aurora_rose = {
			name = "Aurora Rose",
			rarity = "epic",
			cost = 6000,
			price = 2200,
			grow = 2700,
			regrow = 900,
			color = { 255, 90, 170 },
			stock = { chance = 0.06, min = 1, max = 1 },
		},
		void_lotus = {
			name = "Void Lotus",
			rarity = "legendary",
			cost = 25000,
			price = 60000,
			grow = 7200,
			color = { 60, 20, 110 },
			stock = { chance = 0.03, min = 1, max = 1 },
		},
		galaxy_pumpkin = {
			name = "Galaxy Pumpkin",
			rarity = "mythic",
			cost = 120000,
			price = 320000,
			grow = 28800,
			color = { 40, 60, 160 },
			stock = { chance = 0.008, min = 1, max = 1 },
		},
	},

	-- Building materials. Garden ones come with harvests (plants[id].material);
	-- meteor ones fall as fragments during showers.
	materials = {
		star_wood = { name = "Star Wood", color = { 150, 105, 70 } },
		fiber = { name = "Moon Fiber", color = { 235, 235, 255 } },
		glow_spore = { name = "Glow Spore", color = { 120, 255, 160 } },
		space_rock = { name = "Space Rock", color = { 120, 115, 125 } },
		star_iron = { name = "Star Iron", color = { 175, 180, 200 } },
		star_crystal = { name = "Star Crystal", color = { 110, 220, 255 } },
		void_shard = { name = "Void Shard", color = { 110, 40, 200 } },
	},

	-- House building. One block unit of a kind can be placed in any shape.
	-- `price`/`pack`: sold in the Build Shop for coins; kinds without a
	-- price come only from recipes. `material` is a Roblox Material name.
	blocks = {
		wood_plank = {
			name = "Wood Plank",
			color = { 170, 125, 80 },
			material = "WoodPlanks",
			price = 20,
			pack = 10,
		},
		stone_brick = {
			name = "Stone Brick",
			color = { 150, 145, 140 },
			material = "Brick",
			price = 30,
			pack = 10,
		},
		glass = {
			name = "Glass",
			color = { 200, 230, 255 },
			material = "Glass",
			transparency = 0.5,
			price = 40,
			pack = 10,
		},
		star_plank = { name = "Star Plank", color = { 120, 80, 160 }, material = "Wood" },
		moon_cloth = { name = "Moon Cloth", color = { 240, 240, 255 }, material = "Fabric" },
		rock_block = { name = "Space Rock", color = { 110, 105, 120 }, material = "Slate" },
		iron_block = { name = "Star Iron", color = { 180, 185, 205 }, material = "DiamondPlate" },
		crystal_block = {
			name = "Star Crystal",
			color = { 110, 220, 255 },
			material = "Glass",
			transparency = 0.2,
		},
		glow_block = { name = "Glow Block", color = { 120, 255, 160 }, material = "Neon" },
		void_block = { name = "Void Block", color = { 60, 20, 110 }, material = "Neon" },
	},

	-- Shapes every block kind can take. size in studs; "wedge" is a ramp.
	shapes = {
		cube = { name = "Cube", size = { 4, 4, 4 } },
		slab = { name = "Slab", size = { 4, 2, 4 } },
		plate = { name = "Plate", size = { 4, 0.5, 4 } },
		wedge = { name = "Ramp", size = { 4, 4, 4 }, wedge = true },
	},
	shapeOrder = { "cube", "slab", "plate", "wedge" },

	build = {
		cell = 4, -- studs per grid cell
		levels = 12, -- cells high (48 studs)
		maxBlocks = 400,
	},

	-- Meteor fragments: chance an impact leaves one, and which one by weight.
	fragments = {
		chance = 0.6,
		despawnSeconds = 120,
		weights = { space_rock = 60, star_iron = 25, star_crystal = 12, void_shard = 3 },
	},

	-- Meteor mutations. A plant keeps up to `maxMutations` different ones;
	-- the fruit value multiplier is their sum (at least 1).
	mutations = {
		starlit = { name = "Starlit", multiplier = 2, weight = 50, color = { 255, 255, 200 } },
		frozen = { name = "Frozen", multiplier = 3, weight = 25, color = { 150, 220, 255 } },
		molten = { name = "Molten", multiplier = 4, weight = 12, color = { 255, 110, 40 } },
		golden = { name = "Golden", multiplier = 6, weight = 8, color = { 255, 200, 50 } },
		void = { name = "Void", multiplier = 12, weight = 4, color = { 110, 40, 200 } },
		nebula = { name = "Nebula", multiplier = 30, weight = 1, color = { 255, 100, 220 } },
	},
	maxMutations = 3,

	-- Fruit weight: 0.8 + spread * r^3, so most fruits are near 0.8-1.0 and
	-- a few are giants. Mean weight is 1, so prices stay as configured.
	weight = { min = 0.8, spread = 0.8 },

	shop = {
		restockSeconds = 300,
		reach = 18, -- studs from the shop counter to buy or sell
	},

	shower = {
		firstDelay = 180, -- first shower after the server opens
		interval = 720, -- from one shower start to the next
		duration = 90,
		impactsPerPlot = 6, -- meteors per online plot per shower
		neighborChance = 0.25, -- chance each tile next to an impact mutates too
		emptyChance = 0.2, -- share of impacts that land on any tile, planted or not
	},

	-- Map: two rows of plots facing a central plaza. Plot local space: X
	-- along the row, Z away from the plaza. Garden tiles fill a grid on the
	-- left; the right side is reserved for the house (M2).
	map = {
		plotsPerRow = 5,
		plotSize = { 120, 80 },
		plotSpacing = 130,
		rowOffset = 80, -- plot center distance from the plaza center line
		plazaSize = { 640, 60 },
		garden = {
			columns = 6,
			rows = 10,
			tileSize = 5,
			tileSpacing = 6,
			originX = -51, -- local X of the first column center
			originZ = -27, -- local Z of the first row center (plaza side)
		},
		buildArea = { centerX = 24, size = 64 },
		maxTiles = 60,
		reach = 40, -- studs from a tile the owner can plant or harvest
	},
}
