-- Aquarium decorations: backgrounds and ornaments bought with pearls (never
-- with Robux here; premium decor comes with the shop), plus one exclusive
-- ornament per spot for catching all 8 of its species. Decorations add to
-- the tank's beauty. Pure: the server calls it, lune tests it. Progress is
-- passed in through Decor.init.

local Decor = {}

Decor.MAX_SHOWN = 6 -- ornaments on display at once

-- kind: "background" tints the water; "ornament" stands on the sand.
-- size: width and height in pixels in the tank. exclusive: spot index whose
-- complete codex grants it (no price).
Decor.ITEMS = {
	{ id = "bg_lagoon", kind = "background", price = 60, beauty = 1, color = { 60, 170, 190 } },
	{ id = "bg_sunset", kind = "background", price = 100, beauty = 2, color = { 220, 130, 110 } },
	{ id = "bg_night", kind = "background", price = 150, beauty = 3, color = { 30, 40, 90 } },
	{
		id = "kelp",
		kind = "ornament",
		price = 25,
		beauty = 1,
		color = { 60, 150, 70 },
		size = { 18, 90 },
	},
	{
		id = "seagrass",
		kind = "ornament",
		price = 30,
		beauty = 1,
		color = { 110, 190, 90 },
		size = { 44, 36 },
	},
	{
		id = "coral_pink",
		kind = "ornament",
		price = 50,
		beauty = 2,
		color = { 250, 130, 160 },
		size = { 50, 56 },
	},
	{
		id = "coral_fan",
		kind = "ornament",
		price = 80,
		beauty = 3,
		color = { 240, 170, 60 },
		size = { 62, 70 },
	},
	{
		id = "chest",
		kind = "ornament",
		price = 120,
		beauty = 4,
		color = { 140, 90, 50 },
		size = { 62, 40 },
	},
	{
		id = "castle",
		kind = "ornament",
		price = 250,
		beauty = 6,
		color = { 160, 160, 175 },
		size = { 70, 110 },
	},
	{
		id = "pier_anchor",
		kind = "ornament",
		exclusive = 1,
		beauty = 5,
		color = { 240, 200, 60 },
		size = { 44, 72 },
	},
	{
		id = "reef_crown",
		kind = "ornament",
		exclusive = 2,
		beauty = 7,
		color = { 250, 90, 120 },
		size = { 60, 60 },
	},
	{
		id = "abyss_lantern",
		kind = "ornament",
		exclusive = 3,
		beauty = 10,
		color = { 120, 250, 230 },
		size = { 40, 82 },
	},
}

Decor.byId = {}
for _, item in Decor.ITEMS do
	Decor.byId[item.id] = item
end

Decor.SPECIES_PER_SPOT = 8

local Progress

function Decor.init(progress)
	Progress = progress
end

local function ensure(data)
	data.decor = data.decor or {}
	data.decor.owned = data.decor.owned or {}
	data.decor.shown = data.decor.shown or {}
	data.pearls = data.pearls or 0
end

local function place(data, item)
	if item.kind == "background" then
		data.decor.background = item.id
	elseif #data.decor.shown < Decor.MAX_SHOWN and not table.find(data.decor.shown, item.id) then
		table.insert(data.decor.shown, item.id)
	end
end

function Decor.owns(data, id: string): boolean
	ensure(data)
	return data.decor.owned[id] == true
end

-- Buys an item with pearls and puts it in the tank when there is room.
-- Returns "bought", "owned", "exclusive", "poor" or "unknown".
function Decor.buy(data, id: string): string
	ensure(data)
	local item = Decor.byId[id]
	if not item then
		return "unknown"
	end
	if data.decor.owned[id] then
		return "owned"
	end
	if item.exclusive then
		return "exclusive"
	end
	if data.pearls < item.price then
		return "poor"
	end
	data.pearls -= item.price
	data.decor.owned[id] = true
	place(data, item)
	return "bought"
end

-- Uses an owned item: a background replaces the current one (or is cleared
-- if it is the current one); an ornament is shown or hidden.
-- Returns "used", "cleared", "shown", "hidden", "full" or "not_owned".
function Decor.use(data, id: string): string
	ensure(data)
	local item = Decor.byId[id]
	if not item or not data.decor.owned[id] then
		return "not_owned"
	end
	if item.kind == "background" then
		if data.decor.background == id then
			data.decor.background = nil
			return "cleared"
		end
		data.decor.background = id
		return "used"
	end
	local index = table.find(data.decor.shown, id)
	if index then
		table.remove(data.decor.shown, index)
		return "hidden"
	end
	if #data.decor.shown >= Decor.MAX_SHOWN then
		return "full"
	end
	table.insert(data.decor.shown, id)
	return "shown"
end

-- Grants the exclusive ornament of every spot whose 8 species are all in
-- the codex. Returns the ids granted now.
function Decor.grantExclusives(data): { string }
	ensure(data)
	local granted = {}
	for _, item in Decor.ITEMS do
		if
			item.exclusive
			and not data.decor.owned[item.id]
			and Progress.speciesAt(data, item.exclusive) >= Decor.SPECIES_PER_SPOT
		then
			data.decor.owned[item.id] = true
			place(data, item)
			table.insert(granted, item.id)
		end
	end
	return granted
end

function Decor.beauty(data): number
	ensure(data)
	local total = 0
	local background = data.decor.background and Decor.byId[data.decor.background]
	if background then
		total += background.beauty
	end
	for _, id in data.decor.shown do
		local item = Decor.byId[id]
		if item then
			total += item.beauty
		end
	end
	return total
end

-- What a visitor's tank shows.
function Decor.view(data)
	ensure(data)
	return { background = data.decor.background, shown = table.clone(data.decor.shown) }
end

return Decor
