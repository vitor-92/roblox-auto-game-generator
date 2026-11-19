-- Robux products. Ids stay 0 until the user creates the developer products
-- in the Creator Hub (Monetization warns and skips the prompt meanwhile);
-- robux is the price to create them with and what the client shows.
-- Nothing here changes tension, breath, the hook or the shark.
--
-- item: the Decor item a product grants (premium decorations and paints are
-- never sold for pearls). revengeNow brings back the fish that just got away
-- at the current spot after REVENGE_DELAY seconds; the pair still has to
-- hook it and land it.

local Shop = {}

Shop.REVENGE_DELAY = 30

Shop.PRODUCTS = {
	revengeNow = { id = 0, robux = 15 },
	bg_aurora = { id = 0, robux = 49, item = "bg_aurora" },
	shipwreck = { id = 0, robux = 99, item = "shipwreck" },
	royal_castle = { id = 0, robux = 199, item = "royal_castle" },
	paint_lava = { id = 0, robux = 29, item = "paint_lava" },
	paint_rainbow = { id = 0, robux = 99, item = "paint_rainbow" },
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

local Decor

function Shop.init(decor)
	Decor = decor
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
	return "ok"
end

return Shop
