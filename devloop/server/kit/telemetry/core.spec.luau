--!strict
-- lune run kit/telemetry/core.spec (from devloop/server): the counting and
-- dropping rules of the PilotBlox telemetry module.
local Core = require("./Core")

local failures = 0
local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print("FAIL " .. name)
	end
end

-- Grouping: sums add, maxes keep the highest, names cleaned, errors by first line.
do
	local b = Core.newBatch()
	Core.add(b, "bait_bought")
	Core.add(b, "bait_bought")
	Core.add(b, "Coins Spent", 25)
	Core.max(b, "players_max", 3)
	Core.max(b, "players_max", 2)
	Core.addError(b, "Workspace.Fish:12: attempt to index nil\nstack line")
	Core.addError(b, "Workspace.Fish:12: attempt to index nil\nother stack")
	check("sums add", b.sums.bait_bought == 2)
	check("names cleaned", b.sums.coins_spent == 25)
	check("max keeps highest", b.maxes.players_max == 3)
	check("errors grouped by first line", b.errors["Workspace.Fish:12: attempt to index nil"] == 2)
	check("errors counted", b.sums.errors == 2)
	check(
		"bad name skipped",
		(function()
			Core.add(b, "")
			return b.sums[""] == nil
		end)()
	)
end

-- Caps: no more than MAX_KEYS names.
do
	local b = Core.newBatch()
	for i = 1, Core.MAX_KEYS + 10 do
		Core.add(b, "k" .. i)
	end
	local n = 0
	for _ in b.sums do
		n += 1
	end
	check("keys capped", n == Core.MAX_KEYS)
end

-- Sending: taken batches leave; a failed one is retried once (with what was
-- counted meanwhile), then dropped.
do
	local pending: { [string]: Core.Pending } = {}
	local first: Core.Pending = { batch = Core.newBatch(), attempts = 0 }
	Core.add(first.batch, "sessions", 3)
	pending["2026-11-20"] = first

	local list = Core.takeAll(pending)
	check("one day to send", #list == 1 and list[1].day == "2026-11-20")
	-- Counted while the request was out:
	local meanwhile: Core.Pending = { batch = Core.newBatch(), attempts = 0 }
	Core.add(meanwhile.batch, "sessions", 1)
	pending["2026-11-20"] = meanwhile

	check("failed batch kept", Core.settle(pending, "2026-11-20", first, false) == false)
	local retry = pending["2026-11-20"]
	check(
		"retry merges both",
		retry ~= nil and retry.batch.sums.sessions == 4 and retry.attempts == 1
	)

	check("second failure drops", Core.settle(pending, "2026-11-20", retry, false) == true)
	check("dropped day is gone", pending["2026-11-20"] == nil)

	local ok: Core.Pending = { batch = Core.newBatch(), attempts = 0 }
	Core.add(ok.batch, "sessions")
	pending["2026-11-21"] = ok
	check(
		"delivered batch leaves",
		Core.settle(pending, "2026-11-21", ok, true) == false and pending["2026-11-21"] == nil
	)
end

-- Old days are dropped first when too many wait.
do
	local pending: { [string]: Core.Pending } = {}
	for d = 10, 14 do
		local entry: Core.Pending = { batch = Core.newBatch(), attempts = 0 }
		Core.add(entry.batch, "sessions")
		pending["2026-11-" .. d] = entry
	end
	Core.trim(pending)
	check(
		"keeps the newest days",
		pending["2026-11-14"] ~= nil
			and pending["2026-11-12"] ~= nil
			and pending["2026-11-11"] == nil
	)
	local list = Core.takeAll(pending)
	check("oldest first", #list == Core.MAX_DAYS and list[1].day == "2026-11-12")
end

-- Players: one count a day, new players and returns, without sending who.
do
	local day0 = 20_000 * 86400 + 3600
	local counters, meta = Core.visit(nil, day0)
	check("first visit is new", table.concat(counters, ",") == "dau,new_players" and meta ~= nil)
	local again = Core.visit(meta, day0 + 600)
	check("counted once a day", #again == 0)
	local d1, meta1 = Core.visit(meta, day0 + 86400)
	check(
		"next day is D1",
		table.concat(d1, ",") == "dau,d1_return" and meta1 ~= nil and meta1.created == 20_000
	)
	local d3 = Core.visit(meta1, day0 + 3 * 86400)
	check("day 3 is only dau", table.concat(d3, ",") == "dau")
	local d7 = Core.visit({ created = 20_000, lastDay = 20_003 }, day0 + 7 * 86400)
	check("day 7 is D7", table.concat(d7, ",") == "dau,d7_return")
end

check(
	"funnel key",
	Core.funnelKey("Tutorial", 2, "First Catch") == "funnel__tutorial__02_first_catch"
)

check("day key is UTC", Core.dayKey(1795132800) == "2026-11-20")

if failures > 0 then
	error(`{failures} check(s) failed`)
end
print("telemetry core: all checks passed")
