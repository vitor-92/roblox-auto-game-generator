--!strict
-- Pure helpers for PlayerData. No Roblox APIs here, so it runs under Lune tests.

export type Lock = { jobId: string, time: number }

local Core = {}

-- A lock older than this belongs to a server that stopped refreshing it
-- (crash or shutdown without release) and may be taken over.
Core.LOCK_STALE_SECONDS = 180

function Core.deepCopy<T>(value: T): T
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value :: any do
		copy[Core.deepCopy(key)] = Core.deepCopy(item)
	end
	return copy :: any
end

-- Adds keys present in the template but missing from data, recursively.
-- Existing values are never overwritten, so saved progress survives new
-- template fields being added in later versions.
function Core.reconcile(data: { [any]: any }, template: { [any]: any }): { [any]: any }
	for key, default in template do
		local current = data[key]
		if current == nil then
			data[key] = Core.deepCopy(default)
		elseif typeof(current) == "table" and typeof(default) == "table" then
			Core.reconcile(current, default)
		end
	end
	return data
end

function Core.canAcquire(lock: Lock?, jobId: string, now: number, staleSeconds: number?): boolean
	if lock == nil then
		return true
	end
	if lock.jobId == jobId then
		return true
	end
	return now - lock.time >= (staleSeconds or Core.LOCK_STALE_SECONDS)
end

export type Receipts = { [string]: number }

-- Roblox may retry a purchase for days, so receipts are kept, but capped to
-- keep the record small. The oldest receipts are dropped first.
Core.MAX_RECEIPTS = 200

function Core.recordReceipt(receipts: Receipts, purchaseId: string, now: number, max: number?)
	receipts[purchaseId] = now
	local limit = max or Core.MAX_RECEIPTS
	local entries = {}
	for id, time in receipts do
		table.insert(entries, { id = id, time = time })
	end
	if #entries <= limit then
		return
	end
	table.sort(entries, function(a, b)
		return a.time < b.time
	end)
	for index = 1, #entries - limit do
		receipts[entries[index].id] = nil
	end
end

-- Store names must carry the game and a version, e.g. "dailytower_v1",
-- because a recycled slot keeps the previous game's DataStores.
function Core.isValidStoreName(name: string): boolean
	return string.match(name, "^%l[%l%d]*_v%d+$") ~= nil
end

return Core
