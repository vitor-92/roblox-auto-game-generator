--!strict
-- Player profiles on DataStore with session locking.
--
-- Usage (server):
--   PlayerData.start({ store = "dailytower_v1", template = { coins = 0 } })
--   PlayerData.onLoaded(function(player, data) ... end)
--   local data = PlayerData.get(player) -- mutate in place; saved automatically
--
-- A profile is locked to the server that loaded it, so two servers never
-- write the same player at once. The lock is refreshed on every autosave and
-- released when the player leaves. If loading fails outside Studio the player
-- is kicked rather than playing on blank data that would overwrite progress.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Core = require(script.Core)

export type Config = {
	store: string,
	template: { [string]: any },
	autosaveSeconds: number?,
}

type Meta = {
	created: number,
	saves: number,
	lastSave: number?,
	receipts: Core.Receipts?, -- purchaseId -> grant time; older records lack it
	lastDay: number?, -- UTC day number of the last session, set by Metrics
}
type Record = { data: { [string]: any }, meta: Meta, lock: Core.Lock? }
type Profile = { data: { [string]: any }, meta: Meta, persistent: boolean }

local LOAD_ATTEMPTS = 6
local RETRY_SECONDS = 5
local DEFAULT_AUTOSAVE_SECONDS = 60
local KICK_MESSAGE = "Could not load your data. Please rejoin in a minute."

local PlayerData = {}

local store: DataStore? = nil
local template: { [string]: any } = {}
local profiles: { [Player]: Profile } = {}
-- Plain callbacks, not a BindableEvent: BindableEvent:Fire deep-copies
-- tables, so listeners would edit a copy and their changes (starter items,
-- daily rewards) would never reach the saved profile.
local loadedListeners: { (player: Player, data: { [string]: any }) -> () } = {}
local started = false

local function keyFor(player: Player): string
	return "u_" .. player.UserId
end

local function newRecord(): Record
	return {
		data = Core.deepCopy(template),
		meta = { created = os.time(), saves = 0, receipts = {} },
	}
end

local function acquire(player: Player): Record?
	local dataStore = store :: DataStore
	for _ = 1, LOAD_ATTEMPTS do
		local acquired = false
		local ok, result = pcall(function()
			return dataStore:UpdateAsync(keyFor(player), function(record: Record?): Record?
				local current = record or newRecord()
				acquired = Core.canAcquire(current.lock, game.JobId, os.time())
				if not acquired then
					return nil -- locked by another live server; cancel the write
				end
				current.lock = { jobId = game.JobId, time = os.time() }
				return current
			end)
		end)
		if ok and acquired and result then
			return result
		end
		if not ok then
			warn("[PlayerData] load failed for", player.UserId, result)
			if RunService:IsStudio() then
				return nil -- usually API access disabled; fall back without retrying
			end
		end
		if not player.Parent then
			return nil
		end
		task.wait(RETRY_SECONDS)
	end
	return nil
end

local function save(player: Player, release: boolean): boolean
	local profile = profiles[player]
	if not profile or not profile.persistent then
		return true
	end
	local dataStore = store :: DataStore
	local written = false
	local ok, err = pcall(function()
		dataStore:UpdateAsync(keyFor(player), function(record: Record?): Record?
			written = false
			if record and record.lock and record.lock.jobId ~= game.JobId then
				return nil -- another server took over; never overwrite its data
			end
			written = true
			profile.meta.saves += 1
			profile.meta.lastSave = os.time()
			return {
				data = profile.data,
				meta = profile.meta,
				lock = if release then nil else { jobId = game.JobId, time = os.time() },
			}
		end)
	end)
	if not ok then
		warn("[PlayerData] save failed for", player.UserId, err)
	elseif not written then
		warn("[PlayerData] save skipped: profile locked by another server", player.UserId)
	end
	-- Callers such as ProcessReceipt must only acknowledge real writes.
	return ok and written
end

local function load(player: Player)
	local record = if store then acquire(player) else nil
	if not player.Parent then
		if record then
			-- Left while loading: release the lock we just took.
			profiles[player] = { data = record.data, meta = record.meta, persistent = true }
			save(player, true)
			profiles[player] = nil
		end
		return
	end

	local profile: Profile
	if record then
		profile = {
			data = Core.reconcile(record.data, template),
			meta = record.meta,
			persistent = true,
		}
	elseif RunService:IsStudio() then
		-- Studio without API access: play on a fresh profile that is never saved.
		warn("[PlayerData] Studio session without DataStore; progress will not be saved")
		profile = { data = Core.deepCopy(template), meta = newRecord().meta, persistent = false }
	else
		player:Kick(KICK_MESSAGE)
		return
	end

	profiles[player] = profile
	for _, listener in loadedListeners do
		task.spawn(listener, player, profile.data)
	end
end

local function release(player: Player)
	if profiles[player] then
		save(player, true)
		profiles[player] = nil
	end
end

function PlayerData.start(config: Config)
	assert(not started, "PlayerData.start called twice")
	assert(
		Core.isValidStoreName(config.store),
		`Invalid store name "{config.store}"; use "<game>_v<n>"`
	)
	started = true
	template = config.template

	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, config.store)
	if ok then
		store = result
	elseif not RunService:IsStudio() then
		error(result)
	end

	Players.PlayerAdded:Connect(load)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end

	local interval = config.autosaveSeconds or DEFAULT_AUTOSAVE_SECONDS
	task.spawn(function()
		while true do
			task.wait(interval)
			for player in profiles do
				task.spawn(save, player, false)
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for player in profiles do
			pending += 1
			task.spawn(function()
				release(player)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

-- Returns the live data table, or nil while the profile is still loading.
function PlayerData.get(player: Player): { [string]: any }?
	local profile = profiles[player]
	return profile and profile.data
end

-- Yields until the profile is loaded. Returns nil if the player left first.
function PlayerData.waitFor(player: Player): { [string]: any }?
	while player.Parent and not profiles[player] do
		task.wait(0.1)
	end
	return PlayerData.get(player)
end

function PlayerData.onLoaded(callback: (player: Player, data: { [string]: any }) -> ())
	table.insert(loadedListeners, callback)
	for player, profile in profiles do
		task.spawn(callback, player, profile.data)
	end
end

-- Purchase receipts live in the same record as the data they changed, so a
-- grant and its receipt are always saved together. Monetization checks
-- hasReceipt before granting and calls addReceipt right after.
function PlayerData.hasReceipt(player: Player, purchaseId: string): boolean
	local profile = profiles[player]
	local receipts = profile and profile.meta.receipts
	return receipts ~= nil and receipts[purchaseId] ~= nil
end

function PlayerData.addReceipt(player: Player, purchaseId: string)
	local profile = profiles[player]
	assert(profile, "addReceipt called before the profile loaded")
	local receipts = profile.meta.receipts or {}
	profile.meta.receipts = receipts
	Core.recordReceipt(receipts, purchaseId, os.time())
end

-- Profile bookkeeping (creation time, last active day), saved with the data.
-- For shared modules such as Metrics; games keep their state in the data.
function PlayerData.getMeta(player: Player): Meta?
	local profile = profiles[player]
	return profile and profile.meta
end

-- Whether progress for this player is actually persisted (false in Studio
-- sessions without DataStore access).
function PlayerData.isPersistent(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.persistent
end

-- Saves immediately, e.g. right after a purchase is granted.
function PlayerData.save(player: Player): boolean
	return save(player, false)
end

return PlayerData
