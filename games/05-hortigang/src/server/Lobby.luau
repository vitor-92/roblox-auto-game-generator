--!nocheck
-- Matchmaking and room bookkeeping inside this Roblox server: public rooms by mode
-- and level, quick match, private rooms by code, training, tutorial and ranked.
-- Port of packages/server/src/lobby.ts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local S = require(ReplicatedStorage.Shared.Sim)
local Room = require(script.Parent.Room)
local Profiles = require(script.Parent.Profiles)
local Ranking = require(script.Parent.Ranking)

local Lobby = {}

Lobby.MAX_ROOMS = 40
Lobby.MATCH_LEVEL_GAP = 8
Lobby.ROOM_CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
Lobby.ROOM_CODE_LENGTH = 5

-- When on, training matches also give chests (tokens only, no Magic Seeds), one per minute.
Lobby.TRAINING_CHESTS = true
local TRAINING_CHEST_COOLDOWN = 60

local rooms = {} -- id -> Room
local byCode = {} -- code -> Room
local roomOf = {} -- Player -> Room
local joining = {} -- Player -> true
local nextRoomId = 1
local lastTrainingChest = {} -- userId -> os.clock()
local send -- function(player, message)
local rng = Random.new()

local function nowMs()
	return DateTime.now().UnixTimestampMillis
end

local function log(line)
	print("[lobby] " .. line)
end

function Lobby.init(sendFn)
	send = sendFn
end

function Lobby.roomFor(player)
	return roomOf[player]
end

-- `message` is the Portuguese text; a text with numbers in it also carries `key` (the template,
-- with {placeholders}) and `vars`, so the client can show it in the player's language.
local function sendError(player, text, key, vars)
	send(player, { t = "error", message = text, key = key, vars = vars })
end

local function normalizeRoomCode(raw)
	if type(raw) ~= "string" then
		return nil
	end
	local code = string.upper((string.gsub(raw, "%s", "")))
	if #code ~= Lobby.ROOM_CODE_LENGTH then
		return nil
	end
	for i = 1, #code do
		if not string.find(Lobby.ROOM_CODE_ALPHABET, string.sub(code, i, i), 1, true) then
			return nil
		end
	end
	return code
end

local function newCode()
	while true do
		local chars = {}
		for i = 1, Lobby.ROOM_CODE_LENGTH do
			local k = rng:NextInteger(1, #Lobby.ROOM_CODE_ALPHABET)
			chars[i] = string.sub(Lobby.ROOM_CODE_ALPHABET, k, k)
		end
		local code = table.concat(chars)
		if not byCode[code] then
			return code
		end
	end
end

local function roomCount()
	local n = 0
	for _ in rooms do
		n += 1
	end
	return n
end

local credit, creditRanked

local function createRoom(mode, opts)
	opts = opts or {}
	if roomCount() >= Lobby.MAX_ROOMS then
		error({ join = "Servidor lotado. Tente de novo em instantes." })
	end
	local id = "r" .. nextRoomId
	nextRoomId += 1
	local room = Room.new({
		id = id,
		mode = mode,
		seed = rng:NextInteger(1, 99999),
		code = opts.code,
		botLevel = opts.botLevel or "medium",
		equalLevels = opts.equalLevels,
		training = opts.training,
		tutorial = opts.tutorial,
		onRecord = function(record)
			log("match " .. game:GetService("HttpService"):JSONEncode(record))
		end,
		onCredit = function(c)
			credit(c)
		end,
		onRanked = if opts.ranked then function(c)
			creditRanked(c)
		end else nil,
		send = function(player, message)
			send(player, message)
		end,
	})
	rooms[id] = room
	if opts.code then
		byCode[opts.code] = room
	end
	log(`room {id} created ({mode}{if opts.ranked then ", ranked" else ""}{if opts.code then ", private " .. opts.code else ""}{if opts.training then ", training" else ""}{if opts.tutorial then ", tutorial" else ""})`)
	return room
end

local function dropIfEmpty(room)
	if not room or room:humanCount() > 0 or room:reservedCount() > 0 then
		return
	end
	room:close()
	rooms[room.id] = nil
	if room.code then
		byCode[room.code] = nil
	end
	log(`room {room.id} closed`)
end

-- End of a match: the player's chest goes into their profile; they see what was inside.
function credit(c)
	local player = c.conn
	if not player or not player.Parent then
		return
	end
	if c.training then
		if not Lobby.TRAINING_CHESTS then
			return
		end
		local last = lastTrainingChest[player.UserId]
		if last and os.clock() - last < TRAINING_CHEST_COOLDOWN then
			return
		end
		lastTrainingChest[player.UserId] = os.clock()
	end
	local reward
	local profile = Profiles.update(player, function(p)
		local chest = S.rollChest(c.character, { won = c.won, knockouts = c.knockouts }, function()
			return rng:NextNumber()
		end)
		if c.training then
			-- Training: tokens, but no Magic Seeds (bots must not become a farm).
			chest.magicSeeds = 0
		end
		reward = { character = c.character, won = c.won, chest = chest }
		return S.applyMatch(p, reward)
	end)
	if profile and reward then
		send(player, { t = "progress", reward = reward, profile = profile })
	end
end

-- A ranked match moved a player's points.
function creditRanked(c)
	local player = c.conn
	if not player then
		-- Gone: apply to the stored profile when possible (only if still cached here).
		for p, _ in roomOf do
			if tostring(p.UserId) == c.profileId then
				player = p
			end
		end
		if not player then
			player = game:GetService("Players"):GetPlayerByUserId(tonumber(c.profileId) or 0)
		end
	end
	if not player then
		return
	end
	local result
	local profile = Profiles.update(player, function(p)
		local applied = S.applyRanked(p, c.match, nowMs())
		result = applied.result
		return applied.profile
	end)
	if not profile or not result then
		return
	end
	log(`ranked: {result.outcome}{if c.match.left then " (left)" else ""} {result.before} -> {result.after}`)
	Ranking.submit(player, profile)
	if c.conn then
		send(player, { t = "ranked", result = result, profile = profile })
		local room = roomOf[player]
		if room then
			room:attachProfile(player, profile)
		end
	end
end

local function pickRankedRoom(profile)
	if not profile then
		error({ join = "Seu perfil ainda está carregando. Tente de novo." })
	end
	if not S.canPlayRanked(profile) then
		local total, left = S.RANKED_MIN_MATCHES, S.RANKED_MIN_MATCHES - profile.matches
		error({
			join = `A ranqueada abre depois de {total} partidas online. Faltam {left}.`,
			key = "A ranqueada abre depois de {total} partidas online. Faltam {left}.",
			vars = { total = total, left = left },
		})
	end
	local now = nowMs()
	local mode = S.rankedMode(now)
	local points = S.rankedOf(profile, S.seasonOf(now)).points
	local function fits(room)
		local range = room:pointsRange()
		return not range or math.max(range.max, points) - math.min(range.min, points) <= S.RANKED_POINTS_GAP
	end
	local best
	for _, room in rooms do
		if room.ranked and room.mode == mode and room:joinable() and fits(room) then
			if not best or room:humanCount() > best:humanCount() then
				best = room
			end
		end
	end
	return best or createRoom(mode, { botLevel = S.rankedBotLevel(points), ranked = true })
end

local function pickRoom(message, level)
	local requested = message.mode
	if requested ~= S.QUICK_MATCH and not S.MODES[requested] then
		error({ join = "Modo de jogo desconhecido." })
	end
	if message.room ~= nil then
		local code = normalizeRoomCode(message.room)
		local room = code and byCode[code]
		if not room then
			error({ join = "Sala não encontrada. Confira o código." })
		end
		if not room:hasFreeSlot() then
			error({ join = "Essa sala está cheia." })
		end
		return room
	end
	local mode = if requested == S.QUICK_MATCH then S.quickRotationMode(nowMs()) else requested
	local botLevel = if type(message.botLevel) == "string" and S.isBotLevel(message.botLevel) then message.botLevel else "medium"
	if message.tutorial then
		return createRoom("food-fight", { tutorial = message.character })
	end
	if message.training then
		return createRoom(mode, { training = true, botLevel = botLevel })
	end
	if message.create then
		return createRoom(mode, { code = newCode(), botLevel = botLevel, equalLevels = message.equalLevels == true })
	end
	local function fits(room)
		local range = room:levelRange()
		return not range or math.max(range.max, level) - math.min(range.min, level) <= Lobby.MATCH_LEVEL_GAP
	end
	local function gap(room)
		return math.abs((room:level() or level) - level)
	end
	local best
	for _, room in rooms do
		if not room.ranked and room:joinable() and fits(room) and (requested == S.QUICK_MATCH or room.mode == mode) then
			if
				not best
				or room:humanCount() > best:humanCount()
				or (room:humanCount() == best:humanCount() and gap(room) < gap(best))
			then
				best = room
			end
		end
	end
	return best or createRoom(mode)
end

-- message: { mode, character, room?, create?, botLevel?, equalLevels?, ranked?, training?, tutorial? }
function Lobby.join(player, message)
	if type(message) ~= "table" or roomOf[player] or joining[player] then
		return
	end
	if not S.isCharacterId(message.character) then
		sendError(player, "Personagem desconhecido.")
		return
	end
	joining[player] = true
	local data = Profiles.load(player)
	if not joining[player] then
		return -- left while loading
	end
	joining[player] = nil
	local profile = data and data.profile
	-- Back after a drop: the same seat.
	for _, room in rooms do
		if room:rejoin(player) then
			roomOf[player] = room
			room:attachProfile(player, profile)
			log(`room {room.id}: player reconnected`)
			return
		end
	end
	local room
	local good, err = pcall(function()
		local level = if profile then S.characterLevel(profile, message.character) else 1
		if message.ranked == true and message.room == nil and not message.create then
			room = pickRankedRoom(profile)
		else
			room = pickRoom(message, level)
		end
		room:join(player, message.character, profile)
		roomOf[player] = room
		log(`room {room.id}{if room.code then " [" .. room.code .. "]" else ""}: {room:humanCount()} human(s)`)
	end)
	if not good then
		local text = if type(err) == "table" and err.join then err.join else "Não foi possível entrar na partida."
		if not (type(err) == "table" and err.join) then
			warn("[lobby] join failed: " .. tostring(err))
		end
		if type(err) == "table" and err.join then
			sendError(player, text, err.key, err.vars)
		else
			sendError(player, text)
		end
		dropIfEmpty(room)
	end
end

function Lobby.emote(player, emote)
	if S.isEmoteId(emote) then
		local room = roomOf[player]
		if room then
			room:emote(player, emote)
		end
	end
end

function Lobby.switchTeam(player, team)
	if team ~= "blue" and team ~= "red" then
		return
	end
	local room = roomOf[player]
	if room and room:switchTeam(player, team) then
		log(`room {room.id}: player moved to {team}`)
	end
end

function Lobby.input(player, input, seq)
	local room = roomOf[player]
	if room then
		room:setInput(player, input, seq)
	end
end

-- Training: pause/resume (the match stops while the pause menu is open).
function Lobby.setPaused(player, paused)
	local room = roomOf[player]
	if room and (room.training or room.tutorial) then
		room.paused = paused == true
	end
end

function Lobby.attachProfile(player, profile)
	local room = roomOf[player]
	if room then
		room:attachProfile(player, profile)
	end
end

-- `dropped`: the player left the game (not a choice to go back to the menu).
function Lobby.leave(player, dropped)
	joining[player] = nil
	local room = roomOf[player]
	if not room then
		return
	end
	room:leave(player, dropped == true)
	roomOf[player] = nil
	dropIfEmpty(room)
end

function Lobby.tick()
	for _, room in rooms do
		local good, err = pcall(room.tick, room)
		if not good then
			warn(`[lobby] room {room.id} tick failed: {err}`)
		end
		dropIfEmpty(room)
	end
end

function Lobby.stats()
	local players = 0
	for _ in roomOf do
		players += 1
	end
	return { rooms = roomCount(), players = players }
end

return Lobby
