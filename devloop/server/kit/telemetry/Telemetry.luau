--!strict
-- PilotBlox telemetry for this game (server only). Counts daily aggregates and
-- sends them to PilotBlox about once a minute; if PilotBlox does not answer, the
-- batch is tried once more and then dropped. Sending runs in its own thread,
-- so the game never waits for it, and nothing is sent from Studio unless
-- `sendFromStudio` is on.
--
-- Usage, from any server script:
--   local Telemetry = require(path.to.PilotBlox.Telemetry)
--   Telemetry.event("bait_bought")          -- counts one
--   Telemetry.event("coins_spent", 25)      -- adds 25
--   Telemetry.max("best_streak", 7)
--
--   Telemetry.purchase(productId, robux)    -- in ProcessReceipt
--   Telemetry.funnelStep("tutorial", 2, "first_catch")
--
-- Counted for you: sessions, session_seconds, players_max (most players in
-- one server), players per day (dau, new_players, d1_return, d7_return) and
-- script errors per place version.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ScriptContext = game:GetService("ScriptContext")

local Core = require(script.Parent.Core)

export type Config = {
	url: string,
	-- A string (Studio test) or the experience Secret (live): a Secret cannot
	-- be read, only prefixed and sent as a header.
	token: any,
	flushSeconds: number?,
	sendFromStudio: boolean?,
}

local Telemetry = {}

local pending: { [string]: Core.Pending } = {}
local joinedAt: { [Player]: number } = {}
local config: Config? = nil

local function current(): Core.Batch
	local day = Core.dayKey(os.time())
	local entry = pending[day]
	if not entry then
		entry = { batch = Core.newBatch(), attempts = 0 }
		pending[day] = entry
		Core.trim(pending)
	end
	return entry.batch
end

function Telemetry.event(name: string, value: number?)
	Core.add(current(), name, value)
end

function Telemetry.max(name: string, value: number)
	Core.max(current(), name, value)
end

-- A developer product sale: total Robux and Robux per product.
function Telemetry.purchase(productId: number, robux: number)
	Telemetry.event("robux", robux)
	Telemetry.event("robux_p" .. tostring(productId), robux)
end

-- A step of a funnel (for example tutorial 1 "start", 2 "first_catch", 3 "sell").
function Telemetry.funnelStep(funnel: string, index: number, step: string)
	Telemetry.event(Core.funnelKey(funnel, index, step))
end

-- Counts the player for today (players, new players, D1 and D7 returns). The
-- player's days stay in this game's DataStore; never sent.
local function countVisit(player: Player)
	local ok, err = pcall(function()
		local store = DataStoreService:GetDataStore("PilotBloxTelemetry_v1")
		local counters: { string } = {}
		store:UpdateAsync(tostring(player.UserId), function(meta: Core.PlayerMeta?)
			local add, nextMeta = Core.visit(meta, os.time())
			counters = add
			return nextMeta
		end)
		for _, name in counters do
			Telemetry.event(name)
		end
	end)
	if not ok then
		warn("[PilotBlox] could not count the player's day:", err)
	end
end

local function send(cfg: Config, day: string, batch: Core.Batch): boolean
	local ok, response = pcall(function()
		return HttpService:RequestAsync({
			Url = cfg.url,
			Method = "POST",
			Headers = {
				["Content-Type"] = "application/json",
				Authorization = if typeof(cfg.token) == "string"
					then "Bearer " .. cfg.token
					else cfg.token:AddPrefix("Bearer "),
			},
			Body = HttpService:JSONEncode({ day = day, batch = batch }),
		})
	end)
	-- 4xx other than 429 will not get better with a retry: the batch is dropped.
	if
		ok
		and (
			response.Success
			or (
				response.StatusCode >= 400
				and response.StatusCode < 500
				and response.StatusCode ~= 429
			)
		)
	then
		if not response.Success then
			warn(
				"[PilotBlox] telemetry refused:",
				response.StatusCode,
				string.sub(response.Body, 1, 120)
			)
		end
		return true
	end
	return false
end

local function flush()
	local cfg = config
	if not cfg then
		return
	end
	for _, item in Core.takeAll(pending) do
		local delivered = send(cfg, item.day, item.entry.batch)
		Core.settle(pending, item.day, item.entry, delivered)
	end
end

-- Starts counting and sending. Call once, from a server Script.
function Telemetry.start(cfg: Config)
	assert(RunService:IsServer(), "PilotBlox telemetry runs on the server only")
	assert(config == nil, "Telemetry.start called twice")
	config = cfg
	if RunService:IsStudio() and not cfg.sendFromStudio then
		config = nil -- count nothing in Studio by default
		return
	end

	Players.PlayerAdded:Connect(function(player)
		joinedAt[player] = os.time()
		Telemetry.event("sessions")
		-- Per place version too, so PilotBlox can compare a new version with the last one.
		Telemetry.event("sessions_v" .. tostring(game.PlaceVersion))
		Telemetry.max("players_max", #Players:GetPlayers())
		task.spawn(countVisit, player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local start = joinedAt[player]
		joinedAt[player] = nil
		if start then
			Telemetry.event("session_seconds", os.time() - start)
			Telemetry.event("session_seconds_v" .. tostring(game.PlaceVersion), os.time() - start)
		end
	end)
	ScriptContext.Error:Connect(function(message)
		Core.addError(current(), message)
		Telemetry.event("errors_v" .. tostring(game.PlaceVersion))
	end)

	task.spawn(function()
		while true do
			task.wait(cfg.flushSeconds or 60)
			flush()
		end
	end)
	game:BindToClose(function()
		for player, start in joinedAt do
			Telemetry.event("session_seconds", os.time() - start)
			Telemetry.event("session_seconds_v" .. tostring(game.PlaceVersion), os.time() - start)
			joinedAt[player] = nil
		end
		flush()
	end)
end

-- For tests and the PilotBlox check: sends what is counted right now.
function Telemetry.flushNow()
	flush()
end

return Telemetry
