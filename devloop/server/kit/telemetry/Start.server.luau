--!strict
-- Starts PilotBlox telemetry when the game's server starts.
--
-- The token is never in the game's code or files: it comes from the
-- experience's Secrets (Creator Hub > your experience > Secrets, name
-- "pilotblox_telemetry"), or, for a test in Studio, from the attribute
-- "PilotBloxTelemetryToken" on ServerStorage. Both stay on the server.

local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")

local Telemetry = require(script.Parent.Telemetry)

local URL = "{{INGEST_URL}}"

local function token(): any
	local ok, secret = pcall(function()
		return HttpService:GetSecret("pilotblox_telemetry")
	end)
	if ok and secret then
		return secret -- sent as is; a Secret cannot be read
	end
	local attribute = ServerStorage:GetAttribute("PilotBloxTelemetryToken")
	if typeof(attribute) == "string" and attribute ~= "" then
		return attribute
	end
	return nil
end

local value = token()
if value then
	Telemetry.start({
		url = URL,
		token = value,
		sendFromStudio = ServerStorage:GetAttribute("PilotBloxTelemetryToken") ~= nil,
	})
else
	warn('[PilotBlox] telemetry is off: add the token as the Secret "pilotblox_telemetry"')
end
