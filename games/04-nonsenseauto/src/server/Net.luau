-- Central remotes. Clients talk to the server only through Request(action, payload),
-- which is whitelisted, rate limited and wrapped in pcall.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Net = {}

local EVENTS = { "State", "Update", "Notify", "Announce", "Effect", "EventState" }

local folder: Folder
local events: { [string]: RemoteEvent } = {}

type Handler = (player: Player, payload: any) -> any
local handlers: { [string]: { fn: Handler, cooldown: number } } = {}
local lastCall: { [Player]: { [string]: number } } = {}

function Net.init()
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in EVENTS do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		events[name] = remote
	end

	local request = Instance.new("RemoteFunction")
	request.Name = "Request"
	request.Parent = folder
	request.OnServerInvoke = function(player: Player, action: any, payload: any)
		if typeof(action) ~= "string" then
			return false
		end
		local handler = handlers[action]
		if not handler then
			return false
		end
		local now = os.clock()
		local calls = lastCall[player]
		if not calls then
			calls = {}
			lastCall[player] = calls
		end
		if now - (calls[action] or 0) < handler.cooldown then
			return false, "Notify_Busy"
		end
		calls[action] = now
		local ok, result, extra = pcall(handler.fn, player, payload)
		if not ok then
			warn(`[Net] {action} failed for {player.UserId}: {result}`)
			return false
		end
		return result, extra
	end

	Players.PlayerRemoving:Connect(function(player)
		lastCall[player] = nil
	end)

	folder.Parent = ReplicatedStorage
end

-- Register a client request handler. cooldown = min seconds between calls per player.
function Net.handle(action: string, cooldown: number, fn: Handler)
	handlers[action] = { fn = fn, cooldown = cooldown }
end

function Net.fire(name: string, player: Player, ...: any)
	events[name]:FireClient(player, ...)
end

function Net.fireAll(name: string, ...: any)
	events[name]:FireAllClients(...)
end

function Net.notify(player: Player, key: string, args: { [string]: any }?, kind: string?)
	events.Notify:FireClient(player, key, args, kind or "info")
end

return Net
