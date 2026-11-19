-- Pure rules of Bait Buddy's fishing (grown from toys/bait-buddy): no
-- instances, so they run under lune as well.
-- The world is a 2D slice seen from the side: x to the right, y up, water
-- surface at y = 0. The rod tip hangs the line from WORLD.anchor.
--
-- One fishing trip: the bait swims while it has breath, gets in front of a
-- fish, and grabs it when the fish lunges. Then the rod reels against the
-- fish's pull: too much tension snaps the line, too little lets the fish take
-- the line to the deep. Big fish may swallow the bait, which must tickle its
-- way out in 5 seconds.
--
-- Spots set the difficulty: the pier is the gentle one; the reef and the
-- abyss have bigger fish, shorter warnings before a dash, fake dashes, less
-- breath, a shorter grab window and sharks that hunt the bait.

local Fishing = {}
Fishing.__index = Fishing

Fishing.WORLD = {
	anchorX = 0,
	anchorY = 6,
	surface = 0,
	bottom = -70,
	left = -70,
	right = 70,
	lineMax = 78,
	landLength = 8,
}

Fishing.TUNING = {
	baitSpeed = 16,
	breathSeconds = 30, -- underwater, from full to empty
	breathRefillSeconds = 3,
	grabCooldown = 0.8,
	missScareRadius = 15,
	fishCount = 9,
	shinyChance = 0.04,
	giantFrom = 0.95, -- a fish rolled in the top 5% of its weight range is a giant
	shinyPull = 1.15, -- shiny fish pull this much harder...
	shinyRest = 0.65, -- ...and rest this share of the usual time between dashes
	reelSpeed = 10,
	lineOutSpeed = 12,
	snapGrace = 0.35, -- seconds at full tension before the line snaps
	dashJerk = 0.2, -- tension jump when a fish starts a dash while the reel is held
	dashPull = { 1.2, 2.1 }, -- each dash pulls with a strength drawn from this range
	restPull = 0.55,
	resistShare = 0.35, -- pulling against the fish cuts its pull by up to this
	swallowSeconds = 5,
	stunSeconds = 2,
	resetSeconds = 1.2,
}

-- depth = { top, bottom } of where the fish likes to swim.
Fishing.SIZES = {
	{
		id = "S",
		name = "Small",
		radius = 1.6,
		pull = 0.25,
		kg = { 1, 3 },
		swallow = 0,
		tickles = 0,
		depth = { -6, -28 },
		speed = 7,
	},
	{
		id = "M",
		name = "Medium",
		radius = 2.6,
		pull = 0.45,
		kg = { 4, 10 },
		swallow = 0,
		tickles = 0,
		depth = { -14, -44 },
		speed = 6,
	},
	{
		id = "L",
		name = "Large",
		radius = 4,
		pull = 0.7,
		kg = { 12, 30 },
		swallow = 0.12,
		tickles = 14,
		depth = { -28, -58 },
		speed = 5,
	},
	{
		id = "XL",
		name = "Huge",
		radius = 6.5,
		pull = 0.95,
		kg = { 40, 120 },
		swallow = 0.22,
		tickles = 20,
		depth = { -42, -64 },
		speed = 4,
	},
}

-- weights: how often each size spawns. tell: seconds the hooked fish shakes
-- before a dash (0: no warning). feint: chance a shake is not followed by a
-- dash. lunge: seconds a fish keeps its mouth open. reach: grab reach beyond
-- the fish's radius. riseRate: how fast tension climbs while reeling.
Fishing.SPOTS = {
	{
		id = "pier",
		name = "Pier",
		weights = { S = 40, M = 32, L = 20, XL = 8 },
		pullMul = 1,
		riseRate = 2.6,
		tell = 0,
		feint = 0,
		lunge = 0.55,
		reach = 2.5,
		breath = 30,
		sharks = 0,
		sharkSpeed = 0,
	},
	{
		id = "reef",
		name = "Reef",
		weights = { S = 18, M = 34, L = 32, XL = 16 },
		pullMul = 1.1,
		riseRate = 3.4,
		tell = 0.35,
		feint = 0.25,
		lunge = 0.42,
		reach = 2,
		breath = 24,
		sharks = 1,
		sharkSpeed = 8,
	},
	{
		id = "abyss",
		name = "Abyss",
		weights = { S = 4, M = 22, L = 42, XL = 32 },
		pullMul = 1.2,
		riseRate = 4.2,
		tell = 0.22,
		feint = 0.4,
		lunge = 0.32,
		reach = 1.6,
		breath = 20,
		sharks = 1,
		sharkSpeed = 10,
	},
}

Fishing.SHARK = { radius = 4, chase = 2.2, ceiling = -8, sight = 25, away = { 4, 10 } }

local WORLD = Fishing.WORLD
local TUNING = Fishing.TUNING
local SHARK = Fishing.SHARK

local function clamp(value: number, low: number, high: number): number
	return math.max(low, math.min(high, value))
end

local function length(x: number, y: number): number
	return math.sqrt(x * x + y * y)
end

-- `rand` returns a number in [0, 1); injected so tests are deterministic.
-- spotIndex picks a spot from Fishing.SPOTS (default: the pier).
function Fishing.new(rand: () -> number, spotIndex: number?)
	local self = setmetatable({}, Fishing)
	self.rand = rand
	self.spotIndex = spotIndex or 1
	self.spot = Fishing.SPOTS[self.spotIndex]
	self.sharks = {}
	self.fish = {}
	self.nextId = 0
	self.time = 0
	self.stats = { caught = 0, escaped = 0, biggestKg = 0, biggestName = "", bySize = {} }
	-- Extra seconds at full tension before a snap; the duo server sets it to the
	-- rod player's network delay so a release in time on their screen counts.
	self.graceBonus = 0
	self:resetBait()
	for _ = 1, TUNING.fishCount do
		self:spawnFish(true)
	end
	for _ = 1, self.spot.sharks do
		local direction = if self.rand() < 0.5 then -1 else 1
		table.insert(self.sharks, {
			x = self:between(WORLD.left, WORLD.right),
			y = self:between(-45, -20),
			vx = direction * self.spot.sharkSpeed,
			wait = 0, -- seconds off screen before the next pass
		})
	end
	return self
end

function Fishing:between(low: number, high: number): number
	return low + (high - low) * self.rand()
end

-- preset: { size = "L", form = 2, shiny = true, kg = 22.5 } brings back a
-- particular fish (the one that got away); without it the fish is random.
function Fishing:spawnFish(anywhere: boolean, preset: any?)
	if preset then
		return self:spawnPreset(preset)
	end
	local total = 0
	local weights = self.spot.weights
	for _, size in Fishing.SIZES do
		total += weights[size.id]
	end
	local roll = self.rand() * total
	local size = Fishing.SIZES[#Fishing.SIZES]
	for _, candidate in Fishing.SIZES do
		roll -= weights[candidate.id]
		if roll < 0 then
			size = candidate
			break
		end
	end
	self.nextId += 1
	local direction = if self.rand() < 0.5 then -1 else 1
	local x = if anywhere
		then self:between(WORLD.left + 5, WORLD.right - 5)
		elseif direction > 0 then WORLD.left + 2
		else WORLD.right - 2
	local y = self:between(size.depth[2], size.depth[1])
	local shiny = self.rand() < TUNING.shinyChance
	local weightRoll = self.rand()
	local kg = (size.kg[1] + (size.kg[2] - size.kg[1]) * weightRoll) * (if shiny then 1.5 else 1)
	local form = if self.rand() < 0.5 then 1 else 2
	local fish = {
		id = self.nextId,
		size = size,
		form = form,
		species = self.spot.id .. "_" .. size.id .. form,
		revenge = false,
		x = x,
		y = y,
		homeY = y,
		vx = direction * size.speed,
		state = "swim", -- swim | curious | lunge | flee | hooked
		timer = 0,
		shiny = shiny,
		giant = weightRoll >= TUNING.giantFrom,
		kg = math.floor(kg * 10 + 0.5) / 10,
		mouth = 0, -- 0 closed, 1 wide open (for the visuals)
	}
	table.insert(self.fish, fish)
	return fish
end

function Fishing:spawnPreset(preset)
	local size = Fishing.SIZES[1]
	for _, candidate in Fishing.SIZES do
		if candidate.id == preset.size then
			size = candidate
		end
	end
	self.nextId += 1
	local y = (size.depth[1] + size.depth[2]) / 2
	local fish = {
		id = self.nextId,
		size = size,
		form = preset.form,
		species = self.spot.id .. "_" .. size.id .. preset.form,
		revenge = true,
		x = self:between(WORLD.left + 10, WORLD.right - 10),
		y = y,
		homeY = y,
		vx = size.speed,
		state = "swim",
		timer = 0,
		shiny = preset.shiny == true,
		giant = preset.giant == true,
		kg = preset.kg,
		mouth = 0,
	}
	table.insert(self.fish, fish)
	return fish
end

function Fishing:resetBait()
	self.bait = { x = WORLD.anchorX + 3, y = WORLD.surface - 1 }
	self.phase = "free" -- free | hooked | reset
	self.breath = 1
	self.grabCooldown = 0
	self.hooked = nil
	self.tension = 0
	self.overTension = 0
	self.line = 0
	self.heading = 0
	self.headingTarget = 0
	self.dashing = false
	self.telling = false
	self.dashTimer = 0
	self.swallowed = false
	self.swallowDone = false
	self.swallowTimer = 0
	self.tickles = 0
	self.stun = 0
	self.resetTimer = 0
end

-- Direction the hooked fish is swimming toward (away from the rod).
function Fishing:fishDirection(): (number, number)
	return math.cos(self.headingTarget), math.sin(self.headingTarget)
end

-- The fish the bait could grab right now, if any (the nearest one).
function Fishing:grabbable()
	if self.phase ~= "free" then
		return nil
	end
	local best, bestDistance = nil, math.huge
	for _, fish in self.fish do
		local distance = Fishing.reachDistance(fish, self.bait, self.spot.reach)
		if distance and distance < bestDistance then
			best, bestDistance = fish, distance
		end
	end
	return best
end

-- Distance from the bait to a fish that can be grabbed now, or nil. Takes
-- plain tables ({ x, y, state, size }) so a client can run it on what it sees.
-- lungeReach: the spot's reach (default the pier's 2.5).
function Fishing.reachDistance(fish, bait, lungeReach: number?): number?
	local extra = lungeReach or 2.5
	local reach = if fish.state == "lunge"
		then fish.size.radius + extra
		elseif fish.state == "curious" then fish.size.radius + extra - 1
		else -1
	local distance = length(fish.x - bait.x, fish.y - bait.y)
	return if distance < reach then distance else nil
end

-- Moves the bait by a stick input, kept inside the water and the line's reach.
-- Shared with the client so it can predict its own swimming.
function Fishing.moveBait(bait, moveX: number, moveY: number, dt: number)
	local magnitude = length(moveX, moveY)
	if magnitude > 1 then
		moveX, moveY = moveX / magnitude, moveY / magnitude
	end
	bait.x = clamp(bait.x + moveX * TUNING.baitSpeed * dt, WORLD.left + 2, WORLD.right - 2)
	bait.y = clamp(bait.y + moveY * TUNING.baitSpeed * dt, WORLD.bottom + 1.5, WORLD.surface - 0.5)
	local dx, dy = bait.x - WORLD.anchorX, bait.y - WORLD.anchorY
	local distance = length(dx, dy)
	if distance > WORLD.lineMax then
		bait.x = WORLD.anchorX + dx / distance * WORLD.lineMax
		bait.y = WORLD.anchorY + dy / distance * WORLD.lineMax
	end
end

function Fishing:startReset()
	self.phase = "reset"
	self.resetTimer = TUNING.resetSeconds
	self.hooked = nil
	self.tension = 0
	self.swallowed = false
end

function Fishing:release(fish)
	fish.state = "flee"
	fish.timer = 3
	fish.vx = (if fish.x >= WORLD.anchorX then 1 else -1) * fish.size.speed * 2.2
end

function Fishing:escape(reason: string, events)
	local fish = self.hooked
	self.stats.escaped += 1
	self:release(fish)
	table.insert(events, { type = "escape", reason = reason, fish = fish })
	self:startReset()
end

function Fishing:land(events)
	local fish = self.hooked
	local wasSwallowed = self.swallowed
	self.stats.caught += 1
	self.stats.bySize[fish.size.id] = (self.stats.bySize[fish.size.id] or 0) + 1
	if fish.kg > self.stats.biggestKg then
		self.stats.biggestKg = fish.kg
		self.stats.biggestName = fish.size.name
	end
	table.remove(self.fish, table.find(self.fish, fish))
	self:spawnFish(false)
	table.insert(events, { type = "caught", fish = fish, swallowed = wasSwallowed })
	self:startReset()
end

function Fishing:hook(fish, events)
	self.phase = "hooked"
	self.hooked = fish
	fish.state = "hooked"
	fish.mouth = 0
	local dx, dy = self.bait.x - WORLD.anchorX, self.bait.y - WORLD.anchorY
	self.line = length(dx, dy)
	self.heading = math.atan2(dy, dx)
	self.headingTarget = self.heading
	self.tension = 0.2
	self.overTension = 0
	self.dashing = false
	self.telling = false
	self.dashStrength = 1
	self.dashTimer = 0.5
	self.swallowed = false
	self.swallowDone = false
	self.stun = 0
	table.insert(events, { type = "grab", fish = fish })
end

function Fishing:stepFish(dt: number)
	local bait = self.bait
	for index = #self.fish, 1, -1 do
		local fish = self.fish[index]
		local size = fish.size
		local dx, dy = bait.x - fish.x, bait.y - fish.y
		local distance = length(dx, dy)
		if fish.state == "swim" then
			fish.x += fish.vx * dt
			if fish.x < WORLD.left + 3 then
				fish.vx = math.abs(fish.vx)
			elseif fish.x > WORLD.right - 3 then
				fish.vx = -math.abs(fish.vx)
			end
			local wantY = fish.homeY + math.sin(self.time * 0.8 + fish.id) * 1.5
			fish.y += (wantY - fish.y) * math.min(1, dt * 1.5)
			if self.phase == "free" then
				local facing = dx * fish.vx > 0
				if distance < (if facing then 14 else 6) + size.radius * 2 then
					fish.state = "curious"
					fish.timer = 0
				end
			end
		elseif fish.state == "curious" then
			fish.timer += dt
			if distance > 0.01 then
				local step = math.min(distance, size.speed * 1.2 * dt)
				fish.x += dx / distance * step
				fish.y += dy / distance * step
				fish.vx = (if dx >= 0 then 1 else -1) * size.speed
			end
			if self.phase ~= "free" or distance > 30 or fish.timer > 6 then
				fish.state = "swim"
			elseif distance < size.radius + 5 then
				fish.state = "lunge"
				fish.timer = self.spot.lunge
			end
		elseif fish.state == "lunge" then
			fish.mouth = 1
			fish.timer -= dt
			if distance > size.radius * 0.6 then
				local step = math.min(distance - size.radius * 0.6, size.speed * 3 * dt)
				fish.x += dx / distance * step
				fish.y += dy / distance * step
			end
			if fish.timer <= 0 then
				fish.state = "flee"
				fish.timer = 2.5
				fish.vx = (if dx >= 0 then -1 else 1) * size.speed * 2.2
			end
		elseif fish.state == "flee" then
			fish.x += fish.vx * dt
			fish.timer -= dt
			if fish.timer <= 0 then
				fish.state = "swim"
				fish.vx = (if fish.vx >= 0 then 1 else -1) * size.speed
			end
		end
		if fish.state ~= "lunge" then
			fish.mouth = math.max(0, fish.mouth - dt * 3)
		end
		fish.y = clamp(fish.y, WORLD.bottom + size.radius, WORLD.surface - size.radius)
		if fish.state ~= "hooked" and (fish.x < WORLD.left - 12 or fish.x > WORLD.right + 12) then
			table.remove(self.fish, index)
			self:spawnFish(false)
		end
	end
end

function Fishing:stepFree(dt: number, input, events)
	local bait = self.bait
	Fishing.moveBait(bait, input.moveX or 0, input.moveY or 0, dt)

	if bait.y < WORLD.surface - 2 then
		self.breath -= dt / self.spot.breath
	else
		self.breath = math.min(1, self.breath + dt / TUNING.breathRefillSeconds)
	end
	if self.breath <= 0 then
		self.breath = 0
		table.insert(events, { type = "breath" })
		self:startReset()
		return
	end

	self.grabCooldown = math.max(0, self.grabCooldown - dt)
	if input.grab and self.grabCooldown <= 0 then
		local fish = self:grabbable()
		if fish then
			self:hook(fish, events)
		else
			self.grabCooldown = TUNING.grabCooldown
			for _, other in self.fish do
				if length(other.x - bait.x, other.y - bait.y) < TUNING.missScareRadius then
					other.state = "flee"
					other.timer = 2
					other.vx = (if other.x >= bait.x then 1 else -1) * other.size.speed * 2.2
				end
			end
			table.insert(events, { type = "miss" })
		end
	end
end

-- Shiny fish are rare and harder: they pull harder and dash more often.
function Fishing:shinyPull(): number
	return if self.hooked and self.hooked.shiny then TUNING.shinyPull else 1
end

function Fishing:shinyRest(): number
	return if self.hooked and self.hooked.shiny then TUNING.shinyRest else 1
end

function Fishing:startDash(input, size)
	self.dashing = true
	self.dashTimer = self:between(1, 1.8)
	self.headingTarget = self:between(math.rad(-170), math.rad(-10))
	self.dashStrength = self:between(TUNING.dashPull[1], TUNING.dashPull[2])
	if input.reel then
		self.tension += TUNING.dashJerk * size.pull * self.spot.pullMul * self:shinyPull()
	end
end

-- Sharks cross the screen, wait off screen, and cross back at a new depth.
-- Close by, they drift toward the bait (or the hooked fish). They stay below
-- SHARK.ceiling, so the surface is always safe.
function Fishing:stepSharks(dt: number, events)
	for _, shark in self.sharks do
		if shark.wait > 0 then
			shark.wait -= dt
			if shark.wait <= 0 then
				shark.y = self:between(-50, -15)
			end
			continue
		end
		shark.x += shark.vx * dt
		if shark.x < WORLD.left - 8 or shark.x > WORLD.right + 8 then
			shark.x = clamp(shark.x, WORLD.left - 8, WORLD.right + 8)
			shark.vx = -shark.vx
			shark.wait = self:between(SHARK.away[1], SHARK.away[2])
			continue
		end
		local prey = if self.phase == "hooked"
			then self.hooked
			elseif self.phase == "free" then self.bait
			else nil
		if prey and math.abs(prey.x - shark.x) > SHARK.sight then
			prey = nil
		end
		local wantY = if prey then prey.y else shark.y
		local chase = SHARK.chase * dt
		shark.y =
			clamp(shark.y + clamp(wantY - shark.y, -chase, chase), WORLD.bottom + 4, SHARK.ceiling)
		if prey then
			local reach = SHARK.radius
				+ (if self.phase == "hooked" then self.hooked.size.radius * 0.4 else 1.2)
			if length(prey.x - shark.x, prey.y - shark.y) < reach then
				if self.phase == "free" then
					table.insert(events, { type = "eaten" })
					self:startReset()
				else
					local fish = self.hooked
					self.stats.escaped += 1
					table.insert(events, { type = "escape", reason = "shark", fish = fish })
					table.remove(self.fish, table.find(self.fish, fish))
					self:spawnFish(false)
					self:startReset()
				end
				return
			end
		end
	end
end

function Fishing:stepHooked(dt: number, input, events)
	local fish = self.hooked
	local size = fish.size
	local spot = self.spot

	-- Rest, (shake,) dash, rest... A shake warns of a dash; on harder spots
	-- the warning is short and some shakes are fakes.
	self.dashTimer -= dt
	if self.dashTimer <= 0 then
		if self.dashing then
			self.dashing = false
			self.dashTimer = self:between(0.8, 1.5) * self:shinyRest()
		elseif self.telling then
			self.telling = false
			if self.rand() < spot.feint then
				self.dashTimer = self:between(0.6, 1.2) * self:shinyRest()
			else
				self:startDash(input, size)
			end
		elseif spot.tell > 0 then
			self.telling = true
			self.dashTimer = spot.tell
		else
			self:startDash(input, size)
		end
	end

	-- The bait pushing against the fish's swim direction makes it pull less.
	local resist = 0
	if not self.swallowed then
		local fx, fy = self:fishDirection()
		resist = clamp(-((input.moveX or 0) * fx + (input.moveY or 0) * fy), 0, 1)
	end
	self.stun = math.max(0, self.stun - dt)
	local pull = size.pull
		* spot.pullMul
		* self:shinyPull()
		* (if self.dashing then self.dashStrength else TUNING.restPull)
		* (1 - TUNING.resistShare * resist)
		* (if self.stun > 0 then 0.3 else 1)
	self.pull = pull

	local target = if input.reel then pull * 1.15 + 0.1 else pull * 0.25
	local rate = if target > self.tension then spot.riseRate else 3
	self.tension += clamp(target - self.tension, -rate * dt, rate * dt)
	if self.tension >= 1 then
		self.tension = 1
		self.overTension += dt
		if self.overTension > TUNING.snapGrace + self.graceBonus then
			self:escape("snap", events)
			return
		end
	else
		self.overTension = 0
	end

	if input.reel then
		self.line -= TUNING.reelSpeed * (1 - pull * 0.55) * dt
	else
		self.line += pull * TUNING.lineOutSpeed * dt
	end

	local turn = (if self.dashing then 1.2 else 0.4) * dt
	self.heading += clamp(self.headingTarget - self.heading, -turn, turn)
	local x = WORLD.anchorX + math.cos(self.heading) * self.line
	local y = WORLD.anchorY + math.sin(self.heading) * self.line
	self.bait.x = clamp(x, WORLD.left + 2, WORLD.right - 2)
	self.bait.y = clamp(y, WORLD.bottom + 1.5, WORLD.surface - 0.5)
	fish.x, fish.y = self.bait.x, self.bait.y
	fish.vx = (if math.cos(self.headingTarget) >= 0 then 1 else -1) * size.speed

	if self.line <= WORLD.landLength then
		self:land(events)
		return
	end
	if self.line >= WORLD.lineMax then
		self:escape("deep", events)
		return
	end

	if self.swallowed then
		self.tickles += input.tickles or 0
		self.swallowTimer -= dt
		if self.tickles >= size.tickles then
			self.swallowed = false
			self.swallowDone = true
			self.stun = TUNING.stunSeconds
			table.insert(events, { type = "spit", fish = fish })
		elseif self.swallowTimer <= 0 then
			self:escape("swallowed", events)
		end
	elseif size.swallow > 0 and not self.swallowDone and self.rand() < size.swallow * dt then
		self.swallowed = true
		self.swallowTimer = TUNING.swallowSeconds
		self.tickles = 0
		table.insert(events, { type = "swallow", fish = fish })
	end
end

-- input: { moveX, moveY (stick, -1..1), grab (pressed this frame),
-- tickles (taps this frame), reel (held) }. Returns the events of this step.
function Fishing:step(dt: number, input)
	local events = {}
	self.time += dt
	if self.phase == "free" then
		self:stepFree(dt, input, events)
	elseif self.phase == "hooked" then
		self:stepHooked(dt, input, events)
	else
		self.resetTimer -= dt
		local home = { x = WORLD.anchorX + 3, y = WORLD.surface - 1 }
		self.bait.x += (home.x - self.bait.x) * math.min(1, dt * 4)
		self.bait.y += (home.y - self.bait.y) * math.min(1, dt * 4)
		if self.resetTimer <= 0 then
			self:resetBait()
		end
	end
	if #self.sharks > 0 then
		self:stepSharks(dt, events)
	end
	self:stepFish(dt)
	return events
end

return Fishing
