--!strict
-- Seed shop rules. The stock of each restock window is drawn from the
-- window number alone, so every server (and every client) sees the same
-- seeds at the same time and players can compare across servers.
-- `Rng` is the shared CommonClient.Rng module, passed in so this file
-- stays pure (Lune tests require it by path).

export type ShopState = { window: number, bought: { [string]: number } }

local ShopRules = {}

function ShopRules.window(now: number, restockSeconds: number): number
	return math.floor(now / restockSeconds)
end

function ShopRules.nextRestock(now: number, restockSeconds: number): number
	return (ShopRules.window(now, restockSeconds) + 1) * restockSeconds
end

-- Seeds on sale in a window: { [plantId] = quantity per player }.
function ShopRules.stock(config: any, Rng: any, window: number): { [string]: number }
	local ids = {}
	for id in config.plants do
		table.insert(ids, id)
	end
	table.sort(ids)
	local rng = Rng.fromString(`stargarden-stock:{window}`)
	local stock = {}
	for _, id in ids do
		local rule = config.plants[id].stock
		-- Both rolls happen for every plant so one plant's stock never
		-- shifts another's.
		local appears = rng:nextFloat() < rule.chance
		local quantity = rng:nextInt(rule.min, rule.max)
		if appears then
			stock[id] = quantity
		end
	end
	return stock
end

-- How many of a seed the player can still buy in this window.
function ShopRules.remaining(
	config: any,
	Rng: any,
	shop: ShopState,
	window: number,
	plantId: string
): number
	local available = ShopRules.stock(config, Rng, window)[plantId] or 0
	local bought = if shop.window == window then shop.bought[plantId] or 0 else 0
	return math.max(available - bought, 0)
end

-- Buys `quantity` seeds. Returns ok, the new shop state, the cost and an
-- error message. Inputs are not mutated.
function ShopRules.buy(
	config: any,
	Rng: any,
	shop: ShopState,
	coins: number,
	window: number,
	plantId: string,
	quantity: number
): (boolean, ShopState, number, string?)
	local plant = config.plants[plantId]
	if not plant then
		return false, shop, 0, "Unknown seed"
	end
	if quantity < 1 or ShopRules.remaining(config, Rng, shop, window, plantId) < quantity then
		return false, shop, 0, "Out of stock"
	end
	local cost = plant.cost * quantity
	if coins < cost then
		return false, shop, 0, "Not enough coins"
	end
	local bought = if shop.window == window then table.clone(shop.bought) else {}
	bought[plantId] = (bought[plantId] or 0) + quantity
	return true, { window = window, bought = bought }, cost, nil
end

return ShopRules
