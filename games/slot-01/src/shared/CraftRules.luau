--!strict
-- Workbench recipes: what a recipe needs, whether the player knows it, and
-- crafting (consuming materials and, for special recipes, one mutated
-- fruit). Pure; inputs are never mutated.

local CraftRules = {}

function CraftRules.find(config: any, id: string): any?
	for _, recipe in config.recipes do
		if recipe.id == id then
			return recipe
		end
	end
	return nil
end

-- A recipe is shown in full once every ingredient was owned at least once.
function CraftRules.known(recipe: any, discovered: { [string]: boolean }): boolean
	for id in recipe.inputs do
		if not discovered[id] then
			return false
		end
	end
	return recipe.mutatedFruit == nil or discovered["mut:" .. recipe.mutatedFruit] == true
end

-- Index of the cheapest-looking fruit carrying `mutation` (fewest
-- mutations, so the player keeps their best fruit), or nil.
function CraftRules.fruitWith(fruits: { any }, mutation: string): number?
	local best, bestCount = nil, math.huge
	for index, fruit in fruits do
		if table.find(fruit.m, mutation) and #fruit.m < bestCount then
			best, bestCount = index, #fruit.m
		end
	end
	return best
end

-- What is missing to craft, as readable lines; empty when craftable.
function CraftRules.missing(
	config: any,
	recipe: any,
	materials: { [string]: number },
	fruits: { any }
): { string }
	local lines = {}
	local ids = {}
	for id in recipe.inputs do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local need = recipe.inputs[id]
		local have = materials[id] or 0
		if have < need then
			table.insert(lines, `{need - have} {config.materials[id].name}`)
		end
	end
	if recipe.mutatedFruit and not CraftRules.fruitWith(fruits, recipe.mutatedFruit) then
		table.insert(lines, `a {config.mutations[recipe.mutatedFruit].name} fruit`)
	end
	return lines
end

-- Crafts once. Returns ok, new materials, new fruits and an error message.
function CraftRules.craft(
	config: any,
	recipe: any,
	materials: { [string]: number },
	fruits: { any }
): (boolean, { [string]: number }, { any }, string?)
	if #CraftRules.missing(config, recipe, materials, fruits) > 0 then
		return false, materials, fruits, "Missing ingredients"
	end
	local newMaterials = table.clone(materials)
	for id, need in recipe.inputs do
		newMaterials[id] -= need
	end
	local newFruits = fruits
	if recipe.mutatedFruit then
		newFruits = table.clone(fruits)
		table.remove(newFruits, CraftRules.fruitWith(fruits, recipe.mutatedFruit) :: number)
	end
	return true, newMaterials, newFruits, nil
end

return CraftRules
