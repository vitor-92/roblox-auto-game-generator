--!nocheck
-- Remotes shared by server and client, and the hero delta codec (port of the
-- encodeHeroes/decodeHeroes idea in packages/sim/src/protocol.ts).
--
-- Client -> server: Join(table), Leave(), Input(mx, my, ax, ay, flags, seq) [unreliable],
--   Emote(id), Team(team), Api(name, args) [RemoteFunction].
-- Server -> client: Msg(message) where message.t is 'welcome' | 'snapshot' | 'progress' | 'ranked' | 'error'.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

Net.SNAPSHOT_EVERY_TICKS = 2

local EVENTS = { "Join", "Leave", "Emote", "Team", "Msg" }
local UNRELIABLE = { "Input" }
local FUNCTIONS = { "Api" }

local folder
local function getFolder()
	if folder then
		return folder
	end
	if RunService:IsServer() then
		folder = ReplicatedStorage:FindFirstChild("Remotes")
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "Remotes"
			for _, name in EVENTS do
				local r = Instance.new("RemoteEvent")
				r.Name = name
				r.Parent = folder
			end
			for _, name in UNRELIABLE do
				local r = Instance.new("UnreliableRemoteEvent")
				r.Name = name
				r.Parent = folder
			end
			for _, name in FUNCTIONS do
				local r = Instance.new("RemoteFunction")
				r.Name = name
				r.Parent = folder
			end
			folder.Parent = ReplicatedStorage
		end
	else
		folder = ReplicatedStorage:WaitForChild("Remotes")
	end
	return folder
end

function Net.remote(name)
	local f = getFolder()
	return if RunService:IsServer() then f:FindFirstChild(name) else f:WaitForChild(name)
end

-- Input flags packed in one number.
Net.ATTACK = 1
Net.SUPER = 2

-- Hero fields that can become nil: sent as `false` when cleared.
local NULLABLE = { dash = true, pull = true, status = true }
-- Fields the client never needs.
local SKIP = { input = true }

local function round3(n)
	return math.floor(n * 1000 + 0.5) / 1000
end

-- Rounds numbers to 3 decimals (like compactNumbers) and copies tables.
local function compact(v)
	local tv = type(v)
	if tv == "number" then
		if v ~= v or v == math.huge or v == -math.huge then
			return v
		end
		return round3(v)
	elseif tv == "table" then
		local out = {}
		for k, x in v do
			out[k] = compact(x)
		end
		return out
	end
	return v
end
Net.compact = compact

local function key(v)
	local tv = type(v)
	if tv == "table" then
		local parts = {}
		for k, x in v do
			table.insert(parts, tostring(k) .. "=" .. key(x))
		end
		table.sort(parts)
		return "{" .. table.concat(parts, ",") .. "}"
	elseif tv == "number" then
		return tostring(round3(v))
	end
	return tostring(v)
end

-- state: map heroId -> { field -> key } of what was last sent (nil: send every hero whole).
-- Returns a list of deltas, each with `id` and the changed fields.
function Net.encodeHeroes(heroes, state)
	local out = {}
	for _, hero in heroes do
		local last = state and state[hero.id]
		local delta = { id = hero.id }
		local seen = {}
		local fresh = {}
		for k, v in hero do
			if not SKIP[k] then
				seen[k] = true
				local kk = key(v)
				fresh[k] = kk
				if not last or last[k] ~= kk then
					delta[k] = compact(v)
				end
			end
		end
		if last then
			for k in last do
				if not seen[k] and NULLABLE[k] then
					delta[k] = false
				end
			end
		end
		if state then
			state[hero.id] = fresh
		end
		table.insert(out, delta)
	end
	return out
end

-- previous: map heroId -> hero table (client's copy). Returns the new hero list in snapshot order.
function Net.decodeHeroes(previous, deltas)
	local list = {}
	for _, d in deltas do
		local hero = previous[d.id]
		if not hero then
			hero = {}
			previous[d.id] = hero
		end
		for k, v in d do
			if v == false and NULLABLE[k] then
				hero[k] = nil
			else
				hero[k] = v
			end
		end
		table.insert(list, hero)
	end
	return list
end

-- Id-keyed maps go over the wire with string keys (Roblox drops sparse integer keys).
function Net.idMap(map)
	local out = {}
	for id, v in map do
		out[tostring(id)] = v
	end
	return out
end

function Net.fromIdMap(map)
	local out = {}
	if map then
		for id, v in map do
			out[tonumber(id)] = v
		end
	end
	return out
end

return Net
