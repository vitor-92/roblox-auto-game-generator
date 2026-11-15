--!strict
-- Daily aggregate metrics, readable from outside the game through Open Cloud
-- (`scripts/metrics.ps1`). This is how the orchestrator sees each game.
--
-- Usage (server, after PlayerData.start):
--   Metrics.start({ game = "dailytower" })
--
-- Writes to DataStore "<game>_metrics_v1", key "<YYYY-MM-DD>/<shard>":
--   sums:   sessions, session_seconds, dau, new_players, d1_return,
--           d7_return, robux, errors, and one count per Telemetry event
--   maxes:  ccu
--   errors: server script error message -> count
-- Retention: D1 for day N = d1_return[N] / new_players[N - 1].
-- Nothing is written from Studio, so testing never pollutes the numbers.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ScriptContext = game:GetService("ScriptContext")

local Core = require(script.Core)
local PlayerData = require(script.Parent.PlayerData)

export type Config = { game: string, flushSeconds: number? }

local DEFAULT_FLUSH_SECONDS = 60

local Metrics = {}

local store: DataStore? = nil
local pending: { [string]: Core.Batch } = {}
local joinedAt: { [Player]: number } = {}
local started = false

local function batchFor(time: number): Core.Batch
	local day = Core.dayKey(time)
	local batch = pending[day]
	if not batch then
		batch = Core.newBatch()
		pending[day] = batch
	end
	return batch
end

function Metrics.add(name: string, value: number?)
	local sums = batchFor(os.time()).sums
	sums[name] = (sums[name] or 0) + (value or 1)
end

function Metrics.max(name: string, value: number)
	local maxes = batchFor(os.time()).maxes
	maxes[name] = math.max(maxes[name] or value, value)
end

local function addError(message: string)
	local batch = batchFor(os.time())
	local key = Core.errorKey(message)
	batch.errors[key] = (batch.errors[key] or 0) + 1
	batch.sums.errors = (batch.sums.errors or 0) + 1
end

local function flush()
	if not store then
		pending = {}
		return
	end
	local dataStore = store :: DataStore
	local batches = pending
	pending = {}
	local shard = Core.shard(game.JobId)
	for day, batch in batches do
		if Core.isEmpty(batch) then
			continue
		end
		local ok, err = pcall(function()
			dataStore:UpdateAsync(`{day}/{shard}`, function(record: Core.Batch?): Core.Batch
				return Core.merge(record, batch)
			end)
		end)
		if not ok then
			warn("[Metrics] flush failed", err)
			pending[day] = Core.merge(pending[day], batch) -- retry next flush
		end
	end
end

local function endSession(player: Player)
	local start = joinedAt[player]
	if start then
		joinedAt[player] = nil
		Metrics.add("session_seconds", os.time() - start)
	end
end

local function onLoaded(player: Player)
	local meta = PlayerData.getMeta(player)
	if not meta then
		return
	end
	local today = Core.dayNumber(os.time())
	if meta.lastDay == today then
		return -- already counted today, maybe on another server
	end
	meta.lastDay = today
	Metrics.add("dau")
	local age = today - Core.dayNumber(meta.created)
	if age == 0 then
		Metrics.add("new_players")
	elseif age == 1 then
		Metrics.add("d1_return")
	elseif age == 7 then
		Metrics.add("d7_return")
	end
end

local function onJoin(player: Player)
	joinedAt[player] = os.time()
	Metrics.add("sessions")
	Metrics.max("ccu", #Players:GetPlayers())
end

function Metrics.start(config: Config)
	assert(not started, "Metrics.start called twice")
	assert(string.match(config.game, "^%l[%l%d]*$"), `Invalid game key "{config.game}"`)
	started = true

	if not RunService:IsStudio() then
		store = DataStoreService:GetDataStore(config.game .. "_metrics_v1")
	end

	Players.PlayerAdded:Connect(onJoin)
	Players.PlayerRemoving:Connect(endSession)
	for _, player in Players:GetPlayers() do
		onJoin(player)
	end
	PlayerData.onLoaded(onLoaded)

	ScriptContext.Error:Connect(function(message: string)
		addError(message)
	end)

	local interval = config.flushSeconds or DEFAULT_FLUSH_SECONDS
	task.spawn(function()
		while true do
			task.wait(interval)
			flush()
		end
	end)

	game:BindToClose(function()
		for player in joinedAt do
			endSession(player)
		end
		flush()
	end)
end

return Metrics
