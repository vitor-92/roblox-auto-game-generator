local Catalog = require("../shared/src/Monetization/Catalog")

local function noop() end

return function(test: (name: string, body: () -> ()) -> ())
	test("indexes products and passes by id", function()
		local catalog = Catalog.build({
			products = { coins = { id = 11, grant = noop } },
			passes = { vip = { id = 22 } },
		})
		assert(catalog.productsById[11] == "coins", "product not indexed")
		assert(catalog.passesById[22] == "vip", "pass not indexed")
		assert(#catalog.missing == 0, "nothing should be missing")
	end)

	test("lists entries with id 0 as missing instead of indexing them", function()
		local catalog = Catalog.build({
			products = { skip = { id = 0, grant = noop } },
			passes = { vip = { id = 0 } },
		})
		assert(next(catalog.productsById) == nil, "placeholder product indexed")
		assert(
			catalog.missing[1] == "pass:vip" and catalog.missing[2] == "product:skip",
			"missing list wrong"
		)
	end)

	test("rejects duplicate ids", function()
		local ok = pcall(Catalog.build, {
			products = { a = { id = 5, grant = noop }, b = { id = 5, grant = noop } },
		})
		assert(not ok, "duplicate id accepted")
	end)

	test("rejects invalid ids", function()
		assert(not pcall(Catalog.build, { passes = { vip = { id = -1 } } }), "negative id accepted")
		assert(
			not pcall(Catalog.build, { passes = { vip = { id = 1.5 } } }),
			"fractional id accepted"
		)
	end)
end
