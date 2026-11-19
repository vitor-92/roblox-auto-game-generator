-- Snapshot of one fishing session packed into a buffer, sent by the server
-- 20 times a second to the people in that session. Pure, so lune tests it.
-- Layout: header, then PER_FISH bytes per fish, then PER_SHARK per shark.

local Net = {}

Net.SEND_HZ = 20
Net.INTERP = 0.1 -- clients draw this far behind the newest snapshot
Net.LAG_STEPS = { 0, 100, 200, 300 } -- extra round trip the tester can add, in ms

local PHASES = { "free", "hooked", "reset" }
local STATES = { "swim", "curious", "lunge", "flee", "hooked" }
local PHASE_INDEX, STATE_INDEX = {}, {}
for index, name in PHASES do
	PHASE_INDEX[name] = index
end
for index, name in STATES do
	STATE_INDEX[name] = index
end

local HEADER = 32
local PER_FISH = 15
local PER_SHARK = 5

local function byte(value: number): number
	return math.clamp(math.floor(value * 255 + 0.5), 0, 255)
end

local function i16(value: number): number
	return math.clamp(math.floor(value * 100 + 0.5), -32768, 32767)
end

local function u16(value: number): number
	return math.clamp(math.floor(value + 0.5), 0, 65535)
end

-- sim: a Fishing instance. extra: { session, ackSeq, rodReeling, sizeIndex = {[size]=n} }.
function Net.encode(sim, extra): buffer
	local count = #sim.fish
	local sharks = #sim.sharks
	local b = buffer.create(HEADER + PER_FISH * count + PER_SHARK * sharks)
	buffer.writef32(b, 0, sim.time)
	buffer.writeu32(b, 4, extra.ackSeq or 0)
	buffer.writeu8(b, 8, PHASE_INDEX[sim.phase] or 1)
	local flags = (if sim.swallowed then 1 else 0)
		+ (if extra.rodReeling then 2 else 0)
		+ (if sim.dashing then 4 else 0)
		+ (if sim.telling then 8 else 0)
	buffer.writeu8(b, 9, flags)
	buffer.writeu8(b, 10, byte(sim.breath))
	buffer.writeu8(b, 11, byte(math.clamp(sim.tension, 0, 1)))
	buffer.writeu16(b, 12, u16(sim.line * 100))
	buffer.writei16(b, 14, i16(sim.bait.x))
	buffer.writei16(b, 16, i16(sim.bait.y))
	buffer.writeu8(b, 18, math.clamp(math.floor(math.max(0, sim.swallowTimer) * 40 + 0.5), 0, 255))
	buffer.writeu8(b, 19, math.min(sim.tickles, 255))
	buffer.writeu8(b, 20, if sim.hooked then sim.hooked.size.tickles else 0)
	buffer.writeu16(b, 21, u16(sim.stats.caught))
	buffer.writeu16(b, 23, u16(sim.stats.escaped))
	buffer.writeu16(b, 25, u16(sim.stats.biggestKg * 10))
	buffer.writeu8(b, 27, count)
	buffer.writeu16(b, 28, extra.session or 0)
	buffer.writeu8(b, 30, sim.spotIndex)
	buffer.writeu8(b, 31, sharks)
	for index, fish in sim.fish do
		local at = HEADER + PER_FISH * (index - 1)
		buffer.writeu32(b, at, fish.id)
		buffer.writeu8(b, at + 4, extra.sizeIndex[fish.size])
		buffer.writeu8(b, at + 5, STATE_INDEX[fish.state] or 1)
		buffer.writeu8(
			b,
			at + 6,
			(if fish.shiny then 1 else 0)
				+ (if fish.vx >= 0 then 2 else 0)
				+ (if fish.giant then 4 else 0)
		)
		buffer.writeu8(b, at + 7, byte(fish.mouth))
		buffer.writei16(b, at + 8, i16(fish.x))
		buffer.writei16(b, at + 10, i16(fish.y))
		buffer.writeu16(b, at + 12, u16(fish.kg * 10))
		buffer.writeu8(b, at + 14, fish.form + (if fish.revenge then 16 else 0))
	end
	local sharkBase = HEADER + PER_FISH * count
	for index, shark in sim.sharks do
		local at = sharkBase + PER_SHARK * (index - 1)
		buffer.writei16(b, at, i16(shark.x))
		buffer.writei16(b, at + 2, i16(shark.y))
		buffer.writeu8(
			b,
			at + 4,
			(if shark.vx >= 0 then 1 else 0) + (if shark.wait <= 0 then 2 else 0)
		)
	end
	return b
end

function Net.decode(b: buffer, sizes)
	local flags = buffer.readu8(b, 9)
	local snap = {
		t = buffer.readf32(b, 0),
		session = buffer.readu16(b, 28),
		ackSeq = buffer.readu32(b, 4),
		phase = PHASES[buffer.readu8(b, 8)] or "free",
		swallowed = bit32.btest(flags, 1),
		rodReeling = bit32.btest(flags, 2),
		dashing = bit32.btest(flags, 4),
		telling = bit32.btest(flags, 8),
		spot = buffer.readu8(b, 30),
		sharks = {},
		breath = buffer.readu8(b, 10) / 255,
		tension = buffer.readu8(b, 11) / 255,
		line = buffer.readu16(b, 12) / 100,
		bait = { x = buffer.readi16(b, 14) / 100, y = buffer.readi16(b, 16) / 100 },
		swallowTimer = buffer.readu8(b, 18) / 40,
		tickles = buffer.readu8(b, 19),
		need = buffer.readu8(b, 20),
		caught = buffer.readu16(b, 21),
		escaped = buffer.readu16(b, 23),
		biggestKg = buffer.readu16(b, 25) / 10,
		fish = {},
	}
	local count = buffer.readu8(b, 27)
	for index = 1, count do
		local at = HEADER + PER_FISH * (index - 1)
		local fishFlags = buffer.readu8(b, at + 6)
		local formByte = buffer.readu8(b, at + 14)
		table.insert(snap.fish, {
			id = buffer.readu32(b, at),
			size = sizes[buffer.readu8(b, at + 4)],
			state = STATES[buffer.readu8(b, at + 5)] or "swim",
			shiny = bit32.btest(fishFlags, 1),
			giant = bit32.btest(fishFlags, 4),
			vx = if bit32.btest(fishFlags, 2) then 1 else -1,
			mouth = buffer.readu8(b, at + 7) / 255,
			x = buffer.readi16(b, at + 8) / 100,
			y = buffer.readi16(b, at + 10) / 100,
			kg = buffer.readu16(b, at + 12) / 10,
			form = formByte % 16,
			revenge = formByte >= 16,
		})
	end
	local sharkBase = HEADER + PER_FISH * count
	for index = 1, buffer.readu8(b, 31) do
		local at = sharkBase + PER_SHARK * (index - 1)
		local sharkFlags = buffer.readu8(b, at + 4)
		table.insert(snap.sharks, {
			x = buffer.readi16(b, at) / 100,
			y = buffer.readi16(b, at + 2) / 100,
			vx = if bit32.btest(sharkFlags, 1) then 1 else -1,
			visible = bit32.btest(sharkFlags, 2),
		})
	end
	return snap
end

return Net
