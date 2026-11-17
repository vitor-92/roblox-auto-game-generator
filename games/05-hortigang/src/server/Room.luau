--!nocheck
-- A game room: one authoritative world, six hero seats (3 per team). Players take
-- over bot seats when they join and hand them back to bots when they leave.
-- Port of packages/server/src/room.ts. A "connection" here is a Player.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local IS_STUDIO = game:GetService("RunService"):IsStudio()

local S = require(ReplicatedStorage.Shared.Sim)
local Net = require(ReplicatedStorage.Shared.Net)

local Room = {}
Room.__index = Room

Room.MIN_SHARE_FOR_REWARD = 0.5
Room.REJOIN_SECONDS = 30
Room.TEAM_SWITCH_SECONDS = 20
local RESTART_SECONDS = 8
local NO_RESPAWN_JOIN_SECONDS = 8

local rng = Random.new()
local function random()
	return rng:NextNumber()
end

local function nowMs()
	return DateTime.now().UnixTimestampMillis
end

local function finite(v)
	return if type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge then v else 0
end

-- Port of sanitizeInput (protocol.ts).
function Room.sanitizeInput(mx, my, ax, ay, flags)
	local function c(v)
		return math.clamp(finite(v), -50, 50)
	end
	flags = if type(flags) == "number" then flags else 0
	return {
		move = { x = c(mx), y = c(my) },
		aim = { x = c(ax), y = c(ay) },
		attack = bit32.band(flags, Net.ATTACK) ~= 0,
		super = bit32.band(flags, Net.SUPER) ~= 0,
	}
end

function Room.teamSwitchOpen(world)
	return world.tick <= Room.TEAM_SWITCH_SECONDS * S.TICK_RATE or (world.match ~= nil and world.match.phase == "ended")
end

-- Six different characters for the six seats (the first three are blue), drawn by the seed.
function Room.lineupFor(seed)
	local ids = table.clone(S.CHARACTER_IDS)
	local state = (math.floor(seed) % 4294967296) + 1
	for i = #ids, 2, -1 do
		local r = S.nextRandom(state)
		state = r.state
		local j = math.floor(r.value * i) + 1
		ids[i], ids[j] = ids[j], ids[i]
	end
	return { ids[1], ids[2], ids[3], ids[4], ids[5], ids[6] }
end

local function freshStats(humans)
	return { humans = humans, quits = 0, drops = 0, rejoins = 0, overtime = false, recorded = false }
end

-- opts: { id, mode, seed, code, botLevel, equalLevels, ranked, training, tutorial (character),
--         onRecord(record), onCredit(credit), onRanked(credit), send(player, message) }
function Room.new(opts)
	local self = setmetatable({}, Room)
	self.id = opts.id
	self.mode = opts.mode
	self.seed = opts.seed or 1
	self.code = opts.code
	self.botLevel = opts.botLevel or "medium"
	self.equalLevels = opts.equalLevels == true
	self.training = opts.training == true
	self.onRecord = opts.onRecord or function() end
	self.onCredit = opts.onCredit or function() end
	self.onRanked = opts.onRanked
	self.send = opts.send
	self.ranked = opts.onRanked ~= nil
	self.pending = {}
	self.restartAtTick = nil
	self.stats = freshStats(0)
	self.heroState = {}
	self.sentNames = ""
	self.sentLooks = ""
	self.clock = 0
	self.rankedPlayers = {}
	self.waitLeft = if self.ranked then S.RANKED_WAIT_SECONDS * S.TICK_RATE else 0

	local lineup = Room.lineupFor(self.seed)
	self.slots = {}
	for t, team in { "blue", "red" } do
		for index = 0, 2 do
			table.insert(self.slots, {
				team = team,
				index = index,
				character = lineup[(t - 1) * 3 + index + 1],
				heroId = 0,
				conn = nil,
				name = "",
				userId = nil,
				reservedUntil = 0,
				seq = 0,
				ackSeq = 0,
				played = false,
				full = false,
				profile = nil,
				skin = nil,
				joinedTick = 0,
				playerKnockouts = 0,
				emoteTick = -math.huge,
				level = 1,
			})
		end
	end
	local names = S.botNames(#self.slots, {}, random)
	for i, slot in self.slots do
		slot.name = names[i] or "Bot"
	end

	if opts.tutorial then
		-- Tutorial: the player and a training dummy, no clock (sim/tutorial.ts).
		local t = S.createTutorial(opts.tutorial, self.seed)
		self.world = t.world
		self.tutorial = t.state
		self.slots = { self.slots[1] }
		self.slots[1].character = opts.tutorial
		self.slots[1].heroId = t.state.playerId or (t.world.heroes[1] and t.world.heroes[1].id)
	else
		self.world = self:buildWorld()
	end
	return self
end

function Room:waiting()
	return self.waitLeft > 0
end

function Room:pointsRange()
	local min, max
	for _, p in self.rankedPlayers do
		min = if min then math.min(min, p.points) else p.points
		max = if max then math.max(max, p.points) else p.points
	end
	return if min then { min = min, max = max } else nil
end

function Room:humanCount()
	local n = 0
	for _, s in self.slots do
		if s.conn then
			n += 1
		end
	end
	return n
end

function Room:reserved(slot)
	return slot.conn == nil and slot.userId ~= nil and slot.reservedUntil > self.clock
end

function Room:reservedCount()
	local n = 0
	for _, s in self.slots do
		if self:reserved(s) then
			n += 1
		end
	end
	return n
end

function Room:hasFreeSlot()
	for _, s in self.slots do
		if not s.conn and not self:reserved(s) then
			return true
		end
	end
	return false
end

function Room:noRespawn()
	return S.MODES[self.mode].respawnSeconds >= S.NEVER_RESPAWN_SECONDS
end

function Room:joinable()
	if self.tutorial or self.training then
		return false
	end
	local lateForNoRespawn = self:noRespawn() and self.world.tick > NO_RESPAWN_JOIN_SECONDS * S.TICK_RATE
	if self.ranked then
		return self:waiting() and self:hasFreeSlot()
	end
	return self.code == nil
		and self:hasFreeSlot()
		and not (self.world.match and self.world.match.phase == "ended")
		and not lateForNoRespawn
end

function Room:slotOf(conn)
	for _, s in self.slots do
		if s.conn == conn then
			return s
		end
	end
	return nil
end

function Room:has(conn)
	return self:slotOf(conn) ~= nil
end

function Room:heroOf(slot)
	return S.findHero(self.world, slot.heroId)
end

-- A player takes a seat, with their profile (progression): its level and skin.
function Room:join(conn, character, profile)
	if not S.isCharacterId(character) then
		error("unknown character " .. tostring(character))
	end
	if self.tutorial then
		local slot = self.slots[1]
		slot.conn = conn
		slot.name = conn.DisplayName
		slot.userId = conn.UserId
		slot.profile = profile
		slot.skin = if profile then S.wornSkin(profile, character) else nil
		local hero = self:heroOf(slot)
		if hero then
			hero.bot = false
		end
		self.send(conn, self:welcome(slot))
		return
	end
	local function humans(team)
		local n = 0
		for _, s in self.slots do
			if s.team == team and s.conn then
				n += 1
			end
		end
		return n
	end
	local team = if humans("blue") <= humans("red") then "blue" else "red"
	local function free(s)
		return not s.conn and not self:reserved(s)
	end
	local bots = S.filter(self.slots, function(s)
		return s.team == team and free(s)
	end)
	local slot = S.find(bots, function(s)
		return s.character == character
	end) or bots[1] or S.find(self.slots, free)
	if not slot then
		error("room is full")
	end

	slot.conn = conn
	slot.seq, slot.ackSeq = 0, 0
	slot.name = S.cleanName(conn.DisplayName)
	slot.userId = conn.UserId
	slot.profile = profile
	slot.skin = if profile then S.wornSkin(profile, character) else nil
	slot.level = if profile and not self.equalLevels then S.characterLevel(profile, character) else 1
	slot.joinedTick = self.world.tick
	slot.playerKnockouts = 0
	slot.played = true
	self.stats.humans += 1
	if slot.character ~= character then
		slot.character = character
		self:replaceHero(slot)
	else
		local hero = self:heroOf(slot)
		if hero then
			hero.bot = false
		end
	end
	self:syncLevels()
	if self.ranked and profile then
		self.rankedPlayers[profile.id] = { team = slot.team, points = S.rankedOf(profile, S.seasonOf(nowMs())).points, done = false }
	end
	if self:waiting() and not self:hasFreeSlot() then
		self:startRanked()
	end
	self.send(conn, self:welcome(slot))
end

-- Takes back a seat kept after a dropped connection (same Roblox user). Returns false if gone.
function Room:rejoin(conn)
	local slot = S.find(self.slots, function(s)
		return s.userId == conn.UserId and self:reserved(s)
	end)
	if not slot then
		return false
	end
	slot.conn = conn
	slot.reservedUntil = 0
	slot.played = true
	self.stats.rejoins += 1
	slot.seq, slot.ackSeq = 0, 0
	local hero = self:heroOf(slot)
	if hero then
		hero.bot = false
	end
	self.send(conn, self:welcome(slot))
	return true
end

-- A player left. `keepSeat` holds their seat for a while (dropped, not a choice to quit).
function Room:leave(conn, keepSeat)
	local slot = self:slotOf(conn)
	if not slot then
		return
	end
	slot.conn = nil
	if keepSeat then
		self.stats.drops += 1
	else
		self.stats.quits += 1
	end
	if keepSeat and slot.userId then
		slot.reservedUntil = self.clock + Room.REJOIN_SECONDS * S.TICK_RATE
	else
		self:freeSeat(slot)
	end
	local hero = self:heroOf(slot)
	if hero then
		hero.bot = true
		hero.botLevel = self.botLevel
	end
	self:syncLevels()
end

function Room:people()
	return S.filter(self.slots, function(s)
		return s.conn ~= nil or self:reserved(s)
	end)
end

-- Average level of the people in the room (rounded), or nil with nobody.
function Room:level()
	local people = self:people()
	if #people == 0 then
		return nil
	end
	return S.round(S.sum(people, function(s)
		return s.level
	end) / #people)
end

function Room:levelRange()
	local min, max
	for _, s in self:people() do
		min = if min then math.min(min, s.level) else s.level
		max = if max then math.max(max, s.level) else s.level
	end
	return if min then { min = min, max = max } else nil
end

function Room:seatLevel(slot)
	if self.equalLevels then
		return 1
	end
	if slot.conn or self:reserved(slot) then
		return slot.level
	end
	return self:level() or 1
end

function Room:syncLevels()
	if self.tutorial then
		return
	end
	for _, slot in self.slots do
		local hero = self:heroOf(slot)
		if hero then
			S.setHeroLevel(self.world, hero, self:seatLevel(slot))
		end
	end
end

function Room:countKnockouts()
	for _, event in self.world.events do
		if event.type == "death" then
			local victim = S.findHero(self.world, event.heroId)
			if victim and not S.CHARACTERS[victim.character].unit then
				local killer = S.creditedHero(self.world, event.killerId)
				local slot = killer and S.find(self.slots, function(s)
					return s.heroId == killer.id
				end)
				if slot and slot.heroId ~= victim.id then
					slot.playerKnockouts += 1
				end
			end
		end
	end
end

function Room:freeSeat(slot)
	if slot.profile then
		self:forfeit(slot.profile.id)
	end
	slot.userId = nil
	slot.name = self:newBotName(slot)
	slot.profile = nil
	slot.skin = nil
	slot.level = 1
end

function Room:newBotName(slot)
	local taken = {}
	for _, s in self.slots do
		if s ~= slot then
			table.insert(taken, s.name)
		end
	end
	return S.botNames(1, taken, random)[1] or slot.name
end

function Room:botSeats()
	local out = {}
	for _, s in self.slots do
		if not s.conn and not self:reserved(s) then
			table.insert(out, s.heroId)
		end
	end
	return out
end

function Room:forfeit(profileId)
	local player = self.rankedPlayers[profileId]
	if not player or player.done then
		return
	end
	if self:waiting() then
		self.rankedPlayers[profileId] = nil
		return
	end
	if self.world.match and self.world.match.phase == "ended" then
		return
	end
	player.done = true
	if self.onRanked then
		self.onRanked({ conn = nil, profileId = profileId, match = { outcome = "loss", opponents = self:opponentsOf(player.team), left = true } })
	end
end

function Room:startRanked()
	self.waitLeft = 0
	local total, n = 0, 0
	for _, p in self.rankedPlayers do
		total += p.points
		n += 1
	end
	if n == 0 then
		return
	end
	self.botLevel = S.rankedBotLevel(total / n)
	for _, hero in self.world.heroes do
		if hero.bot then
			hero.botLevel = self.botLevel
		end
	end
end

function Room:opponentsOf(team)
	local total, n = 0, 0
	for _, p in self.rankedPlayers do
		if p.team ~= team then
			total += p.points
			n += 1
		end
	end
	return if n > 0 then S.round(total / n) else nil
end

-- The player's profile changed (skin, level up, new ranked points): seat picks it up.
function Room:attachProfile(conn, profile)
	local slot = self:slotOf(conn)
	if not slot then
		return
	end
	slot.profile = profile
	slot.skin = S.wornSkin(profile, slot.character)
	slot.level = if self.equalLevels then 1 else S.characterLevel(profile, slot.character)
	self:syncLevels()
	if self.ranked and self:waiting() then
		self.rankedPlayers[profile.id] = { team = slot.team, points = S.rankedOf(profile, S.seasonOf(nowMs())).points, done = false }
	end
end

function Room:emote(conn, emote)
	local slot = self:slotOf(conn)
	if not slot then
		return false
	end
	local since = self.world.tick - slot.emoteTick
	if since >= 0 and since < S.EMOTE_COOLDOWN_SECONDS * S.TICK_RATE then
		return false
	end
	slot.emoteTick = self.world.tick
	table.insert(self.pending, { type = "emote", heroId = slot.heroId, emote = emote })
	return true
end

function Room:switchTeam(conn, team)
	local from = self:slotOf(conn)
	if self.code == nil or not from or from.team == team or not Room.teamSwitchOpen(self.world) then
		return false
	end
	local to = S.find(self.slots, function(s)
		return s.team == team and not s.conn and not self:reserved(s)
	end)
	if not to then
		return false
	end
	to.conn = conn
	to.name = from.name
	to.userId = from.userId
	to.seq, to.ackSeq = 0, 0
	to.played = true
	to.character = from.character
	to.profile = from.profile
	to.skin = from.skin
	to.joinedTick = from.joinedTick
	to.playerKnockouts = from.playerKnockouts
	to.level = from.level
	to.emoteTick = from.emoteTick
	from.conn = nil
	from.profile = nil -- don't forfeit: the player is still here
	self:freeSeat(from)
	local left = self:heroOf(from)
	if left then
		left.bot = true
		left.botLevel = self.botLevel
	end
	self:replaceHero(to)
	self:syncLevels()
	self.send(conn, self:welcome(to))
	return true
end

function Room:setInput(conn, input, seq)
	local slot = self:slotOf(conn)
	if not slot then
		return
	end
	S.setHeroInput(self.world, slot.heroId, input)
	if type(seq) == "number" and seq == seq then
		slot.seq = seq
	end
end

-- Studio only (called from tick behind IS_STUDIO): a player whose "Autopilot" attribute
-- is true is played by the bot AI, so gameplay videos can be recorded with the real
-- camera and HUD. While it is on, the player also plays under a made-up name like the bots',
-- so their Roblox name never shows in a recording. Set it from the Studio command bar on the server:
--   game.Players:GetPlayers()[1]:SetAttribute("Autopilot", true)
function Room:applyAutopilot()
	for _, slot in self.slots do
		local hero = slot.conn and self:heroOf(slot)
		if hero then
			local on = slot.conn:GetAttribute("Autopilot") == true
			if on ~= (slot.autopilot == true) then
				slot.autopilot = on
				hero.bot = on
				if on then
					hero.botLevel = "hard"
					slot.realName = slot.name
					slot.name = self:newBotName(slot)
				elseif slot.realName then
					slot.name = slot.realName
					slot.realName = nil
				end
			end
		end
	end
end

-- The client is looking at the chest / result: the hero stands still.
function Room:idle(conn)
	local slot = self:slotOf(conn)
	if slot then
		S.setHeroInput(self.world, slot.heroId, {})
	end
end

local function nameMap(self)
	local out = {}
	for _, s in self.slots do
		out[tostring(s.heroId)] = s.name
	end
	return out
end

local function looksMap(self)
	local out = {}
	for _, s in self.slots do
		if s.skin then
			out[tostring(s.heroId)] = { skin = s.skin }
		end
	end
	return out
end

-- Snapshot message (port of snapshotOf). heroState nil: every hero whole.
function Room:snapshot(heroState, includeNames, includeLooks, acks, extra)
	local msg = {
		t = "snapshot",
		tick = self.world.tick,
		heroes = Net.encodeHeroes(self.world.heroes, heroState),
		projectiles = Net.compact(self.world.projectiles),
		zones = Net.compact(self.world.zones),
		match = self.world.match,
		objective = Net.compact(self.world.objective),
		chaos = Net.compact(self.world.chaos),
		events = Net.compact(self.pending),
		acks = acks,
	}
	if includeNames then
		msg.names = nameMap(self)
		msg.bots = self:botSeats()
	end
	if includeLooks then
		msg.looks = looksMap(self)
	end
	if self.tutorial then
		msg.tutorial = self.tutorial
	end
	if extra then
		for k, v in extra do
			msg[k] = v
		end
	end
	return msg
end

local function encodeKey(v)
	return HttpService:JSONEncode(v)
end

-- Advances one simulation tick; sends snapshots and restarts finished matches.
function Room:tick()
	self.clock += 1
	for _, slot in self.slots do
		if not slot.conn and slot.userId and slot.reservedUntil <= self.clock then
			self:freeSeat(slot)
			self:syncLevels()
		end
	end
	if self:waiting() then
		self.waitLeft -= 1
		if not self:waiting() then
			self:startRanked()
		end
		if self.clock % Net.SNAPSHOT_EVERY_TICKS == 0 then
			self:sendWaiting()
		end
		return
	end
	if self.paused then
		return
	end
	for _, slot in self.slots do
		slot.ackSeq = slot.seq
	end
	if IS_STUDIO then
		self:applyAutopilot()
	end
	S.step(self.world)
	if self.tutorial then
		S.advanceTutorial(self.world, self.tutorial)
	end
	for _, e in self.world.events do
		table.insert(self.pending, e)
	end
	self:countKnockouts()

	if self.world.tick % Net.SNAPSHOT_EVERY_TICKS == 0 then
		local acks = {}
		for _, s in self.slots do
			if s.conn then
				acks[tostring(s.heroId)] = s.ackSeq
			end
		end
		local namesKey = encodeKey({ nameMap(self), self:botSeats() })
		local namesChanged = namesKey ~= self.sentNames
		self.sentNames = namesKey
		local looksKey = encodeKey(looksMap(self))
		local looksChanged = looksKey ~= self.sentLooks
		self.sentLooks = looksKey
		local anyFull = S.some(self.slots, function(s)
			return s.conn ~= nil and s.full
		end)
		local full = if anyFull then self:snapshot(nil, true, true, acks) else nil
		local delta = self:snapshot(self.heroState, namesChanged, looksChanged, acks)
		self.pending = {}
		for _, slot in self.slots do
			if slot.conn then
				self.send(slot.conn, if slot.full then full else delta)
				slot.full = false
			end
		end
	end

	local match = self.world.match
	if match and match.phase == "overtime" then
		self.stats.overtime = true
	end
	if match and match.phase == "ended" then
		self:record(true)
		if not self.restartAtTick then
			self.restartAtTick = self.world.tick + RESTART_SECONDS * S.TICK_RATE
		end
		if self.world.tick >= self.restartAtTick and not self.holdRestart then
			self:restart()
		end
	end
end

function Room:sendWaiting()
	local waiting = math.ceil(self.waitLeft / S.TICK_RATE)
	local acks = {}
	for _, s in self.slots do
		if s.conn then
			acks[tostring(s.heroId)] = s.seq
		end
	end
	self.sentNames = encodeKey({ nameMap(self), self:botSeats() })
	self.sentLooks = encodeKey(looksMap(self))
	local saved = self.pending
	self.pending = {}
	local anyFull = S.some(self.slots, function(s)
		return s.conn ~= nil and s.full
	end)
	local full = if anyFull then self:snapshot(nil, true, true, acks, { waiting = waiting }) else nil
	local delta = self:snapshot(self.heroState, true, true, acks, { waiting = waiting })
	self.pending = saved
	for _, slot in self.slots do
		if slot.conn then
			self.send(slot.conn, if slot.full then full else delta)
			slot.full = false
		end
	end
end

function Room:restart()
	self.seed += 1
	self.restartAtTick = nil
	self.pending = {}
	if self.ranked then
		self.waitLeft = S.RANKED_WAIT_SECONDS * S.TICK_RATE
		self.rankedPlayers = {}
	end
	local taken = {}
	for _, s in self.slots do
		if s.conn or self:reserved(s) then
			taken[s.character] = true
		end
	end
	local fresh = S.filter(Room.lineupFor(self.seed), function(id)
		return not taken[id]
	end)
	local free = S.filter(self.slots, function(s)
		return not s.conn and not self:reserved(s)
	end)
	local others = {}
	for _, s in self.slots do
		if not table.find(free, s) then
			table.insert(others, s.name)
		end
	end
	local names = S.botNames(#free, others, random)
	for i, slot in free do
		slot.character = table.remove(fresh, 1) or slot.character
		slot.name = names[i] or slot.name
	end
	self.world = self:buildWorld()
	self.heroState = {}
	self.sentNames = ""
	self.sentLooks = ""
	self.stats = freshStats(self:humanCount())
	for _, slot in self.slots do
		slot.played = slot.conn ~= nil
		slot.joinedTick = 0
		slot.playerKnockouts = 0
		if self.ranked and slot.conn and slot.profile then
			self.rankedPlayers[slot.profile.id] =
				{ team = slot.team, points = S.rankedOf(slot.profile, S.seasonOf(nowMs())).points, done = false }
		end
		if slot.conn then
			self.send(slot.conn, self:welcome(slot))
		end
	end
end

function Room:close()
	self:record(false)
end

function Room:record(finished)
	if self.stats.recorded or self.stats.humans == 0 or self.tutorial then
		return
	end
	self.stats.recorded = true
	local match = self.world.match
	local freeForAll = S.MODES[self.mode].freeForAll
	local function won(slot)
		if not finished or not match then
			return false
		end
		if freeForAll then
			return match.winnerHeroId == slot.heroId
		end
		return match.winner == slot.team
	end
	local heroes = {}
	for _, s in self.slots do
		table.insert(heroes, { team = s.team, character = s.character, human = s.played, won = won(s) })
	end
	self.onRecord({
		v = 1,
		at = DateTime.now():ToIsoDate(),
		room = self.id,
		mode = self.mode,
		private = self.code ~= nil,
		training = self.training,
		botLevel = self.botLevel,
		finished = finished,
		seconds = S.round((10 * self.world.tick) / S.TICK_RATE) / 10,
		overtime = self.stats.overtime,
		score = if match and match.score then table.clone(match.score) else { blue = 0, red = 0 },
		winner = if finished and match then match.winner else nil,
		heroes = heroes,
		humans = self.stats.humans,
		quits = self.stats.quits,
		drops = self.stats.drops,
		rejoins = self.stats.rejoins,
	})
	if not finished then
		return
	end
	for profileId, player in self.rankedPlayers do
		if not player.done then
			player.done = true
			local outcome = if not match or match.winner == nil or match.winner == "draw"
				then "draw"
				elseif match.winner == player.team then "win"
				else "loss"
			local holder = S.find(self.slots, function(s)
				return s.profile ~= nil and s.profile.id == profileId
			end)
			if self.onRanked then
				self.onRanked({ conn = holder and holder.conn, profileId = profileId, match = { outcome = outcome, opponents = self:opponentsOf(player.team) } })
			end
		end
	end
	for _, slot in self.slots do
		if slot.conn and slot.profile then
			if self.world.tick - slot.joinedTick >= self.world.tick * Room.MIN_SHARE_FOR_REWARD then
				self.onCredit({
					conn = slot.conn,
					profileId = slot.profile.id,
					character = slot.character,
					won = won(slot),
					knockouts = slot.playerKnockouts,
					training = self.training,
				})
			end
		end
	end
end

function Room:buildWorld()
	local layout = S.layoutFor(self.mode)
	local world = S.createWorld({ seed = self.seed, layout = layout, mode = self.mode })
	for _, slot in self.slots do
		-- spawns[team] is a TS array: seat index is 0-based data.
		local spawn = layout.spawns[slot.team][slot.index + 1]
		local hero = S.spawnHero(world, slot.character, slot.team, spawn, {
			bot = slot.conn == nil,
			botLevel = self.botLevel,
			level = self:seatLevel(slot),
		})
		slot.heroId = hero.id
	end
	return world
end

function Room:replaceHero(slot)
	local old = self:heroOf(slot)
	S.retain(self.world.heroes, function(h)
		return h.id ~= slot.heroId
	end)
	local layout = S.layoutFor(self.mode)
	local hero = S.spawnHero(self.world, slot.character, slot.team, layout.spawns[slot.team][slot.index + 1], {
		bot = slot.conn == nil,
		botLevel = self.botLevel,
		level = self:seatLevel(slot),
	})
	if old and not old.alive and self:noRespawn() then
		hero.alive = false
		hero.hp = 0
		hero.respawnTicks = old.respawnTicks
		hero.pos = { x = old.pos.x, y = old.pos.y }
	end
	slot.heroId = hero.id
end

function Room:welcome(slot)
	slot.full = true
	local modeDef = S.MODES[self.mode]
	return {
		t = "welcome",
		roomId = self.id,
		roomCode = self.code,
		mode = self.mode,
		botLevel = self.botLevel,
		equalLevels = self.equalLevels,
		training = self.training,
		tutorial = self.tutorial ~= nil,
		heroId = slot.heroId,
		team = slot.team,
		layout = if modeDef then modeDef.layout else "horta",
		arena = self.world.arena,
		obstacles = Net.compact(self.world.obstacles),
		bushes = Net.compact(self.world.bushes),
		names = nameMap(self),
		bots = self:botSeats(),
		looks = looksMap(self),
		ranked = self.ranked or nil,
		waiting = if self:waiting() then math.ceil(self.waitLeft / S.TICK_RATE) else nil,
	}
end

return Room
