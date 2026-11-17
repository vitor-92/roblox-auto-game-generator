local Config = require("../games/01-star-garden/src/shared/Config")
local BuildRules = require("../games/01-star-garden/src/shared/BuildRules")
local CraftRules = require("../games/01-star-garden/src/shared/CraftRules")

return function(test: (name: string, body: () -> ()) -> ())
	test("every recipe uses real materials and makes real things", function()
		assert(#Config.recipes == 20, `{#Config.recipes} recipes`)
		local seen = {}
		for _, recipe in Config.recipes do
			assert(not seen[recipe.id], `duplicate {recipe.id}`)
			seen[recipe.id] = true
			for id, amount in recipe.inputs do
				assert(Config.materials[id] and amount > 0, `{recipe.id} input {id}`)
			end
			if recipe.mutatedFruit then
				assert(Config.mutations[recipe.mutatedFruit], `{recipe.id} mutation`)
			end
			local output = recipe.output
			assert(output.amount > 0, `{recipe.id} amount`)
			assert(
				(output.block and Config.blocks[output.block])
					or (output.item and Config.items[output.item]),
				`{recipe.id} output`
			)
		end
		-- Every block without a shop price comes from some recipe.
		for id, block in Config.blocks do
			if not block.price then
				local made = false
				for _, recipe in Config.recipes do
					made = made or recipe.output.block == id
				end
				assert(made, `{id} has no source`)
			end
		end
		for id, item in Config.items do
			assert(#item.parts > 0, `{id} has no parts`)
			local made = false
			for _, recipe in Config.recipes do
				made = made or recipe.output.item == id
			end
			assert(made, `{id} has no recipe`)
		end
	end)

	test("recipes stay hidden until every ingredient was owned", function()
		local bed = CraftRules.find(Config, "bed")
		assert(not CraftRules.known(bed, { star_wood = true }), "fiber unknown")
		assert(CraftRules.known(bed, { star_wood = true, fiber = true }), "known")
		local fountain = CraftRules.find(Config, "golden_fountain")
		assert(not CraftRules.known(fountain, { space_rock = true }), "needs golden seen")
		assert(
			CraftRules.known(fountain, { space_rock = true, ["mut:golden"] = true }),
			"fountain known"
		)
	end)

	test("crafting consumes inputs and the plainest mutated fruit", function()
		local planks = CraftRules.find(Config, "star_planks")
		local materials = { star_wood = 3 }
		local ok, after = CraftRules.craft(Config, planks, materials, {})
		assert(ok and after.star_wood == 1 and materials.star_wood == 3, "consumed, input kept")
		local poor = CraftRules.craft(Config, planks, { star_wood = 1 }, {})
		assert(not poor, "not enough")
		assert(#CraftRules.missing(Config, planks, { star_wood = 1 }, {}) == 1, "one line missing")

		local fountain = CraftRules.find(Config, "golden_fountain")
		local fruits = {
			{ p = "lunar_carrot", m = { "golden", "void" }, w = 1 },
			{ p = "lunar_carrot", m = { "golden" }, w = 1 },
			{ p = "comet_pepper", m = {}, w = 1 },
		}
		local made, _, left = CraftRules.craft(Config, fountain, { space_rock = 4 }, fruits)
		assert(made and #left == 2 and #fruits == 3, "one fruit used, input kept")
		assert(#left[1].m == 2, "kept the double-mutated fruit")
		local none = CraftRules.craft(Config, fountain, { space_rock = 4 }, { fruits[3] })
		assert(not none, "needs a golden fruit")
	end)

	test("items share the grid with blocks", function()
		local build = { [BuildRules.key(2, 0, 2)] = { b = "wood_plank", s = "cube", r = 0 } }
		local items = { chair = 1 }
		assert(BuildRules.itemError(Config, build, items, 3, 0, 2, "chair", 1) == nil, "ok")
		assert(BuildRules.itemError(Config, build, items, 2, 0, 2, "chair", 1), "occupied")
		assert(BuildRules.itemError(Config, build, {}, 3, 0, 2, "chair", 1), "none left")
		assert(BuildRules.itemError(Config, build, items, 3, 0, 2, "throne", 1), "unknown")
		local _, floorY = BuildRules.cellFloor(Config, 0, 1, 0)
		local _, cubeY = BuildRules.localCenter(Config, 0, 1, 0, "cube")
		assert(floorY == cubeY - 2, "floor is the cube bottom")
	end)
end
