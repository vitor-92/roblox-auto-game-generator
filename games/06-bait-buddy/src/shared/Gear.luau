-- Fishing gear sold in the shop: costumes worn by the bait (seen by the
-- buddy in the water), line colors (the rod's line in the water and the
-- line and bobber on the island) and plaque frames (your name on the king
-- plaques and the plate of your tank in the aquarium hall). Only looks: nothing here touches tension,
-- breath, the hook or the shark. Pure: the server calls it, lune tests it.

local Gear = {}

-- color, accent: RGB used by the client to draw the item.
Gear.ITEMS = {
	{
		id = "costume_donut",
		kind = "costume",
		color = { 250, 150, 190 },
		accent = { 200, 140, 80 },
	},
	{
		id = "costume_shark",
		kind = "costume",
		color = { 110, 125, 145 },
		accent = { 235, 235, 240 },
	},
	{ id = "costume_worm", kind = "costume", color = { 240, 130, 150 }, accent = { 200, 90, 110 } },
	{ id = "line_gold", kind = "line", color = { 250, 205, 60 }, accent = { 250, 205, 60 } },
	{ id = "line_neon", kind = "line", color = { 80, 255, 140 }, accent = { 40, 220, 110 } },
	{ id = "line_rainbow", kind = "line", color = { 255, 80, 80 }, accent = { 120, 90, 255 } },
	{ id = "frame_gold", kind = "frame", color = { 245, 200, 60 }, accent = { 255, 240, 160 } },
	{ id = "frame_coral", kind = "frame", color = { 250, 110, 140 }, accent = { 255, 200, 210 } },
	{ id = "frame_galaxy", kind = "frame", color = { 120, 70, 220 }, accent = { 90, 220, 255 } },
}

Gear.byId = {}
for _, item in Gear.ITEMS do
	Gear.byId[item.id] = item
end

local function ensure(data)
	data.gear = data.gear or {}
	data.gear.owned = data.gear.owned or {}
end

function Gear.owns(data, id: string): boolean
	ensure(data)
	return data.gear.owned[id] == true
end

-- Gives an item (a shop purchase) and wears it. False if unknown or owned.
function Gear.grant(data, id: string): boolean
	ensure(data)
	local item = Gear.byId[id]
	if not item or data.gear.owned[id] then
		return false
	end
	data.gear.owned[id] = true
	data.gear[item.kind] = id
	return true
end

-- Wears an owned item, or takes it off if it is already worn.
-- Returns "equipped", "unequipped", "not_owned" or "unknown".
function Gear.equip(data, id: string): string
	ensure(data)
	local item = Gear.byId[id]
	if not item then
		return "unknown"
	end
	if not data.gear.owned[id] then
		return "not_owned"
	end
	if data.gear[item.kind] == id then
		data.gear[item.kind] = nil
		return "unequipped"
	end
	data.gear[item.kind] = id
	return "equipped"
end

-- What others see: the worn costume and line, or nil.
function Gear.view(data): { costume: string?, line: string?, frame: string? }
	ensure(data)
	return { costume = data.gear.costume, line = data.gear.line, frame = data.gear.frame }
end

return Gear
