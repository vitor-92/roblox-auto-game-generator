--!strict
-- Server-side networking. Every remote is created here, and every client
-- message is rate limited and type checked before reaching game code.
-- Clients reach remotes with ReplicatedStorage.Remotes:WaitForChild(name).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Validator = (value: any) -> boolean
export type Options = {
	rate: number?, -- sustained messages per second
	burst: number?, -- messages allowed at once
}
type Bucket = { tokens: number, last: number }

local FOLDER_NAME = "Remotes"
local DEFAULT_RATE = 10
local DEFAULT_BURST = 20

local Net = {}

local folder: Folder? = nil
local buckets: { [Player]: { [string]: Bucket } } = {}

local function getFolder(): Folder
	if folder then
		return folder
	end
	local created = Instance.new("Folder")
	created.Name = FOLDER_NAME
	created.Parent = ReplicatedStorage
	folder = created
	return created
end

local function getRemote(name: string, className: string): Instance
	local parent = getFolder()
	local existing = parent:FindFirstChild(name)
	if existing then
		assert(
			existing.ClassName == className,
			`Remote "{name}" already exists as {existing.ClassName}`
		)
		return existing
	end
	local remote = Instance.new(className) :: Instance
	remote.Name = name
	remote.Parent = parent
	return remote
end

local function allow(player: Player, name: string, options: Options?): boolean
	local rate = (options and options.rate) or DEFAULT_RATE
	local burst = (options and options.burst) or DEFAULT_BURST
	local now = os.clock()

	local playerBuckets = buckets[player]
	if not playerBuckets then
		playerBuckets = {}
		buckets[player] = playerBuckets
	end

	local bucket = playerBuckets[name]
	if not bucket then
		bucket = { tokens = burst, last = now }
		playerBuckets[name] = bucket
	end

	bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.last) * rate)
	bucket.last = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

local function validate(validators: { Validator }, ...: any): boolean
	local args = table.pack(...)
	if args.n > #validators then
		return false
	end
	for index, validator in validators do
		if not validator(args[index]) then
			return false
		end
	end
	return true
end

-- Listens to a RemoteEvent. The handler only runs for messages that pass the
-- rate limit and whose arguments match the validators, in order.
function Net.on(
	name: string,
	validators: { Validator },
	handler: (player: Player, ...any) -> (),
	options: Options?
)
	local remote = getRemote(name, "RemoteEvent") :: RemoteEvent
	remote.OnServerEvent:Connect(function(player: Player, ...: any)
		if allow(player, name, options) and validate(validators, ...) then
			handler(player, ...)
		end
	end)
end

-- Answers a RemoteFunction. Rejected calls return nil.
function Net.handle(
	name: string,
	validators: { Validator },
	handler: (player: Player, ...any) -> ...any,
	options: Options?
)
	local remote = getRemote(name, "RemoteFunction") :: RemoteFunction
	remote.OnServerInvoke = function(player: Player, ...: any): ...any
		if allow(player, name, options) and validate(validators, ...) then
			return handler(player, ...)
		end
		return nil
	end
end

-- Declares a server-to-client RemoteEvent so it exists before clients look for it.
function Net.declare(name: string)
	getRemote(name, "RemoteEvent")
end

function Net.fire(player: Player, name: string, ...: any)
	local remote = getRemote(name, "RemoteEvent") :: RemoteEvent
	remote:FireClient(player, ...)
end

function Net.fireAll(name: string, ...: any)
	local remote = getRemote(name, "RemoteEvent") :: RemoteEvent
	remote:FireAllClients(...)
end

local t = {}

function t.number(value: any): boolean
	-- Rejects NaN and infinities, which clients can send to corrupt math.
	return typeof(value) == "number" and value == value and math.abs(value) ~= math.huge
end

function t.integer(value: any): boolean
	return t.number(value) and value % 1 == 0
end

function t.boolean(value: any): boolean
	return typeof(value) == "boolean"
end

function t.range(min: number, max: number): Validator
	return function(value: any): boolean
		return t.number(value) and value >= min and value <= max
	end
end

function t.integerRange(min: number, max: number): Validator
	return function(value: any): boolean
		return t.integer(value) and value >= min and value <= max
	end
end

function t.string(maxLength: number): Validator
	return function(value: any): boolean
		return typeof(value) == "string" and #value <= maxLength
	end
end

function t.oneOf(options: { any }): Validator
	return function(value: any): boolean
		return table.find(options, value) ~= nil
	end
end

function t.optional(validator: Validator): Validator
	return function(value: any): boolean
		return value == nil or validator(value)
	end
end

Net.t = t

Players.PlayerRemoving:Connect(function(player: Player)
	buckets[player] = nil
end)

return Net
