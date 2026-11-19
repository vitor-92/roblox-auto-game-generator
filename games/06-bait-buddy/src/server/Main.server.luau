-- Bait Buddy server. Every pair's fishing runs here as numbers (Session +
-- Fishing, grown from toys/bait-buddy-duo): clients send the stick, taps and
-- the reel button, and draw the snapshots they receive.
--
-- Everyone starts alone with a robot partner; another player takes the
-- robot's seat with one tap (JOIN). Catches fill both players' albums,
-- collecting species opens deeper spots, and big fish that get away come
-- back next session (the revenge). Records per spot: this server and a
-- global weekly board.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Common = ServerStorage:WaitForChild("Common")
local Leaderboard = require(Common.Leaderboard)
local Metrics = require(Common.Metrics)
local Monetization = require(Common.Monetization)
local PlayerData = require(Common.PlayerData)
local Telemetry = require(Common.Telemetry)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Aquarium = require(Shared.Aquarium)
local Decor = require(Shared.Decor)
local Bots = require(Shared.Bots)
local Fishing = require(Shared.Fishing)
local Net = require(Shared.Net)
local Progress = require(Shared.Progress)
local Session = require(Shared.Session)
local Species = require(Shared.Species)
local Shop = require(Shared.Shop)
local Gear = require(Shared.Gear)
Session.init(Fishing, Bots)
Decor.init(Progress)
Shop.init(Decor, Gear)
Aquarium.init(Progress, Decor)

local Lobby = require(script.Parent.Lobby)

PlayerData.start({ store = "baitbuddy_v1", template = Progress.template() })
Metrics.start({ game = "baitbuddy" })

local remotes = Instance.new("Folder")
remotes.Name = "FishRemotes"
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

-- Avatars drawn as the fisher and the bait: every client clones them from
-- here. The robot partner is a classic yellow, blue and green figure.
local avatarFolder = Instance.new("Folder")
avatarFolder.Name = "Avatars"
avatarFolder.Parent = ReplicatedStorage

local function makeAvatar(name: string, description: HumanoidDescription)
	local ok, model = pcall(
		Players.CreateHumanoidModelFromDescription,
		Players,
		description,
		Enum.HumanoidRigType.R15
	)
	if not ok then
		warn("[Avatars] could not build", name, model)
		return
	end
	model.Name = name
	local old = avatarFolder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	model.Parent = avatarFolder
end

task.spawn(function()
	local robot = Instance.new("HumanoidDescription")
	local yellow, blue, green =
		Color3.fromRGB(245, 205, 48), Color3.fromRGB(13, 105, 172), Color3.fromRGB(40, 127, 71)
	robot.HeadColor, robot.LeftArmColor, robot.RightArmColor = yellow, yellow, yellow
	robot.TorsoColor = blue
	robot.LeftLegColor, robot.RightLegColor = green, green
	makeAvatar("Robot", robot)
end)

local function loadAvatar(player: Player)
	local ok, description =
		pcall(Players.GetHumanoidDescriptionFromUserId, Players, math.max(player.UserId, 1))
	if ok and player.Parent then
		makeAvatar(tostring(player.UserId), description)
	end
end

local random = Random.new()
local function rand(): number
	return random:NextNumber()
end

local SIZE_INDEX = {}
for index, size in Fishing.SIZES do
	SIZE_INDEX[size] = index
end

-- Weekly global boards of the biggest fish per spot (kg x 10).
local boards = {}
for index, spot in Fishing.SPOTS do
	boards[index] =
		Leaderboard.new({ name = `baitbuddy_king_{spot.id}_v1`, period = "week", size = 10 })
end
-- Keyed by spot index as a string: remotes drop sparse number keys.
local serverBest: { [string]: { kg: number, names: string } } = {}

local sessions: { [number]: any } = {}
local nextSessionId = 0
local sessionOf: { [Player]: any } = {}
local lagOf: { [Player]: number } = {} -- fake round trip (Studio tests only), seconds
local rttOf: { [Player]: number } = {}
local byUserId: { [number]: Player } = {}
local catchesThisSession: { [Player]: number } = {}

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

-- The player's tank in the aquarium hall on the island.
local function updateHallTank(player: Player, data)
	local view = Aquarium.view(data)
	local looks = {}
	for _, entry in view.fish do
		local species = Species.byId[entry.species]
		if species then
			local paint = entry.paint and Decor.byId[entry.paint]
			local color = if paint then paint.colors[1] else species.color
			local fin = if paint then paint.fin else species.fin
			table.insert(looks, {
				key = entry.species .. entry.variant .. (entry.paint or ""),
				color = Color3.fromRGB(color[1], color[2], color[3]),
				fin = Color3.fromRGB(fin[1], fin[2], fin[3]),
				stretch = species.stretch,
				giant = entry.variant == "giant",
				shiny = entry.variant == "shiny",
			})
		end
	end
	local frame = Gear.byId[Gear.view(data).frame or ""]
	Lobby.showTank(
		player,
		player.DisplayName,
		view.beauty,
		view.likes,
		looks,
		if frame then Color3.fromRGB(frame.color[1], frame.color[2], frame.color[3]) else nil
	)
end

local function sendProgress(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	updateHallTank(player, data)
	eventRemote:FireClient(player, "progress", {
		open = Progress.openSpots(data),
		album = data.album,
		caught = data.caught,
		pearls = data.pearls or 0,
		tank = data.tank or {},
		decor = data.decor,
		gear = data.gear,
		likes = data.likes or 0,
		best = data.best,
		escaped = data.escaped,
	})
end

local function lobbyList()
	local list = {}
	for id, session in sessions do
		local bait, rod = byUserId[session.seats.bait or 0], byUserId[session.seats.rod or 0]
		local baitData = bait and PlayerData.get(bait)
		local rodData = rod and PlayerData.get(rod)
		table.insert(list, {
			-- What the buddy sees: the bait's costume and the rod's line.
			costume = if baitData then Gear.view(baitData).costume else nil,
			line = if rodData then Gear.view(rodData).line else nil,
			id = id,
			spot = session.sim.spotIndex,
			bait = session.seats.bait or 0,
			rod = session.seats.rod or 0,
			baitName = if bait then bait.DisplayName else "",
			rodName = if rod then rod.DisplayName else "",
		})
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

local function broadcastLobby()
	eventRemote:FireAllClients("lobby", lobbyList(), serverBest)
	-- On the island, a fisher with the robot as buddy can be joined.
	for _, session in sessions do
		local alone = session:humans() == 1
		for _, person in peopleIn(session) do
			Lobby.setJoinable(person, alone)
		end
	end
end

-- Puts the characters of a session on its spot on the dock: the bait seat
-- in front, the rod seat beside it.
local function parkSession(session)
	local spot = session.sim.spotIndex
	for role, userId in session.seats do
		local person = byUserId[userId]
		if person then
			local data = PlayerData.get(person)
			local line = data and Gear.byId[Gear.view(data).line or ""]
			Lobby.park(
				person,
				spot,
				if role == "bait" then 1 else 2,
				Fishing.SPOTS[spot].name,
				if line then Color3.fromRGB(line.color[1], line.color[2], line.color[3]) else nil
			)
		end
	end
end

-- Puts a fish that got away back at this spot, if someone here has one.
local function stockRevenge(session)
	for _, person in peopleIn(session) do
		local data = PlayerData.get(person)
		local preset = data and Progress.revengeAt(data, session.sim.spotIndex)
		if preset then
			session:addRevenge(preset)
			return
		end
	end
end

local function leaveSession(player: Player)
	local session = sessionOf[player]
	if not session then
		return
	end
	session:stand(player.UserId)
	sessionOf[player] = nil
	if session:humans() == 0 then
		sessions[session.id] = nil
	end
end

local function fishAlone(player: Player, wanted: number?)
	leaveSession(player)
	local data = PlayerData.get(player)
	local spot = wanted or data and data.lastSpot or 1
	if not (data and Progress.isOpen(data, spot)) then
		spot = 1
	end
	nextSessionId += 1
	local session = Session.new(nextSessionId, rand, spot)
	sessions[session.id] = session
	session:sit(player.UserId, "bait")
	sessionOf[player] = session
	parkSession(session)
	stockRevenge(session)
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
	parkSession(target)
	Telemetry.event(player, "duo_join")
	for _, person in peopleIn(target) do
		if person ~= player then
			Telemetry.event(person, "duo_joined_by")
		end
	end
	broadcastLobby()
end

local function changeSpot(player: Player, spot: number)
	local session = sessionOf[player]
	local data = PlayerData.get(player)
	if not session or not data or not Fishing.SPOTS[spot] or not Progress.isOpen(data, spot) then
		return
	end
	if session:setSpot(spot) then
		for _, person in peopleIn(session) do
			local personData = PlayerData.get(person)
			if personData and Progress.isOpen(personData, spot) then
				personData.lastSpot = spot
			end
		end
		stockRevenge(session)
		parkSession(session)
		Telemetry.event(player, "spot_" .. Fishing.SPOTS[spot].id)
		broadcastLobby()
	end
end

-- A spot's prompt on the dock: fish there if it is open for this player.
local function fishAt(player: Player, spot: number)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	if not Progress.isOpen(data, spot) then
		eventRemote:FireClient(player, "locked", spot)
		return
	end
	local session = sessionOf[player]
	if session then
		changeSpot(player, spot)
	else
		fishAlone(player, spot)
		Telemetry.event(player, "lobby_fish_" .. Fishing.SPOTS[spot].id)
	end
end

local spotNames = {}
for index, spot in Fishing.SPOTS do
	spotNames[index] = spot.name
end
Lobby.build(spotNames, fishAt)
Lobby.onJoin(function(joiner: Player, owner: Player)
	local session = sessionOf[owner]
	if session then
		joinBuddy(joiner, session.id)
	end
end)

-- Sends a player's aquarium to a visitor (or to the owner).
local function showAquarium(visitor: Player, owner: Player)
	local ownerData = PlayerData.get(owner)
	local visitorData = PlayerData.get(visitor)
	if not ownerData or not visitorData then
		return
	end
	local view = Aquarium.view(ownerData)
	view.owner = owner.UserId
	view.name = owner.DisplayName
	view.likedToday = Aquarium.likedToday(visitorData, owner.UserId, Aquarium.day(os.time()))
	eventRemote:FireClient(visitor, "aquarium", view)
end

-- King plaques on the dock: the weekly global top 3 of each spot, or the
-- server record while the board is empty (Studio, or a new week).
local function updatePlaque(spot: number)
	local rows = {}
	for _, entry in boards[spot]:top() do
		if #rows >= 3 then
			break
		end
		local person = byUserId[entry.userId]
		local data = person and PlayerData.get(person)
		local frame = data and Gear.byId[Gear.view(data).frame or ""]
		table.insert(rows, {
			name = entry.name,
			kg = entry.value / 10,
			frame = if frame
				then Color3.fromRGB(frame.color[1], frame.color[2], frame.color[3])
				else nil,
		})
	end
	local best = serverBest[tostring(spot)]
	if #rows == 0 and best then
		rows[1] = { name = best.names, kg = best.kg }
	end
	Lobby.setKing(spot, rows)
end

local function updatePlaques()
	for spot in Fishing.SPOTS do
		updatePlaque(spot)
	end
end

Lobby.buildPlaques()
for spot, board in boards do
	board:onRefresh(function()
		updatePlaque(spot)
	end)
end
updatePlaques()

-- Tanks in the aquarium hall on the island open the same view.
Lobby.buildHall(function(visitor: Player, owner: Player)
	if owner ~= visitor then
		Telemetry.event(visitor, "aquarium_visit")
	end
	Telemetry.event(visitor, "hall_visit")
	showAquarium(visitor, owner)
end)

local function finite(value: any): boolean
	return typeof(value) == "number" and value == value and math.abs(value) < 1e6
end

-- A user id from the network: a whole number (ids are far above 1e6).
local function userIdArg(value: any): boolean
	return typeof(value) == "number"
		and value == value
		and value % 1 == 0
		and math.abs(value) < 2 ^ 53
end

inputRemote.OnServerEvent:Connect(function(player: Player, kind: any, a: any, b: any, c: any)
	if typeof(kind) ~= "string" then
		return
	end
	if kind == "lag" then
		if RunService:IsStudio() and finite(a) and table.find(Net.LAG_STEPS, a) then
			lagOf[player] = a / 1000
		end
		return
	elseif kind == "hello" then
		-- The client's listeners are ready: send what it may have missed.
		eventRemote:FireClient(player, "lobby", lobbyList(), serverBest)
		sendProgress(player)
		return
	elseif kind == "display" then
		local data = PlayerData.get(player)
		if data and typeof(a) == "string" and #a < 32 then
			local result = Aquarium.toggle(data, a)
			if result == "added" then
				Telemetry.event(player, "aquarium_display")
			end
			eventRemote:FireClient(player, "display", result)
			sendProgress(player)
		end
		return
	elseif kind == "buy" or kind == "decor" then
		local data = PlayerData.get(player)
		if data and typeof(a) == "string" and Decor.byId[a] then
			local price = Decor.byId[a].price or 0
			local result = if kind == "buy" then Decor.buy(data, a) else Decor.use(data, a)
			if result == "bought" then
				Telemetry.event(player, "decor_buy", price)
			end
			eventRemote:FireClient(player, "decorResult", { id = a, result = result })
			sendProgress(player)
		end
		return
	elseif kind == "shop" then
		local data = PlayerData.get(player)
		local context = if b == "escape" or b == "decor" or b == "shop" then b else nil
		if data and typeof(a) == "string" and Shop.PRODUCTS[a] then
			local result = Shop.offer(data, a)
			local session = sessionOf[player]
			if
				a == "revengeNow"
				and not (session and Progress.revengeAt(data, session.sim.spotIndex))
			then
				result = "no_fish"
			end
			if result == "ok" then
				Monetization.promptProduct(player, a, context)
			else
				eventRemote:FireClient(player, "decorResult", { id = a, result = result })
			end
		end
		return
	elseif kind == "gear" then
		local data = PlayerData.get(player)
		if data and typeof(a) == "string" and Gear.byId[a] then
			local result = Gear.equip(data, a)
			if result == "equipped" then
				Telemetry.event(player, "gear_equip_" .. a)
			end
			if Gear.byId[a].kind == "frame" then
				updatePlaques()
			end
			eventRemote:FireClient(player, "decorResult", { id = a, result = result })
			sendProgress(player)
			local session = sessionOf[player]
			if session then
				parkSession(session)
			end
			broadcastLobby()
		end
		return
	elseif kind == "paint" then
		local data = PlayerData.get(player)
		if
			data
			and typeof(a) == "string"
			and #a < 32
			and typeof(b) == "string"
			and Decor.byId[b]
		then
			local result = Decor.paint(data, a, b)
			if result == "painted" then
				Telemetry.event(player, "fish_paint_" .. b)
			end
			eventRemote:FireClient(player, "decorResult", { id = b, result = result })
			sendProgress(player)
		end
		return
	elseif kind == "visit" then
		local owner = if userIdArg(a) then byUserId[a] else nil
		if owner then
			if owner ~= player then
				Telemetry.event(player, "aquarium_visit")
			end
			showAquarium(player, owner)
		end
		return
	elseif kind == "like" then
		local owner = if userIdArg(a) then byUserId[a] else nil
		local data = PlayerData.get(player)
		local ownerData = owner and PlayerData.get(owner)
		if owner and data and ownerData then
			if
				Aquarium.like(data, player.UserId, ownerData, owner.UserId, Aquarium.day(os.time()))
			then
				Telemetry.event(player, "aquarium_like")
				eventRemote:FireClient(
					owner,
					"liked",
					{ name = player.DisplayName, pearls = Aquarium.LIKE_PEARLS }
				)
				sendProgress(owner)
			end
			showAquarium(player, owner)
		end
		return
	elseif kind == "stop" then
		if sessionOf[player] then
			leaveSession(player)
			Lobby.park(player, nil)
			Telemetry.event(player, "lobby_back")
			broadcastLobby()
		end
		return
	elseif kind == "join" then
		if finite(a) then
			joinBuddy(player, a)
		end
		return
	elseif kind == "invite" then
		Telemetry.event(player, "invite_" .. (if a == "nudge" then "nudge" else "button"))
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
				parkSession(session)
				broadcastLobby()
			end
		elseif kind == "leave" then
			if session:humans() == 2 then
				fishAlone(player, session.sim.spotIndex)
			end
		elseif kind == "spot" then
			if finite(a) then
				changeSpot(player, a)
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
	catchesThisSession[player] = 0
	task.spawn(loadAvatar, player)
	Lobby.assignTank(player)
	-- Players start on the island; a respawn while fishing goes back to the spot.
	player.CharacterAdded:Connect(function()
		task.defer(function()
			local session = sessionOf[player]
			if session then
				parkSession(session)
			end
		end)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

PlayerData.onLoaded(function(player)
	sendProgress(player)
	local session = sessionOf[player]
	local data = PlayerData.get(player)
	if session and session:humans() == 1 and data then
		local spot = data.lastSpot or 1
		if spot ~= session.sim.spotIndex and Progress.isOpen(data, spot) then
			session:setSpot(spot)
		end
		stockRevenge(session)
		broadcastLobby()
	end
end)

Players.PlayerRemoving:Connect(function(player)
	leaveSession(player)
	Lobby.park(player, nil) -- drops the bobber left on the water
	Lobby.releaseTank(player)
	byUserId[player.UserId] = nil
	local avatar = avatarFolder:FindFirstChild(tostring(player.UserId))
	if avatar then
		avatar:Destroy()
	end
	sessionOf[player], lagOf[player], rttOf[player], catchesThisSession[player] = nil, nil, nil, nil
	broadcastLobby()
end)

-- What the clients need to know about an event, without the sim's tables.
local function describe(event)
	local fish = event.fish
	return {
		type = event.type,
		reason = event.reason,
		size = if fish then fish.size.name else nil,
		species = if fish then fish.species else nil,
		kg = if fish then fish.kg else nil,
		shiny = if fish then fish.shiny else nil,
		giant = if fish then fish.giant else nil,
		revenge = if fish then fish.revenge else nil,
		swallowed = event.swallowed,
	}
end

local function onCaught(session, fish, people)
	local spot = session.sim.spotIndex
	local names = {}
	for _, person in people do
		table.insert(names, person.DisplayName)
	end
	local best = serverBest[tostring(spot)]
	local serverRecord = not best or fish.kg > best.kg
	if serverRecord then
		serverBest[tostring(spot)] = { kg = fish.kg, names = table.concat(names, " & ") }
		task.defer(updatePlaque, spot)
	end
	for _, person in people do
		local data = PlayerData.get(person)
		if data then
			local result = Progress.catch(data, spot, fish)
			catchesThisSession[person] = (catchesThisSession[person] or 0) + 1
			Telemetry.event(person, "fish_caught", fish.kg)
			Telemetry.event(person, "fish_caught_" .. fish.size.id)
			if fish.shiny then
				Telemetry.event(person, "fish_caught_shiny")
			end
			if #people == 2 then
				Telemetry.event(person, "fish_caught_duo")
			end
			if data.caught == 1 then
				Telemetry.onboardingStep(person, 2, "first_catch")
			elseif data.caught == 5 then
				Telemetry.onboardingStep(person, 3, "five_catches")
			end
			if result.revenge then
				Telemetry.event(person, "revenge_caught")
			end
			Telemetry.event(person, "pearls_earned", result.pearls)
			if result.newVariant then
				Telemetry.event(person, "codex_new_" .. result.newVariant)
			end
			if result.newSpecies or result.newVariant then
				Aquarium.afterCatch(data, fish.species)
			end
			for _, id in Decor.grantExclusives(data) do
				Telemetry.event(person, "decor_exclusive_" .. id)
				eventRemote:FireClient(
					person,
					"exclusive",
					{ id = id, spot = Decor.byId[id].exclusive }
				)
			end
			if result.opened then
				Telemetry.event(person, "spot_opened_" .. Fishing.SPOTS[result.opened].id)
			end
			boards[spot]:submit(person, math.floor(fish.kg * 10 + 0.5))
			eventRemote:FireClient(person, "catch", {
				species = fish.species,
				kg = fish.kg,
				newSpecies = result.newSpecies,
				newVariant = result.newVariant,
				rarity = result.rarity,
				pearls = result.pearls,
				giant = fish.giant,
				shiny = fish.shiny,
				opened = result.opened,
				revenge = result.revenge,
				record = result.record,
				serverRecord = serverRecord,
			})
			sendProgress(person)
		end
	end
	if serverRecord then
		broadcastLobby()
	end
end

local function onEscape(session, fish, people, reason: string)
	for _, person in people do
		Telemetry.event(person, "fish_lost_" .. reason)
		if fish.shiny then
			Telemetry.event(person, "fish_lost_shiny")
		end
		local data = PlayerData.get(person)
		if data and Progress.escape(data, session.sim.spotIndex, fish) then
			eventRemote:FireClient(person, "marked", { species = fish.species, kg = fish.kg })
			sendProgress(person)
		end
	end
end

-- Robux products (see Shop). Grants validate nothing that can fail after
-- mutating and never yield, as Monetization requires.
local function revengeNow(player: Player, data)
	task.delay(Shop.REVENGE_DELAY, function()
		local session = sessionOf[player]
		local preset = session and Progress.revengeAt(data, session.sim.spotIndex)
		if preset and player.Parent then
			session:addRevenge(preset) -- clients toast it when it shows up
		end
	end)
	eventRemote:FireClient(player, "revengeSoon", Shop.REVENGE_DELAY)
end

local shopProducts = {}
for name, product in Shop.PRODUCTS do
	shopProducts[name] = {
		id = product.id,
		grant = function(player: Player, data)
			if product.gear then
				if Gear.byId[product.gear].kind == "frame" then
					task.defer(updatePlaques)
				end
				if Gear.grant(data, product.gear) then
					eventRemote:FireClient(
						player,
						"decorResult",
						{ id = product.gear, result = "bought" }
					)
				end
				sendProgress(player)
				local session = sessionOf[player]
				if session then
					parkSession(session)
				end
				broadcastLobby()
			elseif product.item then
				if Decor.grant(data, product.item) then
					eventRemote:FireClient(
						player,
						"decorResult",
						{ id = product.item, result = "bought" }
					)
				end
				sendProgress(player)
			else
				revengeNow(player, data)
			end
		end,
	}
end
Monetization.start({ products = shopProducts })

local SEND_EVERY = 1 / Net.SEND_HZ
local sendClock = 0

RunService.Heartbeat:Connect(function(dt)
	dt = math.min(dt, 1 / 20)
	sendClock += dt
	local send = sendClock >= SEND_EVERY
	if send then
		sendClock = math.min(sendClock - SEND_EVERY, SEND_EVERY)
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
				if event.type == "caught" then
					onCaught(session, event.fish, people)
				elseif event.type == "escape" then
					onEscape(session, event.fish, people, event.reason)
				elseif event.type == "grab" then
					local baiter = byUserId[session.seats.bait or 0]
					local data = baiter and PlayerData.get(baiter)
					if baiter and data and data.caught == 0 then
						Telemetry.onboardingStep(baiter, 1, "first_hook")
					end
				end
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
	end
end)
