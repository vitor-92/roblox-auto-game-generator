--!nocheck
-- Daily aggregate metrics in the portfolio's format, read from outside the game
-- with `scripts/metrics.ps1 05-hortigang` and by the management platform.
--
-- Same records as the shared `Metrics` module (shared/src/Metrics): DataStore
-- "hortigang_metrics_v1", key "<YYYY-MM-DD>/<shard>", merged with the shared Core
-- (mounted at ServerStorage.MetricsCore):
--   sums:   sessions, session_seconds, dau, new_players, d1_return, d7_return,
--           robux, purchase, errors, and one count per event passed to Metrics.add
--           (match_<mode>, match_training, match_tutorial, match_end, match_win,
--           ranked_win / ranked_loss / ranked_draw, purchase_<seeds>)
--   maxes:  ccu
--   errors: server script error message -> count
-- Retention: D1 for day N = d1_return[N] / new_players[N - 1].
-- Nothing is written from Studio (Studio shares the live DataStores).
-- Required only by init.server.luau, so the headless server harness never loads it.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ScriptContext = game:GetService("ScriptContext")
local ServerStorage = game:GetService("ServerStorage")

local Core = require(ServerStorage.MetricsCore)

local GAME_KEY = "hortigang"
local FLUSH_SECONDS = 60
-- firstDay of players who already had a profile when metrics were added: their
-- real first day is unknown, so they never count in the new / D1 / D7 cohorts.
local LEGACY = -1

local Metrics = {}

local store = nil
local pending = {}
local joinedAt = {}
local lastRoom = {} -- player -> room id of the last match counted

local function batchFor(time)
	local day = Core.dayKey(time)
	local batch = pending[day]
	if not batch then
		batch = Core.newBatch()
		pending[day] = batch
	end
	return batch
end

-- Counts an event (or adds `value` to a running total).
function Metrics.add(name, value)
	local sums = batchFor(os.time()).sums
	sums[name] = (sums[name] or 0) + (value or 1)
end

function Metrics.max(name, value)
	local maxes = batchFor(os.time()).maxes
	maxes[name] = math.max(maxes[name] or value, value)
end

-- A credited Robux purchase: counts it and adds the Robux actually spent.
function Metrics.purchase(robux, seeds)
	Metrics.add("purchase")
	if type(robux) == "number" and robux > 0 then
		Metrics.add("robux", robux)
	end
	if type(seeds) == "number" then
		Metrics.add("purchase_" .. seeds)
	end
end

-- Watches every server -> client message for the match funnel. A player gets
-- "welcome" again on reconnect or team switch, so a match counts once per room.
function Metrics.message(player, message)
	if type(message) ~= "table" then
		return
	end
	local kind = message.t
	if kind == "welcome" then
		if lastRoom[player] == message.roomId then
			return
		end
		lastRoom[player] = message.roomId
		if message.tutorial then
			Metrics.add("match_tutorial")
		elseif message.training then
			Metrics.add("match_training")
		else
			Metrics.add("match_" .. tostring(message.mode))
		end
	elseif kind == "progress" and type(message.reward) == "table" then
		Metrics.add("match_end")
		if message.reward.won then
			Metrics.add("match_win")
		end
	elseif kind == "ranked" and type(message.result) == "table" then
		Metrics.add("ranked_" .. tostring(message.result.outcome))
	end
end

local function addError(message)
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
	local batches = pending
	pending = {}
	local shard = Core.shard(game.JobId)
	for day, batch in batches do
		if Core.isEmpty(batch) then
			continue
		end
		local ok, err = pcall(function()
			store:UpdateAsync(`{day}/{shard}`, function(record)
				return Core.merge(record, batch)
			end)
		end)
		if not ok then
			warn("[Metrics] flush failed", err)
			pending[day] = Core.merge(pending[day], batch) -- retry next flush
		end
	end
end

local function endSession(player)
	lastRoom[player] = nil
	local start = joinedAt[player]
	if start then
		joinedAt[player] = nil
		Metrics.add("session_seconds", os.time() - start)
	end
end

-- Counts the player once per day, and in the new / D1 / D7 cohorts by first day.
-- `info.isNew`: no stored profile existed. `info.readOnly`: the stored profile could
-- not be read, so nothing written to meta would be saved.
local function onLoaded(_player, data, info)
	local meta = data.meta
	local today = Core.dayNumber(os.time())
	if info.readOnly then
		Metrics.add("dau")
		return
	end
	if type(meta.firstDay) ~= "number" then
		meta.firstDay = if info.isNew then today else LEGACY
	end
	if meta.metricsDay == today then
		return -- already counted today, maybe on another server
	end
	meta.metricsDay = today
	Metrics.add("dau")
	if meta.firstDay == LEGACY then
		return
	end
	local age = today - meta.firstDay
	if age == 0 then
		Metrics.add("new_players")
	elseif age == 1 then
		Metrics.add("d1_return")
	elseif age == 7 then
		Metrics.add("d7_return")
	end
end

local function onJoin(player)
	joinedAt[player] = os.time()
	Metrics.add("sessions")
	Metrics.max("ccu", #Players:GetPlayers())
end

-- `Profiles` is passed in to keep this module free of server requires.
function Metrics.init(Profiles)
	if not RunService:IsStudio() then
		local ok, result = pcall(function()
			return DataStoreService:GetDataStore(GAME_KEY .. "_metrics_v1")
		end)
		store = if ok then result else nil
	end

	Players.PlayerAdded:Connect(onJoin)
	Players.PlayerRemoving:Connect(endSession)
	for _, player in Players:GetPlayers() do
		onJoin(player)
	end
	Profiles.onLoaded(function(player, data, info)
		onLoaded(player, data, info)
		Profiles.markDirty(player)
	end)

	ScriptContext.Error:Connect(function(message)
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
