--!strict
-- Meteor Rush configuration shared by server and client. All balancing
-- lives here so it can be tuned (and A/B tested) without touching logic.

return {
	gameKey = "meteorrush",
	dataStore = "meteorrush_v1",

	-- Saved player profile. New fields are added to existing players on load.
	template = {
		coins = 0,
		backpack = { units = 0, value = 0 }, -- ore carried, and what it sells for
		levels = { pickaxe = 1, backpack = 1, boots = 1, radar = 1 },
		meteorsBroken = 0,
	},

	-- Tuned with tools/economy-sim (2026-11-16): first upgrade ~30 s, zones
	-- open around 3/15/39 min, first rebirth ~55 min. A Lune spec keeps the
	-- plan's 45-60 min target; rerun the sim after any change here.
	-- Equipment: value at level L = round(base * growth^(L-1));
	-- cost to go from L to L+1 = round(costBase * costGrowth^(L-1)).
	equipment = {
		pickaxe = { maxLevel = 15, base = 1, growth = 1.45, costBase = 15, costGrowth = 1.8 },
		backpack = { maxLevel = 12, base = 10, growth = 1.5, costBase = 20, costGrowth = 1.7 },
		boots = { maxLevel = 8, base = 16, growth = 1.06, costBase = 40, costGrowth = 1.8 },
		radar = { maxLevel = 5, base = 1, growth = 1.5, costBase = 100, costGrowth = 1.6 },
	},

	-- How the pickaxe looks from each level up: head color, material and a
	-- sparkle on the last tier. The head also grows a little every level.
	pickaxeLooks = {
		{ level = 1, name = "Stone", color = { 130, 125, 120 }, material = "Slate" },
		{ level = 3, name = "Copper", color = { 205, 120, 70 }, material = "Metal" },
		{ level = 5, name = "Iron", color = { 180, 185, 200 }, material = "Metal" },
		{ level = 7, name = "Gold", color = { 255, 200, 60 }, material = "Metal" },
		{ level = 9, name = "Crystal", color = { 110, 220, 255 }, material = "Glass" },
		{ level = 11, name = "Void", color = { 140, 60, 220 }, material = "Neon" },
		{
			level = 13,
			name = "Nebula",
			color = { 255, 110, 200 },
			material = "Neon",
			sparkles = true,
		},
	},

	-- Meteors by zone. hp in pickaxe-damage units; each break gives `ore`
	-- units worth `orePrice` coins each to every eligible contributor.
	meteors = {
		rock = { zone = 1, hp = 10, ore = 3, orePrice = 2, weight = 10 },
		iron = { zone = 1, hp = 25, ore = 4, orePrice = 4, weight = 3 },
		crystal = { zone = 2, hp = 80, ore = 5, orePrice = 4, weight = 8 },
		gold = { zone = 3, hp = 250, ore = 6, orePrice = 12, weight = 8 },
		void = { zone = 4, hp = 800, ore = 8, orePrice = 35, weight = 8 },
		nebula = { zone = 5, hp = 2500, ore = 10, orePrice = 105, weight = 8 },
	},

	-- Zones are rings around the base; each needs a minimum pickaxe level.
	zones = {
		{ id = 1, minPickaxe = 1, inner = 16, outer = 60 },
		{ id = 2, minPickaxe = 4, inner = 60, outer = 110 },
		{ id = 3, minPickaxe = 7, inner = 110, outer = 160 },
		{ id = 4, minPickaxe = 10, inner = 160, outer = 210 },
		{ id = 5, minPickaxe = 13, inner = 210, outer = 260 },
	},

	-- First rebirth unlocks at this pickaxe level (plan: 45-60 min of play).
	rebirth = { minPickaxe = 12 },

	mining = {
		swingSeconds = 0.3, -- fastest accepted hit rate per player
		reach = 12, -- studs from the meteor's surface a hit counts
		-- Every contributor who dealt at least this share of the meteor's
		-- health gets the full reward, so arriving together never hurts.
		minShare = 0.1,
		despawnSeconds = 45, -- unmined meteors fade after this
	},

	-- Falling rhythm scales with players so the map is never empty or full.
	spawning = {
		baseSeconds = 6, -- seconds between meteors with one player
		perPlayerFactor = 0.85, -- each extra player multiplies the interval
		minSeconds = 1.5,
		maxActive = 12,
		zoneRadius = 60, -- zone 1 radius around the base
	},
}
