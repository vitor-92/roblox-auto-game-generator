--!strict
-- Pure catalog validation for Monetization. No Roblox APIs, so it runs under Lune.

export type Product = {
	id: number, -- developer product id; 0 until created in the Creator Hub
	grant: (player: any, data: { [string]: any }) -> (),
}
export type Pass = {
	id: number, -- game pass id; 0 until created in the Creator Hub
	onOwned: ((player: any) -> ())?,
}
export type Config = {
	products: { [string]: Product }?,
	passes: { [string]: Pass }?,
}
export type Catalog = {
	productsById: { [number]: string },
	passesById: { [number]: string },
	missing: { string }, -- entries still waiting for a real id
}

local Catalog = {}

local function index(
	entries: { [string]: { id: number } },
	kind: string,
	byId: { [number]: string },
	missing: { string }
)
	for name, entry in entries do
		assert(
			typeof(entry.id) == "number" and entry.id >= 0 and entry.id % 1 == 0,
			`{kind} "{name}" has an invalid id`
		)
		if entry.id == 0 then
			table.insert(missing, `{kind}:{name}`)
		else
			assert(
				byId[entry.id] == nil,
				`{kind} id {entry.id} is used by "{byId[entry.id]}" and "{name}"`
			)
			byId[entry.id] = name
		end
	end
end

function Catalog.build(config: Config): Catalog
	local catalog: Catalog = { productsById = {}, passesById = {}, missing = {} }
	index((config.products or {}) :: any, "product", catalog.productsById, catalog.missing)
	index((config.passes or {}) :: any, "pass", catalog.passesById, catalog.missing)
	table.sort(catalog.missing)
	return catalog
end

return Catalog
