-- Aquarium decorations: backgrounds, ornaments and fish paints bought with
-- pearls (premium ones come with the shop, which grants through Decor.grant),
-- plus one exclusive ornament per spot for catching all 8 of its species.
-- Decorations and painted fish on display add to the tank's beauty. Pure: the server calls it, lune tests it. Progress is
-- passed in through Decor.init.

local Decor = {}

Decor.MAX_SHOWN = 6 -- ornaments on display at once

-- kind: "background" tints the water; "ornament" stands on the sand;
-- "paint" recolors any number of fish on display (one paint per species,
-- beauty counted per painted fish). size: width and height in pixels in the
-- tank. exclusive: spot index whose complete codex grants it (no price).
-- premium: sold only for Robux (see Shop), never for pearls.
-- colors: gradient of a painted fish, fin: its tail.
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
		id = "paint_neon",
		kind = "paint",
		price = 80,
		beauty = 1,
		color = { 90, 255, 160 },
		colors = { { 60, 255, 140 }, { 250, 80, 230 } },
		fin = { 255, 250, 120 },
	},
	{
		id = "paint_gold",
		kind = "paint",
		price = 150,
		beauty = 1,
		color = { 245, 200, 60 },
		colors = { { 255, 235, 140 }, { 220, 160, 30 } },
		fin = { 200, 140, 20 },
	},
	{
		id = "paint_galaxy",
		kind = "paint",
		price = 300,
		beauty = 2,
		color = { 90, 60, 170 },
		colors = { { 40, 20, 90 }, { 120, 60, 200 }, { 60, 170, 230 } },
		fin = { 230, 220, 255 },
	},
	{
		id = "bg_aurora",
		kind = "background",
		premium = true,
		beauty = 4,
		color = { 70, 50, 130 },
		colors = { { 40, 30, 110 }, { 60, 170, 150 }, { 150, 70, 170 } },
	},
	{
		id = "shipwreck",
		kind = "ornament",
		premium = true,
		beauty = 6,
		color = { 110, 80, 55 },
		size = { 110, 64 },
	},
	{
		id = "royal_castle",
		kind = "ornament",
		premium = true,
		beauty = 9,
		color = { 235, 205, 120 },
		size = { 80, 130 },
	},
	{
		id = "paint_lava",
		kind = "paint",
		premium = true,
		beauty = 2,
		color = { 230, 70, 30 },
		colors = { { 255, 200, 60 }, { 255, 80, 20 }, { 120, 10, 10 } },
		fin = { 255, 200, 60 },
	},
	{
		id = "paint_rainbow",
		kind = "paint",
		premium = true,
		beauty = 3,
		color = { 250, 120, 200 },
		colors = {
			{ 255, 70, 70 },
			{ 255, 200, 60 },
			{ 80, 220, 110 },
			{ 70, 140, 255 },
			{ 170, 90, 230 },
		},
		fin = { 255, 255, 255 },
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
	data.decor.painted = data.decor.painted or {} -- [species id] = paint id
	data.pearls = data.pearls or 0
end

local function place(data, item)
	if item.kind == "background" then
		data.decor.background = item.id
	elseif
		item.kind == "ornament"
		and #data.decor.shown < Decor.MAX_SHOWN
		and not table.find(data.decor.shown, item.id)
	then
		table.insert(data.decor.shown, item.id)
	end
end

function Decor.owns(data, id: string): boolean
	ensure(data)
	return data.decor.owned[id] == true
end

-- Buys an item with pearls and puts it in the tank when there is room.
-- Returns "bought", "owned", "exclusive", "premium", "poor" or "unknown".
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
	if item.premium then
		return "premium"
	end
	if data.pearls < item.price then
		return "poor"
	end
	data.pearls -= item.price
	data.decor.owned[id] = true
	place(data, item)
	return "bought"
end

-- Gives an item without pearls (a shop purchase). Returns false when the
-- player already owned it or it does not exist.
function Decor.grant(data, id: string): boolean
	ensure(data)
	local item = Decor.byId[id]
	if not item or data.decor.owned[id] then
		return false
	end
	data.decor.owned[id] = true
	place(data, item)
	return true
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
	if item.kind == "paint" then
		return "pick_fish" -- paints go on a fish through Decor.paint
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

local function onDisplay(data, species: string): boolean
	for _, slot in data.tank or {} do
		if slot.species == species then
			return true
		end
	end
	return false
end

-- Paints a fish on display with an owned paint; the same paint again takes
-- it off. Returns "painted", "cleared", "not_owned", "not_shown" or "unknown".
function Decor.paint(data, species: string, id: string): string
	ensure(data)
	local item = Decor.byId[id]
	if not item or item.kind ~= "paint" then
		return "unknown"
	end
	if not data.decor.owned[id] then
		return "not_owned"
	end
	if not onDisplay(data, species) then
		return "not_shown"
	end
	if data.decor.painted[species] == id then
		data.decor.painted[species] = nil
		return "cleared"
	end
	data.decor.painted[species] = id
	return "painted"
end

-- The paint of a species, or nil.
function Decor.paintOf(data, species: string): string?
	ensure(data)
	return data.decor.painted[species]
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
	for _, slot in data.tank or {} do
		local paint = Decor.byId[data.decor.painted[slot.species] or ""]
		if paint then
			total += paint.beauty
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
