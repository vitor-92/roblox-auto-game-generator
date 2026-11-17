local Config = require("../games/01-star-garden/src/shared/Config")
local BuildRules = require("../games/01-star-garden/src/shared/BuildRules")

return function(test: (name: string, body: () -> ()) -> ())
	test("grid covers the build area inside the plot", function()
		local side = BuildRules.side(Config)
		assert(side == 16, `side {side}`)
		local half = Config.map.plotSize[1] / 2
		local depth = Config.map.plotSize[2] / 2
		for _, corner in { { 0, 0 }, { side - 1, side - 1 } } do
			local x, _, z = BuildRules.localCenter(Config, corner[1], 0, corner[2], "cube")
			assert(math.abs(x) + 2 <= half and math.abs(z) + 2 <= depth, "cell outside plot")
		end
		-- Build area must not reach the garden tiles.
		local gardenRight = Config.map.garden.originX
			+ (Config.map.garden.columns - 1) * Config.map.garden.tileSpacing
			+ Config.map.garden.tileSize / 2
		local x0 = BuildRules.localCenter(Config, 0, 0, 0, "cube")
		assert(x0 - Config.build.cell / 2 > gardenRight, "build area overlaps the garden")
	end)

	test("cells round-trip between positions and keys", function()
		for _, cell in { { 0, 0, 0 }, { 5, 3, 9 }, { 15, 11, 15 } } do
			local lx, ly, lz = BuildRules.localCenter(Config, cell[1], cell[2], cell[3], "slab")
			local x, y, z = BuildRules.cellAt(Config, lx, ly, lz)
			assert(x == cell[1] and y == cell[2] and z == cell[3], "round trip")
			local key = BuildRules.key(x :: number, y :: number, z :: number)
			local px, py, pz = BuildRules.parse(key)
			assert(px == x and py == y and pz == z, "parse")
		end
		assert(BuildRules.cellAt(Config, 1000, 1, 0) == nil, "outside")
		assert(BuildRules.parse("1,2") == nil, "bad key")
		-- Slabs rest on the floor of their cell.
		local _, cubeY = BuildRules.localCenter(Config, 0, 0, 0, "cube")
		local _, slabY = BuildRules.localCenter(Config, 0, 0, 0, "slab")
		assert(cubeY - 2 == slabY - 1, "same bottom")
	end)

	test("placement checks block, bounds, overlap, stock and limit", function()
		local build = {}
		local blocks = { wood_plank = 2 }
		assert(
			BuildRules.placeError(Config, build, blocks, 1, 0, 1, "wood_plank", "cube", 0) == nil,
			"ok"
		)
		build[BuildRules.key(1, 0, 1)] = { b = "wood_plank", s = "cube", r = 0 }
		assert(
			BuildRules.placeError(Config, build, blocks, 1, 0, 1, "wood_plank", "cube", 0),
			"overlap"
		)
		assert(
			BuildRules.placeError(Config, build, blocks, 16, 0, 1, "wood_plank", "cube", 0),
			"bounds"
		)
		assert(
			BuildRules.placeError(Config, build, blocks, 0, 0, 0, "glass", "cube", 0),
			"no stock"
		)
		assert(BuildRules.placeError(Config, build, blocks, 0, 0, 0, "nope", "cube", 0), "unknown")
		assert(
			BuildRules.placeError(Config, build, blocks, 0, 0, 0, "wood_plank", "cube", 4),
			"rotation"
		)
		assert(
			BuildRules.placeError(Config, build, blocks, 0.5, 0, 0, "wood_plank", "cube", 0),
			"fraction"
		)
		local full = {}
		for index = 1, Config.build.maxBlocks do
			full[`k{index}`] = { b = "wood_plank", s = "cube", r = 0 }
		end
		assert(
			BuildRules.placeError(Config, full, blocks, 0, 0, 0, "wood_plank", "cube", 0),
			"limit"
		)
	end)

	test("every block kind is sold or has a source", function()
		for id, block in Config.blocks do
			assert(block.name and block.color and block.material, `{id} incomplete`)
			if block.price then
				assert(block.pack and block.pack > 0, `{id} pack`)
			end
		end
		for _, shape in Config.shapeOrder do
			assert(Config.shapes[shape], `shape {shape}`)
		end
	end)
end
