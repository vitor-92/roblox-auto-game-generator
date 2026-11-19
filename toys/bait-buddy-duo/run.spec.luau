-- Run with: lune run toys/bait-buddy-duo/run.spec
-- Checks the duo toy's pure parts (snapshot packing, seats, late grabs) and
-- prints how a robot rod does when its view and its button arrive late, which
-- is the network question this toy exists to answer.

local Bots = require("../bait-buddy/src/client/Bots")
local Fishing = require("../bait-buddy/src/client/Fishing")
local Net = require("./src/shared/Net")
local Session = require("./src/shared/Session")
Session.init(Fishing, Bots)

local function check(condition, message)
	if not condition then
		error(message, 2)
	end
end

local function lcg(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

local DT = 1 / 60
local SIZE_INDEX = {}
for index, size in Fishing.SIZES do
	SIZE_INDEX[size] = index
end

-- 1. A snapshot survives packing.
do
	local sim = Fishing.new(lcg(1))
	sim.bait.x, sim.bait.y, sim.breath = -12.34, -20.5, 0.5
	local packet =
		Net.encode(sim, { session = 7, ackSeq = 42, rodReeling = true, sizeIndex = SIZE_INDEX })
	local snap = Net.decode(packet, Fishing.SIZES)
	check(snap.session == 7 and snap.ackSeq == 42 and snap.rodReeling, "header fields survive")
	check(
		math.abs(snap.bait.x + 12.34) < 0.01 and math.abs(snap.bait.y + 20.5) < 0.01,
		"bait position survives"
	)
	check(math.abs(snap.breath - 0.5) < 0.01 and snap.phase == "free", "breath and phase survive")
	check(#snap.fish == #sim.fish, "every fish is sent")
	for index, fish in sim.fish do
		local got = snap.fish[index]
		check(
			got.id == fish.id and got.size == fish.size and got.state == fish.state,
			"fish identity survives"
		)
		check(
			math.abs(got.x - fish.x) < 0.01 and math.abs(got.y - fish.y) < 0.01,
			"fish position survives"
		)
		check(math.abs(got.kg - fish.kg) < 0.06 and got.shiny == fish.shiny, "fish weight survives")
	end
	check(buffer.len(packet) < 400, "a snapshot is small: " .. buffer.len(packet) .. " bytes")
end

-- 2. Seats: alone with a robot, a friend takes the robot's seat, swap, leave.
do
	local session = Session.new(1, lcg(2))
	check(session:sit(10, "bait") == "bait" and session:humans() == 1, "first player sits as bait")
	check(session:freeRole() == "rod", "the robot holds the rod")
	check(session:sit(20) == "rod" and session:humans() == 2, "a friend takes the rod")
	check(session:sit(30) == nil, "a full session takes no one else")
	check(
		session:swap() and session:roleOf(10) == "rod" and session:roleOf(20) == "bait",
		"swap trades seats"
	)
	session:setReel(20, true)
	check(not session.reel, "the bait cannot press the rod's button")
	check(
		session:stand(20) == "bait" and session:freeRole() == "bait",
		"leaving gives the seat back to the robot"
	)
	session:sit(30, "bait")
	session.rodDelay = 0.2
	session:step(1 / 60)
	check(math.abs(session.sim.graceBonus - 0.2) < 1e-6, "a slow rod player gets more snap grace")
	session:stand(10)
	session:step(1 / 60)
	check(session.sim.graceBonus == 0, "the robot rod gets no extra grace")
	session.sim.phase = "hooked"
	check(not session:swap(), "no swapping with a fish on the line")
end

-- 3. A player alone fishes with the robot rod and lands fish.
do
	local session = Session.new(1, lcg(3))
	session:sit(10, "bait")
	local caught = 0
	local bait = Bots.newBait(lcg(4))
	for _ = 1, 60 * 300 do
		local input = Bots.bait(bait, session.sim, DT)
		session:setMove(10, input.moveX, input.moveY, 1)
		if input.grab then
			local target = session.sim:grabbable()
			session:grab(10, if target then target.id else 0, 0)
		end
		if input.tickles > 0 then
			session:tickle(10, input.tickles)
		end
		for _, event in session:step(DT) do
			if event.type == "caught" then
				caught += 1
			end
		end
	end
	check(caught >= 5, "a player with the robot rod lands fish, got " .. caught)
	check(session.net.caughtSolo == caught, "solo catches are counted as solo")
end

-- 4. A late grab: the fish was in reach a moment ago. Saved inside the rewind
-- window, a miss outside it.
local function lateGrab(window: number)
	local session = Session.new(1, lcg(5))
	session:sit(10, "bait")
	local sim = session.sim
	table.clear(sim.fish)
	local fish = sim:spawnFish(true)
	sim.bait.x, sim.bait.y = 10, -20
	fish.x, fish.y, fish.state, fish.timer, fish.vx = 12, -20, "lunge", 0.1, 0
	fish.size = Fishing.SIZES[1]
	session:step(DT) -- recorded in reach
	for _ = 1, 9 do -- 0.15 s later the fish has turned away
		fish.state, fish.timer, fish.x = "flee", 2, fish.x + 1
		session:step(DT)
	end
	check(sim:grabbable() == nil, "the fish is out of reach now")
	session:grab(10, fish.id, window)
	session:step(DT)
	return sim.phase == "hooked", session.net
end
do
	local hooked, net = lateGrab(0.3)
	check(hooked and net.rewound == 1, "a grab 0.15 s late is saved by a 0.3 s rewind")
	hooked, net = lateGrab(0.05)
	check(not hooked and net.misses == 1, "the same grab with a 0.05 s rewind misses")
	hooked = lateGrab(5)
	check(hooked, "a huge window is capped, but still covers 0.15 s")
end

-- 5. The rod over a network: a robot rod that sees the tension late and whose
-- button reaches the server late. Prints landed share per fish size for each
-- round trip. View delay = half the round trip + half a snapshot interval;
-- action delay = the other half of the round trip.
local function rodOverNetwork(roundTripMs: number, compensate: boolean): string
	local roundTrip = roundTripMs / 1000 + 0.04 -- a good phone connection on top of the fake lag
	local viewDelay = roundTrip / 2 + 0.5 / Net.SEND_HZ
	local actDelay = roundTrip / 2
	local rand = lcg(42)
	local sim = Fishing.new(rand)
	if compensate then
		sim.graceBonus = Session.rodGrace(viewDelay + actDelay)
	end
	local rod = Bots.newRod(rand)
	local bait = Bots.newBait(rand)
	local seen, pressed = {}, {}
	local clock = 0
	local landed, lost = {}, {}
	for _ = 1, 60 * 60 * 30 do
		clock += DT
		table.insert(seen, { t = clock, phase = sim.phase, tension = sim.tension })
		while #seen > 1 and seen[2].t <= clock - viewDelay do
			table.remove(seen, 1)
		end
		local view = seen[1]
		local want = Bots.rod(rod, { phase = view.phase, tension = view.tension }, DT)
		table.insert(pressed, { t = clock, reel = want })
		while #pressed > 1 and pressed[2].t <= clock - actDelay do
			table.remove(pressed, 1)
		end
		local input = Bots.bait(bait, sim, DT)
		input.reel = pressed[1].reel and sim.phase == "hooked"
		for _, event in sim:step(DT, input) do
			local id = event.fish and event.fish.size.id
			if event.type == "caught" then
				landed[id] = (landed[id] or 0) + 1
			elseif event.type == "escape" then
				lost[id] = (lost[id] or 0) + 1
			end
		end
	end
	local parts = {}
	for _, size in Fishing.SIZES do
		local l, x = landed[size.id] or 0, lost[size.id] or 0
		table.insert(
			parts,
			string.format(
				"%s %d%%",
				size.id,
				if l + x > 0 then math.floor(100 * l / (l + x)) else 0
			)
		)
	end
	return table.concat(parts, "  ")
end

print("robot rod with network delay, 30 minutes each (landed share per size):")
for _, roundTripMs in Net.LAG_STEPS do
	print(
		string.format(
			"  +%3d ms fake lag: plain %s | compensated %s",
			roundTripMs,
			rodOverNetwork(roundTripMs, false),
			rodOverNetwork(roundTripMs, true)
		)
	)
end

print("bait-buddy duo toy: ok")
