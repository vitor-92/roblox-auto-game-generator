-- A player's aquarium, stored in PlayerData next to the codex: up to MAX
-- codex entries on display, a beauty score from their rarity, and likes from
-- visitors (one per visitor per tank per UTC day), each worth pearls to the
-- owner. Pure: the server calls it, lune tests it. Progress is passed in
-- through Aquarium.init, like Session does with Fishing.

local Aquarium = {}

Aquarium.MAX = 12
Aquarium.LIKE_PEARLS = 5 -- pearls the owner gets per like

local Progress, Decor

-- decor is optional: without it the tank has no decorations (tests).
function Aquarium.init(progress, decor)
	Progress, Decor = progress, decor
end

-- Fields older profiles may lack.
local function ensure(data)
	data.tank = data.tank or {} -- { { species, variant } }
	data.likes = data.likes or 0
	data.likesGiven = data.likesGiven or {} -- [owner user id as string] = UTC day
	data.pearls = data.pearls or 0
end

function Aquarium.day(time: number): number
	return math.floor(time / 86400)
end

-- The best variant of a species the player has caught, or nil.
function Aquarium.bestVariant(data, species: string): string?
	local entry = data.album[species]
	if not entry then
		return nil
	end
	return if entry.shiny then "shiny" elseif entry.giant then "giant" else "normal"
end

function Aquarium.indexOf(data, species: string): number?
	ensure(data)
	for index, slot in data.tank do
		if slot.species == species then
			return index
		end
	end
	return nil
end

-- Puts a species on display in its best variant, or takes it off.
-- Returns "added", "removed", "full" or "not_caught".
function Aquarium.toggle(data, species: string): string
	ensure(data)
	local index = Aquarium.indexOf(data, species)
	if index then
		table.remove(data.tank, index)
		return "removed"
	end
	local variant = Aquarium.bestVariant(data, species)
	if not variant then
		return "not_caught"
	end
	if #data.tank >= Aquarium.MAX then
		return "full"
	end
	table.insert(data.tank, { species = species, variant = variant })
	return "added"
end

-- After a catch: a new species goes on display while there is room, and a
-- species already on display shows its best variant.
function Aquarium.afterCatch(data, species: string)
	ensure(data)
	local variant = Aquarium.bestVariant(data, species)
	if not variant then
		return
	end
	local index = Aquarium.indexOf(data, species)
	if index then
		data.tank[index].variant = variant
	elseif #data.tank < Aquarium.MAX then
		table.insert(data.tank, { species = species, variant = variant })
	end
end

-- Sum of the rarity tiers of the fish on display.
function Aquarium.beauty(data): number
	ensure(data)
	local total = 0
	for _, slot in data.tank do
		total += Progress.rarity(slot.species, slot.variant)
	end
	if Decor then
		total += Decor.beauty(data)
	end
	return total
end

-- A visitor likes an owner's tank. Returns true when it counted: not your
-- own tank, and once per owner per day.
function Aquarium.like(likerData, likerId: number, ownerData, ownerId: number, day: number): boolean
	ensure(likerData)
	ensure(ownerData)
	if likerId == ownerId then
		return false
	end
	local key = tostring(ownerId)
	if likerData.likesGiven[key] == day then
		return false
	end
	likerData.likesGiven[key] = day
	ownerData.likes += 1
	ownerData.pearls += Aquarium.LIKE_PEARLS
	return true
end

function Aquarium.likedToday(likerData, ownerId: number, day: number): boolean
	ensure(likerData)
	return likerData.likesGiven[tostring(ownerId)] == day
end

-- What a visitor sees: the fish on display with their best weight.
function Aquarium.view(data)
	ensure(data)
	local fish = {}
	for _, slot in data.tank do
		local entry = data.album[slot.species]
		table.insert(fish, {
			species = slot.species,
			variant = slot.variant,
			kg = if entry then entry.bestKg else 0,
			rarity = Progress.rarity(slot.species, slot.variant),
			paint = if Decor then Decor.paintOf(data, slot.species) else nil,
		})
	end
	return {
		fish = fish,
		beauty = Aquarium.beauty(data),
		likes = data.likes,
		decor = if Decor then Decor.view(data) else nil,
	}
end

return Aquarium
