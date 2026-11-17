-- Daily aggregate metrics in the portfolio's format, read from outside the game
-- with `scripts/metrics.ps1 04-nonsenseauto` and by the management platform.
--
-- Same records as the shared `Metrics` module (shared/src/Metrics): DataStore
-- "nonsenseauto_metrics_v1", key "<YYYY-MM-DD>/<shard>", merged with the shared Core:
--   sums:   sessions, session_seconds, dau, new_players, d1_return, d7_return,
--           robux, purchase, errors, and one count per event passed to Metrics.add
--   maxes:  ccu
--   errors: server script error message -> count
-- Retention: D1 for day N = d1_return[N] / new_players[N - 1].
-- Nothing is written from Studio (Studio shares the live DataStores).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ScriptContext = game:GetService("ScriptContext")
local ServerStorage = game:GetService("ServerStorage")

local Core = require(ServerStorage.MetricsCore)
local PlayerData = require(script.Parent.PlayerData)

local GAME_KEY = "nonsenseauto"
local FLUSH_SECONDS = 60
-- firstDay value for players who already had a save when metrics were added:
-- their real first day is unknown, so they never count as new or returning cohorts.
local LEGACY = -1

local Metrics = {}

local store: DataStore? = nil
local pending: { [string]: any } = {}
local joinedAt: { [Player]: number } = {}

local function batchFor(time: number)
	local day = Core.dayKey(time)
	local batch = pending[day]
	if not batch then
		batch = Core.newBatch()
		pending[day] = batch
	end
	return batch
end

-- Counts an event (or adds `value` to a running total).
function Metrics.add(name: string, value: number?)
	local sums = batchFor(os.time()).sums
	sums[name] = (sums[name] or 0) + (value or 1)
end

function Metrics.max(name: string, value: number)
	local maxes = batchFor(os.time()).maxes
	maxes[name] = math.max(maxes[name] or value, value)
end

-- A Robux purchase: counts it and adds the Robux actually spent.
function Metrics.purchase(robux: number?)
	Metrics.add("purchase")
	if robux and robux > 0 then
		Metrics.add("robux", robux)
	end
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
			dataStore:UpdateAsync(`{day}/{shard}`, function(record)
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

-- Counts the player once per day, and in the new / D1 / D7 cohorts by first day.
local function onLoaded(_player: Player, data: PlayerData.Data)
	local today = Core.dayNumber(os.time())
	if data.firstDay == 0 then
		-- A save that has never been written has lastOnline = 0: a brand-new player.
		data.firstDay = if data.lastOnline == 0 then today else LEGACY
	end
	if data.metricsDay == today then
		return -- already counted today, maybe on another server
	end
	data.metricsDay = today
	Metrics.add("dau")
	if data.firstDay == LEGACY then
		return
	end
	local age = today - data.firstDay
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

function Metrics.init()
	if not RunService:IsStudio() then
		store = DataStoreService:GetDataStore(GAME_KEY .. "_metrics_v1")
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

	task.spawn(function()
		while true do
			task.wait(FLUSH_SECONDS)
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
