--!strict
-- Client-side state shared by the HUD, garden input and shops: the latest
-- stats from the server and the seed the player picked to plant.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ClientState = {}

ClientState.stats = nil :: { [string]: any }?
ClientState.selectedSeed = nil :: string?
ClientState.mode = "garden" -- "garden" or "build"

local changed = Instance.new("BindableEvent")
ClientState.changed = changed.Event

function ClientState.notify()
	changed:Fire()
end

function ClientState.setMode(mode: string)
	ClientState.mode = mode
	changed:Fire()
end

function ClientState.select(seed: string?)
	ClientState.selectedSeed = seed
	changed:Fire()
end

function ClientState.remote(name: string): Instance
	return ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name)
end

-- Invokes a RemoteFunction and returns its table result, or nil.
function ClientState.invoke(name: string, ...: any): { [string]: any }?
	local remote = ClientState.remote(name) :: RemoteFunction
	local ok, result = pcall(remote.InvokeServer, remote, ...)
	if ok and typeof(result) == "table" then
		return result
	end
	return nil
end

-- Seconds on the server's os.time clock (tiles and showers use it).
function ClientState.now(): number
	return Workspace:GetServerTimeNow()
end

function ClientState.start()
	local stats = ClientState.remote("Stats") :: RemoteEvent
	stats.OnClientEvent:Connect(function(value: any)
		if typeof(value) ~= "table" then
			return
		end
		ClientState.stats = value
		-- Drop the selection when that seed runs out.
		local selected = ClientState.selectedSeed
		if selected and (value.seeds[selected] or 0) <= 0 then
			ClientState.selectedSeed = nil
		end
		changed:Fire()
	end)
end

return ClientState
