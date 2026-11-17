--!nocheck
-- Player profiles (progression) in a DataStore, keyed by Roblox UserId.
-- Stored value: { profile = <sim Profile>, meta = { tutorialDone, settings, receipts } }.
-- The sim decides the rules (progression.ts, shop.ts, ranking.ts); this only loads,
-- caches, applies updates atomically per server, and saves.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local S = require(ReplicatedStorage.Shared.Sim)

local Profiles = {}

local STORE_NAME = "HortiGang_profiles_v1"
local AUTOSAVE_SECONDS = 90
local MAX_RECEIPTS = 50

local store
local ok = pcall(function()
	store = DataStoreService:GetDataStore(STORE_NAME)
end)
if not ok then
	store = nil
	warn("[Profiles] DataStore unavailable (Studio without API access?): profiles stay in memory")
end

-- userId -> { data = { profile, meta }, dirty = bool, loaded = bool, waiters = {} }
local cache = {}
local changedHandlers = {}
local loadedHandlers = {}

local function retry(fn)
	local delay = 1
	for attempt = 1, 5 do
		local good, result = pcall(fn)
		if good then
			return true, result
		end
		warn(`[Profiles] attempt {attempt} failed: {result}`)
		if attempt < 5 then
			task.wait(delay)
			delay *= 2
		end
	end
	return false, nil
end

local function blank(userId)
	return { profile = S.welcomeProfile(tostring(userId)), meta = { tutorialDone = false, settings = {}, receipts = {} } }
end

local function sanitize(raw, userId)
	if type(raw) ~= "table" then
		return blank(userId)
	end
	local meta = if type(raw.meta) == "table" then raw.meta else {}
	meta.receipts = if type(meta.receipts) == "table" then meta.receipts else {}
	meta.settings = if type(meta.settings) == "table" then meta.settings else {}
	meta.tutorialDone = meta.tutorialDone == true
	-- Portfolio metrics: first day played and last day counted (day numbers).
	meta.firstDay = if type(meta.firstDay) == "number" then meta.firstDay else nil
	meta.metricsDay = if type(meta.metricsDay) == "number" then meta.metricsDay else nil
	return { profile = S.sanitizeProfile(raw.profile, tostring(userId)), meta = meta }
end

-- Loads (or returns the cached) profile entry of a player. Yields.
function Profiles.load(player)
	local userId = player.UserId
	local entry = cache[userId]
	if entry then
		while not entry.loaded do
			task.wait(0.1)
		end
		return entry.data
	end
	entry = { loaded = false, dirty = false }
	cache[userId] = entry
	local data
	local isNew = true
	if store then
		local good, raw = retry(function()
			return store:GetAsync(tostring(userId))
		end)
		data = if good then sanitize(raw, userId) else blank(userId)
		entry.readOnly = not good -- never overwrite a profile we could not read
		isNew = good and raw == nil
	else
		data = blank(userId)
	end
	-- The Roblox display name is the player's name in matches.
	data.profile.name = player.DisplayName
	entry.data = data
	entry.loaded = true
	local info = { isNew = isNew, readOnly = entry.readOnly == true }
	for _, handler in loadedHandlers do
		task.spawn(handler, player, data, info)
	end
	return data
end

-- Called once per load with (player, data, { isNew, readOnly }). Handlers may edit
-- data.meta; they must call Profiles.markDirty for the change to be saved.
function Profiles.onLoaded(fn)
	table.insert(loadedHandlers, fn)
end

function Profiles.get(player)
	local entry = cache[player.UserId]
	return entry and entry.loaded and entry.data or nil
end

function Profiles.profile(player)
	local data = Profiles.get(player)
	return data and data.profile
end

function Profiles.onChanged(fn)
	table.insert(changedHandlers, fn)
end

-- Applies `fn(profile, meta) -> newProfile | nil` atomically (on this server). nil means refused.
-- Returns the new profile or nil.
function Profiles.update(player, fn)
	local entry = cache[player.UserId]
	if not entry or not entry.loaded then
		return nil
	end
	local data = entry.data
	local nextProfile = fn(data.profile, data.meta)
	if nextProfile == nil then
		return nil
	end
	nextProfile.name = player.DisplayName
	data.profile = nextProfile
	entry.dirty = true
	for _, handler in changedHandlers do
		task.spawn(handler, player, nextProfile)
	end
	return nextProfile
end

function Profiles.markDirty(player)
	local entry = cache[player.UserId]
	if entry then
		entry.dirty = true
	end
end

-- Saves now. Returns true when stored (or nothing to store).
function Profiles.save(userId)
	local entry = cache[userId]
	if not entry or not entry.loaded or not store or entry.readOnly then
		return entry == nil or not store
	end
	local data = entry.data
	local receipts = data.meta.receipts
	while #receipts > MAX_RECEIPTS do
		table.remove(receipts, 1)
	end
	local good = retry(function()
		store:UpdateAsync(tostring(userId), function()
			return data
		end)
	end)
	if good then
		entry.dirty = false
	end
	return good
end

function Profiles.release(player)
	local userId = player.UserId
	Profiles.save(userId)
	cache[userId] = nil
end

-- Developer product receipts already credited (idempotent ProcessReceipt).
function Profiles.hasReceipt(player, purchaseId)
	local data = Profiles.get(player)
	return data ~= nil and table.find(data.meta.receipts, purchaseId) ~= nil
end

function Profiles.addReceipt(player, purchaseId)
	local data = Profiles.get(player)
	if data then
		table.insert(data.meta.receipts, purchaseId)
		Profiles.markDirty(player)
	end
end

task.spawn(function()
	while true do
		task.wait(AUTOSAVE_SECONDS)
		for userId, entry in cache do
			if entry.dirty then
				task.spawn(Profiles.save, userId)
			end
		end
	end
end)

game:BindToClose(function()
	if RunService:IsStudio() and not store then
		return
	end
	local pending = 0
	for userId in cache do
		pending += 1
		task.spawn(function()
			Profiles.save(userId)
			pending -= 1
		end)
	end
	local start = os.clock()
	while pending > 0 and os.clock() - start < 25 do
		task.wait(0.2)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	Profiles.release(player)
end)

return Profiles
