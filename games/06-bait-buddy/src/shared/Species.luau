-- The 24 species at launch: 8 per spot, two forms per size. A fish's species
-- id is "<spot>_<size><form>" (Fishing.spawnFish). Pure data, shared by the
-- server (album, records) and the client (colors, names).

export type Species = {
	id: string,
	name: string,
	spot: number,
	size: string,
	color: { number }, -- RGB 0-255
	fin: { number },
	stretch: number, -- body length multiplier (1 = round, 1.3 = long)
	pattern: string?, -- "stripes", "band" or "spots", in the fin color
	extra: string?, -- "teeth", "whiskers", "bigeye", "bigmouth", "lure" or "crown"
}

local Species = {}

local SPOT_IDS = { "pier", "reef", "abyss" }
local SIZE_IDS = { "S", "M", "L", "XL" }

-- [spot][size] = { form 1, form 2 }: { name, color, fin, stretch, pattern, extra }
local TABLE = {
	{
		S = {
			{ "Pier Minnow", { 196, 206, 214 }, { 140, 160, 175 }, 1.2, "band", nil },
			{ "Bubble Sprat", { 150, 205, 230 }, { 90, 160, 200 }, 1, "spots", nil },
		},
		M = {
			{ "Grumpy Perch", { 120, 160, 90 }, { 200, 120, 60 }, 1.05, "stripes", nil },
			{ "Dock Snapper", { 210, 110, 90 }, { 160, 70, 60 }, 1.15, nil, "teeth" },
		},
		L = {
			{ "Barrel Bass", { 90, 120, 80 }, { 60, 80, 50 }, 1, "band", nil },
			{ "Rust Grouper", { 170, 100, 60 }, { 120, 70, 40 }, 1.1, "spots", nil },
		},
		XL = {
			{ "Old Boot Carp", { 150, 130, 90 }, { 110, 90, 60 }, 1.15, "spots", "whiskers" },
			{ "Harbor Hulk", { 90, 100, 110 }, { 60, 70, 80 }, 1.05, "stripes", nil },
		},
	},
	{
		S = {
			{ "Clown Dart", { 245, 140, 40 }, { 250, 250, 250 }, 1.1, "stripes", nil },
			{ "Coral Puff", { 250, 170, 190 }, { 230, 110, 150 }, 0.9, "spots", nil },
		},
		M = {
			{ "Parrot Chomper", { 60, 200, 170 }, { 120, 90, 220 }, 1.15, "band", "teeth" },
			{ "Zebra Tang", { 250, 225, 60 }, { 40, 40, 40 }, 1, "stripes", nil },
		},
		L = {
			{ "Reef Brute", { 70, 110, 200 }, { 250, 200, 60 }, 1.1, "band", nil },
			{ "Lantern Wrasse", { 230, 80, 120 }, { 250, 210, 80 }, 1.25, "stripes", nil },
		},
		XL = {
			{ "Coral Crusher", { 200, 70, 60 }, { 250, 160, 120 }, 1.05, "spots", "teeth" },
			{ "Moray Monarch", { 110, 150, 60 }, { 230, 220, 90 }, 1.6, "spots", "crown" },
		},
	},
	{
		S = {
			{ "Glow Tetra", { 90, 250, 220 }, { 40, 160, 150 }, 1.1, "band", nil },
			{ "Pin Eye", { 170, 150, 230 }, { 110, 90, 180 }, 1, nil, "bigeye" },
		},
		M = {
			{ "Gulper", { 60, 50, 90 }, { 150, 90, 220 }, 0.95, "spots", "bigmouth" },
			{ "Fang Smelt", { 80, 90, 110 }, { 220, 230, 240 }, 1.3, "band", "teeth" },
		},
		L = {
			{ "Lantern Angler", { 50, 60, 80 }, { 250, 240, 120 }, 1, "spots", "lure" },
			{ "Void Cod", { 30, 30, 50 }, { 110, 60, 160 }, 1.2, "stripes", nil },
		},
		XL = {
			{ "Abyss Titan", { 40, 50, 70 }, { 90, 220, 250 }, 1.15, "band", "bigeye" },
			{ "Deep King", { 70, 30, 50 }, { 250, 120, 60 }, 1.05, "stripes", "crown" },
		},
	},
}

Species.byId = {} :: { [string]: Species }
Species.list = {} :: { Species }

for spotIndex, sizes in TABLE do
	for _, sizeId in SIZE_IDS do
		for form, entry in sizes[sizeId] do
			local id = SPOT_IDS[spotIndex] .. "_" .. sizeId .. form
			local species: Species = {
				id = id,
				name = entry[1],
				spot = spotIndex,
				size = sizeId,
				color = entry[2],
				fin = entry[3],
				stretch = entry[4],
				pattern = entry[5],
				extra = entry[6],
			}
			Species.byId[id] = species
			table.insert(Species.list, species)
		end
	end
end

function Species.ofSpot(spotIndex: number): { Species }
	local result = {}
	for _, species in Species.list do
		if species.spot == spotIndex then
			table.insert(result, species)
		end
	end
	return result
end

return Species
