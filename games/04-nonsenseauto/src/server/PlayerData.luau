-- Loads, holds and saves player data with session locking.
-- The lock stops two servers from editing the same player at once (item duplication).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Characters = require(ReplicatedStorage.Shared.Config.Characters)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)

export type OwnedCharacter = {
	uid: number,
	id: string,
	mutation: string,
	size: string,
	slot: number,
}

export type Quest = { key: string, progress: number, claimed: boolean }

export type Data = {
	version: number,
	coins: number,
	vault: number,
	totalEarned: number,
	rebirths: number,
	pedestalsBought: number,
	characters: { OwnedCharacter },
	nextUid: number,
	index: { [string]: boolean },
	daily: { streak: number, lastDay: number },
	quests: { day: number, list: { Quest } },
	codes: { [string]: boolean },
	boosts: { [string]: number }, -- kind -> expires at (os.time)
	offlinePending: number,
	lastOnline: number,
	receipts: { [string]: number },
	starterPack: boolean,
	tutorialStep: number,
	settings: { music: boolean, sfx: boolean, lowFx: boolean },
	stats: { bought: number, fused: number, collected: number, timePlayed: number },
	firstDay: number, -- Metrics: day number of the first session (0 = not set, -1 = unknown)
	metricsDay: number, -- Metrics: last day number this player was counted
}

local STORE_NAME = "PlayerData_live1"
local DATA_VERSION = 2
-- A lock older than this is considered abandoned (crashed server). Autosave refreshes it.
local LOCK_STALE_SECONDS = 10 * 60
local LOAD_ATTEMPTS = 6
local SAVE_ATTEMPTS = 3
local SHUTDOWN_TIMEOUT = 25

local store = DataStoreService:GetDataStore(STORE_NAME)

local profiles: { [Player]: Data } = {}
local loadedCallbacks: { (Player, Data) -> () } = {}
local beforeSaveCallbacks: { (Player, Data) -> () } = {}

local PlayerData = {}

local function keyFor(player: Player): string
	return "u_" .. player.UserId
end

local function num(value: any, default: number): number
	if type(value) == "number" and value == value and value >= 0 and value < math.huge then
		return value
	end
	return default
end

local function bool(value: any, default: boolean): boolean
	if type(value) == "boolean" then
		return value
	end
	return default
end

local function stringSet(value: any): { [string]: boolean }
	local out = {}
	if type(value) == "table" then
		for key, flag in value do
			if type(key) == "string" and flag == true then
				out[key] = true
			end
		end
	end
	return out
end

local function newData(): Data
	return {
		version = DATA_VERSION,
		coins = EconomyConfig.STARTING_COINS,
		vault = 0,
		totalEarned = 0,
		rebirths = 0,
		pedestalsBought = 0,
		characters = {
			{ uid = 1, id = Characters.STARTER_ID, mutation = "None", size = "Normal", slot = 1 },
		},
		nextUid = 2,
		index = { [Characters.STARTER_ID] = true, [Characters.STARTER_ID .. "|None"] = true },
		daily = { streak = 0, lastDay = 0 },
		quests = { day = 0, list = {} },
		codes = {},
		boosts = {},
		offlinePending = 0,
		lastOnline = 0,
		receipts = {},
		starterPack = false,
		tutorialStep = 0,
		settings = { music = true, sfx = true, lowFx = false },
		stats = { bought = 0, fused = 0, collected = 0, timePlayed = 0 },
		firstDay = 0,
		metricsDay = 0,
	}
end

local function reconcile(raw: any): Data
	local data = newData()
	if type(raw) ~= "table" or raw.version ~= DATA_VERSION then
		return data
	end

	data.coins = num(raw.coins, data.coins)
	data.vault = num(raw.vault, 0)
	data.totalEarned = num(raw.totalEarned, 0)
	data.rebirths = math.floor(num(raw.rebirths, 0))
	data.pedestalsBought = math.floor(num(raw.pedestalsBought, 0))
	data.nextUid = math.floor(num(raw.nextUid, 2))
	data.offlinePending = num(raw.offlinePending, 0)
	data.lastOnline = num(raw.lastOnline, 0)
	data.starterPack = bool(raw.starterPack, false)
	data.tutorialStep = math.floor(num(raw.tutorialStep, 0))
	data.firstDay = math.floor(num(raw.firstDay, 0))
	data.metricsDay = math.floor(num(raw.metricsDay, 0))

	if type(raw.characters) == "table" then
		data.characters = {}
		local usedSlots = {}
		for _, c in raw.characters do
			if
				type(c) == "table"
				and type(c.id) == "string"
				and Characters.byId[c.id]
				and Mutations.byKey[c.mutation]
				and Mutations.sizeByKey[c.size]
				and type(c.slot) == "number"
				and not usedSlots[c.slot]
			then
				usedSlots[c.slot] = true
				table.insert(data.characters, {
					uid = math.floor(num(c.uid, 0)),
					id = c.id,
					mutation = c.mutation,
					size = c.size,
					slot = math.floor(c.slot),
				})
			end
		end
	end

	data.index = stringSet(raw.index)
	data.codes = stringSet(raw.codes)

	if type(raw.daily) == "table" then
		data.daily = { streak = math.floor(num(raw.daily.streak, 0)), lastDay = math.floor(num(raw.daily.lastDay, 0)) }
	end
	if type(raw.quests) == "table" and type(raw.quests.list) == "table" then
		data.quests.day = math.floor(num(raw.quests.day, 0))
		for _, q in raw.quests.list do
			if type(q) == "table" and type(q.key) == "string" then
				table.insert(
					data.quests.list,
					{ key = q.key, progress = num(q.progress, 0), claimed = bool(q.claimed, false) }
				)
			end
		end
	end
	if type(raw.boosts) == "table" then
		for kind, expires in raw.boosts do
			if type(kind) == "string" then
				data.boosts[kind] = num(expires, 0)
			end
		end
	end
	if type(raw.receipts) == "table" then
		for id, time in raw.receipts do
			if type(id) == "string" then
				data.receipts[id] = num(time, 0)
			end
		end
	end
	if type(raw.settings) == "table" then
		data.settings.music = bool(raw.settings.music, true)
		data.settings.sfx = bool(raw.settings.sfx, true)
		data.settings.lowFx = bool(raw.settings.lowFx, false)
	end
	if type(raw.stats) == "table" then
		for key in data.stats do
			data.stats[key] = num(raw.stats[key], 0)
		end
	end
	return data
end

local function newLock()
	return { jobId = game.JobId, time = os.time() }
end

local function tryLoad(player: Player): Data?
	local key = keyFor(player)
	for attempt = 1, LOAD_ATTEMPTS do
		local locked = false
		local loaded: Data? = nil
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(old)
				local lock = if type(old) == "table" then old.lock else nil
				if
					type(lock) == "table"
					and lock.jobId ~= game.JobId
					and os.time() - (tonumber(lock.time) or 0) < LOCK_STALE_SECONDS
				then
					locked = true
					return nil -- cancel: another server still owns this player
				end
				locked = false
				local data = reconcile(old)
				loaded = data
				local stored = table.clone(data) :: any
				stored.lock = newLock()
				return stored
			end)
		end)

		if ok and not locked and loaded then
			return loaded
		end
		if not ok then
			warn(`[PlayerData] load failed for {player.UserId} (attempt {attempt}): {err}`)
		end
		if not player.Parent then
			return nil
		end
		task.wait(math.min(2 ^ attempt, 15))
	end
	return nil
end

local function saveNow(player: Player, data: Data, release: boolean): boolean
	for _, callback in beforeSaveCallbacks do
		pcall(callback, player, data)
	end
	data.lastOnline = os.time()

	local key = keyFor(player)
	for attempt = 1, SAVE_ATTEMPTS do
		local lockLost = false
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(old)
				local lock = if type(old) == "table" then old.lock else nil
				if type(lock) == "table" and lock.jobId ~= game.JobId then
					lockLost = true
					return nil -- lost the lock to another server; do not overwrite its data
				end
				lockLost = false
				-- A save that started while the session was live (autosave) but lands after
				-- the session ended must not re-acquire the lock the release save gave back.
				local releasing = release or profiles[player] ~= data
				local stored = table.clone(data) :: any
				stored.lock = if releasing then nil else newLock()
				return stored
			end)
		end)
		if ok then
			if lockLost then
				warn(`[PlayerData] save skipped for {player.UserId}: session lock owned by another server`)
				return false
			end
			return true
		end
		warn(`[PlayerData] save failed for {player.UserId} (attempt {attempt}): {err}`)
		task.wait(attempt)
	end
	return false
end

-- Saves in flight. BindToClose waits for all of them, including ones started by
-- PlayerRemoving (in Studio, PlayerRemoving fires before BindToClose).
local activeSaves = 0
-- Saves in flight per UserId. A rejoin to this same server waits for them, otherwise
-- tryLoad (which accepts our own JobId's lock) could read data older than the save.
local savesByUser: { [number]: number } = {}

local function save(player: Player, data: Data, release: boolean): boolean
	local userId = player.UserId
	activeSaves += 1
	savesByUser[userId] = (savesByUser[userId] or 0) + 1
	local ok, result = pcall(saveNow, player, data, release)
	activeSaves -= 1
	local remaining = savesByUser[userId] - 1
	savesByUser[userId] = if remaining > 0 then remaining else nil
	return ok and result
end

local function onPlayerAdded(player: Player)
	local waitStarted = os.clock()
	while savesByUser[player.UserId] and os.clock() - waitStarted < SHUTDOWN_TIMEOUT do
		task.wait(0.1)
	end
	if not player.Parent then
		return
	end
	local data = tryLoad(player)
	if not data then
		if player.Parent then
			player:Kick("Não foi possível carregar seus dados / Could not load your data. Tente de novo / Try again.")
		end
		return
	end
	if not player.Parent then
		save(player, data, true) -- left while loading: give the lock back
		return
	end
	profiles[player] = data
	for _, callback in loadedCallbacks do
		local ok, err = pcall(callback, player, data)
		if not ok then
			warn(`[PlayerData] onLoaded callback failed: {err}`)
		end
	end
end

local function onPlayerRemoving(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	profiles[player] = nil
	save(player, data, true)
end

function PlayerData.get(player: Player): Data?
	return profiles[player]
end

function PlayerData.all(): { [Player]: Data }
	return profiles
end

-- Callbacks run in registration order, synchronously, right after the data loads.
function PlayerData.onLoaded(callback: (Player, Data) -> ())
	table.insert(loadedCallbacks, callback)
end

-- Runs before every save (e.g. to fold pending values into the data).
function PlayerData.onBeforeSave(callback: (Player, Data) -> ())
	table.insert(beforeSaveCallbacks, callback)
end

-- Immediate save that keeps the lock. Used after Robux purchases.
function PlayerData.saveNow(player: Player): boolean
	local data = profiles[player]
	if not data then
		return false
	end
	return save(player, data, false)
end

function PlayerData.init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	task.spawn(function()
		while true do
			task.wait(EconomyConfig.AUTOSAVE_SECONDS)
			for player, data in profiles do
				task.spawn(save, player, data, false)
			end
		end
	end)

	game:BindToClose(function()
		local toSave = table.clone(profiles)
		table.clear(profiles) -- so PlayerRemoving does not save a second time
		for player, data in toSave do
			task.spawn(save, player, data, true)
		end
		local started = os.clock()
		while activeSaves > 0 and os.clock() - started < SHUTDOWN_TIMEOUT do
			task.wait()
		end
	end)
end

return PlayerData
