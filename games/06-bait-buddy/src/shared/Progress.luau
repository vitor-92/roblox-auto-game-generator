-- A player's progress, stored in PlayerData: the album of species caught,
-- which spots are open, the fish that got away (one per spot) and the best
-- fish per spot. Pure: the server calls it, lune tests it.
--
-- Spots open by collecting: 5 pier species open the reef ("Reef Line"),
-- 5 reef species open the abyss ("Abyss Suit"). Gear is never sold.

local Progress = {}

local SPOT_IDS = { "pier", "reef", "abyss" } -- species ids start with these

Progress.UNLOCK = {
	{ spot = 2, from = 1, need = 5, gear = "Reef Line" },
	{ spot = 3, from = 2, need = 5, gear = "Abyss Suit" },
}
Progress.SPOT_NAMES = { "Pier", "Reef", "Abyss" }

-- Codex: every species has three entries (normal, giant, shiny).
Progress.VARIANTS = { "normal", "giant", "shiny" }
Progress.CODEX_TOTAL = 72

-- Rarity from size and spot (S at the pier is 1, XL at the abyss 6), one
-- tier up for a giant and two for a shiny, capped at legendary.
Progress.RARITY = {
	{ name = "Common", color = { 200, 200, 200 } },
	{ name = "Uncommon", color = { 110, 210, 110 } },
	{ name = "Rare", color = { 90, 160, 250 } },
	{ name = "Epic", color = { 190, 110, 250 } },
	{ name = "Legendary", color = { 250, 190, 60 } },
}
Progress.PEARLS = { 1, 2, 4, 8, 15 } -- pearls per catch, by rarity tier
Progress.NEW_ENTRY_PEARLS = 10 -- bonus for a codex entry caught for the first time
local SIZE_RANK = { S = 1, M = 2, L = 3, XL = 4 }

-- What a new profile holds (PlayerData template).
function Progress.template()
	return {
		album = {}, -- [speciesId] = { count, bestKg, shiny, giant }
		caught = 0,
		pearls = 0,
		tank = {}, -- aquarium: { { species, variant } }, see Aquarium
		likes = 0,
		likesGiven = {},
		decor = { owned = {}, shown = {} }, -- see Decor
		escaped = {}, -- [spot index as string] = { size, form, shiny, kg }
		best = {}, -- [spot index as string] = kg
		lastSpot = 1,
	}
end

function Progress.speciesAt(data, spot: number): number
	local count = 0
	local prefix = SPOT_IDS[spot] .. "_"
	for id in data.album do
		if string.sub(id, 1, #prefix) == prefix then
			count += 1
		end
	end
	return count
end

function Progress.variantOf(fish): string
	return if fish.shiny then "shiny" elseif fish.giant then "giant" else "normal"
end

-- Rarity tier (1 to 5) of a species id ("reef_L2") in a variant.
function Progress.rarity(speciesId: string, variant: string): number
	local spot = 1
	for index, prefix in SPOT_IDS do
		if string.sub(speciesId, 1, #prefix + 1) == prefix .. "_" then
			spot = index
		end
	end
	local sizeId = string.match(speciesId, "_(%u+)%d$") or "S"
	local base = math.max(1, (SIZE_RANK[sizeId] or 1) + spot - 2)
	local bump = if variant == "shiny" then 2 elseif variant == "giant" then 1 else 0
	return math.min(#Progress.RARITY, base + bump)
end

-- Codex entries caught: each species caught, plus its giant and shiny.
function Progress.codexCount(data): number
	local count = 0
	for _, entry in data.album do
		count += 1 + (if entry.giant then 1 else 0) + (if entry.shiny then 1 else 0)
	end
	return count
end

function Progress.isOpen(data, spot: number): boolean
	if spot == 1 then
		return true
	end
	for _, rule in Progress.UNLOCK do
		if rule.spot == spot then
			return Progress.speciesAt(data, rule.from) >= rule.need
		end
	end
	return false
end

function Progress.openSpots(data): { boolean }
	return { Progress.isOpen(data, 1), Progress.isOpen(data, 2), Progress.isOpen(data, 3) }
end

-- Records a landed fish. Returns { newSpecies, newVariant ("giant" or
-- "shiny" the first time), rarity, pearls, opened = spot or nil, revenge =
-- true when it was the fish that got away, record = new best }.
function Progress.catch(data, spot: number, fish)
	local before = Progress.openSpots(data)
	local entry = data.album[fish.species]
	local newSpecies = entry == nil
	if not entry then
		entry = { count = 0, bestKg = 0, shiny = false, giant = false }
		data.album[fish.species] = entry
	end
	local variant = Progress.variantOf(fish)
	local newVariant = nil
	if variant == "shiny" and not entry.shiny then
		newVariant = "shiny"
	elseif variant == "giant" and not entry.giant then
		newVariant = "giant"
	end
	entry.count += 1
	entry.bestKg = math.max(entry.bestKg, fish.kg)
	entry.shiny = entry.shiny or fish.shiny == true
	entry.giant = entry.giant or fish.giant == true

	local rarity = Progress.rarity(fish.species, variant)
	local pearls = Progress.PEARLS[rarity]
		+ (if newSpecies or newVariant then Progress.NEW_ENTRY_PEARLS else 0)
	data.pearls = (data.pearls or 0) + pearls
	data.caught += 1

	local key = tostring(spot)
	local record = fish.kg > (data.best[key] or 0)
	if record then
		data.best[key] = fish.kg
	end
	local revenge = fish.revenge == true
	if revenge then
		data.escaped[key] = nil
	end

	local opened = nil
	local after = Progress.openSpots(data)
	for index = 1, 3 do
		if after[index] and not before[index] then
			opened = index
		end
	end
	return {
		newSpecies = newSpecies,
		newVariant = newVariant,
		rarity = rarity,
		pearls = pearls,
		opened = opened,
		revenge = revenge,
		record = record,
	}
end

-- Whether a fish that got away is worth a revenge: big, huge or shiny.
function Progress.worthRevenge(fish): boolean
	return fish.shiny or fish.size.id == "L" or fish.size.id == "XL"
end

-- Marks the fish that got away at this spot (the newest one wins).
function Progress.escape(data, spot: number, fish): boolean
	if not Progress.worthRevenge(fish) then
		return false
	end
	data.escaped[tostring(spot)] = {
		size = fish.size.id,
		form = fish.form,
		shiny = fish.shiny,
		giant = fish.giant,
		kg = fish.kg,
	}
	return true
end

function Progress.revengeAt(data, spot: number)
	return data.escaped[tostring(spot)]
end

return Progress
