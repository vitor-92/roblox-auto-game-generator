--!strict
-- lune run kit/telemetry/demo.check <ingest-url> <token>
-- Sends three days of synthetic but varied batches (today and the two days
-- before), each built with the kit's own Core, to fill a dashboard for a
-- check. Not real players: label what it shows as test data.
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Core = require("./Core")

local url, token = process.args[1], process.args[2]
assert(url and token, "usage: lune run kit/telemetry/demo.check <ingest-url> <token>")

local DAYS = {
	{
		ago = 2,
		players = 40,
		new = 40,
		d1 = 0,
		sessions = 52,
		minutes = 9,
		robux = 120,
		errors = 3,
	},
	{
		ago = 1,
		players = 46,
		new = 30,
		d1 = 14,
		sessions = 61,
		minutes = 11,
		robux = 205,
		errors = 1,
	},
	{
		ago = 0,
		players = 38,
		new = 22,
		d1 = 11,
		sessions = 49,
		minutes = 12,
		robux = 160,
		errors = 0,
	},
}

for _, d in DAYS do
	local b = Core.newBatch()
	Core.add(b, "dau", d.players)
	Core.add(b, "new_players", d.new)
	if d.d1 > 0 then
		Core.add(b, "d1_return", d.d1)
	end
	Core.add(b, "sessions", d.sessions)
	Core.add(b, "session_seconds", d.sessions * d.minutes * 60)
	Core.max(b, "players_max", math.floor(d.players / 6))
	Core.add(b, "robux", d.robux)
	Core.add(b, "robux_p1754399217", math.floor(d.robux * 0.6))
	Core.add(b, "robux_p1754399488", d.robux - math.floor(d.robux * 0.6))
	Core.add(b, Core.funnelKey("tutorial", 1, "cast"), d.new)
	Core.add(b, Core.funnelKey("tutorial", 2, "first_catch"), math.floor(d.new * 0.8))
	Core.add(b, Core.funnelKey("tutorial", 3, "sell_fish"), math.floor(d.new * 0.55))
	Core.add(b, "bait_bought", d.sessions * 2)
	for _ = 1, d.errors do
		Core.addError(b, "ServerScriptService.Fishing:88: attempt to index nil with 'Rod'")
		Core.add(b, "errors_v23")
	end
	local day = Core.dayKey(os.time() - d.ago * 86400)
	local response = net.request({
		url = url,
		method = "POST",
		headers = { ["Content-Type"] = "application/json", Authorization = "Bearer " .. token },
		body = serde.encode("json", { day = day, batch = b }),
	})
	print(day, response.statusCode, response.body)
end
