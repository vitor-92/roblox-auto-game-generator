--!strict
-- Daily Tower cosmetics: catalog and the daily shop rotation. Pure, so the
-- rotation is tested in Lune and computed the same on server and client.
-- Cosmetics are bought with coins only and never affect gameplay.

export type Kind = "trail" | "aura"
export type Item = {
	id: string,
	name: string,
	kind: Kind,
	price: number, -- coins
	color: { number }, -- RGB 0-255, main color
	color2: { number }?, -- RGB, second color for gradients
	exclusive: boolean?, -- never sold in the rotation (e.g. VIP reward)
}

local Cosmetics = {}

Cosmetics.ROTATION_SIZE = 6
Cosmetics.SEED_PREFIX = "dailytower-shop:"

local function item(
	id: string,
	name: string,
	kind: Kind,
	price: number,
	color: { number },
	color2: { number }?
): Item
	return { id = id, name = name, kind = kind, price = price, color = color, color2 = color2 }
end

Cosmetics.items = {
	item("trail_ember", "Ember Trail", "trail", 150, { 255, 120, 40 }, { 255, 220, 80 }),
	item("trail_frost", "Frost Trail", "trail", 150, { 140, 210, 255 }, { 255, 255, 255 }),
	item("trail_mint", "Mint Trail", "trail", 150, { 90, 230, 170 }),
	item("trail_violet", "Violet Trail", "trail", 200, { 160, 90, 255 }, { 255, 120, 220 }),
	item("trail_gold", "Gold Trail", "trail", 400, { 255, 205, 60 }, { 255, 255, 200 }),
	item("trail_rainbow", "Prism Trail", "trail", 800, { 255, 60, 60 }, { 60, 120, 255 }),
	item("trail_shadow", "Shadow Trail", "trail", 300, { 40, 40, 60 }, { 120, 120, 160 }),
	item("trail_bubblegum", "Bubblegum Trail", "trail", 200, { 255, 140, 200 }),
	item("aura_sparks", "Spark Aura", "aura", 250, { 255, 230, 120 }),
	item("aura_snow", "Snow Aura", "aura", 250, { 230, 245, 255 }),
	item("aura_leaf", "Leaf Aura", "aura", 250, { 110, 200, 90 }),
	item("aura_flame", "Flame Aura", "aura", 500, { 255, 110, 40 }),
	item("aura_void", "Void Aura", "aura", 600, { 90, 40, 160 }),
	item("aura_stars", "Starlight Aura", "aura", 900, { 200, 220, 255 }),
	item("aura_hearts", "Heart Aura", "aura", 350, { 255, 90, 130 }),
	item("aura_bubbles", "Bubble Aura", "aura", 300, { 130, 220, 255 }),
	-- Granted by the VIP game pass; not for sale.
	{
		id = "trail_vip",
		name = "VIP Trail",
		kind = "trail",
		price = 0,
		color = { 255, 215, 80 },
		color2 = { 255, 120, 220 },
		exclusive = true,
	},
} :: { Item }

local byId: { [string]: Item } = {}
for _, entry in Cosmetics.items do
	assert(byId[entry.id] == nil, `Duplicate cosmetic id {entry.id}`)
	byId[entry.id] = entry
end

function Cosmetics.get(id: string): Item?
	return byId[id]
end

-- The ids on sale on a UTC day: ROTATION_SIZE distinct items, always at
-- least one trail and one aura. `Rng` is the shared deterministic Rng.
function Cosmetics.rotation(day: number, Rng: any): { string }
	local rng = Rng.fromString(Cosmetics.SEED_PREFIX .. day)
	local pool = {}
	for _, entry in Cosmetics.items do
		if not entry.exclusive then
			table.insert(pool, entry)
		end
	end
	-- Fisher-Yates shuffle with the day's generator.
	for index = #pool, 2, -1 do
		local other = rng:nextInt(1, index)
		pool[index], pool[other] = pool[other], pool[index]
	end
	local chosen: { string } = {}
	local hasKind: { [string]: boolean } = {}
	for _, entry in pool do
		if #chosen == Cosmetics.ROTATION_SIZE then
			break
		end
		table.insert(chosen, entry.id)
		hasKind[entry.kind] = true
	end
	-- Guarantee variety by swapping the last pick if a kind is missing.
	for _, kind in { "trail", "aura" } do
		if not hasKind[kind] then
			for _, entry in pool do
				if entry.kind == kind then
					chosen[#chosen] = entry.id
					hasKind[kind] = true
					break
				end
			end
		end
	end
	return chosen
end

function Cosmetics.isOnSale(id: string, day: number, Rng: any): boolean
	return table.find(Cosmetics.rotation(day, Rng), id) ~= nil
end

return Cosmetics
