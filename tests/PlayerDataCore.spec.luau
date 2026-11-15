local Core = require("../shared/src/PlayerData/Core")

return function(test: (name: string, body: () -> ()) -> ())
	test("deepCopy produces independent nested tables", function()
		local original = { a = { b = 1 }, list = { 1, 2 } }
		local copy = Core.deepCopy(original)
		copy.a.b = 2
		table.insert(copy.list, 3)
		assert(original.a.b == 1, "nested value changed")
		assert(#original.list == 2, "nested list changed")
	end)

	test("reconcile adds missing keys without overwriting", function()
		local data = { coins = 50, settings = { music = false } }
		local template = { coins = 0, gems = 0, settings = { music = true, sfx = true } }
		Core.reconcile(data, template)
		assert(data.coins == 50, "existing value overwritten")
		assert(data.gems == 0, "missing key not added")
		assert(data.settings.music == false, "nested value overwritten")
		assert(data.settings.sfx == true, "nested missing key not added")
	end)

	test("reconcile copies template tables instead of sharing them", function()
		local template = { owned = {} }
		local data = Core.reconcile({}, template)
		table.insert(data.owned, "x")
		assert(#template.owned == 0, "template mutated through data")
	end)

	test("canAcquire allows free, own and stale locks only", function()
		assert(Core.canAcquire(nil, "a", 1000), "free lock refused")
		assert(Core.canAcquire({ jobId = "a", time = 999 }, "a", 1000), "own lock refused")
		assert(
			not Core.canAcquire({ jobId = "b", time = 990 }, "a", 1000),
			"fresh foreign lock granted"
		)
		assert(Core.canAcquire({ jobId = "b", time = 0 }, "a", 1000), "stale foreign lock refused")
	end)

	test("recordReceipt keeps receipts up to the cap, dropping the oldest", function()
		local receipts = {}
		for index = 1, 5 do
			Core.recordReceipt(receipts, "p" .. index, index, 3)
		end
		assert(receipts.p1 == nil and receipts.p2 == nil, "oldest receipts kept")
		assert(
			receipts.p3 == 3 and receipts.p4 == 4 and receipts.p5 == 5,
			"recent receipts dropped"
		)
	end)

	test("recordReceipt on an existing id refreshes it", function()
		local receipts = { a = 1, b = 2 }
		Core.recordReceipt(receipts, "a", 10, 2)
		assert(receipts.a == 10 and receipts.b == 2, "existing receipt not refreshed")
	end)

	test("store names require game and version", function()
		assert(Core.isValidStoreName("dailytower_v1"), "valid name refused")
		assert(Core.isValidStoreName("meteorrush_v12"), "valid name refused")
		assert(not Core.isValidStoreName("PlayerData"), "unversioned name accepted")
		assert(not Core.isValidStoreName("daily tower_v1"), "name with space accepted")
	end)
end
