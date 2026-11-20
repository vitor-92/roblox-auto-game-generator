--!strict
-- PilotBlox telemetry: pure counting and sending rules, no Roblox APIs, so it
-- runs under Lune. Only aggregates per day, never a player id.

export type Batch = {
	sums: { [string]: number },
	maxes: { [string]: number },
	errors: { [string]: number },
}

export type Pending = {
	batch: Batch,
	attempts: number,
}

local Core = {}

-- Same caps as the PilotBlox server.
Core.MAX_KEYS = 300
Core.MAX_ERRORS = 50
Core.ERROR_LENGTH = 120
-- A batch the server did not take is tried this many times, then dropped:
-- the game never piles up data or waits on us.
Core.MAX_ATTEMPTS = 2
-- Days kept waiting at most (older ones are dropped first).
Core.MAX_DAYS = 3

function Core.newBatch(): Batch
	return { sums = {}, maxes = {}, errors = {} }
end

function Core.isEmpty(batch: Batch): boolean
	return next(batch.sums) == nil and next(batch.maxes) == nil and next(batch.errors) == nil
end

function Core.dayKey(time: number): string
	return os.date("!%Y-%m-%d", time) :: string
end

local function count(map: { [string]: number }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

-- Event names the server accepts: lowercase letters, digits and underscores.
function Core.cleanName(name: string): string?
	local clean = string.lower(name):gsub("[^%w_]", "_"):sub(1, 64)
	if clean == "" or string.find(clean, "[^a-z0-9_]") then
		return nil
	end
	return clean
end

function Core.add(batch: Batch, name: string, value: number?)
	local key = Core.cleanName(name)
	if not key then
		return
	end
	if batch.sums[key] == nil and count(batch.sums) >= Core.MAX_KEYS then
		return
	end
	batch.sums[key] = (batch.sums[key] or 0) + (value or 1)
end

function Core.max(batch: Batch, name: string, value: number)
	local key = Core.cleanName(name)
	if not key then
		return
	end
	if batch.maxes[key] == nil and count(batch.maxes) >= Core.MAX_KEYS then
		return
	end
	batch.maxes[key] = math.max(batch.maxes[key] or value, value)
end

-- Script errors are grouped by their first line, cut to ERROR_LENGTH.
function Core.addError(batch: Batch, message: string)
	local key = (string.split(message, "\n")[1] or ""):sub(1, Core.ERROR_LENGTH)
	if key == "" then
		key = "unknown"
	end
	if batch.errors[key] ~= nil or count(batch.errors) < Core.MAX_ERRORS then
		batch.errors[key] = (batch.errors[key] or 0) + 1
	end
	Core.add(batch, "errors")
end

-- Adds `from` into `into` (used when a failed batch is put back).
function Core.merge(into: Batch, from: Batch)
	for key, value in from.sums do
		Core.add(into, key, value)
	end
	for key, value in from.maxes do
		Core.max(into, key, value)
	end
	for key, value in from.errors do
		if into.errors[key] ~= nil or count(into.errors) < Core.MAX_ERRORS then
			into.errors[key] = (into.errors[key] or 0) + value
		end
	end
end

-- What to send now: every waiting day, oldest first. The caller sends each
-- and reports back with `settle`.
function Core.takeAll(pending: { [string]: Pending }): { { day: string, entry: Pending } }
	local list = {}
	for day, entry in pending do
		if not Core.isEmpty(entry.batch) then
			table.insert(list, { day = day, entry = entry })
		end
	end
	table.sort(list, function(a, b)
		return a.day < b.day
	end)
	return list
end

-- After a send: a taken batch leaves; a failed one is kept for another try
-- (merged with anything counted meanwhile) until MAX_ATTEMPTS, then dropped.
-- Returns whether the batch was dropped.
function Core.settle(
	pending: { [string]: Pending },
	day: string,
	sent: Pending,
	ok: boolean
): boolean
	local current = pending[day]
	if ok then
		if current == sent then
			pending[day] = nil
		end
		return false
	end
	if sent.attempts + 1 >= Core.MAX_ATTEMPTS then
		if current == sent then
			pending[day] = nil
		end
		return true
	end
	local retry: Pending = { batch = Core.newBatch(), attempts = sent.attempts + 1 }
	Core.merge(retry.batch, sent.batch)
	if current and current ~= sent then
		Core.merge(retry.batch, current.batch)
	end
	pending[day] = retry
	return false
end

-- Keeps at most MAX_DAYS waiting days, dropping the oldest.
function Core.trim(pending: { [string]: Pending })
	local days = {}
	for day in pending do
		table.insert(days, day)
	end
	table.sort(days)
	while #days > Core.MAX_DAYS do
		pending[table.remove(days, 1) :: string] = nil
	end
end

-- Players, without sending who they are: the game keeps each player's first
-- and last day in its own DataStore; only the counts below reach PilotBlox.
export type PlayerMeta = { created: number, lastDay: number }

function Core.dayNumber(time: number): number
	return math.floor(time / 86400)
end

-- What a player's visit adds today ("dau", plus "new_players", "d1_return"
-- or "d7_return") and the meta to save; nothing if already counted today.
function Core.visit(meta: PlayerMeta?, now: number): ({ string }, PlayerMeta?)
	local today = Core.dayNumber(now)
	if meta and meta.lastDay == today then
		return {}, nil
	end
	local created = if meta then meta.created else today
	local counters = { "dau" }
	local age = today - created
	if age == 0 then
		table.insert(counters, "new_players")
	elseif age == 1 then
		table.insert(counters, "d1_return")
	elseif age == 7 then
		table.insert(counters, "d7_return")
	end
	return counters, { created = created, lastDay = today }
end

-- The counter name of a funnel step: funnel__<funnel>__<nn>_<step>.
function Core.funnelKey(funnel: string, index: number, step: string): string
	local f = (Core.cleanName(funnel) or "funnel"):sub(1, 24)
	local s = (Core.cleanName(step) or "step"):sub(1, 24)
	return string.format("funnel__%s__%02d_%s", f, math.clamp(index, 0, 99), s)
end

return Core
