--!nocheck
-- Ranking geral: OrderedDataStore of ranked points per season (key = UserId).
local DataStoreService = game:GetService("DataStoreService")
local UserService = game:GetService("UserService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local S = require(ReplicatedStorage.Shared.Sim)

local Ranking = {}

local REFRESH_SECONDS = 90
local cacheBySeason = {} -- season -> { at = os.clock(), top = {...} }

local function nowMs()
	return DateTime.now().UnixTimestampMillis
end

local function storeFor(season)
	local ok, store = pcall(function()
		return DataStoreService:GetOrderedDataStore("HortiGang_ranked_" .. season)
	end)
	return if ok then store else nil
end

-- Called after a ranked match moved the player's points.
function Ranking.submit(player, profile)
	local season = S.seasonOf(nowMs())
	local store = storeFor(season)
	if not store then
		return
	end
	local points = S.rankedOf(profile, season).points
	task.spawn(function()
		pcall(function()
			store:SetAsync(tostring(player.UserId), math.max(0, math.floor(points)))
		end)
	end)
	cacheBySeason[season] = nil
end

local function fetchTop(season)
	local cached = cacheBySeason[season]
	if cached and os.clock() - cached.at < REFRESH_SECONDS then
		return cached.top
	end
	local store = storeFor(season)
	local top = {}
	if store then
		local ok, pages = pcall(function()
			return store:GetSortedAsync(false, S.RANKING_SIZE or 100)
		end)
		if ok and pages then
			local entries = pages:GetCurrentPage()
			local ids = {}
			for _, e in entries do
				table.insert(ids, tonumber(e.key))
			end
			local names = {}
			local okNames, infos = pcall(function()
				return UserService:GetUserInfosByUserIdsAsync(ids)
			end)
			if okNames and infos then
				for _, info in infos do
					names[info.Id] = info.DisplayName
				end
			end
			-- Ties share the position.
			local position, lastPoints = 0, nil
			for i, e in entries do
				if e.value ~= lastPoints then
					position = i
					lastPoints = e.value
				end
				local id = tonumber(e.key)
				table.insert(top, { position = position, userId = id, name = names[id] or ("#" .. e.key), points = e.value })
			end
		end
	end
	cacheBySeason[season] = { at = os.clock(), top = top }
	return top
end

-- What the Ranking screen shows (port of GET /api/ranking).
function Ranking.view(player, profile)
	local at = nowMs()
	local season = S.seasonOf(at)
	local top = fetchTop(season)
	local me
	if profile then
		local state = S.rankedOf(profile, season)
		local played = profile.ranked ~= nil and profile.ranked.season == season
		local position
		if played then
			for _, e in top do
				if e.userId == player.UserId then
					position = e.position
				end
			end
		end
		me = {
			name = player.DisplayName,
			points = state.points,
			best = state.best,
			wins = state.wins,
			losses = state.losses,
			position = position,
			matches = profile.matches,
		}
	end
	return {
		season = season,
		seasonName = S.seasonName(season),
		seasonEndsInMs = S.msToSeasonEnd(at),
		mode = S.rankedMode(at),
		modeEndsInMs = S.msToNextRankedMode(at),
		top = top,
		me = me,
	}
end

return Ranking
