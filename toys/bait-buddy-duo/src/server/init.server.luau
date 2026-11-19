-- Duo toy test of Bait Buddy: the fishing of every pair runs here, on the
-- server, as numbers (Session + Fishing). Clients send only the stick, taps
-- and the reel button, and draw the snapshots they receive.
--
-- Everyone starts alone with a robot partner. Another player takes the
-- robot's seat with one tap (JOIN), and LEAVE goes back to fishing alone.
-- Each tester can add a fake round trip (+0/100/200/300 ms) to feel how the
-- game holds up with a slow phone connection.
--
-- Every minute, and when a session ends, a line with the numbers of the test
-- goes to the server Output, to record in the idea file.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bots = require(Shared.Bots)
local Fishing = require(Shared.Fishing)
local Net = require(Shared.Net)
local Session = require(Shared.Session)
Session.init(Fishing, Bots)

Players.CharacterAutoLoads = false

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local snapshotRemote = Instance.new("UnreliableRemoteEvent")
snapshotRemote.Name = "Snapshot"
snapshotRemote.Parent = remotes
local eventRemote = Instance.new("RemoteEvent")
eventRemote.Name = "Event"
eventRemote.Parent = remotes
local inputRemote = Instance.new("RemoteEvent")
inputRemote.Name = "Input"
inputRemote.Parent = remotes
local pingRemote = Instance.new("RemoteFunction")
pingRemote.Name = "Ping"
pingRemote.Parent = remotes
remotes.Parent = ReplicatedStorage

local random = Random.new()
local function rand(): number
	return random:NextNumber()
end

local SIZE_INDEX = {}
for index, size in Fishing.SIZES do
	SIZE_INDEX[size] = index
end

local sessions: { [number]: any } = {}
local nextSessionId = 0
local sessionOf: { [Player]: any } = {}
local lagOf: { [Player]: number } = {} -- fake round trip added for this tester, in seconds
local rttOf: { [Player]: number } = {} -- round trip the client measured, in seconds
local byUserId: { [number]: Player } = {}

-- Half the fake round trip on the way in, half on the way out.
local function later(player: Player, callback: () -> ())
	local lag = lagOf[player] or 0
	if lag > 0 then
		task.delay(lag / 2, callback)
	else
		callback()
	end
end

local function peopleIn(session): { Player }
	local people = {}
	for _, userId in session.seats do
		local person = byUserId[userId]
		if person then
			table.insert(people, person)
		end
	end
	return people
end

local function report(session, why: string)
	local net = session.net
	local stats = session.sim.stats
	local pings = {}
	for _, person in peopleIn(session) do
		table.insert(
			pings,
			string.format(
				"%s %d ms (+%d fake)",
				person.Name,
				math.floor((rttOf[person] or 0) * 1000),
				math.floor((lagOf[person] or 0) * 1000)
			)
		)
	end
	print(
		string.format(
			"[duo-toy] session %d (%s): %d:%02d as a duo; duo caught %d lost %d; solo caught %d lost %d; "
				.. "human grabs %d (rewound %d, empty %d); by size %s; ping %s",
			session.id,
			why,
			math.floor(net.duoSeconds / 60),
			math.floor(net.duoSeconds % 60),
			net.caughtDuo,
			net.lostDuo,
			net.caughtSolo,
			net.lostSolo,
			net.grabs,
			net.rewound,
			net.misses,
			string.format(
				"S%d M%d L%d XL%d",
				stats.bySize.S or 0,
				stats.bySize.M or 0,
				stats.bySize.L or 0,
				stats.bySize.XL or 0
			),
			if #pings > 0 then table.concat(pings, ", ") else "-"
		)
	)
end

local function broadcastLobby()
	local list = {}
	for id, session in sessions do
		local bait, rod = byUserId[session.seats.bait or 0], byUserId[session.seats.rod or 0]
		table.insert(list, {
			id = id,
			bait = session.seats.bait or 0,
			rod = session.seats.rod or 0,
			baitName = if bait then bait.DisplayName else "",
			rodName = if rod then rod.DisplayName else "",
		})
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	eventRemote:FireAllClients("lobby", list)
end

local function leaveSession(player: Player)
	local session = sessionOf[player]
	if not session then
		return
	end
	session:stand(player.UserId)
	sessionOf[player] = nil
	if session:humans() == 0 then
		report(session, "ended")
		sessions[session.id] = nil
	end
end

local function fishAlone(player: Player)
	leaveSession(player)
	nextSessionId += 1
	local session = Session.new(nextSessionId, rand)
	sessions[session.id] = session
	session:sit(player.UserId, "bait")
	sessionOf[player] = session
	broadcastLobby()
end

local function joinBuddy(player: Player, id: number)
	local target = sessions[id]
	if not target or target == sessionOf[player] or not target:freeRole() then
		return
	end
	leaveSession(player)
	target:sit(player.UserId)
	sessionOf[player] = target
	broadcastLobby()
end

local function finite(value: any): boolean
	return typeof(value) == "number" and value == value and math.abs(value) < 1e6
end

inputRemote.OnServerEvent:Connect(function(player: Player, kind: any, a: any, b: any, c: any)
	if typeof(kind) ~= "string" then
		return
	end
	if kind == "lag" then
		if finite(a) and table.find(Net.LAG_STEPS, a) then
			lagOf[player] = a / 1000
		end
		return
	elseif kind == "rtt" then
		if finite(a) then
			rttOf[player] = math.clamp(a, 0, 5)
		end
		return
	end
	later(player, function()
		local session = sessionOf[player]
		if not session or not player.Parent then
			return
		end
		local userId = player.UserId
		if kind == "move" then
			if finite(a) and finite(b) and finite(c) then
				session:setMove(userId, a, b, c)
			end
		elseif kind == "grab" then
			if finite(a) and finite(b) then
				session:grab(userId, a, b)
			end
		elseif kind == "tickle" then
			session:tickle(userId, 1)
		elseif kind == "reel" then
			if typeof(a) == "boolean" then
				session:setReel(userId, a)
			end
		elseif kind == "swap" then
			if session:swap() then
				broadcastLobby()
			end
		elseif kind == "join" then
			if finite(a) then
				joinBuddy(player, a)
			end
		elseif kind == "leave" then
			if session:humans() == 2 then
				fishAlone(player)
			end
		end
	end)
end)

pingRemote.OnServerInvoke = function(player: Player)
	local lag = lagOf[player] or 0
	if lag > 0 then
		task.wait(lag)
	end
	return true
end

local function onPlayerAdded(player: Player)
	byUserId[player.UserId] = player
	lagOf[player] = 0
	fishAlone(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	leaveSession(player)
	byUserId[player.UserId] = nil
	sessionOf[player], lagOf[player], rttOf[player] = nil, nil, nil
	broadcastLobby()
end)

-- What the clients need to know about an event, without the sim's tables.
local function describe(event)
	local fish = event.fish
	return {
		type = event.type,
		reason = event.reason,
		size = if fish then fish.size.name else nil,
		kg = if fish then fish.kg else nil,
		shiny = if fish then fish.shiny else nil,
		swallowed = event.swallowed,
	}
end

local SEND_EVERY = 1 / Net.SEND_HZ
local sendClock = 0
local statsClock = 0
local reportClock = 0

RunService.Heartbeat:Connect(function(dt)
	dt = math.min(dt, 1 / 20)
	sendClock += dt
	statsClock += dt
	reportClock += dt
	local send = sendClock >= SEND_EVERY
	if send then
		sendClock = math.min(sendClock - SEND_EVERY, SEND_EVERY)
	end
	local sendStats = statsClock >= 1
	if sendStats then
		statsClock = 0
	end

	for _, session in sessions do
		local rodPlayer = byUserId[session.seats.rod or 0]
		session.rodDelay = if rodPlayer then (rttOf[rodPlayer] or 0) + 0.5 / Net.SEND_HZ else 0
		local events = session:step(dt)
		local people = peopleIn(session)
		if #events > 0 then
			local out = {}
			for _, event in events do
				table.insert(out, describe(event))
			end
			for _, person in people do
				later(person, function()
					if person.Parent then
						eventRemote:FireClient(person, "events", out)
					end
				end)
			end
		end
		if send then
			local packet = Net.encode(session.sim, {
				session = session.id,
				ackSeq = session.moveSeq,
				rodReeling = session.rodReeling,
				sizeIndex = SIZE_INDEX,
			})
			for _, person in people do
				later(person, function()
					if person.Parent then
						snapshotRemote:FireClient(person, packet)
					end
				end)
			end
		end
		if sendStats then
			for _, person in people do
				eventRemote:FireClient(person, "net", session.net)
			end
		end
	end

	if reportClock >= 60 then
		reportClock = 0
		for _, session in sessions do
			report(session, "every minute")
		end
	end
end)
