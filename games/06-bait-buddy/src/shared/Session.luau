-- One fishing session on the server: a Fishing sim with two seats, bait and
-- rod. An empty seat is played by a robot, so a player alone has the whole
-- game, and a second player takes the robot's place with one tap.
--
-- Pure (no instances): the server script feeds it network input, and lune
-- tests it. Fishing and Bots are passed in through Session.init.
--
-- Grabbing over the network: the bait's client sees the fish a little late,
-- so a grab that arrives just after the fish closed its mouth is checked
-- against the last few tenths of a second ("rewind"), capped at MAX_REWIND.

local Session = {}
Session.__index = Session

Session.MAX_REWIND = 0.35
Session.HISTORY = 0.5
Session.MAX_ROD_GRACE = 0.3

-- Extra snap grace for a rod player whose screen and button run `delay`
-- seconds behind the server (round trip plus snapshot wait), capped.
function Session.rodGrace(delay: number): number
	return math.clamp(delay, 0, Session.MAX_ROD_GRACE)
end

local Fishing, Bots

function Session.init(fishing, bots)
	Fishing, Bots = fishing, bots
end

function Session.new(id: number, rand: () -> number, spot: number?)
	local self = setmetatable({}, Session)
	self.id = id
	self.rand = rand
	self.sim = Fishing.new(rand, spot)
	self.seats = { bait = nil, rod = nil } -- user ids; nil is the robot
	self.rodBot = Bots.newRod(rand)
	self.baitBot = Bots.newBait(rand)
	self.history = {}
	self.rodReeling = false
	self.rodDelay = 0 -- seconds the rod player's screen and button run behind
	self.net = {
		grabs = 0,
		rewound = 0,
		misses = 0,
		duoSeconds = 0,
		caughtDuo = 0,
		lostDuo = 0,
		caughtSolo = 0,
		lostSolo = 0,
	}
	self:clearInputs()
	return self
end

function Session:clearInputs()
	self.moveX, self.moveY, self.moveSeq = 0, 0, 0
	self.pendingGrab = nil
	self.tickles = 0
	self.reel = false
end

function Session:roleOf(userId: number): string?
	for role, who in self.seats do
		if who == userId then
			return role
		end
	end
	return nil
end

function Session:humans(): number
	return (if self.seats.bait then 1 else 0) + (if self.seats.rod then 1 else 0)
end

function Session:freeRole(): string?
	return if not self.seats.bait then "bait" elseif not self.seats.rod then "rod" else nil
end

function Session:sit(userId: number, role: string?): string?
	role = role or self:freeRole()
	if not role or self.seats[role] ~= nil then
		return nil
	end
	self.seats[role] = userId
	self:clearInputs()
	return role
end

function Session:stand(userId: number): string?
	local role = self:roleOf(userId)
	if role then
		self.seats[role] = nil
		self:clearInputs()
	end
	return role
end

-- Swaps the two seats (person with person, or person with robot). Not while a
-- fish is on the line: nobody should lose a fish by tapping the wrong button.
function Session:swap(): boolean
	if self.sim.phase == "hooked" then
		return false
	end
	self.seats.bait, self.seats.rod = self.seats.rod, self.seats.bait
	self.rodBot = Bots.newRod(self.rand)
	self.baitBot = Bots.newBait(self.rand)
	self:clearInputs()
	return true
end

-- Moves the pair to another spot (a fresh pond). Not with a fish on the line.
function Session:setSpot(spot: number): boolean
	if self.sim.phase == "hooked" or spot == self.sim.spotIndex then
		return false
	end
	self.sim = Fishing.new(self.rand, spot)
	table.clear(self.history)
	self:clearInputs()
	return true
end

-- Puts the fish that got away back in the water, in place of a random one.
function Session:addRevenge(preset)
	for _, fish in self.sim.fish do
		if fish.revenge then
			return -- already one swimming
		end
	end
	table.remove(self.sim.fish, 1)
	self.sim:spawnFish(true, preset)
end

-- Input from the network; anything from someone not in that seat is ignored.

function Session:setMove(userId: number, x: number, y: number, seq: number)
	if self.seats.bait ~= userId then
		return
	end
	local magnitude = math.sqrt(x * x + y * y)
	if magnitude > 1 then
		x, y = x / magnitude, y / magnitude
	end
	self.moveX, self.moveY = x, y
	self.moveSeq = math.max(self.moveSeq, seq)
end

function Session:grab(userId: number, fishId: number, window: number)
	if self.seats.bait ~= userId then
		return
	end
	self.pendingGrab = { fishId = fishId, window = math.clamp(window, 0, Session.MAX_REWIND) }
end

function Session:tickle(userId: number, taps: number)
	if self.seats.bait == userId then
		self.tickles += math.clamp(taps, 0, 10)
	end
end

function Session:setReel(userId: number, held: boolean)
	if self.seats.rod == userId then
		self.reel = held
	end
end

function Session:fishById(id: number)
	for _, fish in self.sim.fish do
		if fish.id == id then
			return fish
		end
	end
	return nil
end

-- Whether the fish was within the bait's reach at some point in the last
-- `window` seconds of server time.
function Session:wasInReach(fishId: number, window: number): boolean
	local now = self.sim.time
	for index = #self.history, 1, -1 do
		local entry = self.history[index]
		if now - entry.t > window then
			break
		end
		if entry.ids[fishId] then
			return true
		end
	end
	return false
end

function Session:step(dt: number)
	local sim = self.sim
	local events = {}
	local input
	if self.seats.bait then
		input = {
			moveX = self.moveX,
			moveY = self.moveY,
			grab = false,
			tickles = self.tickles,
			reel = false,
		}
		self.tickles = 0
		local pending = self.pendingGrab
		self.pendingGrab = nil
		if pending and sim.phase == "free" and sim.grabCooldown <= 0 then
			self.net.grabs += 1
			local fish = if sim:grabbable() then nil else self:fishById(pending.fishId)
			if fish and fish.state ~= "hooked" and self:wasInReach(fish.id, pending.window) then
				sim:hook(fish, events)
				self.net.rewound += 1
			else
				input.grab = true -- grabs what is in reach now, or misses
			end
		end
	else
		input = Bots.bait(self.baitBot, sim, dt)
	end
	sim.graceBonus = if self.seats.rod then Session.rodGrace(self.rodDelay) else 0
	local reel = if self.seats.rod then self.reel else Bots.rod(self.rodBot, sim, dt)
	input.reel = reel
	self.rodReeling = reel and sim.phase == "hooked"

	for _, event in sim:step(dt, input) do
		table.insert(events, event)
	end

	local duo = self:humans() == 2
	if duo then
		self.net.duoSeconds += dt
	end
	for _, event in events do
		if event.type == "miss" and self.seats.bait then
			self.net.misses += 1
		elseif event.type == "caught" then
			if duo then
				self.net.caughtDuo += 1
			else
				self.net.caughtSolo += 1
			end
		elseif event.type == "escape" then
			if duo then
				self.net.lostDuo += 1
			else
				self.net.lostSolo += 1
			end
		end
	end

	local ids = {}
	if sim.phase == "free" then
		for _, fish in sim.fish do
			if Fishing.reachDistance(fish, sim.bait) then
				ids[fish.id] = true
			end
		end
	end
	table.insert(self.history, { t = sim.time, ids = ids })
	while self.history[1] and sim.time - self.history[1].t > Session.HISTORY do
		table.remove(self.history, 1)
	end
	return events
end

return Session
