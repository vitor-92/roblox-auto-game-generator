--!nocheck
-- Port of packages/client/src/models/harvester-bot.ts
--
-- Robô Colheitadeira: the biggest machine of the cast, a squat combine harvester, slow and
-- unstoppable, who thinks every enemy is wheat. A harvest-yellow body over steel on two huge lugged
-- tires (and two small ones behind), the cab on top with two big eyes pressed to the windshield,
-- a crooked wiper for a mustache and an orange beacon. In front, the wide header with pointed crop
-- dividers, a row of knife guards and the screw inside; over it, the reel of slats that never stops
-- turning. The grain tank behind the cab is full to the top; the unloading auger is folded along
-- her left side, the exhaust stack on the right puffs smoke.
--
-- Her attack swings the header down and forward while the reel whirls (a sweep that pulls); the
-- super (`dashing`) lowers the header and charges with the reel at full speed.
--
-- Named parts (skins hang on them): body, torso, chassis, shell, skirt, grain-tank, grain, cab,
-- glass, roof, beacon, eye-left, eye-right, wiper, feeder, header, trough, dividers, knives,
-- cross-auger, reel, reel-arms, auger, exhaust, exhaust-cap, smoke, patch, vents, straw,
-- wheel-left, wheel-right, wheel-back-left, wheel-back-right.
--
-- The module is a callable table: `require(script)(G, P)` builds the model; the fields are the
-- exports of the TS file (HARVESTER_COLORS, HARVESTER_BODY, HARVESTER_CAB, HARVESTER_HEADER).
--
-- Approximations and simplifications (part budget, Roblox mobile):
-- * RoundedBoxGeometry -> box. The 4-sided frustum of the grain tank -> two stacked boxes.
-- * The auger flighting (TS: a TubeGeometry helix, 7 turns x 10 segments) -> one thin disc per turn,
--   tilted by the helix angle, so it wobbles like a screw as the cross auger turns.
-- * Knife guards: 13 three-sided cones -> 13 thin straight cylinders (one Part each).
-- * Reel tines: 9 per slat -> 3 per slat (at both ends and the middle), straight cylinders.
-- * Straw caught in the reel: 5 + 4 blades -> 3 + 2.
-- * Slightly tapered cylinders (beacon, exhaust stack, auger tube and spout) are straight.
-- * The crop dividers' 4-sided cones are round cones; their 0.7 X squash is dropped.

local M = {}

local PALETTE = {
	harvestYellow = 0xf2c12e,
	robotSteel = 0xb0bec5,
	carrot500 = 0xff8a1f,
}

-- Each logical part has its own hex, so a skin can repaint one without touching the others.
local PAINT = PALETTE.harvestYellow
local PAINT_DARK = 0xc99a1e
local STEEL = PALETTE.robotSteel
local STEEL_DARK = 0x6f828c
local BAT = 0xf5d35a
local TINE = 0xd7dde0
local GLASS = 0xcdeef2
local CAB_FRAME = 0x37474f
local ROOF = 0xf4f1e8
local BEACON = PALETTE.carrot500
local EYE_WHITE = 0xfbfbf5
local WIPER = 0x263238
local TIRE = 0x2f3437
local HUB = 0xdcae22
local GRAIN = 0xe7b84a
local AUGER = 0xe9b928
local EXHAUST = 0x4b5a62
local SMOKE = 0xcfd8dc
local PLATE = 0x9fb0b8
local BOLT = 0x5f7480
local STRAW = 0xf3d98b
local VENT = 0x2f3c43

-- The colors of the original model, by part (skins repaint them: Skins/harvester-bot.luau).
M.HARVESTER_COLORS = {
	paint = PAINT,
	paintDark = PAINT_DARK,
	steel = STEEL,
	steelDark = STEEL_DARK,
	bat = BAT,
	tine = TINE,
	glass = GLASS,
	cabFrame = CAB_FRAME,
	roof = ROOF,
	beacon = BEACON,
	eyeWhite = EYE_WHITE,
	wiper = WIPER,
	tire = TIRE,
	hub = HUB,
	grain = GRAIN,
	auger = AUGER,
	exhaust = EXHAUST,
	smoke = SMOKE,
	plate = PLATE,
	bolt = BOLT,
	straw = STRAW,
	vent = VENT,
}

-- The main body, in the 'torso' group (before the model's scale): a box `width` wide from `bottom` to `top`, `back` to `front`.
M.HARVESTER_BODY = { width = 1.0, bottom = 0.38, top = 1.42, back = -0.95, front = 0.3 }
-- The cab on top of the front of the body, in the 'torso' group: its glass box and the roof's top.
M.HARVESTER_CAB =
	{ x = -0.06, width = 0.8, bottom = 1.42, top = 2.02, back = -0.16, front = 0.36, roof = 2.1 }
-- The header in front, in its own 'header' group (whose origin is its hinge on the feeder): a trough `width` wide.
M.HARVESTER_HEADER = { width = 2.0, back = 0.08, front = 0.64, floor = -0.42 }
local SCALE = 0.98

local W, B0, TOP, BACK, FRONT =
	M.HARVESTER_BODY.width,
	M.HARVESTER_BODY.bottom,
	M.HARVESTER_BODY.top,
	M.HARVESTER_BODY.back,
	M.HARVESTER_BODY.front
local CAB = M.HARVESTER_CAB
local HEAD = M.HARVESTER_HEADER

-- A coil of flighting around an axle along X: the screw of an auger. TS: a TubeGeometry helix of
-- `turns * 10` segments; here one thin disc per turn, tilted by the helix angle (one Part per turn).
local function flightGeometry(G, length, radius, turns)
	local pitch = length / turns
	local tilt = math.atan2(pitch, math.pi * 2 * radius)
	local discs = {}
	for i = 0, turns - 1 do
		discs[i + 1] = G.cylinder(radius + 0.025, radius + 0.025, 0.025, 8)
			:rotateZ(math.pi / 2)
			:rotateY(tilt)
			:translate(-length / 2 + (i + 0.5) * pitch, 0, 0)
	end
	return G.merge(table.unpack(discs))
end

local function create(G, P)
	local F = require(script.Parent["farm-parts"])(G, P)
	local bolts, pointAlong, strawGeometry, tractorTire =
		F.bolts, F.pointAlong, F.strawGeometry, F.tractorTire

	local root = G.group("harvester-bot")

	local body = G.group("body")
	body.scale:setScalar(SCALE)
	root:add(body)

	-- Two huge drive tires in front and two small steering ones behind.
	local wheelSpins = {}
	for _, w in
		{
			{ "wheel-left", -1, 0.5, 0.3, 0.02 },
			{ "wheel-right", 1, 0.5, 0.3, 0.02 },
			{ "wheel-back-left", -1, 0.3, 0.2, -0.76 },
			{ "wheel-back-right", 1, 0.3, 0.2, -0.76 },
		}
	do
		local name, side, radius, width, z = w[1], w[2], w[3], w[4], w[5]
		local wheel = G.group(name)
		wheel.position:set(side * (W / 2 + width / 2 + 0.02), radius, z)
		local spin = tractorTire(
			radius,
			width,
			{ tire = TIRE, hub = HUB, bolt = BOLT },
			if radius > 0.4 then 12 else 9
		)
		wheel:add(spin)
		body:add(wheel)
		table.insert(wheelSpins, spin)
	end

	local torso = G.group("torso")
	body:add(torso)

	local chassis = G.part(
		G.merge(
			G.box(W - 0.1, 0.14, BACK * -1 + FRONT - 0.1)
				:translate(0, B0 - 0.02, (BACK + FRONT) / 2),
			G.cylinder(0.07, 0.07, W + 0.4, 6):rotateZ(math.pi / 2):translate(0, 0.5, 0.02),
			G.cylinder(0.05, 0.05, W + 0.2, 6):rotateZ(math.pi / 2):translate(0, 0.3, -0.76)
		),
		STEEL_DARK,
		{ flat = true }
	)
	chassis.name = "chassis"
	torso:add(chassis)

	-- TS: RoundedBoxGeometry.
	local shell = G.part(G.box(W, TOP - B0, FRONT - BACK), PAINT, { flat = true })
	shell.name = "shell"
	shell.position:set(0, (B0 + TOP) / 2, (BACK + FRONT) / 2)
	torso:add(shell)
	local skirt = G.part(G.box(W + 0.02, 0.12, FRONT - BACK + 0.02), PAINT_DARK, { flat = true })
	skirt.name = "skirt"
	skirt.position:set(0, B0 + 0.08, (BACK + FRONT) / 2)
	torso:add(skirt)

	-- Vents on the back and a rear spreader spitting straw.
	local ventGeos = {}
	for i = 0, 3 do
		ventGeos[i + 1] = G.box(0.6, 0.05, 0.02):translate(0, 1.2 - i * 0.11, BACK - 0.005)
	end
	local vents = G.part(G.merge(table.unpack(ventGeos)), VENT)
	vents.name = "vents"
	torso:add(vents)

	-- The grain tank behind the cab, wider at the top and full of grain.
	local grainTank = G.group("grain-tank")
	grainTank.position:set(0.02, TOP, -0.56)
	torso:add(grainTank)
	-- TS: a 4-sided CylinderGeometry(0.78, 0.6, 0.44) turned square and squashed to 0.68 in Z (a
	-- square frustum 0.85 -> 1.10 wide, 0.58 -> 0.75 deep); two stacked boxes at the quarter widths.
	grainTank:add(
		G.part(
			G.merge(
				G.box(0.913, 0.22, 0.62):translate(0, 0.11, 0),
				G.box(1.04, 0.22, 0.707):translate(0, 0.33, 0)
			),
			PAINT,
			{ flat = true }
		)
	)
	grainTank:add(
		G.part(G.box(1.12, 0.06, 0.78):translate(0, 0.45, 0), PAINT_DARK, { flat = true })
	)
	local grain = G.part(G.icosahedron(1):scale(0.5, 0.17, 0.33), GRAIN, { flat = true })
	grain.name = "grain"
	grain.position:set(0, 0.47, 0)
	grainTank:add(grain)

	-- The cab: a glass box on the front of the body, a cream roof (crooked) and an orange beacon.
	local cab = G.group("cab")
	cab.position:set(CAB.x, CAB.bottom, (CAB.back + CAB.front) / 2)
	torso:add(cab)
	local cabDepth = CAB.front - CAB.back
	local cabHeight = CAB.top - CAB.bottom
	local glass = G.part(
		G.box(CAB.width, cabHeight, cabDepth):translate(0, cabHeight / 2, 0),
		GLASS,
		{ flat = true }
	)
	glass.name = "glass"
	cab:add(glass)
	-- Posts at the corners.
	local postGeos = {}
	for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		table.insert(
			postGeos,
			G.box(0.07, cabHeight, 0.07)
				:translate((c[1] * CAB.width) / 2, cabHeight / 2, (c[2] * cabDepth) / 2)
		)
	end
	cab:add(G.part(G.merge(table.unpack(postGeos)), CAB_FRAME, { flat = true }))
	local roof = G.group("roof")
	roof.position:set(0, cabHeight + 0.04, 0.03)
	roof.rotation:set(0.06, 0, -0.05)
	-- TS: RoundedBoxGeometry.
	roof:add(G.part(G.box(CAB.width + 0.16, 0.09, cabDepth + 0.2), ROOF, { flat = true }))
	cab:add(roof)
	local beacon = G.group("beacon")
	beacon.position:set(0.22, 0.05, -0.12)
	-- TS radii 0.07/0.08 and 0.06/0.07: straight cylinders at the mean (one Part each).
	beacon:add(G.part(G.cylinder(0.075, 0.075, 0.05, 8):translate(0, 0.02, 0), CAB_FRAME))
	local beaconLight =
		G.part(G.cylinder(0.065, 0.065, 0.12, 8):translate(0, 0.1, 0), BEACON, { flat = true })
	beacon:add(beaconLight)
	roof:add(beacon)

	-- Eyes pressed against the windshield (one bigger), and the wiper hanging like a crooked mustache.
	local eyes = {}
	for _, d in { { "eye-left", -0.18, 0.34, 0.17 }, { "eye-right", 0.18, 0.36, 0.14 } } do
		local e = P.eye(d[4], { iris = EYE_WHITE, pupilScale = 0.5 })
		e.name = d[1]
		e.position:set(d[2], d[3], cabDepth / 2 + 0.02)
		e.rotation.x = -0.25
		cab:add(e)
		table.insert(eyes, e)
	end
	local wiper = G.group("wiper")
	wiper.position:set(0.02, 0.1, cabDepth / 2 + 0.03)
	wiper:add(G.part(G.box(0.03, 0.04, 0.04), WIPER))
	wiper:add(G.part(G.box(0.42, 0.045, 0.03):translate(0.2, 0, 0.01), WIPER))
	cab:add(wiper)

	-- The feeder: a sloping throat from the front of the body down to the header.
	local feeder = G.part(G.box(0.72, 0.42, 0.5):rotateX(0.5), PAINT_DARK, { flat = true })
	feeder.name = "feeder"
	feeder.position:set(0, 0.62, FRONT + 0.12)
	torso:add(feeder)

	-- The header: a wide trough with crop dividers at the ends, knife guards along the front edge and
	-- the cross auger inside. It hinges at the bottom of the feeder.
	local header = G.group("header")
	header.position:set(0, 0.62, FRONT + 0.3)
	torso:add(header)
	local HW = HEAD.width
	local floorY = HEAD.floor
	local trough = G.part(
		G.merge(
			G.box(HW, 0.06, HEAD.front - HEAD.back)
				:translate(0, floorY + 0.03, (HEAD.front + HEAD.back) / 2),
			G.box(HW, 0.46, 0.07):translate(0, floorY + 0.23, HEAD.back),
			G.box(HW, 0.08, 0.2):rotateX(-0.6):translate(0, floorY + 0.47, HEAD.back + 0.06)
		),
		STEEL,
		{ flat = true }
	)
	trough.name = "trough"
	header:add(trough)
	local dividerGeos = {}
	for _, side in { -1, 1 } do
		table.insert(
			dividerGeos,
			G.box(0.07, 0.36, HEAD.front - HEAD.back)
				:translate(side * (HW / 2), floorY + 0.18, (HEAD.front + HEAD.back) / 2)
		)
		-- TS: a 4-sided cone squashed to 0.7 in X; a round cone here.
		table.insert(
			dividerGeos,
			G.cone(0.11, 0.42, 4)
				:rotateX(math.pi / 2)
				:translate(side * (HW / 2), floorY + 0.1, HEAD.front + 0.18)
		)
	end
	local dividers = G.part(G.merge(table.unpack(dividerGeos)), PAINT, { flat = true })
	dividers.name = "dividers"
	header:add(dividers)
	-- TS: 13 three-sided cones (0.045 wide at the base); thin straight cylinders here (one Part each).
	local knifeGeos = {}
	for i = 0, 12 do
		knifeGeos[i + 1] =
			G.cylinder(0.022, 0.022, 0.16, 3)
				:rotateX(math.pi / 2)
				:translate(-HW / 2 + 0.15 + (i * (HW - 0.3)) / 12, floorY + 0.04, HEAD.front + 0.06)
	end
	local knives = G.part(G.merge(table.unpack(knifeGeos)), TINE, { flat = true })
	knives.name = "knives"
	header:add(knives)
	local crossAuger = G.group("cross-auger")
	crossAuger.position:set(0, floorY + 0.16, HEAD.back + 0.2)
	crossAuger:add(
		G.part(
			G.cylinder(0.08, 0.08, HW - 0.14, 8):rotateZ(math.pi / 2),
			STEEL_DARK,
			{ flat = true }
		)
	)
	crossAuger:add(G.part(flightGeometry(G, HW - 0.2, 0.11, 7), TINE))
	header:add(crossAuger)

	-- The reel over the header: five slats with tines, on spiders at both ends and in the middle,
	-- held by two arms from the back of the header.
	local REEL_R = 0.34
	local reelAt = G.v3(0, floorY + 0.62, HEAD.back + 0.42)
	local armGeos = {}
	for _, side in { -1, 1 } do
		local from = G.v3(side * (HW / 2 - 0.1), floorY + 0.5, HEAD.back)
		local dir = reelAt:clone()
		dir.x = from.x
		dir:sub(from)
		local len = dir:length()
		table.insert(
			armGeos,
			pointAlong(G.box(0.07, len, 0.07):translate(0, len / 2, 0), dir):translate(
				from.x,
				from.y,
				from.z
			)
		)
	end
	local reelArms = G.part(G.merge(table.unpack(armGeos)), STEEL_DARK, { flat = true })
	reelArms.name = "reel-arms"
	header:add(reelArms)
	local reel = G.group("reel")
	reel.position:copy(reelAt)
	header:add(reel)
	local SLATS = 5
	local reelLength = HW - 0.22
	reel:add(
		G.part(
			G.cylinder(0.05, 0.05, reelLength + 0.08, 6):rotateZ(math.pi / 2),
			STEEL_DARK,
			{ flat = true }
		)
	)
	local spiderGeos = {}
	for _, x in { -reelLength / 2, 0, reelLength / 2 } do
		for i = 0, SLATS - 1 do
			table.insert(
				spiderGeos,
				G.box(0.035, REEL_R, 0.035)
					:translate(x, REEL_R / 2, 0)
					:rotateX((i / SLATS) * math.pi * 2)
			)
		end
	end
	reel:add(G.part(G.merge(table.unpack(spiderGeos)), STEEL_DARK, { flat = true }))
	local batGeos = {}
	for i = 0, SLATS - 1 do
		batGeos[i + 1] = G.box(reelLength + 0.06, 0.09, 0.06)
			:translate(0, REEL_R, 0)
			:rotateX((i / SLATS) * math.pi * 2)
	end
	reel:add(G.part(G.merge(table.unpack(batGeos)), BAT, { flat = true }))
	-- TS: 9 tapered tines per slat (0.012 -> 0.016); 3 straight ones per slat here (TS tine indices
	-- 0, 4 and 8: both ends and the middle).
	local tineGeos = {}
	for slat = 0, SLATS - 1 do
		for _, k in { 0, 4, 8 } do
			local x = -reelLength / 2 + 0.1 + (k / 8) * (reelLength - 0.2)
			table.insert(
				tineGeos,
				G.cylinder(0.014, 0.014, 0.16, 3)
					:translate(0, REEL_R - 0.08, 0.03)
					:rotateX(0.3)
					:translate(x, 0, 0)
					:rotateX((slat / SLATS) * math.pi * 2)
			)
		end
	end
	reel:add(G.part(G.merge(table.unpack(tineGeos)), TINE))
	-- Straw caught in the reel (TS: 5 and 4 blades; 3 and 2 here).
	local reelStraw = G.part(
		G.merge(
			pointAlong(strawGeometry(3, 0.2), G.v3(0.2, 1, 0.3)):translate(-0.5, REEL_R, 0),
			pointAlong(strawGeometry(2, 0.18), G.v3(-0.2, -0.4, 1)):translate(
				0.35,
				math.cos(2.5) * REEL_R,
				math.sin(2.5) * REEL_R
			)
		),
		STRAW
	)
	reel:add(reelStraw)

	-- The unloading auger, folded along her left side, its spout turned down; crooked.
	local auger = G.group("auger")
	auger.position:set(-0.5, TOP + 0.2, -0.86)
	auger.rotation:set(0, -0.3, 0)
	torso:add(auger)
	local augerLength = 1.25
	-- TS radii 0.075/0.085: straight at the mean (its rotateZ(PI / 8) only turns the octagon's facets).
	auger:add(
		G.part(
			G.cylinder(0.08, 0.08, augerLength, 8)
				:rotateX(math.pi / 2)
				:translate(0, 0, augerLength / 2),
			AUGER,
			{ flat = true }
		)
	)
	auger:add(
		G.part(G.cylinder(0.1, 0.1, 0.06, 8):rotateX(math.pi / 2):translate(0, 0, 0.42), STEEL_DARK)
	)
	auger:add(
		G.part(G.cylinder(0.1, 0.1, 0.06, 8):rotateX(math.pi / 2):translate(0, 0, 0.9), STEEL_DARK)
	)
	-- TS: flared 0.08 -> 0.11; straight at the mean (one Part).
	local spout = G.part(
		G.cylinder(0.095, 0.095, 0.22, 8):translate(0, -0.08, augerLength + 0.02),
		STEEL_DARK,
		{ flat = true }
	)
	auger:add(spout)
	auger:add(
		G.part(G.box(0.06, 0.32, 0.06):translate(0, -0.16, 0.05), STEEL_DARK, { flat = true })
	)

	-- The exhaust stack on the right, with a flapping rain cap, and puffs of smoke.
	local exhaust = G.group("exhaust")
	exhaust.position:set(0.4, TOP, -0.88)
	torso:add(exhaust)
	-- TS radii 0.06/0.07: straight at the mean (one Part).
	exhaust:add(
		G.part(G.cylinder(0.065, 0.065, 0.62, 7):translate(0, 0.31, 0), EXHAUST, { flat = true })
	)
	local exhaustCap = G.group("exhaust-cap")
	exhaustCap.position:set(0, 0.62, -0.06)
	exhaustCap:add(G.part(G.cylinder(0.08, 0.08, 0.025, 8):translate(0, 0, 0.06), EXHAUST))
	exhaust:add(exhaustCap)
	local smoke = G.group("smoke")
	exhaust:add(smoke)
	local puffs = {}
	for i = 1, 3 do
		local puff = G.part(G.icosahedron(1), SMOKE, { flat = true })
		smoke:add(puff)
		puffs[i] = puff
	end

	-- A plate riveted crooked over a dent on her right side, and bolts around the face of the body.
	local patch = G.group("patch")
	patch.position:set(W / 2 + 0.01, 1.05, -0.45)
	patch.rotation:set(-0.15, math.pi / 2, 0)
	patch:add(G.part(G.box(0.42, 0.32, 0.03), PLATE, { flat = true }))
	patch:add(bolts({
		{ -0.17, 0.12, 0.02 },
		{ 0.17, 0.12, 0.02 },
		{ -0.17, -0.12, 0.02 },
		{ 0.17, -0.12, 0.02 },
	}, BOLT))
	torso:add(patch)
	torso:add(bolts({
		{ -0.42, 1.34, FRONT + 0.01 },
		{ 0.42, 1.34, FRONT + 0.01 },
		{ -0.42, 0.95, FRONT + 0.01 },
		{ 0.42, 0.95, FRONT + 0.01 },
	}, BOLT))

	-- Straw out of the rear spreader.
	local straw = G.part(pointAlong(strawGeometry(7, 0.3, 1.6), G.v3(0, -0.3, -1)), STRAW)
	straw.name = "straw"
	straw.position:set(0, 0.55, BACK - 0.02)
	torso:add(straw)

	local function animate(state)
		local time = state.time
		local moving = state.moving
		local attackAge = state.attackAge or math.huge
		local dashing = state.dashing
		local spinning = state.spinning

		local freq = if moving then 8 else 2
		local phase = math.sin(time * freq)
		-- The sweep (attack and super alike): the header swings down and out, the reel whirls.
		local sweeping = attackAge >= 0 and attackAge < 0.4
		local sweep = if sweeping then math.sin((attackAge / 0.4) * math.pi) else 0
		local charge = if dashing then 1 else 0

		local roll = if moving or dashing or spinning then time * (if dashing then 14 else 7) else 0
		for idx, spin in wheelSpins do
			local i = idx - 1 -- TS index
			spin.rotation.x = if i < 2 then roll else roll * 1.6
		end
		body.rotation.y = if spinning then time * 10 else 0
		-- The engine rumbles even at rest; she bounces heavily on the move.
		local rumble = math.sin(time * 41) * 0.006
		body.position.y = if moving then math.abs(phase) * 0.03 else 0
		torso.position.y = rumble
		torso.rotation:set(
			(if moving then 0.03 + phase * 0.02 else 0) + sweep * 0.03 + charge * 0.04,
			0,
			if moving then math.sin(time * freq * 0.5) * 0.03 else math.sin(time * 1.1) * 0.006
		)

		header.rotation.x = sweep * 0.3
			+ charge * 0.15
			+ (if moving then phase * 0.04 else math.sin(time * 1.4) * 0.015)
		header.position.z = FRONT + 0.3 + sweep * 0.18 + charge * 0.08
		header.rotation.z = 0.025 -- One end lower: bent on purpose.
		local reelSpeed = if dashing or spinning
			then 16
			elseif sweeping then 12
			elseif moving then 4.5
			else 1.3
		reel.rotation.x = time * reelSpeed + sweep * 2.5
		crossAuger.rotation.x = -time * (if dashing then 18 elseif moving then 8 else 3)

		-- Eyes: wide while she sweeps and charges, rolling a little at rest.
		local stare = 1 + sweep * 0.15 + charge * 0.1
		for idx, e in eyes do
			local i = idx - 1 -- TS index
			e.scale:set(stare, stare * (if dashing then 0.75 else 1), 0.65)
			e.rotation.y = math.sin(time * 0.7 + i) * 0.12
		end
		wiper.rotation.z = -0.15
			+ math.sin(time * (if moving then 6 else 1.5)) * (if moving then 0.5 else 0.12)
		beaconLight.rotation.y = time * 6

		local busy = moving or dashing
		exhaustCap.rotation.x = -math.max(0, math.sin(time * (if busy then 18 else 6)))
			* (if busy then 0.9 else 0.4)
		for idx, puff in puffs do
			local i = idx - 1 -- TS index
			local u = (((time * (if busy then 1.4 else 0.6) + i / #puffs) % 1) + 1) % 1
			puff.position:set(
				math.sin(u * 3 + i) * 0.05,
				0.7 + u * 0.5,
				-u * (if busy then 0.5 else 0.1)
			)
			puff.scale:setScalar((0.06 + u * 0.12) * (1 - u * 0.5) * (if dashing then 1.4 else 1))
		end
		straw.rotation.x = if moving then math.sin(time * 12) * 0.12 else 0
		auger.rotation.z = if moving then math.sin(time * freq - 1) * 0.02 else 0
	end

	-- The resting pose is set here, so the model is whole even if nobody animates it.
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
