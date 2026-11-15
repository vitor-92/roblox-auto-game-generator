local Core = require("../shared/src/Metrics/Core")

return function(test: (name: string, body: () -> ()) -> ())
	test("dayKey and dayNumber use UTC days", function()
		assert(Core.dayKey(0) == "1970-01-01", "epoch day wrong")
		assert(Core.dayKey(86399) == "1970-01-01", "end of day wrong")
		assert(Core.dayKey(86400) == "1970-01-02", "next day wrong")
		assert(Core.dayNumber(86399) == 0 and Core.dayNumber(86400) == 1, "day number wrong")
	end)

	test("shard is stable and within range", function()
		assert(Core.shard("") == 0, "empty job id shard wrong")
		local shard = Core.shard("6f1c2a3b-0000-4000-8000-1234567890ab")
		assert(shard >= 0 and shard < Core.SHARDS, "shard out of range")
		assert(Core.shard("6f1c2a3b-0000-4000-8000-1234567890ab") == shard, "shard not stable")
	end)

	test("merge sums, keeps maxima and does not mutate inputs", function()
		local record = { sums = { sessions = 3 }, maxes = { ccu = 10 }, errors = { boom = 1 } }
		local batch =
			{ sums = { sessions = 2, dau = 1 }, maxes = { ccu = 7 }, errors = { boom = 2 } }
		local merged = Core.merge(record, batch)
		assert(merged.sums.sessions == 5 and merged.sums.dau == 1, "sums wrong")
		assert(merged.maxes.ccu == 10, "max wrong")
		assert(merged.errors.boom == 3, "errors wrong")
		assert(record.sums.sessions == 3 and batch.sums.sessions == 2, "inputs mutated")
	end)

	test("merge into nothing copies the batch", function()
		local merged = Core.merge(nil, { sums = { a = 1 }, maxes = { ccu = 4 }, errors = {} })
		assert(merged.sums.a == 1 and merged.maxes.ccu == 4, "batch not copied")
	end)

	test("merge caps new keys but still adds to existing ones", function()
		local record = Core.newBatch()
		for index = 1, Core.MAX_KEYS do
			record.sums["k" .. index] = 1
		end
		local merged = Core.merge(record, { sums = { k1 = 1, extra = 1 }, maxes = {}, errors = {} })
		assert(merged.sums.k1 == 2, "existing key not updated at cap")
		assert(merged.sums.extra == nil, "new key added past cap")
	end)

	test("errorKey groups messages that differ only by line number", function()
		local a = Core.errorKey("ServerScriptService.Main:12: attempt to index nil")
		local b = Core.errorKey("ServerScriptService.Main:48: attempt to index nil")
		assert(a == b, "line numbers not normalized")
		assert(#Core.errorKey(string.rep("x", 500)) == Core.ERROR_LENGTH, "error key not truncated")
	end)
end
