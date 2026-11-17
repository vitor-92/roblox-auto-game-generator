-- Global leaderboards via OrderedDataStore. Results are published as JSON attributes on
-- ReplicatedStorage.Leaderboards; the client renders the boards.
-- Total earned can exceed integer limits, so it is stored as log10(value) * 1e4.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerData = require(script.Parent.PlayerData)

local Leaderboards = {}

local WRITE_INTERVAL = 120
local READ_INTERVAL = 90
local TOP = 10

local boards = {
	TopEarned = {
		store = DataStoreService:GetOrderedDataStore("TopEarned_live1"),
		encode = function(data: PlayerData.Data): number
			return math.floor(math.log10(data.totalEarned + 1) * 1e4)
		end,
		decode = function(value: number): number
			return 10 ^ (value / 1e4)
		end,
	},
	TopRebirths = {
		store = DataStoreService:GetOrderedDataStore("TopRebirths_live1"),
		encode = function(data: PlayerData.Data): number
			return data.rebirths
		end,
		decode = function(value: number): number
			return value
		end,
	},
}

local nameCache: { [number]: string } = {}

local function nameFor(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	local result = if ok and name then name else "?"
	nameCache[userId] = result
	return result
end

local function writeAll()
	-- Snapshot: the loop yields, and players joining/leaving meanwhile would mutate the
	-- live profiles table under the iterator.
	for player, data in table.clone(PlayerData.all()) do
		if not player.Parent then
			continue
		end
		for _, board in boards do
			local value = board.encode(data)
			if value > 0 then
				pcall(board.store.SetAsync, board.store, tostring(player.UserId), value)
			end
		end
		task.wait(0.5)
	end
end

local function readAll(folder: Folder)
	for key, board in boards do
		local ok, pages = pcall(board.store.GetSortedAsync, board.store, false, TOP)
		if ok and pages then
			local entries = {}
			for rank, item in pages:GetCurrentPage() do
				local userId = tonumber(item.key)
				if userId then
					table.insert(entries, {
						rank = rank,
						name = nameFor(userId),
						value = board.decode(item.value),
					})
				end
			end
			folder:SetAttribute(key, HttpService:JSONEncode(entries))
		end
	end
end

function Leaderboards.init()
	local folder = Instance.new("Folder")
	folder.Name = "Leaderboards"
	folder.Parent = ReplicatedStorage

	task.spawn(function()
		task.wait(15)
		while true do
			local ok, err = pcall(writeAll)
			if not ok then
				warn("[Leaderboards] write failed:", err)
			end
			task.wait(WRITE_INTERVAL)
		end
	end)
	task.spawn(function()
		task.wait(5)
		while true do
			local ok, err = pcall(readAll, folder)
			if not ok then
				warn("[Leaderboards] read failed:", err)
			end
			task.wait(READ_INTERVAL)
		end
	end)
end

return Leaderboards
