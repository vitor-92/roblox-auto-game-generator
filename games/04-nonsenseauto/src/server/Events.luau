-- Server-wide timed events (Golden Rain, Chaos Hour, ...).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventsConfig = require(ReplicatedStorage.Shared.Config.Events)

local Net = require(script.Parent.Net)

local Events = {}

local current: EventsConfig.EventDef? = nil
local endsAt = 0

function Events.current(): EventsConfig.EventDef?
	if current and os.time() < endsAt then
		return current
	end
	return nil
end

local function payload()
	local event = Events.current()
	return if event then { key = event.key, endsAt = endsAt } else nil
end

local function pickEvent(): EventsConfig.EventDef
	local total = 0
	for _, event in EventsConfig.list do
		total += event.weight
	end
	local roll = math.random() * total
	for _, event in EventsConfig.list do
		roll -= event.weight
		if roll <= 0 then
			return event
		end
	end
	return EventsConfig.list[1]
end

function Events.start(key: string?)
	local event = if key then EventsConfig.byKey[key] else pickEvent()
	if not event then
		return
	end
	current = event
	endsAt = os.time() + event.duration
	Net.fireAll("EventState", payload())
	task.delay(event.duration, function()
		if current == event and os.time() >= endsAt then
			current = nil
			Net.fireAll("EventState", nil)
		end
	end)
end

function Events.init()
	Players.PlayerAdded:Connect(function(player)
		task.wait(3)
		if player.Parent then
			Net.fire("EventState", player, payload())
		end
	end)
	task.spawn(function()
		task.wait(EventsConfig.FIRST_DELAY)
		while true do
			Events.start()
			task.wait(EventsConfig.INTERVAL)
		end
	end)
end

return Events
