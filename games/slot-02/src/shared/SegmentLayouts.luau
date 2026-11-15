--!strict
-- Pure layouts for every Daily Tower segment type. A layout describes parts
-- in segment-local studs; the server builder turns them into Instances and
-- attaches behaviors. No Roblox APIs, so Lune tests can check every layout.
--
-- Conventions:
--   * The player arrives standing on the previous landing: an 8x8 platform
--     whose top surface is centered at the origin.
--   * Segments advance along +Z and climb along +Y.
--   * `path` lists, in order, the parts the player stands on. The last one
--     is this segment's own 8x8 landing; `exit` is the top center of it.
--   * `reachable` encodes what the default character (WalkSpeed 16,
--     JumpHeight 7.2) can do, with margin. Every generated path must pass it.

export type Vec = { number } -- { x, y, z }
export type Kind = "platform" | "truss" | "conveyor" | "moving" | "vanishing" | "spinner" | "laser"

export type Part = {
	kind: Kind,
	position: Vec, -- center
	size: Vec,
	walkable: boolean,
	motion: Vec?, -- moving: travels between position - motion and position + motion
	period: number?, -- moving, spinner, laser, vanishing: seconds per cycle
	speed: number?, -- conveyor: studs per second along `direction`
	direction: Vec?, -- conveyor push direction
	delay: number?, -- vanishing: seconds after touch before it disappears
	phase: number?, -- laser: 0-1 offset in its on/off cycle
}

export type Layout = { parts: { Part }, path: { number }, exit: Vec }

local SegmentLayouts = {}

SegmentLayouts.LANDING_SIZE = 8
SegmentLayouts.MAX_RISE = 5
SegmentLayouts.BASE_GAP = 6.5

local THICKNESS = 1

local function top(part: Part): number
	return part.position[2] + part.size[2] / 2
end

local function platform(
	kind: Kind,
	x: number,
	topY: number,
	z: number,
	sizeX: number,
	sizeZ: number
): Part
	return {
		kind = kind,
		position = { x, topY - THICKNESS / 2, z },
		size = { sizeX, THICKNESS, sizeZ },
		walkable = true,
	}
end

-- Builder state shared by the layouts: tracks where the path currently ends.
type Builder = {
	parts: { Part },
	path: { number },
	z: number, -- far edge (+Z) of the last path part
	y: number, -- top of the last path part
	x: number, -- center X of the last path part
}

local function newBuilder(): Builder
	local half = SegmentLayouts.LANDING_SIZE / 2
	return { parts = {}, path = {}, z = half, y = 0, x = 0 }
end

local function add(builder: Builder, part: Part, onPath: boolean): Part
	table.insert(builder.parts, part)
	if onPath then
		table.insert(builder.path, #builder.parts)
		builder.z = part.position[3] + part.size[3] / 2
		builder.y = top(part)
		builder.x = part.position[1]
	end
	return part
end

-- Places a walkable part `gap` studs past the current end, `rise` higher.
local function step(
	builder: Builder,
	kind: Kind,
	gap: number,
	rise: number,
	x: number,
	sizeX: number,
	sizeZ: number
): Part
	local z = builder.z + gap + sizeZ / 2
	return add(builder, platform(kind, x, builder.y + rise, z, sizeX, sizeZ), true)
end

local function finish(builder: Builder, gap: number, rise: number): Layout
	local size = SegmentLayouts.LANDING_SIZE
	local landing = step(builder, "platform", gap, rise, 0, size, size)
	return {
		parts = builder.parts,
		path = builder.path,
		exit = { 0, top(landing), landing.position[3] },
	}
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- 0 at difficulty 1, 1 at difficulty 5.
local function scale(difficulty: number): number
	return (math.clamp(difficulty, 1, 5) - 1) / 4
end

local layouts: { [string]: (rng: any, difficulty: number) -> Layout } = {}

function layouts.gaps(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 4 + difficulty do
		local size = lerp(7, 3.5, t)
		local gap = lerp(2, 4.5, t) + rng:nextFloat()
		local rise = rng:nextFloat() * 2 - 0.5
		local x = math.clamp(builder.x + (rng:nextFloat() * 4 - 2), -6, 6)
		step(builder, "platform", gap, rise, x, size, size)
	end
	return finish(builder, 3, 1)
end

function layouts.steps(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 5 + difficulty do
		local rise = lerp(2, 3.6, t) + rng:nextFloat() * 0.6
		step(builder, "platform", 1 + rng:nextFloat(), rise, 0, lerp(8, 5, t), 4)
	end
	return finish(builder, 1.5, 1.5)
end

function layouts.zigzag(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	local side = if rng:nextFloat() < 0.5 then -1 else 1
	for _ = 1, 6 + difficulty do
		local size = lerp(5, 3.2, t)
		step(builder, "platform", lerp(1, 2.5, t), 0.6, side * lerp(3, 4, t), size, size)
		side = -side
	end
	return finish(builder, 2, 0.5)
end

function layouts.truss(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	-- TrussPart sizes must be multiples of 2 studs.
	local height = 2 * math.floor((lerp(12, 22, t) + rng:nextInt(0, 4)) / 2)
	local base = builder.y - 1
	local truss: Part = {
		kind = "truss",
		position = { 0, base + height / 2, builder.z + 1 },
		size = { 2, height, 2 },
		walkable = true,
	}
	add(builder, truss, true)
	-- Path state after a climb: standing level with the truss top.
	builder.y = base + height
	return finish(builder, 1.5, 0.5)
end

function layouts.narrow(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 2 + math.ceil(difficulty / 2) do
		local width = lerp(2.2, 1.1, t)
		local length = lerp(10, 16, t) + rng:nextInt(0, 4)
		local x = math.clamp(builder.x + rng:nextInt(-2, 2), -5, 5)
		step(builder, "platform", lerp(1, 2.5, t), rng:nextFloat(), x, width, length)
	end
	return finish(builder, 2, 0.5)
end

function layouts.conveyor(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 2 + math.ceil(difficulty / 2) do
		local part = step(builder, "conveyor", lerp(2, 3.5, t), rng:nextFloat(), 0, 6, 14)
		local sideways = rng:nextFloat() < 0.5
		local sign = if rng:nextFloat() < 0.5 then -1 else 1
		part.direction = if sideways then { sign, 0, 0 } else { 0, 0, -1 }
		part.speed = lerp(6, 14, t)
	end
	return finish(builder, 3, 0.5)
end

function layouts.moving(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 1 + difficulty do
		local part = step(
			builder,
			"moving",
			lerp(2.5, 3.5, t),
			rng:nextFloat(),
			0,
			lerp(7, 4.5, t),
			lerp(7, 4.5, t)
		)
		local amplitude = lerp(5, 9, t)
		part.motion = if rng:nextFloat() < 0.5
			then { amplitude, 0, 0 }
			else { 0, amplitude * 0.4, 0 }
		part.period = lerp(4.5, 2.8, t)
	end
	return finish(builder, 3, 0.5)
end

function layouts.spinner(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	local count = if difficulty >= 5 then 2 else 1
	for _ = 1, count do
		local arena = step(builder, "platform", 3, 0.5, 0, 18, 18)
		local bar: Part = {
			kind = "spinner",
			position = { arena.position[1], top(arena) + 1.5, arena.position[3] },
			size = { lerp(14, 17, t), 1.2, 1.2 },
			walkable = false,
			period = lerp(4, 2.2, t) + rng:nextFloat() * 0.4,
		}
		add(builder, bar, false)
	end
	return finish(builder, 3, 0.5)
end

function layouts.vanishing(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 5 + difficulty do
		local size = lerp(6, 4, t)
		local x = math.clamp(builder.x + (rng:nextFloat() * 4 - 2), -5, 5)
		local part =
			step(builder, "vanishing", lerp(2.5, 4, t), rng:nextFloat() * 1.5 - 0.3, x, size, size)
		part.delay = lerp(0.8, 0.45, t)
		part.period = 3
	end
	return finish(builder, 3, 0.5)
end

function layouts.lasers(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	local length = 40
	local floor = step(builder, "platform", 2, 0.5, 0, 10, length)
	local start = floor.position[3] - length / 2
	local count = difficulty + 1
	for index = 1, count do
		local laser: Part = {
			kind = "laser",
			position = { 0, top(floor) + 2, start + index * length / (count + 1) },
			size = { 10, 0.4, 0.4 },
			walkable = false,
			period = lerp(3, 2, t),
			phase = rng:nextFloat(),
		}
		add(builder, laser, false)
	end
	return finish(builder, 2, 0.5)
end

-- Thin pillars of varying height: small tops, mostly climbing.
function layouts.pillars(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 4 + difficulty do
		local size = lerp(4, 2.2, t)
		local rise = rng:nextFloat() * lerp(2, 3.5, t) - 0.5
		local x = math.clamp(builder.x + rng:nextInt(-2, 2), -6, 6)
		local part = step(builder, "platform", lerp(2, 3.6, t), rise, x, size, size)
		-- Extend the pillar down so it reads as a column, keeping its top.
		local height = 12
		part.size = { size, height, size }
		part.position = { part.position[1], builder.y - height / 2, part.position[3] }
	end
	return finish(builder, 3, 0.5)
end

-- Steps along a half circle, climbing as they go around.
function layouts.spiral(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	local count = 6 + difficulty
	local radius = 9
	local size = lerp(5, 3.4, t)
	local rise = lerp(1.5, 2.6, t)
	local side = if rng:nextFloat() < 0.5 then -1 else 1
	local centerZ = builder.z + 2 + radius
	for index = 1, count do
		local angle = math.pi * index / (count + 1)
		local x = side * math.sin(angle) * radius
		local z = centerZ - math.cos(angle) * radius
		local part = platform("platform", x, builder.y + rise, z, size, size)
		add(builder, part, true)
	end
	-- `step` measures from the far edge of the last part; the arc ends on
	-- the far side of the circle, so continue straight from there.
	return finish(builder, 2, 0.5)
end

-- One or two lifts that carry the player up to a high ledge.
function layouts.elevator(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, if difficulty >= 4 then 2 else 1 do
		local lift = step(builder, "moving", 2.5, 0, 0, 6, 6)
		local travel = lerp(5, 8, t)
		-- Centered `travel` above its low point, so it rests level with the
		-- floor at the bottom of its cycle and reaches 2 * travel higher.
		lift.position = { lift.position[1], lift.position[2] + travel, lift.position[3] }
		lift.motion = { 0, travel, 0 }
		lift.period = lerp(6, 4, t) + rng:nextFloat()
		-- The ledge sits just below the top of the lift's travel.
		builder.y = top(lift) + travel - 1
	end
	return finish(builder, 3, 0)
end

-- Narrow beams that drop away a moment after being touched.
function layouts.crumble(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 3 + difficulty do
		local width = lerp(3, 1.8, t)
		local length = lerp(6, 8, t)
		local x = math.clamp(builder.x + rng:nextInt(-2, 2), -5, 5)
		local part =
			step(builder, "vanishing", lerp(1.5, 2.8, t), rng:nextFloat() * 0.8, x, width, length)
		part.delay = lerp(0.6, 0.35, t)
		part.period = 3
	end
	return finish(builder, 2.5, 0.5)
end

-- Down a staircase of wide steps and back up a truss: a breather segment.
function layouts.dropdown(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 3 + difficulty do
		step(builder, "platform", lerp(1, 2.5, t), -lerp(2, 3, t) - rng:nextFloat(), 0, 7, 5)
	end
	local base = builder.y - 1
	local climb = 2 * math.ceil((-builder.y + lerp(6, 10, t)) / 2)
	local truss: Part = {
		kind = "truss",
		position = { 0, base + climb / 2, builder.z + 1 },
		size = { 2, climb, 2 },
		walkable = true,
	}
	add(builder, truss, true)
	builder.y = base + climb
	return finish(builder, 1.5, 0.5)
end

-- Big platforms far apart, each a little lower: long jumps that use the
-- drop to reach further.
function layouts.islands(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 3 + difficulty do
		local drop = lerp(1.5, 3, t) + rng:nextFloat()
		local gap = lerp(4.5, 6.8, t) + rng:nextFloat() * 0.4
		local x = math.clamp(builder.x + rng:nextInt(-3, 3), -6, 6)
		step(builder, "platform", gap, -drop, x, 8, 8)
	end
	return finish(builder, 2, 1.5)
end

-- A narrow walkway crossed by blinking lasers.
function layouts.laserBeam(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	local length = 36
	local beam = step(builder, "platform", 2, 0.5, 0, lerp(3, 1.8, t), length)
	local start = beam.position[3] - length / 2
	local count = difficulty
	for index = 1, count do
		local laser: Part = {
			kind = "laser",
			position = { 0, top(beam) + 2, start + index * length / (count + 1) },
			size = { 8, 0.4, 0.4 },
			walkable = false,
			period = lerp(3, 2.2, t),
			phase = rng:nextFloat(),
		}
		add(builder, laser, false)
	end
	return finish(builder, 2, 0.5)
end

-- Platforms that slide along the direction of travel across a wide gap.
function layouts.ferry(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 1 + math.ceil(difficulty / 2) do
		local amplitude = lerp(4, 6, t)
		-- Placed so that at the near end of its travel the ferry is a short
		-- hop away, and at the far end it nearly reaches the next stop.
		local part = step(builder, "moving", 2.5 + amplitude, 0, 0, 6, 6)
		part.motion = { 0, 0, amplitude }
		part.period = lerp(5, 3.5, t) + rng:nextFloat()
		builder.z += amplitude
	end
	return finish(builder, 2.5, 0.5)
end

-- Climbing steps that drop away after a touch: no stopping.
function layouts.collapse(_rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 4 + difficulty do
		local size = lerp(5, 3.5, t)
		local part = step(builder, "vanishing", lerp(1, 2.5, t), lerp(1.5, 2.8, t), 0, size, size)
		part.delay = lerp(0.7, 0.4, t)
		part.period = 3
	end
	return finish(builder, 2, 1)
end

-- Rising conveyors that push sideways while the player climbs.
function layouts.windySteps(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 3 + difficulty do
		local part = step(builder, "conveyor", lerp(1.5, 2.5, t), lerp(1.5, 2.5, t), 0, 7, 5)
		local sign = if rng:nextFloat() < 0.5 then -1 else 1
		part.direction = { sign, 0, 0 }
		part.speed = lerp(5, 10, t)
	end
	return finish(builder, 2, 1)
end

-- Tiny stepping stones at nearly the same height: precise short hops.
function layouts.stones(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 6 + difficulty do
		local size = lerp(3, 2, t)
		local x = math.clamp(builder.x + (rng:nextFloat() * 3 - 1.5), -5, 5)
		step(builder, "platform", lerp(2.5, 4, t), rng:nextFloat() * 0.6 - 0.2, x, size, size)
	end
	return finish(builder, 3, 0.5)
end

-- A long bridge with bars sweeping across it at intervals.
function layouts.sweepers(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	local count = difficulty - 1
	local spacing = 14
	local length = spacing * (count + 1)
	local bridge = step(builder, "platform", 2, 0.5, 0, lerp(6, 4, t), length)
	local start = bridge.position[3] - length / 2
	for index = 1, count do
		local bar: Part = {
			kind = "spinner",
			position = { 0, top(bridge) + 1.5, start + index * spacing },
			size = { lerp(9, 11, t), 1.2, 1.2 },
			walkable = false,
			period = lerp(3.5, 2.2, t) + rng:nextFloat() * 0.5,
		}
		add(builder, bar, false)
	end
	return finish(builder, 2, 0.5)
end

-- Platforms that shrink as the player goes: an easy warm-up that tightens.
function layouts.funnel(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	local count = 5 + difficulty
	for index = 1, count do
		local progress = (index - 1) / math.max(count - 1, 1)
		local width = lerp(lerp(8, 6, t), lerp(3, 2, t), progress)
		step(builder, "platform", lerp(2, 3, t), rng:nextFloat() * 0.8, 0, width, 4)
	end
	return finish(builder, 2.5, 0.5)
end

-- A steep climb that switches sides on every step.
function layouts.switchback(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	local side = if rng:nextFloat() < 0.5 then -1 else 1
	for _ = 1, 5 + difficulty do
		local size = lerp(5, 3.5, t)
		step(builder, "platform", 0.5, lerp(2.5, 3.6, t), side * 3, size, size)
		side = -side
	end
	return finish(builder, 1.5, 1)
end

-- One long conveyor running against the direction of travel.
function layouts.treadmill(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	local part =
		step(builder, "conveyor", 2, 0.5, 0, lerp(8, 5, t), lerp(24, 36, t) + rng:nextInt(0, 4))
	part.direction = { 0, 0, -1 }
	-- Below walking speed (16) so it can always be beaten on foot.
	part.speed = lerp(6, 11, t)
	return finish(builder, 2.5, 0.5)
end

-- Platforms swaying left and right along a wave, gently climbing.
function layouts.wave(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	local count = 6 + difficulty
	local offset = rng:nextFloat() * math.pi * 2
	for index = 1, count do
		local x = math.sin(offset + index * 0.9) * lerp(3, 5, t)
		local size = lerp(5, 3.5, t)
		step(builder, "platform", lerp(1.5, 2.5, t), 0.8, x, size, size)
	end
	return finish(builder, 2, 0.5)
end

-- The hardest mix: a long floor with spinning bars and lasers in turn.
function layouts.gauntlet(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	local stations = 2 + difficulty - 3
	local spacing = 13
	local length = spacing * (stations + 1)
	local floor = step(builder, "platform", 2, 0.5, 0, 9, length)
	local start = floor.position[3] - length / 2
	for index = 1, stations do
		local z = start + index * spacing
		local hazard: Part = if index % 2 == 1
			then {
				kind = "spinner",
				position = { 0, top(floor) + 1.5, z },
				size = { lerp(10, 12, t), 1.2, 1.2 },
				walkable = false,
				period = lerp(3, 2.2, t) + rng:nextFloat() * 0.4,
			}
			else {
				kind = "laser",
				position = { 0, top(floor) + 2, z },
				size = { 9, 0.4, 0.4 },
				walkable = false,
				period = lerp(2.6, 2, t),
				phase = rng:nextFloat(),
			}
		add(builder, hazard, false)
	end
	return finish(builder, 2, 0.5)
end

-- Side-by-side pairs where one of each pair drops away: pick the solid one
-- (it is the one in the theme's main color; the decoy uses the accent).
function layouts.hopscotch(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 4 + difficulty do
		local size = lerp(4.5, 3.5, t)
		local side = if rng:nextFloat() < 0.5 then -1 else 1
		local solid = step(builder, "platform", lerp(2, 3, t), 0.5, side * 3, size, size)
		local decoy = platform("vanishing", -side * 3, top(solid), solid.position[3], size, size)
		decoy.delay = 0.25
		decoy.period = 3
		add(builder, decoy, false)
	end
	return finish(builder, 2.5, 0.5)
end

-- Sideways-moving platforms with small fixed stops in between.
function layouts.relay(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 1 + math.ceil(difficulty / 2) do
		local mover = step(builder, "moving", 3, 0.5, 0, lerp(5.5, 4.5, t), lerp(5.5, 4.5, t))
		mover.motion = { lerp(6, 9, t), 0, 0 }
		mover.period = lerp(4.5, 3, t) + rng:nextFloat()
		step(builder, "platform", 3, 0.5, 0, 3, 3)
	end
	return finish(builder, 3, 0.5)
end

-- Tall steps near the jump-height limit with short gaps.
function layouts.bigSteps(rng, difficulty)
	local t = scale(difficulty)
	local builder = newBuilder()
	for _ = 1, 3 + difficulty do
		local rise = lerp(3.5, 4.4, t) + rng:nextFloat() * 0.4
		step(builder, "platform", lerp(1, 1.8, t), rise, 0, lerp(7, 5, t), 3.5)
	end
	return finish(builder, 1, 1)
end

SegmentLayouts.layouts = layouts

function SegmentLayouts.build(segmentType: string, rng: any, difficulty: number): Layout
	local layout = layouts[segmentType]
	assert(layout, `No layout for segment type "{segmentType}"`)
	return layout(rng, difficulty)
end

local function gapAt(a: Part, aOffset: Vec, b: Part, bOffset: Vec): number
	local dx = math.abs((a.position[1] + aOffset[1]) - (b.position[1] + bOffset[1]))
		- (a.size[1] + b.size[1]) / 2
	local dz = math.abs((a.position[3] + aOffset[3]) - (b.position[3] + bOffset[3]))
		- (a.size[3] + b.size[3]) / 2
	dx, dz = math.max(dx, 0), math.max(dz, 0)
	return math.sqrt(dx * dx + dz * dz)
end

local function samples(part: Part): { Vec }
	local motion = part.motion
	if not motion then
		return { { 0, 0, 0 } }
	end
	return {
		{ -motion[1], -motion[2], -motion[3] },
		{ 0, 0, 0 },
		{ motion[1], motion[2], motion[3] },
	}
end

-- Whether the default character can get from standing on `a` to `b`.
-- Moving parts count as reachable if some point of their travel works.
function SegmentLayouts.reachable(a: Part, b: Part): boolean
	if b.kind == "truss" then
		-- Walk up to it and climb: must be adjacent and start within reach.
		local bottom = b.position[2] - b.size[2] / 2
		return gapAt(a, { 0, 0, 0 }, b, { 0, 0, 0 }) <= 1.5
			and bottom <= top(a) + 2
			and top(b) >= top(a)
	end
	if a.kind == "truss" then
		-- Step off at the top of the climb.
		local rise = top(b) - top(a)
		return gapAt(a, { 0, 0, 0 }, b, { 0, 0, 0 }) <= 2.5 and rise <= 2 and rise >= -6
	end
	for _, aOffset in samples(a) do
		for _, bOffset in samples(b) do
			local rise = (top(b) + bOffset[2]) - (top(a) + aOffset[2])
			if rise <= SegmentLayouts.MAX_RISE then
				local maxGap = SegmentLayouts.BASE_GAP
					- math.max(rise, 0) * 0.6
					+ math.min(math.max(-rise, 0), 8) * 0.3
				if gapAt(a, aOffset, b, bOffset) <= maxGap then
					return true
				end
			end
		end
	end
	return false
end

-- The landing the player stands on when a segment starts.
function SegmentLayouts.entryLanding(): Part
	local size = SegmentLayouts.LANDING_SIZE
	return platform("platform", 0, 0, 0, size, size)
end

-- Checks a layout end to end. Returns nil when valid, or a reason.
function SegmentLayouts.validate(layout: Layout): string?
	if #layout.path == 0 then
		return "empty path"
	end
	local previous = SegmentLayouts.entryLanding()
	for position, partIndex in layout.path do
		local part = layout.parts[partIndex]
		if not part then
			return `path step {position} points to a missing part`
		end
		if not part.walkable then
			return `path step {position} is not walkable`
		end
		for axis = 1, 3 do
			if part.size[axis] <= 0 then
				return `path step {position} has a non-positive size`
			end
		end
		if not SegmentLayouts.reachable(previous, part) then
			return `path step {position} ({part.kind}) cannot be reached`
		end
		previous = part
	end
	local last = layout.parts[layout.path[#layout.path]]
	local size = SegmentLayouts.LANDING_SIZE
	if last.kind ~= "platform" or last.size[1] ~= size or last.size[3] ~= size then
		return "segment must end on a landing"
	end
	if math.abs(layout.exit[2] - top(last)) > 1e-6 then
		return "exit is not on top of the landing"
	end
	return nil
end

return SegmentLayouts
