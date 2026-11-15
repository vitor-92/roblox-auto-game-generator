--!strict
-- Global leaderboards on OrderedDataStore, split by period (day, week or
-- all time). Only a player's best score per period is kept.
--
-- Usage (server):
--   local daily = Leaderboard.new({ name = "dailytower_time_v1", period = "day", ascending = true })
--   daily:submit(player, timeMs) -- integers only; lower wins when ascending
--   daily:onRefresh(function(entries) ... end)
--
-- Clients receive the current top list on the "Board_<name>" remote when
-- they join and after every refresh: { { rank, userId, name, value } }.
-- Paid advantages must never reach submit (see portfolio/PLAN.md).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Core = require(script.Core)
local Net = require(script.Parent.Net)

export type Entry = { rank: number, userId: number, name: string, value: number }
export type Options = {
	name: string, -- "<game>_<board>_v<n>"
	period: Core.Period,
	ascending: boolean?, -- true when lower is better (times)
	size: number?, -- entries kept in the top list
	refreshSeconds: number?,
}

local DEFAULT_SIZE = 50
local DEFAULT_REFRESH_SECONDS = 60

local Leaderboard = {}
Leaderboard.__index = Leaderboard

export type Board = typeof(setmetatable(
	{} :: {
		options: Options,
		remote: string,
		entries: { Entry },
		best: { [number]: number }, -- userId -> best this period, as known here
		bestPeriod: string,
		listeners: { (entries: { Entry }) -> () },
	},
	Leaderboard
))

local nameCache: { [number]: string } = {}

local function nameOf(userId: number): string
	local cached = nameCache[userId]
	if cached then
		return cached
	end
	local player = Players:GetPlayerByUserId(userId)
	local result = "Player"
	if player then
		result = player.Name
	else
		local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		if ok and typeof(name) == "string" then
			result = name
		end
	end
	nameCache[userId] = result
	return result
end

local function storeFor(board: Board): OrderedDataStore
	local scope = Core.periodKey(board.options.period, os.time())
	return DataStoreService:GetOrderedDataStore(board.options.name, scope)
end

function Leaderboard.new(options: Options): Board
	assert(
		string.match(options.name, "^%l[%l%d]*_[%l%d_]+_v%d+$"),
		`Invalid board name "{options.name}"`
	)
	local self = setmetatable({
		options = options,
		remote = "Board_" .. options.name,
		entries = {},
		best = {},
		bestPeriod = Core.periodKey(options.period, os.time()),
		listeners = {},
	}, Leaderboard)

	Net.declare(self.remote)
	Players.PlayerAdded:Connect(function(player)
		Net.fire(player, self.remote, self.entries)
	end)

	task.spawn(function()
		while true do
			self:refresh()
			task.wait(options.refreshSeconds or DEFAULT_REFRESH_SECONDS)
		end
	end)
	return self
end

-- Records a score if it beats the player's best for the current period.
-- Returns immediately; the write happens in the background.
function Leaderboard.submit(self: Board, player: Player, value: number)
	assert(Core.isValidScore(value), "Leaderboard scores must be integers")
	local ascending = self.options.ascending == true

	local period = Core.periodKey(self.options.period, os.time())
	if period ~= self.bestPeriod then
		self.best = {}
		self.bestPeriod = period
	end
	if not Core.isBetter(value, self.best[player.UserId], ascending) then
		return
	end
	self.best[player.UserId] = value

	task.spawn(function()
		local ok, err = pcall(function()
			storeFor(self):UpdateAsync(tostring(player.UserId), function(current: number?): number?
				if Core.isBetter(value, current, ascending) then
					return value
				end
				return nil -- stored score is better; keep it
			end)
		end)
		if not ok then
			warn("[Leaderboard] submit failed", self.options.name, err)
			self.best[player.UserId] = nil -- allow the next submit to retry
		end
	end)
end

function Leaderboard.refresh(self: Board)
	local ok, result = pcall(function()
		local pages = storeFor(self):GetSortedAsync(
			self.options.ascending == true,
			self.options.size or DEFAULT_SIZE
		)
		return pages:GetCurrentPage()
	end)
	if not ok then
		warn("[Leaderboard] refresh failed", self.options.name, result)
		return
	end

	local entries: { Entry } = {}
	for rank, item in result do
		local userId = tonumber(item.key)
		if userId then
			table.insert(
				entries,
				{ rank = rank, userId = userId, name = nameOf(userId), value = item.value }
			)
		end
	end
	self.entries = entries
	Net.fireAll(self.remote, entries)
	for _, listener in self.listeners do
		task.spawn(listener, entries)
	end
end

function Leaderboard.top(self: Board): { Entry }
	return self.entries
end

function Leaderboard.onRefresh(self: Board, callback: (entries: { Entry }) -> ())
	table.insert(self.listeners, callback)
end

-- Seconds until the board resets, or nil for all-time boards.
function Leaderboard.secondsLeft(self: Board): number?
	return Core.secondsLeft(self.options.period, os.time())
end

return Leaderboard
