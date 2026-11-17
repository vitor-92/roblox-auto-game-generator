-- Portfolio metrics module, headless: `lune run tests/server/metrics`
-- Loads src/server/Metrics.luau with mocked Roblox services and the shared Core, then
-- checks cohorts (new, legacy, D1, D7, read-only), the match funnel, purchases and the
-- record written to the DataStore on shutdown.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local failures = 0
local function check(label, actual, expected)
	if actual ~= expected then
		failures += 1
		print(`FAIL {label}: expected {tostring(expected)}, got {tostring(actual)}`)
	end
end

local function signal()
	local handlers = {}
	return {
		Connect = function(_, fn)
			table.insert(handlers, fn)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...)
			for _, fn in handlers do
				fn(...)
			end
		end,
	}
end

local Core = luau.load(fs.readFile("../../shared/src/Metrics/Core.luau"), { debugName = "Core" })()

local records = {}
local store = {
	UpdateAsync = function(_, key, transform)
		records[key] = transform(records[key])
	end,
}

local playerList = {}
local Players = { PlayerAdded = signal(), PlayerRemoving = signal() }
function Players:GetPlayers()
	return playerList
end

local closeHandlers = {}
local services = {
	DataStoreService = {
		GetDataStore = function(_, name)
			check("store name", name, "hortigang_metrics_v1")
			return store
		end,
	},
	Players = Players,
	RunService = {
		IsStudio = function()
			return false
		end,
	},
	ScriptContext = { Error = signal() },
	ServerStorage = { MetricsCore = Core },
}
local game = {
	JobId = "job-1",
	GetService = function(_, name)
		return assert(services[name], "mock service missing: " .. name)
	end,
	BindToClose = function(_, fn)
		table.insert(closeHandlers, fn)
	end,
}

local Metrics = luau.load(fs.readFile("src/server/Metrics.luau"), {
	debugName = "Metrics",
	environment = {
		game = game,
		warn = print,
		-- The flush loop never runs here; flushing happens through BindToClose.
		task = { spawn = function() end, wait = function() end },
		require = function(module)
			return module
		end,
	},
})()

local loaded
local dirty = 0
local Profiles = {
	onLoaded = function(fn)
		loaded = fn
	end,
	markDirty = function()
		dirty += 1
	end,
}
Metrics.init(Profiles)

local today = Core.dayNumber(os.time())
local function profile(meta)
	return { profile = {}, meta = meta }
end

-- New player.
local fresh = profile({})
loaded({}, fresh, { isNew = true, readOnly = false })
check("new firstDay", fresh.meta.firstDay, today)
check("new metricsDay", fresh.meta.metricsDay, today)
-- Same player again today (another server): not counted twice.
loaded({}, fresh, { isNew = false, readOnly = false })
-- Player who had a profile before metrics existed.
local legacy = profile({})
loaded({}, legacy, { isNew = false, readOnly = false })
check("legacy firstDay", legacy.meta.firstDay, -1)
-- Returning cohorts.
loaded({}, profile({ firstDay = today - 1 }), { isNew = false, readOnly = false })
loaded({}, profile({ firstDay = today - 7 }), { isNew = false, readOnly = false })
-- Unreadable profile: counted as active, meta left alone.
local unreadable = profile({})
loaded({}, unreadable, { isNew = false, readOnly = true })
check("read-only firstDay", unreadable.meta.firstDay, nil)
check("markDirty per load", dirty, 6)

-- Match funnel: the same room twice (reconnect) counts once.
local p1, p2 = {}, {}
Metrics.message(p1, { t = "welcome", roomId = 1, mode = "potato" })
Metrics.message(p1, { t = "welcome", roomId = 1, mode = "potato" })
Metrics.message(p2, { t = "welcome", roomId = 1, mode = "potato" })
Metrics.message(p1, { t = "welcome", roomId = 2, mode = "hill", training = true })
Metrics.message(p2, { t = "welcome", roomId = 3, mode = "food-fight", tutorial = true })
Metrics.message(p1, { t = "progress", reward = { won = true } })
Metrics.message(p2, { t = "progress", reward = { won = false } })
Metrics.message(p1, { t = "ranked", result = { outcome = "win" } })
Metrics.message(p1, { t = "snapshot" })
Metrics.message(p1, "not a table")

-- Purchases.
Metrics.purchase(400, 500)
Metrics.purchase(nil, 100)

-- Sessions and peak players.
playerList = { p1, p2 }
Players.PlayerAdded:Fire(p1)
Players.PlayerAdded:Fire(p2)

services.ScriptContext.Error:Fire("Workspace.Script:12: boom")

for _, fn in closeHandlers do
	fn()
end

local record = records[`{Core.dayKey(os.time())}/{Core.shard("job-1")}`]
if not record then
	print("FAIL no record written")
	process.exit(1)
end
local sums = record.sums
local expected = {
	dau = 5,
	new_players = 1,
	d1_return = 1,
	d7_return = 1,
	match_potato = 2,
	match_training = 1,
	match_tutorial = 1,
	match_end = 2,
	match_win = 1,
	ranked_win = 1,
	purchase = 2,
	robux = 400,
	purchase_500 = 1,
	purchase_100 = 1,
	sessions = 2,
	errors = 1,
}
for name, value in expected do
	check("sums." .. name, sums[name], value)
end
check("maxes.ccu", record.maxes.ccu, 2)
check("session_seconds counted", type(sums.session_seconds), "number")

if failures > 0 then
	print(`{failures} metrics check(s) failed`)
	process.exit(1)
end
print("metrics: all checks passed")
