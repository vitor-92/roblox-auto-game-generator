--!strict
-- Pure helpers for Metrics. No Roblox APIs, so it runs under Lune.

export type Batch = {
	sums: { [string]: number }, -- added across servers
	maxes: { [string]: number }, -- highest value across servers
	errors: { [string]: number }, -- script error message -> count
}

local Core = {}

-- Each server writes to one of these keys per day, so many servers flushing
-- at once do not hit the per-key write limit. Readers sum all shards.
Core.SHARDS = 8
Core.MAX_KEYS = 300
Core.MAX_ERRORS = 50
Core.ERROR_LENGTH = 120

function Core.newBatch(): Batch
	return { sums = {}, maxes = {}, errors = {} }
end

function Core.isEmpty(batch: Batch): boolean
	return next(batch.sums) == nil and next(batch.maxes) == nil and next(batch.errors) == nil
end

function Core.dayNumber(time: number): number
	return time // 86400
end

-- Uses the "!*t" table form: Roblox documents only "*t"/"!*t" for
-- os.date's format parameter, so strftime strings like "!%Y-%m-%d" are
-- not relied on.
function Core.dayKey(time: number): string
	local date = os.date("!*t", time) :: any
	return string.format("%04d-%02d-%02d", date.year, date.month, date.day)
end

function Core.shard(jobId: string): number
	local total = 0
	for index = 1, #jobId do
		total += string.byte(jobId, index)
	end
	return total % Core.SHARDS
end

-- Keeps error keys short and groups the same error from different lines.
function Core.errorKey(message: string): string
	local key = string.gsub(message, ":%d+:", ":?:")
	return string.sub(key, 1, Core.ERROR_LENGTH)
end

local function count(map: { [string]: number }): number
	local total = 0
	for _ in map do
		total += 1
	end
	return total
end

local function addCapped(target: { [string]: number }, source: { [string]: number }, cap: number)
	local size = count(target)
	for key, value in source do
		if target[key] ~= nil then
			target[key] += value
		elseif size < cap then
			target[key] = value
			size += 1
		end
	end
end

-- Returns a new record with the batch merged in. Neither input is mutated,
-- because DataStore UpdateAsync may call the transform more than once.
function Core.merge(record: Batch?, batch: Batch): Batch
	local result = Core.newBatch()
	if record then
		addCapped(result.sums, record.sums or {}, math.huge)
		addCapped(result.errors, record.errors or {}, math.huge)
		for key, value in record.maxes or {} do
			result.maxes[key] = value
		end
	end
	addCapped(result.sums, batch.sums, Core.MAX_KEYS)
	addCapped(result.errors, batch.errors, Core.MAX_ERRORS)
	for key, value in batch.maxes do
		local current = result.maxes[key]
		result.maxes[key] = if current then math.max(current, value) else value
	end
	return result
end

return Core
