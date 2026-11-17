--!nocheck
-- Robô Colheitadeira, blocky toy style (docs/ART-STYLE.md; was a port of packages/client/src/models/harvester-bot.ts).
--
-- The biggest machine of the cast, a squat combine harvester, slow and unstoppable, who thinks every
-- enemy is wheat. A harvest-yellow block body on two huge lugged tires (and two small ones behind),
-- the cab on top with the face on its windshield (box eyes, angry brows, a toothy grin, a crooked
-- wiper) and an orange beacon on the roof. In front, the wide header with pointed crop dividers,
-- knife guards and the cross auger inside; over it, the reel of slats that never stops turning.
-- The grain tank behind the cab is full to the top; the unloading auger is folded along her left
-- side, the exhaust stack on the right puffs smoke.
--
-- Her attack swings the header down and forward while the reel whirls (a sweep that pulls); the
-- super (`dashing`) lowers the header and charges with the reel at full speed.
--
-- Rig contract (skins and animate use these): body, torso, chassis, shell, skirt, grain-tank, grain,
-- cab, glass, windshield, roof, beacon, face, eye-left, eye-right, brow-left, brow, mouth, wiper, feeder,
-- header, trough, dividers, knives, cross-auger, reel, reel-arms, auger, exhaust, exhaust-cap,
-- smoke, patch, vents, straw, wheel-left, wheel-right, wheel-back-left, wheel-back-right, plus the
-- color constants below (HARVESTER_COLORS).
--
-- The module is a callable table: `require(script)(G, P)` builds the model; the fields
-- (HARVESTER_COLORS, HARVESTER_BODY, HARVESTER_CAB, HARVESTER_HEADER) are for the skins.

local M = {}

-- One hex per role (skins recolor by value).
local PAINT = 0xffd43a
local PAINT_DARK = 0xeaa822
local STEEL = 0xb4bec8
local STEEL_DARK = 0x5f6b78
local BAT = 0xffdf5a
local TINE = 0xdfe6f0
local GLASS = 0x9fdcf0
local CAB_FRAME = 0x37474f
local ROOF = 0xf4f1e8
local BEACON = 0xff8a1f
local WIPER = 0x263238
local TIRE = 0x33393d
local HUB = 0xe8a91c
local GRAIN = 0xf0c25a
local AUGER = 0xf5b820
local EXHAUST = 0x4b5a62
local SMOKE = 0xdde3e6
local PLATE = 0x9fb0b8
local STRAW = 0xffe38a
local VENT = 0x2f3c43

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
	wiper = WIPER,
	tire = TIRE,
	hub = HUB,
	grain = GRAIN,
	auger = AUGER,
	exhaust = EXHAUST,
	smoke = SMOKE,
	plate = PLATE,
	straw = STRAW,
	vent = VENT,
}

-- The main body, in the 'torso' group (model units; feet on y = 0, front +Z): a box `width` wide
-- from `bottom` to `top`, `back` to `front`.
M.HARVESTER_BODY = { width = 1.0, bottom = 0.4, top = 1.36, back = -0.92, front = 0.3 }
-- The cab on top of the front of the body, in the 'torso' group: its glass box; the windshield on
-- its front leans back by `lean` from its bottom edge, with the face on it (the eyes `faceY` up the
-- windshield).
M.HARVESTER_CAB = { x = -0.04, width = 0.82, bottom = 1.36, top = 1.98, back = -0.18, front = 0.36, faceY = 0.4, lean = 0.32 }
-- The header in front, in its own 'header' group (whose origin is its hinge on the feeder): a trough
-- `width` wide, its floor at `floor`, from its back wall at `back` to its front edge at `front`.
M.HARVESTER_HEADER = { width = 2.0, back = 0.08, front = 0.64, floor = -0.4 }

local W, B0, TOP, BACK, FRONT =
	M.HARVESTER_BODY.width, M.HARVESTER_BODY.bottom, M.HARVESTER_BODY.top, M.HARVESTER_BODY.back, M.HARVESTER_BODY.front
local CAB = M.HARVESTER_CAB
local HEAD = M.HARVESTER_HEADER
local HEADER_Y, HEADER_Z = 0.62, FRONT + 0.3

local function create(G, P)
	local S = require(script.Parent["style-farm"])(G, P)
	local function box(w, h, d, color, x, y, z)
		local m = G.part(G.box(w, h, d), color, { flat = true })
		m.position:set(x or 0, y or 0, z or 0)
		return m
	end

	local root = G.group("harvester-bot")
	local body = G.group("body")
	root:add(body)

	-- Two huge drive tires in front and two small steering ones behind.
	local wheelSpins = {}
	for _, w in {
		{ "wheel-left", -1, 0.5, 0.3, 0.0, 8 },
		{ "wheel-right", 1, 0.5, 0.3, 0.0, 8 },
		{ "wheel-back-left", -1, 0.28, 0.2, -0.72, 0 },
		{ "wheel-back-right", 1, 0.28, 0.2, -0.72, 0 },
	} do
		local name, side, radius, width = w[1], w[2], w[3], w[4]
		local wheel = G.group(name)
		wheel.position:set(side * (W / 2 + width / 2 + 0.02), radius, w[5])
		local spin = S.tire(radius, width, TIRE, HUB, w[6])
		wheel:add(spin)
		body:add(wheel)
		table.insert(wheelSpins, spin)
	end

	local torso = G.group("torso")
	body:add(torso)

	local chassis = G.part(
		G.merge(
			G.box(W - 0.1, 0.12, FRONT - BACK - 0.1):translate(0, B0 - 0.03, (BACK + FRONT) / 2),
			G.box(W + 0.36, 0.12, 0.12):translate(0, 0.5, 0),
			G.box(W + 0.2, 0.1, 0.1):translate(0, 0.28, -0.72)
		),
		STEEL_DARK,
		{ flat = true, name = "chassis" }
	)
	torso:add(chassis)
	local shell = box(W, TOP - B0, FRONT - BACK, PAINT, 0, (B0 + TOP) / 2, (BACK + FRONT) / 2)
	shell.name = "shell"
	torso:add(shell)
	local skirt = box(W + 0.04, 0.12, FRONT - BACK + 0.04, PAINT_DARK, 0, B0 + 0.07, (BACK + FRONT) / 2)
	skirt.name = "skirt"
	torso:add(skirt)

	-- Vents on the back.
	local ventGeos = {}
	for i = 0, 2 do
		ventGeos[i + 1] = G.box(0.62, 0.07, 0.03):translate(0, 1.16 - i * 0.14, BACK - 0.01)
	end
	torso:add(G.part(G.merge(table.unpack(ventGeos)), VENT, { flat = true, name = "vents" }))

	-- The grain tank behind the cab, wider at the top and full of grain.
	local grainTank = G.group("grain-tank")
	grainTank.position:set(0.02, TOP, -0.58)
	torso:add(grainTank)
	grainTank:add(G.part(
		G.merge(G.box(0.88, 0.22, 0.6):translate(0, 0.11, 0), G.box(1.04, 0.24, 0.7):translate(0, 0.34, 0)),
		PAINT,
		{ flat = true }
	))
	grainTank:add(box(1.1, 0.07, 0.76, PAINT_DARK, 0, 0.47, 0))
	local grain = G.part(
		G.merge(G.box(0.94, 0.08, 0.62):translate(0, 0.5, 0), G.box(0.5, 0.08, 0.36):translate(-0.08, 0.57, 0.02)),
		GRAIN,
		{ flat = true, name = "grain" }
	)
	grainTank:add(grain)

	-- The cab: a glass box on the front of the body, its windshield leaning back so the face on it
	-- looks up at the game camera, a cream roof (crooked) and an orange beacon.
	local cab = G.group("cab")
	cab.position:set(CAB.x, CAB.bottom, (CAB.back + CAB.front) / 2)
	torso:add(cab)
	local cabDepth = CAB.front - CAB.back
	local cabHeight = CAB.top - CAB.bottom
	local slant = cabHeight * math.tan(CAB.lean) -- how far back the windshield's top edge sits
	local glassFront = cabDepth / 2 - slant
	local glass = G.part(
		G.merge(
			G.box(CAB.width, cabHeight, glassFront + cabDepth / 2):translate(0, cabHeight / 2, (glassFront - cabDepth / 2) / 2),
			G.box(CAB.width, cabHeight * 0.4, slant * 0.55):translate(0, cabHeight * 0.2, glassFront + slant * 0.27)
		),
		GLASS,
		{ flat = true, name = "glass" }
	)
	cab:add(glass)
	cab:add(G.part(
		G.merge(
			G.box(0.08, cabHeight, 0.08):translate(-CAB.width / 2, cabHeight / 2, -cabDepth / 2),
			G.box(0.08, cabHeight, 0.08):translate(CAB.width / 2, cabHeight / 2, -cabDepth / 2)
		),
		CAB_FRAME,
		{ flat = true }
	))
	-- The windshield: a framed glass slab hinged at its bottom front edge.
	local windshield = G.group("windshield")
	windshield.position:set(0, 0, cabDepth / 2)
	windshield.rotation.x = -CAB.lean
	cab:add(windshield)
	local slab = cabHeight / math.cos(CAB.lean)
	windshield:add(box(CAB.width + 0.08, slab + 0.04, 0.06, CAB_FRAME, 0, slab / 2, -0.05))
	windshield:add(box(CAB.width - 0.06, slab - 0.08, 0.04, GLASS, 0, slab / 2, -0.01))
	local roof = G.group("roof")
	roof.position:set(0, cabHeight + 0.05, (glassFront + 0.04 - cabDepth / 2 - 0.08) / 2)
	roof.rotation:set(0.05, 0, -0.05)
	roof:add(box(CAB.width + 0.16, 0.1, glassFront + 0.04 + cabDepth / 2 + 0.08, ROOF))
	cab:add(roof)
	local beacon = G.group("beacon")
	beacon.position:set(0.24, 0.05, -0.06)
	beacon:add(box(0.16, 0.05, 0.16, CAB_FRAME, 0, 0.02, 0))
	local beaconLight = box(0.13, 0.14, 0.13, BEACON, 0, 0.11, 0)
	beacon:add(beaconLight)
	roof:add(beacon)

	-- The face on the windshield, and the wiper hanging crooked under it.
	local face = G.group("face")
	face.position:set(0, CAB.faceY, 0)
	windshield:add(face)
	local features = P.faceKit({ width = 0.44, eye = 0.23, mood = "angry", mouth = "grin", mouthY = -0.24 })
	face:add(features)
	local eyes = { features:getObjectByName("eye-left"), features:getObjectByName("eye-right") }
	local wiper = G.group("wiper")
	wiper.position:set(0.3, -CAB.faceY + 0.05, 0.03)
	wiper:add(box(0.05, 0.05, 0.05, WIPER))
	wiper:add(box(0.36, 0.04, 0.03, WIPER, -0.17, 0, 0.01))
	face:add(wiper)

	-- The feeder: a sloping throat from the front of the body down to the header.
	local feeder = box(0.72, 0.42, 0.5, PAINT_DARK, 0, 0.64, FRONT + 0.12)
	feeder.name = "feeder"
	feeder.rotation.x = 0.5
	torso:add(feeder)

	-- The header: a wide trough with pointed crop dividers at the ends, knife guards along the front
	-- edge and the cross auger inside. It hinges at the bottom of the feeder.
	local header = G.group("header")
	header.position:set(0, HEADER_Y, HEADER_Z)
	torso:add(header)
	local HW = HEAD.width
	local floorY = HEAD.floor
	local trough = G.part(
		G.merge(
			G.box(HW, 0.07, HEAD.front - HEAD.back):translate(0, floorY + 0.035, (HEAD.front + HEAD.back) / 2),
			G.box(HW, 0.46, 0.08):translate(0, floorY + 0.23, HEAD.back),
			G.box(HW, 0.08, 0.22):rotateX(-0.6):translate(0, floorY + 0.47, HEAD.back + 0.06)
		),
		STEEL,
		{ flat = true, name = "trough" }
	)
	header:add(trough)
	local dividerGeos = {}
	for _, side in { -1, 1 } do
		table.insert(dividerGeos, G.box(0.1, 0.34, HEAD.front - HEAD.back):translate(side * HW / 2, floorY + 0.17, (HEAD.front + HEAD.back) / 2))
		table.insert(dividerGeos, G.box(0.1, 0.24, 0.24):rotateX(math.pi / 4):translate(side * HW / 2, floorY + 0.12, HEAD.front + 0.02))
	end
	header:add(G.part(G.merge(table.unpack(dividerGeos)), PAINT, { flat = true, name = "dividers" }))
	local knifeGeos = {}
	for i = 0, 5 do
		knifeGeos[i + 1] = G.box(0.07, 0.05, 0.16):translate(-HW / 2 + 0.22 + i * (HW - 0.44) / 5, floorY + 0.03, HEAD.front + 0.06)
	end
	header:add(G.part(G.merge(table.unpack(knifeGeos)), TINE, { flat = true, name = "knives" }))
	local crossAuger = G.group("cross-auger")
	crossAuger.position:set(0, floorY + 0.17, HEAD.back + 0.2)
	crossAuger:add(G.part(G.cylinder(0.08, 0.08, HW - 0.16, 8):rotateZ(math.pi / 2), STEEL_DARK))
	local flights = {}
	for i = 0, 3 do
		local x = -HW / 2 + 0.3 + i * (HW - 0.6) / 3
		flights[i + 1] = G.box(0.05, 0.26, 0.26):rotateX(i * 0.6):rotateY(0.3):translate(x, 0, 0)
	end
	crossAuger:add(G.part(G.merge(table.unpack(flights)), TINE, { flat = true }))
	header:add(crossAuger)

	-- The reel over the header: five slats on spiders at both ends, held by two arms.
	local REEL_R = 0.34
	local reelAt = G.v3(0, floorY + 0.64, HEAD.back + 0.42)
	local reelLength = HW - 0.24
	local armGeos = {}
	for _, side in { -1, 1 } do
		local from = G.v3(side * (HW / 2 - 0.1), floorY + 0.5, HEAD.back)
		local to = G.v3(from.x, reelAt.y, reelAt.z)
		local dir = G.v3():subVectors(to, from)
		local len = dir:length()
		table.insert(
			armGeos,
			G.box(0.08, 0.08, len):rotateX(-math.atan2(dir.y, dir.z)):translate(from.x, (from.y + to.y) / 2, (from.z + to.z) / 2)
		)
	end
	header:add(G.part(G.merge(table.unpack(armGeos)), STEEL_DARK, { flat = true, name = "reel-arms" }))
	local reel = G.group("reel")
	reel.position:copy(reelAt)
	header:add(reel)
	local SLATS = 5
	reel:add(G.part(G.cylinder(0.05, 0.05, reelLength + 0.1, 6):rotateZ(math.pi / 2), STEEL_DARK))
	local spokeGeos = {}
	for _, x in { -reelLength / 2, reelLength / 2 } do
		for i = 0, SLATS - 1 do
			table.insert(spokeGeos, G.box(0.05, REEL_R, 0.05):translate(x, REEL_R / 2, 0):rotateX((i / SLATS) * math.pi * 2))
		end
	end
	reel:add(G.part(G.merge(table.unpack(spokeGeos)), STEEL_DARK, { flat = true }))
	local batGeos = {}
	for i = 0, SLATS - 1 do
		batGeos[i + 1] = G.box(reelLength + 0.06, 0.1, 0.08):translate(0, REEL_R, 0):rotateX((i / SLATS) * math.pi * 2)
	end
	reel:add(G.part(G.merge(table.unpack(batGeos)), BAT, { flat = true }))

	-- The unloading auger, folded along her left side, its spout turned down; crooked.
	local auger = G.group("auger")
	auger.position:set(-0.52, TOP + 0.2, -0.86)
	auger.rotation:set(0, -0.3, 0)
	torso:add(auger)
	local augerLength = 1.2
	auger:add(box(0.16, 0.16, augerLength, AUGER, 0, 0, augerLength / 2))
	auger:add(box(0.2, 0.22, 0.2, STEEL_DARK, 0, -0.1, augerLength))
	auger:add(box(0.08, 0.32, 0.08, STEEL_DARK, 0, -0.16, 0.08))

	-- The exhaust stack on the right, with a flapping rain cap, and puffs of smoke.
	local exhaust = G.group("exhaust")
	exhaust.position:set(0.4, TOP, -0.86)
	torso:add(exhaust)
	exhaust:add(G.part(G.cylinder(0.075, 0.075, 0.62, 8):translate(0, 0.31, 0), EXHAUST))
	local exhaustCap = G.group("exhaust-cap")
	exhaustCap.position:set(0, 0.63, -0.07)
	exhaustCap:add(box(0.18, 0.03, 0.18, EXHAUST, 0, 0, 0.07))
	exhaust:add(exhaustCap)
	local smoke = G.group("smoke")
	exhaust:add(smoke)
	local puffs = {}
	for i = 1, 3 do
		local puff = G.part(G.box(1, 1, 1):rotateY(i * 0.7):rotateX(0.4), SMOKE, { flat = true })
		smoke:add(puff)
		puffs[i] = puff
	end

	-- A plate riveted crooked over a dent on her right side.
	local patch = box(0.03, 0.32, 0.42, PLATE, W / 2 + 0.015, 1.02, -0.45)
	patch.name = "patch"
	patch.rotation.x = -0.15
	torso:add(patch)

	-- Straw out of the rear spreader.
	local straw = G.part(S.strawGeometry(5, 0.32, 1.5):rotateX(-1.85), STRAW, { flat = true, name = "straw" })
	straw.position:set(0, 0.56, BACK - 0.02)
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
			spin.rotation.x = if idx <= 2 then roll else roll * 1.6
		end
		body.rotation.y = if spinning then time * 10 else 0
		-- The engine rumbles even at rest; she bounces heavily on the move.
		body.position.y = if moving then math.abs(phase) * 0.03 else 0
		torso.position.y = math.sin(time * 41) * 0.006
		torso.rotation:set(
			(if moving then 0.03 + phase * 0.02 else 0) + sweep * 0.03 + charge * 0.04,
			0,
			if moving then math.sin(time * freq * 0.5) * 0.03 else math.sin(time * 1.1) * 0.006
		)

		header.rotation.x = sweep * 0.3 + charge * 0.15 + (if moving then phase * 0.04 else math.sin(time * 1.4) * 0.015)
		header.position.z = HEADER_Z + sweep * 0.18 + charge * 0.08
		header.rotation.z = 0.025 -- One end lower: bent on purpose.
		local reelSpeed = if dashing or spinning then 16 elseif sweeping then 12 elseif moving then 4.5 else 1.3
		reel.rotation.x = time * reelSpeed + sweep * 2.5
		crossAuger.rotation.x = -time * (if dashing then 18 elseif moving then 8 else 3)

		-- Eyes: wide while she sweeps and charges, narrowed when she charges.
		local stare = 1 + sweep * 0.18 + charge * 0.1
		for _, e in eyes do
			e.scale:set(stare, stare * (if dashing then 0.7 else 1), 1)
		end
		wiper.rotation.z = -0.15 + math.sin(time * (if moving then 6 else 1.5)) * (if moving then 0.5 else 0.12)
		beaconLight.rotation.y = time * 6

		local busy = moving or dashing
		exhaustCap.rotation.x = -math.max(0, math.sin(time * (if busy then 18 else 6))) * (if busy then 0.9 else 0.4)
		for idx, puff in puffs do
			local i = idx - 1
			local u = (((time * (if busy then 1.4 else 0.6) + i / #puffs) % 1) + 1) % 1
			puff.position:set(math.sin(u * 3 + i) * 0.05, 0.72 + u * 0.5, -u * (if busy then 0.5 else 0.1))
			puff.scale:setScalar((0.1 + u * 0.16) * (1 - u * 0.5) * (if dashing then 1.4 else 1))
		end
		straw.rotation.x = if moving then math.sin(time * 12) * 0.12 else 0
		auger.rotation.z = if moving then math.sin(time * freq - 1) * 0.02 else 0
	end

	-- The resting pose is set here, so the model is whole even if nobody animates it.
	animate({ time = 0, moving = false, attackAge = math.huge, dashing = false, spinning = false })
	return { root = root, animate = animate }
end

return setmetatable(M, {
	__call = function(_, G, P)
		return create(G, P)
	end,
})
