--!nocheck
-- Robô Aspirador, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/vacuum-bot.ts).
--
-- A canister vacuum cleaner, fat and greedy, who thinks everything is dirt, enemies included: a
-- chunky grey canister (an octagon of two boxes) on big red wheels, a purple lid with a carry
-- handle, and on the front a yellow screen with an angry face under a visor. A thick ribbed hose
-- leaves the back, arcs over the right shoulder and ends in a wide nozzle in front: his mouth,
-- with bristles for teeth. A glass dust bin full of sucked-up leaves sits on his back.
--
-- His attack lunges the nozzle and gulps (the bin puffs up); the super (`spinning`) spins him
-- whole, whips the hose around and draws a whirlwind of dust on the ground as wide as it reaches.
--
-- Rig contract (skins and animate use these): body, torso, drum, stripes, lid, cap, vents, handle,
-- plate, screen, eye-left, eye-right, visor, mouth, wheel-left, wheel-right, caster, bag-mount, bag
-- (the dust bin; it puffs and shakes), sack (the glass), bin-lid, bag-patches (the leaves inside),
-- bag-tail (the bin's handle; it wags), bag-knot, socket, hose, hose-tape, nozzle, nozzle-head,
-- jaw, jaw-lower, vortex, plus the colors in VACUUM_COLORS.
--
-- Callable table: `require(script)(G, P)` builds the model; the fields (colors and dimensions)
-- are for Skins/vacuum-bot.luau.

local M = {}

-- Each logical part has its own hex, so a skin can repaint one without touching the others.
local DRUM = 0xa3afbf -- canister
local LID = 0x8e5bd6 -- the lid and the bin's lid
local CAP = 0x6c3fb8 -- motor block on the lid
local VENT = 0x2f2a40
local STRIPE = 0x5d6875 -- bumper band around the foot
local PLATE = 0xc9d1d9
local BOLT = 0x6b7884
local HOUSING = 0x2b2f35 -- screen bezel
local EYE = 0xffd84a -- the screen
local INK = 0x2b2118 -- the face drawn on the screen
local TONGUE = 0xe5737a
local VISOR = 0x7d8894
local TIRE = 0x37414a
local HUB = 0xe53935
local HOSE = 0x3a3f45
local HOSE_RIB = 0x5f6b78
local CUFF = 0x8a96a3 -- socket, elbow
local TAPE = 0xd7dde0
local NOZZLE = 0x9aa5b1
local LIP = 0x6b7884
local MOUTH = 0x1f2326
local BRISTLE = 0xfff3d6
local BAG = 0xd9f2ff -- the bin's glass
local CLAMP = 0x5f6b78 -- the bin's mount and base
local KNOT = 0x8f9aa6 -- the bin's handle
local TWINE = 0x3a3f45 -- the handle's grip
local PATCH_A = 0x5cbf3a -- leaves in the bin
local PATCH_B = 0x93e04a
local VORTEX_FILL = 0xcfd8dc
local VORTEX_ARM = 0xf4f7f8
local VORTEX_RIM = 0xffca4f
local VORTEX_SPECK = 0xd8c9a8

-- The colors of the original model, by part (skins repaint them: Skins/vacuum-bot.luau).
M.VACUUM_COLORS = {
	drum = DRUM,
	lid = LID,
	cap = CAP,
	vent = VENT,
	stripe = STRIPE,
	plate = PLATE,
	bolt = BOLT,
	housing = HOUSING,
	eye = EYE,
	ink = INK,
	tongue = TONGUE,
	visor = VISOR,
	tire = TIRE,
	hub = HUB,
	hose = HOSE,
	hoseRib = HOSE_RIB,
	cuff = CUFF,
	tape = TAPE,
	nozzle = NOZZLE,
	lip = LIP,
	mouth = MOUTH,
	bristle = BRISTLE,
	bag = BAG,
	clamp = CLAMP,
	knot = KNOT,
	twine = TWINE,
	patchA = PATCH_A,
	patchB = PATCH_B,
	vortexFill = VORTEX_FILL,
	vortexArm = VORTEX_ARM,
	vortexRim = VORTEX_RIM,
	vortexSpeck = VORTEX_SPECK,
}

local TURN = math.pi * 2

-- Radius of the turbo's whirlwind, the same as the super's radius in the sim (kits).
local TURBO_RADIUS = 2.8

-- The canister, in the 'torso' group (wheels on y = 0): an octagon made of two crossed boxes, one
-- `width` x `shallow` and one `narrow` x `depth`, from `bottom` to `top`. The front is +Z.
M.VACUUM_DRUM = { width = 1.24, shallow = 0.7, narrow = 0.9, depth = 1.04, bottom = 0.24, top = 1.16 }
-- The bumper band around its foot (the same octagon, a little proud of the wall).
M.VACUUM_BAND = { bottom = 0.24, top = 0.38, lift = 0.03 }
-- The dust bin, in the 'bag' group (whose origin is where it plugs into the back of the canister):
-- a glass box of `size` around `center`; its lid's top is at `lidTop`.
M.VACUUM_BIN = { center = { 0, 0.1, -0.32 }, size = { 0.66, 0.74, 0.46 }, lidTop = 0.6 }

local function create(G, P)
	local function box(w, h, d, color, x, y, z, options)
		local m = G.part(G.box(w, h, d), color, options or { flat = true })
		m.position:set(x or 0, y or 0, z or 0)
		return m
	end

	-- The octagon: two crossed boxes, grown by `grow` on every side, from y0 to y1, as one part.
	local function octagon(grow, y0, y1)
		local d = M.VACUUM_DRUM
		local h = y1 - y0
		return G.merge(
			G.box(d.width + grow * 2, h, d.shallow + grow * 2):translate(0, (y0 + y1) / 2, 0),
			G.box(d.narrow + grow * 2, h, d.depth + grow * 2):translate(0, (y0 + y1) / 2, 0)
		)
	end

	-- Half of the nozzle's mouth: a narrow slab at the back and a wide one in front, growing up from
	-- y = 0 (the upper jaw) or down from it (the lower one), with bristle teeth along the front.
	local MOUTH_DEPTH = 0.42
	local MOUTH_WIDTH = 1.0
	local function jawHalf(group, color, down, teeth)
		local s = if down then -1 else 1
		group:add(box(0.4, 0.12, 0.2, color, 0, s * 0.06, 0.1))
		group:add(box(MOUTH_WIDTH, 0.1, 0.24, color, 0, s * 0.05, 0.3))
		group:add(box(MOUTH_WIDTH - 0.1, 0.02, 0.34, MOUTH, 0, s * -0.005, 0.24))
		for i = 0, teeth - 1 do
			local x = -(MOUTH_WIDTH - 0.24) / 2 + (MOUTH_WIDTH - 0.24) * i / (teeth - 1)
			group:add(box(0.07, 0.08, 0.06, BRISTLE, x, s * -0.04, MOUTH_DEPTH - 0.06))
		end
	end

	-- The whirlwind's arms: three flat ribbons spiralling out to the edge of the turbo's reach.
	local function vortexArms()
		local STEPS = 8
		local geos = {}
		local function at(arm, s)
			local u = s / STEPS
			local angle = (arm / 3) * TURN + u * math.pi * 1.35
			local r = 0.8 + u * (TURBO_RADIUS - 1.0)
			local half = 0.03 + math.sin(u * math.pi) * 0.17
			return math.cos(angle) * r, -math.sin(angle) * r, half
		end
		for arm = 0, 2 do
			for s = 0, STEPS - 2, 2 do
				local x0, z0, h0 = at(arm, s)
				local x1, z1, h1 = at(arm, s + 2)
				local dx, dz = x1 - x0, z1 - z0
				local len = math.sqrt(dx * dx + dz * dz)
				local _, _, hm = at(arm, s + 1)
				local width = (h0 + h1 + 2 * hm) / 2
				table.insert(geos, G.box(width, 0.02, len * 1.08):rotateY(math.atan2(dx, dz)):translate((x0 + x1) / 2, 0, (z0 + z1) / 2))
			end
		end
		return G.merge(table.unpack(geos))
	end

	local root = G.group("vacuum-bot")

	local body = G.group("body")
	root:add(body)

	-- Two big red wheels at the sides and a little caster in front.
	local wheels = {}
	for _, side in { -1, 1 } do
		local wheel = G.group(if side < 0 then "wheel-left" else "wheel-right")
		wheel.position:set(side * 0.68, 0.27, -0.12)
		local spin = G.group()
		-- The right one is bent on its axle, so it wobbles as it rolls.
		if side > 0 then
			spin.rotation.z = 0.13
		end
		local tire = G.part(G.cylinder(0.27, 0.27, 0.16, 10):rotateZ(math.pi / 2), TIRE, { flat = true })
		local hub = G.part(G.cylinder(0.17, 0.17, 0.2, 8):rotateZ(math.pi / 2), HUB, { flat = true })
		-- A bar across the hub shows the wheel turning.
		local bar = box(0.06, 0.24, 0.07, BOLT, side * 0.07, 0, 0)
		spin:add(tire, hub, bar)
		wheel:add(spin)
		body:add(wheel)
		table.insert(wheels, wheel)
	end
	local caster = G.group("caster")
	caster.position:set(0, 0.2, 0.42)
	caster:add(box(0.14, 0.12, 0.12, CLAMP, 0, -0.02, -0.03))
	local casterWheel = G.part(G.cylinder(0.1, 0.1, 0.09, 8):rotateZ(math.pi / 2), TIRE, { flat = true })
	casterWheel.position:set(0, -0.1, -0.06)
	caster:add(casterWheel)
	body:add(caster)

	-- Everything above the wheels rocks together.
	local torso = G.group("torso")
	body:add(torso)

	local DR = M.VACUUM_DRUM
	local FRONT = DR.depth / 2
	local drum = G.part(octagon(0, DR.bottom, DR.top), DRUM, { flat = true, name = "drum" })
	torso:add(drum)
	local band = M.VACUUM_BAND
	local stripes = G.part(octagon(band.lift, band.bottom, band.top), STRIPE, { flat = true, name = "stripes" })
	torso:add(stripes)

	-- The lid (a little wider than the canister), the motor block on it, its vents and a carry handle.
	local LID_TOP = DR.top + 0.18
	local lid = G.part(octagon(0.04, DR.top, LID_TOP), LID, { flat = true, name = "lid" })
	torso:add(lid)
	local cap = box(0.66, 0.16, 0.56, CAP, 0, LID_TOP + 0.08, -0.08, { flat = true, name = "cap" })
	torso:add(cap)
	local ventGeos = {}
	for i = -1, 1 do
		table.insert(ventGeos, G.box(0.1, 0.02, 0.4):translate(i * 0.17, LID_TOP + 0.165, -0.08))
	end
	torso:add(G.part(G.merge(table.unpack(ventGeos)), VENT, { name = "vents" }))
	local handle = G.group("handle")
	handle.position:set(0, LID_TOP + 0.16, -0.08)
	torso:add(handle)
	handle:add(box(0.08, 0.2, 0.1, KNOT, -0.26, 0.1, 0), box(0.08, 0.2, 0.1, KNOT, 0.26, 0.1, 0), box(0.6, 0.08, 0.12, KNOT, 0, 0.22, 0))

	-- A plate riveted over a hole in his left side, crooked.
	local plate = G.group("plate")
	plate.position:set(-DR.width / 2 - 0.015, 0.78, 0)
	plate.rotation:set(0.2, -math.pi / 2, 0)
	plate:add(box(0.32, 0.26, 0.03, PLATE))
	plate:add(G.part(G.merge(G.box(0.05, 0.05, 0.02):translate(-0.11, 0.08, 0.02), G.box(0.05, 0.05, 0.02):translate(0.11, -0.08, 0.02)), BOLT))
	torso:add(plate)

	-- The face: a yellow screen in a dark bezel, an angry face drawn on it, a visor over the top.
	local screen = G.group("screen")
	screen.position:set(0, 0.76, FRONT)
	-- Tilted back a little, so the game's high camera sees the face.
	screen.rotation.x = -0.3
	torso:add(screen)
	screen:add(box(0.8, 0.52, 0.06, HOUSING, 0, 0, 0.03))
	screen:add(box(0.7, 0.42, 0.04, EYE, 0, 0, 0.06))
	local eyes = {}
	for _, side in { -1, 1 } do
		local eye = box(0.13, 0.16, 0.03, INK, side * 0.15, 0.02, 0.085, { flat = true, name = if side < 0 then "eye-left" else "eye-right" })
		eye:add(box(0.04, 0.04, 0.02, 0xffffff, 0.02, 0.04, 0.012))
		screen:add(eye)
		table.insert(eyes, eye)
		local brow = box(0.2, 0.05, 0.03, INK, side * 0.15, 0.14, 0.085)
		brow.rotation.z = side * 0.4
		screen:add(brow)
	end
	local mouth = box(0.24, 0.09, 0.03, INK, 0.02, -0.12, 0.085, { flat = true, name = "mouth" })
	mouth:add(box(0.12, 0.04, 0.02, TONGUE, 0.02, -0.02, 0.012))
	screen:add(mouth)
	local visor = box(0.86, 0.07, 0.1, VISOR, 0, 0.28, 0.05, { flat = true, name = "visor" })
	visor.rotation.x = 0.15
	screen:add(visor)

	-- The dust bin plugged into the back: a glass box full of leaves, with a purple lid and a handle.
	local bin = M.VACUUM_BIN
	local bagMount = G.group("bag-mount")
	bagMount.position:set(0, 0.72, -DR.depth / 2)
	torso:add(bagMount)
	bagMount:add(box(0.5, 0.5, 0.12, CLAMP, 0, 0.02, -0.04))
	local bag = G.group("bag")
	bagMount:add(bag)
	local c, size = bin.center, bin.size
	local sack = G.part(G.box(size[1], size[2], size[3]), BAG, { glass = true, transparency = 0.55, castShadow = false, name = "sack" })
	sack.position:set(c[1], c[2], c[3])
	bag:add(sack)
	bag:add(box(size[1] + 0.06, 0.1, size[3] + 0.06, CLAMP, c[1], c[2] - size[2] / 2 - 0.03, c[3]))
	local binLid = box(size[1] + 0.08, 0.12, size[3] + 0.08, LID, c[1], bin.lidTop - 0.06, c[3], { flat = true, name = "bin-lid" })
	bag:add(binLid)
	local leaves = G.group("bag-patches")
	bag:add(leaves)
	leaves:add(box(size[1] - 0.08, 0.34, size[3] - 0.08, PATCH_A, c[1], c[2] - size[2] / 2 + 0.19, c[3]))
	for _, l in { { -0.14, 0.04, 0.6, PATCH_B }, { 0.13, 0.1, -0.5, PATCH_A }, { 0, 0.18, 0.2, PATCH_B } } do
		local leaf = box(0.2, 0.05, 0.14, l[4], c[1] + l[1], c[2] + l[2], c[3] + 0.04)
		leaf.rotation:set(0.3, l[3], l[3] * 0.6)
		leaves:add(leaf)
	end
	-- The bin's handle on its lid flops back and wags like a tail.
	local TAIL_TILT = -0.25
	local bagTail = G.group("bag-tail")
	bagTail.position:set(c[1], bin.lidTop, c[3])
	bagTail.rotation.x = TAIL_TILT
	bag:add(bagTail)
	local knot = G.group("bag-knot")
	bagTail:add(knot)
	knot:add(box(0.06, 0.16, 0.06, KNOT, -0.15, 0.08, 0), box(0.06, 0.16, 0.06, KNOT, 0.15, 0.08, 0), box(0.4, 0.08, 0.09, TWINE, 0, 0.18, 0))

	-- The hose: its socket stays on the canister; the hose and the nozzle swing from it.
	local SOCKET = G.v3(0.5, 0.95, -DR.shallow / 2)
	local socket = box(0.26, 0.26, 0.16, CUFF, SOCKET.x, SOCKET.y, SOCKET.z - 0.06, { flat = true, name = "socket" })
	torso:add(socket)
	local hose = G.group("hose")
	hose.position:copy(SOCKET)
	torso:add(hose)
	-- From the socket: up and out, over the right shoulder (beside the lid), forward and down to the
	-- nozzle in front of the canister. In the 'hose' group.
	local points = {}
	for _, p in {
		{ 0.5, 0.95, -0.42 },
		{ 0.8, 1.28, -0.42 },
		{ 0.88, 1.46, -0.04 },
		{ 0.88, 1.32, 0.4 },
		{ 0.78, 0.94, 0.74 },
		{ 0.48, 0.56, 0.9 },
		{ 0.16, 0.44, 0.9 },
	} do
		table.insert(points, G.v3(p[1], p[2], p[3]):sub(SOCKET))
	end
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		hose:add(P.blockLimb(a, b, 0.2, 0.2, HOSE))
		-- Corrugation: a fat rib at each bend and one halfway along.
		hose:add(P.blockLimb(a:clone():lerp(b, 0.44), a:clone():lerp(b, 0.56), 0.26, 0.26, HOSE_RIB))
		if i > 1 then
			-- At the bend, turned halfway between the two stretches.
			local along = G.v3():subVectors(b, points[i - 1]):normalize()
			hose:add(P.blockLimb(a:clone():addScaledVector(along, -0.07), a:clone():addScaledVector(along, 0.07), 0.26, 0.26, HOSE_RIB))
		end
	end
	-- Mended with tape where it cracked.
	local ta, tb = points[3], points[4]
	hose:add(P.blockLimb(ta:clone():lerp(tb, 0.62), ta:clone():lerp(tb, 0.86), 0.28, 0.28, TAPE, { flat = true, name = "hose-tape" }))

	-- The nozzle, his mouth: an elbow and a wide flat head that opens, with bristles for teeth.
	local nozzle = G.group("nozzle")
	nozzle.position:copy(points[#points])
	hose:add(nozzle)
	nozzle:add(box(0.26, 0.26, 0.26, CUFF))
	local head = G.group("nozzle-head")
	head.position:set(-0.16, -0.02, 0.06)
	head.rotation.x = 0.16
	nozzle:add(head)
	local lowerJaw = G.group("jaw-lower")
	head:add(lowerJaw)
	jawHalf(lowerJaw, NOZZLE, true, 4)
	local jaw = G.group("jaw")
	head:add(jaw)
	jawHalf(jaw, NOZZLE, false, 5)
	jaw:add(box(MOUTH_WIDTH + 0.04, 0.06, 0.08, LIP, 0, 0.11, MOUTH_DEPTH - 0.04))

	-- The turbo's whirlwind (the super): spiral arms of dust on the ground, as wide as it pulls, and
	-- dust balls sucked in along them. Hidden, and shrunk to nothing so that it does not count in the
	-- model's size, until the turbine is on.
	local vortex = G.group("vortex")
	vortex.visible = false
	vortex.scale:setScalar(0.001)
	root:add(vortex)
	local fill = G.part(G.circle(TURBO_RADIUS):rotateX(-math.pi / 2), VORTEX_FILL, { transparency = 1 - 0.16, castShadow = false })
	fill.position.y = 0.06
	local vortexRim = G.part(G.ring(TURBO_RADIUS - 0.13, TURBO_RADIUS, 48):rotateX(-math.pi / 2), VORTEX_RIM, {
		neon = true,
		transparency = 1 - 0.7,
		castShadow = false,
	})
	vortexRim.position.y = 0.08
	local arms = G.part(vortexArms(), VORTEX_ARM, { transparency = 1 - 0.5, castShadow = false })
	arms.position.y = 0.1
	local innerArms = G.part(vortexArms(), VORTEX_ARM, { transparency = 1 - 0.5, castShadow = false })
	innerArms.position.y = 0.11
	innerArms.scale:set(0.55, 1, 0.55)
	vortex:add(fill, vortexRim, arms, innerArms)
	local specks = {}
	for _ = 1, 8 do
		local speck = G.part(G.box(1, 1, 1), VORTEX_SPECK, { transparency = 1 - 0.8, castShadow = false })
		vortex:add(speck)
		table.insert(specks, speck)
	end

	local function animate(state)
		local time, moving, attackAge, spinning = state.time, state.moving, state.attackAge, state.spinning
		local freq = if moving then 10 else 2.2
		local phase = math.sin(time * freq)
		-- The gulp: the nozzle lunges out and comes back; the bin puffs up at once and sags slowly.
		local gulping = not spinning and attackAge >= 0 and attackAge < 0.3
		local k = if gulping then attackAge / 0.3 else 1
		local lunge = if gulping then math.sin(k * math.pi) else 0
		local puff = if gulping then math.sin(math.sqrt(k) * math.pi) else 0

		-- He rolls: the wheels turn (the bent one wobbles), the caster flutters, the canister rattles and rocks.
		local roll = if spinning then time * 18 elseif moving then time * 9 else 0
		wheels[1].rotation.x = roll
		wheels[2].rotation.x = roll
		caster.rotation.y = if spinning then time * 25 elseif moving then math.sin(time * 23) * 0.6 else 0
		body.position.y = if moving then math.abs(math.sin(time * freq)) * 0.035 else 0
		body.rotation.y = if spinning then time * 14 else 0
		torso.position.x = if moving or spinning then 0 else math.sin(time * 37) * 0.004
		torso.rotation.x = if spinning then 0 else (if moving then 0.045 + phase * 0.04 else 0) + lunge * 0.07
		torso.rotation.z = if spinning then 0.09 elseif moving then math.sin(time * freq * 0.5) * 0.05 else math.sin(time * 1.1) * 0.012

		-- The bin breathes; it shakes when he rolls, and swells while the turbine is on.
		local swell = if spinning
			then 1.25 + math.sin(time * 22) * 0.06
			else 1 + puff * 0.3 + (if moving then 0 else math.sin(time * 2.2) * 0.02)
		local wobble = if moving then math.sin(time * freq * 2) * 0.06 else 0
		bag.scale:set(swell * (1 - wobble * 0.5), swell * (1 + wobble), swell)
		bag.rotation.z = if moving then math.sin(time * freq - 0.9) * 0.12 else 0
		bag.rotation.x = if moving then math.cos(time * freq - 0.9) * 0.07 else 0
		local busy = moving or gulping or spinning
		bagTail.rotation:set(TAIL_TILT, 0, math.sin(time * (if busy then 13 else 5)) * (if busy then 0.5 else 0.3))

		-- The hose swings from its socket and stretches like an accordion; the nozzle sniffs around.
		local open
		if spinning then
			-- It whips around, flung outward, the mouth chomping.
			hose.rotation:set(-0.5 + math.sin(time * 9) * 0.14, math.sin(time * 13) * 0.22, 0)
			hose.scale:set(1, 1, 1.2)
			nozzle.rotation:set(0, math.sin(time * 17) * 0.3, 0)
			open = 0.6 + math.sin(time * 31) * 0.3
		else
			hose.rotation:set(-lunge * 0.1 + (if moving then math.sin(time * freq - 1.2) * 0.04 else math.sin(time * 2.2) * 0.015), 0, 0)
			hose.scale:set(1, 1, 1 + lunge * 0.24)
			nozzle.rotation:set(
				0,
				if gulping then 0 else math.sin(time * (if moving then freq * 0.5 else 1.7)) * (if moving then 0.2 else 0.14),
				0
			)
			open = 0.2 + lunge * 0.75 + (if moving then math.abs(phase) * 0.08 else math.sin(time * 2.2) * 0.03)
		end
		jaw.rotation.x = -open
		lowerJaw.rotation.x = open * 0.25

		-- Eyes pop when he gulps, and squeeze shut with the effort of the turbo.
		local stare = if spinning then 0.3 else 1 + lunge * 0.25
		for _, eye in eyes do
			eye.scale:set(if spinning then 1.2 else stare, stare, 1)
		end
		visor.rotation.x = 0.15 + (if spinning then 0.2 else -lunge * 0.15)

		vortex.visible = spinning
		vortex.scale:setScalar(if spinning then 1 else 0.001)
		if spinning then
			-- The arms turn the way that drags the eye inward.
			arms.rotation.y = time * 4.5
			innerArms.rotation.y = time * 7 + 1
			vortexRim.rotation.y = -time * 0.8
			local pulse = 1 + math.sin(time * 9) * 0.02
			fill.scale:set(pulse, 1, pulse)
			fill:setTransparency(1 - (0.15 + math.sin(time * 9) * 0.04))
			vortexRim:setTransparency(1 - (0.62 + math.sin(time * 9) * 0.12))
			-- Each dust ball spirals in from the edge, rising as it nears the nozzle.
			for idx, speck in specks do
				local i = idx - 1
				local u = (time * 0.8 + i / #specks) % 1
				local angle = i * 2.4 + u * 5.5 + time * 1.5
				local reach = TURBO_RADIUS - 0.15 - u * (TURBO_RADIUS - 1.0)
				local speckSize = 0.1 + math.sin(u * math.pi) * 0.12
				speck.position:set(math.cos(angle) * reach, 0.15 + u * u * 0.8, -math.sin(angle) * reach)
				speck.scale:setScalar(speckSize)
				speck.rotation:set(time * 5 + i, time * 3, 0)
			end
		end
	end
	-- The resting pose is the model as built.
	animate({
		time = 0,
		moving = false,
		attackAge = math.huge,
		dashing = false,
		spinning = false,
		form = "normal",
		heat = 0,
		dizzy = false,
		cloaked = false,
	})

	return { root = root, animate = animate }
end

return setmetatable(M, {
	__call = function(_, G, P)
		return create(G, P)
	end,
})
