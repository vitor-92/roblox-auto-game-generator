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

-- What a new profile holds (PlayerData template).
function Progress.template()
	return {
		album = {}, -- [speciesId] = { count, bestKg, shiny }
		caught = 0,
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

-- Records a landed fish. Returns { newSpecies, opened = spot or nil,
-- revenge = true when it was the fish that got away, record = new best }.
function Progress.catch(data, spot: number, fish)
	local before = Progress.openSpots(data)
	local entry = data.album[fish.species]
	local newSpecies = entry == nil
	if not entry then
		entry = { count = 0, bestKg = 0, shiny = false }
		data.album[fish.species] = entry
	end
	entry.count += 1
	entry.bestKg = math.max(entry.bestKg, fish.kg)
	entry.shiny = entry.shiny or fish.shiny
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
	return { newSpecies = newSpecies, opened = opened, revenge = revenge, record = record }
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
		kg = fish.kg,
	}
	return true
end

function Progress.revengeAt(data, spot: number)
	return data.escaped[tostring(spot)]
end

return Progress
