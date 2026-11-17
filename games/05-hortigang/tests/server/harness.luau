-- Loads the server modules (src/server, src/shared/Net) in Lune with small mocks of the
-- Roblox APIs they touch, so rooms and the lobby can run whole matches headless.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local task = require("@lune/task")

local S = require("../lib/loadSim")

local H = {}

-- Generic mock object: any method call returns nil, any connect returns a dummy connection.
local function signal()
	local handlers = {}
	return {
		Connect = function(_, fn)
			table.insert(handlers, fn)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...)
			for _, fn in handlers do
				fn(...)
			end
		end,
	}
end

local function instance(className)
	local obj = { ClassName = className, Name = className, children = {} }
	obj.OnServerEvent = signal()
	obj.OnClientEvent = signal()
	function obj:FindFirstChild(name)
		return self.children[name]
	end
	function obj:WaitForChild(name)
		return self.children[name]
	end
	function obj:FireClient() end
	function obj:FireAllClients() end
	return setmetatable(obj, {
		__newindex = function(t, k, v)
			if k == "Parent" and type(v) == "table" and v.children then
				v.children[t.Name] = t
			end
			rawset(t, k, v)
		end,
	})
end

local Players = { children = {}, PlayerAdded = signal(), PlayerRemoving = signal() }
function Players:GetPlayers()
	return {}
end
function Players:GetPlayerByUserId(id)
	return H.players[id]
end

local services = {
	RunService = {
		IsServer = function()
			return true
		end,
		IsStudio = function()
			return false
		end,
		Heartbeat = signal(),
	},
	Players = Players,
	HttpService = {
		JSONEncode = function(_, v)
			return H.json(v)
		end,
		GenerateGUID = function()
			return tostring(math.random())
		end,
	},
	DataStoreService = {
		GetDataStore = function(_, name)
			return H.store(name)
		end,
		GetOrderedDataStore = function(_, name)
			return H.store(name)
		end,
	},
	UserService = {
		GetUserInfosByUserIdsAsync = function(_, ids)
			local out = {}
			for _, id in ids do
				table.insert(out, { Id = id, DisplayName = "User" .. id })
			end
			return out
		end,
	},
	MarketplaceService = {
		-- Products in the universe, as Creator Hub would list them (names carry the seed count).
		products = {
			{ Name = "100 Sementes Mágicas", ProductId = 9001, PriceInRobux = 80 },
			{ Name = "500 Sementes Mágicas", ProductId = 9002, PriceInRobux = 400 },
			{ Name = "1.000 Sementes Mágicas", ProductId = 9003, PriceInRobux = 800 },
			{ Name = "Unrelated product", ProductId = 9100, PriceInRobux = 5 },
			{ Name = "2000 Sementes Mágicas", ProductId = 9004, PriceInRobux = 1600 },
		},
		prompts = {},
		GetDeveloperProductsAsync = function(self)
			local all = self.products
			local page = 1
			return {
				IsFinished = #all <= 3,
				GetCurrentPage = function(pages)
					return table.move(all, (page - 1) * 3 + 1, math.min(#all, page * 3), 1, {})
				end,
				AdvanceToNextPageAsync = function(pages)
					page += 1
					pages.IsFinished = page * 3 >= #all
				end,
			}
		end,
		PromptProductPurchase = function(self, player, id)
			table.insert(self.prompts, { player = player, id = id })
		end,
	},
}

local ReplicatedStorage = instance("ReplicatedStorage")
services.ReplicatedStorage = ReplicatedStorage

local game = {
	GetService = function(_, name)
		local s = services[name]
		if not s then
			error("mock service missing: " .. name)
		end
		return s
	end,
	BindToClose = function() end,
}

-- JSON-ish key for comparisons (HttpService:JSONEncode stand-in).
function H.json(v)
	if type(v) == "table" then
		local keys = {}
		for k in v do
			table.insert(keys, tostring(k))
		end
		table.sort(keys)
		local parts = {}
		for _, k in keys do
			local val = v[k]
			if val == nil then
				val = v[tonumber(k)]
			end
			table.insert(parts, k .. ":" .. H.json(val))
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return tostring(v)
end

-- Module tables: { __path = file } resolved by our require.
local cache = {}
local env
local function load(path)
	if cache[path] ~= nil then
		return cache[path]
	end
	local source = fs.readFile(path)
	local fn = luau.load(source, { debugName = path, environment = env(path) })
	local result = fn()
	cache[path] = result
	return result
end

local function moduleRef(path)
	return { __path = path }
end

local serverFolder = {
	Room = moduleRef("src/server/Room.luau"),
	Lobby = moduleRef("src/server/Lobby.luau"),
	Profiles = moduleRef("src/server/Profiles.luau"),
	Ranking = moduleRef("src/server/Ranking.luau"),
	Products = moduleRef("src/server/Products.luau"),
	Api = moduleRef("src/server/Api.luau"),
}
ReplicatedStorage.Shared = { Sim = { __value = S }, Net = moduleRef("src/shared/Net.luau") }

local Random = {
	new = function(seed)
		local state = seed or 12345
		local r = {}
		function r:NextNumber(a, b)
			state = S.nextRandom(state).state
			local v = S.nextRandom(state).value
			if a then
				return a + (b - a) * v
			end
			return v
		end
		function r:NextInteger(a, b)
			return a + math.floor(self:NextNumber() * (b - a + 1))
		end
		return r
	end,
}

local DateTime = {
	now = function()
		return {
			UnixTimestampMillis = H.nowMs or 1763200000000,
			ToIsoDate = function()
				return "2026-11-15T00:00:00Z"
			end,
		}
	end,
}

local Enum = setmetatable({}, {
	__index = function(_, k)
		return setmetatable({}, {
			__index = function(_, v)
				return k .. "." .. v
			end,
		})
	end,
})

function env(path)
	local e = setmetatable({}, { __index = _G })
	e.game = game
	e.workspace = {}
	e.Instance = { new = instance }
	e.Random = Random
	e.DateTime = DateTime
	e.Enum = Enum
	e.task = task
	e.warn = function(...)
		H.warnings += 1
		print("WARN", ...)
	end
	e.print = function(...)
		if H.verbose then
			print(...)
		end
	end
	e.script = { Parent = serverFolder }
	for k, v in serverFolder do
		if v.__path == path then
			e.script = { Parent = serverFolder, Name = k }
		end
	end
	e.require = function(ref)
		if type(ref) == "table" and ref.__value then
			return ref.__value
		end
		if type(ref) == "table" and ref.__path then
			return load(ref.__path)
		end
		error("cannot require " .. tostring(ref))
	end
	return e
end

H.warnings = 0
H.stores = {}
-- In-memory DataStore / OrderedDataStore.
function H.store(name)
	if H.stores[name] then
		return H.stores[name]
	end
	local data = {}
	local store = { data = data }
	function store:GetAsync(key)
		return data[key]
	end
	function store:SetAsync(key, value)
		data[key] = value
	end
	function store:UpdateAsync(key, fn)
		local v = fn(data[key])
		if v ~= nil then
			data[key] = v
		end
		return v
	end
	function store:GetSortedAsync(ascending, size)
		local list = {}
		for k, v in data do
			table.insert(list, { key = k, value = v })
		end
		table.sort(list, function(a, b)
			if ascending then
				return a.value < b.value
			end
			return a.value > b.value
		end)
		local page = {}
		for i = 1, math.min(size, #list) do
			page[i] = list[i]
		end
		return { GetCurrentPage = function()
			return page
		end }
	end
	H.stores[name] = store
	return store
end
H.players = {}
H.services = services
H.S = S

function H.module(name)
	return load(serverFolder[name].__path)
end

function H.player(userId, name)
	local p = { UserId = userId, DisplayName = name or ("Player" .. userId), Name = name, Parent = Players }
	H.players[userId] = p
	return p
end

return H
