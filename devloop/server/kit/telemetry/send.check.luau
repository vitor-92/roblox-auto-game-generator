--!strict
-- lune run kit/telemetry/send.check <ingest-url> <token>
-- Sends one batch built by the kit's own Core to a PilotBlox server, the way a
-- game server does (same JSON body and header). Used to check a live server.
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Core = require("./Core")

local url, token = process.args[1], process.args[2]
assert(url and token, "usage: lune run kit/telemetry/send.check <ingest-url> <token>")

local batch = Core.newBatch()
Core.add(batch, "sessions", 2)
Core.add(batch, "session_seconds", 340)
Core.add(batch, "bait_bought")
Core.max(batch, "players_max", 2)
Core.addError(batch, "ServerScriptService.Fishing:42: attempt to index nil with 'Parent'\nstack")

local response = net.request({
	url = url,
	method = "POST",
	headers = { ["Content-Type"] = "application/json", Authorization = "Bearer " .. token },
	body = serde.encode("json", { day = Core.dayKey(os.time()), batch = batch }),
})
print(response.statusCode, response.body)
if not response.ok then
	process.exit(1)
end
