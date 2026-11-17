-- Daily login streak, playtime gifts, daily quests, promo codes, offline earnings and tutorial.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Codes = require(Shared.Config.Codes)
local EconomyConfig = require(Shared.Config.Economy)
local Retention = require(Shared.Config.Retention)

local Economy = require(script.Parent.Economy)
local Net = require(script.Parent.Net)
local Passes = require(script.Parent.Passes)
local PlayerData = require(script.Parent.PlayerData)

local RetentionService = {}

local sessionStart: { [Player]: number } = {}
local playtimeClaimed: { [Player]: { [number]: boolean } } = {}

local function today(): number
	return os.time() // 86400
end

local function questDef(key: string)
	for _, def in Retention.QUEST_POOL do
		if def.key == key then
			return def
		end
	end
	return nil
end

local function refreshQuests(data: PlayerData.Data)
	if data.quests.day == today() then
		return
	end
	local pool = table.clone(Retention.QUEST_POOL)
	local list = {}
	for _ = 1, math.min(Retention.QUESTS_PER_DAY, #pool) do
		local def = table.remove(pool, math.random(1, #pool))
		table.insert(list, { key = def.key, progress = 0, claimed = false })
	end
	data.quests = { day = today(), list = list }
end

local function sessionSeconds(player: Player): number
	return os.time() - (sessionStart[player] or os.time())
end

-- Tutorial ----------------------------------------------------------------------
-- 0: buy on the belt, 1: collect the vault, 2: fusion hint, 3: done

local TUTORIAL_NAMES = { "BuyOnBelt", "CollectVault", "FusionHint" }

local function advanceTutorial(player: Player, data: PlayerData.Data, fromStep: number)
	if data.tutorialStep ~= fromStep then
		return
	end
	data.tutorialStep += 1
	pcall(
		AnalyticsService.LogOnboardingFunnelStepEvent,
		AnalyticsService,
		player,
		data.tutorialStep,
		TUTORIAL_NAMES[fromStep + 1] or "Done"
	)
	Economy.pushState(player)
	if data.tutorialStep == 2 then
		task.delay(10, function()
			local current = PlayerData.get(player)
			if current then
				advanceTutorial(player, current, 2)
			end
		end)
	end
end

-- Handlers ------------------------------------------------------------------------

local function claimDaily(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return false
	end
	local day = today()
	if data.daily.lastDay == day then
		return false, "Notify_NotReady"
	end
	local streak = if data.daily.lastDay == day - 1 then data.daily.streak + 1 else 1
	data.daily = { streak = streak, lastDay = day }
	local rewardIndex = ((streak - 1) % #Retention.DAILY_REWARDS) + 1
	return true, Economy.grantReward(player, Retention.DAILY_REWARDS[rewardIndex], "Daily")
end

local function claimPlaytime(player: Player, index: any)
	if typeof(index) ~= "number" then
		return false
	end
	local gift = Retention.PLAYTIME_GIFTS[index]
	local claimed = playtimeClaimed[player]
	if not gift or not claimed or claimed[index] then
		return false
	end
	if sessionSeconds(player) < gift.minutes * 60 then
		return false, "Notify_NotReady"
	end
	claimed[index] = true
	return true, Economy.grantReward(player, gift.reward, "Playtime")
end

local function claimQuest(player: Player, index: any)
	local data = PlayerData.get(player)
	if not data or typeof(index) ~= "number" then
		return false
	end
	refreshQuests(data)
	local quest = data.quests.list[index]
	local def = quest and questDef(quest.key)
	if not quest or not def or quest.claimed or quest.progress < def.target then
		return false, "Notify_NotReady"
	end
	quest.claimed = true
	return true, Economy.grantReward(player, def.reward, "Quest")
end

local function redeemCode(player: Player, code: any)
	local data = PlayerData.get(player)
	if not data or typeof(code) ~= "string" or #code > 32 then
		return false, "Notify_CodeInvalid"
	end
	local key = string.upper((string.gsub(code, "%s", "")))
	local reward = (Codes :: any)[key]
	if not reward then
		return false, "Notify_CodeInvalid"
	end
	if data.codes[key] then
		return false, "Notify_CodeUsed"
	end
	data.codes[key] = true
	return true, Economy.grantReward(player, reward, "Code")
end

function RetentionService.claimOffline(player: Player, multiplier: number): number
	local data = PlayerData.get(player)
	if not data or data.offlinePending <= 0 then
		return 0
	end
	local amount = math.floor(data.offlinePending * multiplier)
	data.offlinePending = 0
	Economy.grantReward(player, { coins = amount }, "Offline")
	return amount
end

-- Init ------------------------------------------------------------------------------

function RetentionService.init()
	PlayerData.onLoaded(function(player, data)
		sessionStart[player] = os.time()
		playtimeClaimed[player] = {}
		refreshQuests(data)

		-- Offline earnings since the last save (needs passes loaded for the VIP cap).
		if data.lastOnline > 0 then
			local capHours = if Passes.has(player, "VIP")
				then EconomyConfig.OFFLINE_CAP_HOURS_VIP
				else EconomyConfig.OFFLINE_CAP_HOURS
			local elapsed = math.clamp(os.time() - data.lastOnline, 0, capHours * 3600)
			if elapsed >= EconomyConfig.OFFLINE_MIN_SECONDS then
				local income = Economy.incomePerSecond(player, data, true)
				data.offlinePending += math.floor(income * elapsed * EconomyConfig.OFFLINE_RATE)
			end
		end
	end)

	Economy.extendState(function(player, data, state)
		refreshQuests(data)
		local quests = {}
		for _, quest in data.quests.list do
			local def = questDef(quest.key)
			if def then
				table.insert(quests, {
					kind = def.kind,
					target = def.target,
					progress = math.min(quest.progress, def.target),
					claimed = quest.claimed,
					reward = def.reward,
				})
			end
		end
		state.quests = quests
		state.daily = {
			streak = data.daily.streak,
			canClaim = data.daily.lastDay ~= today(),
			nextStreak = if data.daily.lastDay == today() - 1 then data.daily.streak + 1 else 1,
		}
		state.playtime = {
			sessionSeconds = sessionSeconds(player),
			claimed = playtimeClaimed[player] or {},
		}
		state.codesUsed = data.codes
	end)

	Economy.onAction(function(player, kind, amount)
		local data = PlayerData.get(player)
		if not data then
			return
		end
		refreshQuests(data)
		local changed = false
		for _, quest in data.quests.list do
			local def = questDef(quest.key)
			if def and def.kind == kind and not quest.claimed and quest.progress < def.target then
				quest.progress += amount
				changed = true
			end
		end
		if kind == "buy" then
			advanceTutorial(player, data, 0)
		elseif kind == "collect" then
			advanceTutorial(player, data, 1)
		end
		if changed then
			Economy.pushState(player)
		end
	end)

	-- Playtime quest progress, one tick per minute.
	task.spawn(function()
		while true do
			task.wait(60)
			for player in PlayerData.all() do
				Economy.action(player, "playMinutes", 1)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		sessionStart[player] = nil
		playtimeClaimed[player] = nil
	end)

	Net.handle("claimDaily", 1, claimDaily)
	Net.handle("claimPlaytime", 0.5, claimPlaytime)
	Net.handle("claimQuest", 0.5, claimQuest)
	Net.handle("redeemCode", 2, redeemCode)
	Net.handle("claimOffline", 1, function(player)
		return RetentionService.claimOffline(player, 1) > 0
	end)
	Net.handle("settings", 0.5, function(player, payload)
		local data = PlayerData.get(player)
		if not data or typeof(payload) ~= "table" then
			return false
		end
		for _, key in { "music", "sfx", "lowFx" } do
			if typeof(payload[key]) == "boolean" then
				(data.settings :: any)[key] = payload[key]
			end
		end
		return true
	end)
	Net.handle("skipTutorial", 2, function(player)
		local data = PlayerData.get(player)
		if data then
			data.tutorialStep = 3
			Economy.pushState(player)
		end
		return true
	end)
end

return RetentionService
