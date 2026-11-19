-- Robux products. Ids come from scripts/create-products.ps1 (Open Cloud,
-- games/06-bait-buddy/products.json -> products.ids.json); robux is the
-- price shown by the client and must match products.json.
-- Nothing here changes tension, breath, the hook or the shark.
--
-- gear: the Gear item a product grants (costumes and line colors).
-- item: the Decor item a product grants (premium decorations and paints are
-- never sold for pearls). revengeNow brings back the fish that just got away
-- at the current spot after REVENGE_DELAY seconds; the pair still has to
-- hook it and land it.

local Shop = {}

Shop.REVENGE_DELAY = 30

Shop.PRODUCTS = {
	revengeNow = { id = 3733719248, robux = 15 },
	bg_aurora = { id = 3733719259, robux = 49, item = "bg_aurora" },
	shipwreck = { id = 3733719266, robux = 99, item = "shipwreck" },
	royal_castle = { id = 3733719276, robux = 199, item = "royal_castle" },
	paint_lava = { id = 3733719287, robux = 29, item = "paint_lava" },
	paint_rainbow = { id = 3733719296, robux = 99, item = "paint_rainbow" },
	costume_donut = { id = 3733719308, robux = 49, gear = "costume_donut" },
	costume_shark = { id = 3733719313, robux = 99, gear = "costume_shark" },
	costume_worm = { id = 3733719322, robux = 149, gear = "costume_worm" },
	line_gold = { id = 3733719328, robux = 25, gear = "line_gold" },
	line_neon = { id = 3733719332, robux = 35, gear = "line_neon" },
	line_rainbow = { id = 3733719339, robux = 49, gear = "line_rainbow" },
	frame_gold = { id = 3733719344, robux = 25, gear = "frame_gold" },
	frame_coral = { id = 3733719347, robux = 49, gear = "frame_coral" },
	frame_galaxy = { id = 3733719352, robux = 99, gear = "frame_galaxy" },
}

-- Order of the shop panel.
Shop.ORDER = {
	"costume_donut",
	"costume_shark",
	"costume_worm",
	"line_gold",
	"line_neon",
	"line_rainbow",
	"frame_gold",
	"frame_coral",
	"frame_galaxy",
	"paint_lava",
	"paint_rainbow",
	"bg_aurora",
	"shipwreck",
	"royal_castle",
}

-- The product that sells a Decor item, or nil.
function Shop.productFor(itemId: string): string?
	for name, product in Shop.PRODUCTS do
		if product.item == itemId then
			return name
		end
	end
	return nil
end

local Decor, Gear

function Shop.init(decor, gear)
	Decor, Gear = decor, gear
end

-- Whether a product can be offered to this player now: "ok", "owned" (an
-- item bought before; prompting again would charge for nothing) or
-- "unknown". revengeNow is checked by the server, which knows the spot.
function Shop.offer(data, name: string): string
	local product = Shop.PRODUCTS[name]
	if not product then
		return "unknown"
	end
	if product.item and Decor.owns(data, product.item) then
		return "owned"
	end
	if product.gear and Gear and Gear.owns(data, product.gear) then
		return "owned"
	end
	return "ok"
end

return Shop
