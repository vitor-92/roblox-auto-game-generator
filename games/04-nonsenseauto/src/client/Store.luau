-- Client-side copy of the server state, plus a safe request helper.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local requestRemote = remotes:WaitForChild("Request") :: RemoteFunction

local Store = {}

Store.state = nil :: { [string]: any }?
Store.stateReceivedAt = 0

local changedEvent = Instance.new("BindableEvent")
local updatedEvent = Instance.new("BindableEvent")

-- Full state replaced (characters, quests, etc. may have changed).
function Store.onChanged(callback: (state: { [string]: any }, previous: { [string]: any }?) -> ())
	return changedEvent.Event:Connect(callback)
end

-- Fires on both full state and the light per-second update.
function Store.onUpdated(callback: (state: { [string]: any }) -> ())
	return updatedEvent.Event:Connect(callback)
end

function Store.remote(name: string): RemoteEvent
	return remotes:WaitForChild(name) :: RemoteEvent
end

function Store.request(action: string, payload: any?): (any, any)
	local ok, result, extra = pcall(requestRemote.InvokeServer, requestRemote, action, payload)
	if not ok then
		return false, nil
	end
	return result, extra
end

-- Seconds of the current session, estimated locally between state pushes.
function Store.sessionSeconds(): number
	local state = Store.state
	if not state or not state.playtime then
		return 0
	end
	return state.playtime.sessionSeconds + (os.clock() - Store.stateReceivedAt)
end

function Store.init()
	Store.remote("State").OnClientEvent:Connect(function(state)
		local previous = Store.state
		Store.state = state
		Store.stateReceivedAt = os.clock()
		changedEvent:Fire(state, previous)
		updatedEvent:Fire(state)
	end)
	Store.remote("Update").OnClientEvent:Connect(function(update)
		local state = Store.state
		if not state then
			return
		end
		for key, value in update do
			state[key] = value
		end
		updatedEvent:Fire(state)
	end)
end

return Store
